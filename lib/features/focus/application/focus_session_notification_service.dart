import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'focus_session_controller.dart';

const String focusSessionNotificationsDisabledHint =
    'Notifications are off. Enable them in Android Settings to receive session-end alerts.';

abstract interface class FocusSessionNotificationService {
  Future<void> initialize();

  void setNotificationTapHandler(void Function()? handler);

  Future<bool> areNotificationsEnabled();

  Future<bool> shouldRequestNotificationPermission();

  Future<bool> requestNotificationPermission();

  Future<void> markNotificationPermissionHandled();

  Future<void> scheduleCompletion({
    required FocusMode mode,
    required DateTime endsAtUtc,
  });

  Future<void> cancelCompletion();
}

class NoopFocusSessionNotificationService
    implements FocusSessionNotificationService {
  @override
  Future<void> initialize() async {}

  @override
  void setNotificationTapHandler(void Function()? handler) {}

  @override
  Future<bool> areNotificationsEnabled() async => true;

  @override
  Future<bool> shouldRequestNotificationPermission() async => false;

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<void> markNotificationPermissionHandled() async {}

  @override
  Future<void> scheduleCompletion({
    required FocusMode mode,
    required DateTime endsAtUtc,
  }) async {}

  @override
  Future<void> cancelCompletion() async {}
}

final focusSessionNotificationServiceProvider =
    Provider<FocusSessionNotificationService>(
  (ref) => NoopFocusSessionNotificationService(),
);

final focusSessionNotificationHintProvider =
    NotifierProvider<FocusSessionNotificationHintController, String?>(
  FocusSessionNotificationHintController.new,
);

class FocusSessionNotificationHintController extends Notifier<String?> {
  @override
  String? build() => null;

  void show([String message = focusSessionNotificationsDisabledHint]) {
    state = message;
  }

  void clear() {
    state = null;
  }
}

class FocusSessionNotificationHint extends ConsumerWidget {
  const FocusSessionNotificationHint({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hint = ref.watch(focusSessionNotificationHintProvider);
    if (hint == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Text(
        hint,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.secondary,
              fontSize: 11,
              height: 1.35,
            ),
      ),
    );
  }
}

class FocusSessionNotificationScheduler {
  FocusSessionNotificationScheduler({
    required FocusSessionNotificationService service,
    required ValueChanged<String?> onHintChanged,
    DateTime Function()? clock,
  })  : _service = service,
        _onHintChanged = onHintChanged,
        _clock = clock ?? DateTime.now;

  final FocusSessionNotificationService _service;
  final ValueChanged<String?> _onHintChanged;
  final DateTime Function() _clock;

  Future<void> _operations = Future<void>.value();
  FocusSessionState? _latestState;
  bool _isBackground = false;
  bool _disposed = false;
  bool _hasScheduledNotification = false;
  FocusMode? _scheduledMode;
  DateTime? _scheduledEndAtUtc;

  Future<void> restore(FocusSessionState state) {
    _latestState = state;
    return _enqueueSync();
  }

  Future<void> onSessionChanged({
    required FocusSessionState? previous,
    required FocusSessionState next,
  }) {
    if (previous != null &&
        previous.isRunning == next.isRunning &&
        previous.isComplete == next.isComplete &&
        previous.mode == next.mode &&
        previous.countdownEndsAtUtc == next.countdownEndsAtUtc) {
      return Future<void>.value();
    }
    _latestState = next;
    return _enqueueSync();
  }

  Future<void> onLifecycleChanged(AppLifecycleState lifecycleState) {
    _isBackground = lifecycleState == AppLifecycleState.hidden ||
        lifecycleState == AppLifecycleState.paused ||
        lifecycleState == AppLifecycleState.detached;
    return _enqueueSync();
  }

  Future<void> _enqueueSync() {
    final operation = _operations.then((_) async {
      if (!_disposed) await _synchronize();
    });
    _operations = operation.catchError((Object error, StackTrace stackTrace) {
      debugPrint('FocusOra session notification sync failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      _onHintChanged(
        'Session alerts could not be scheduled. Check notification settings.',
      );
    });
    return _operations;
  }

  Future<void> _synchronize() async {
    final session = _latestState;
    final deadline = session?.countdownEndsAtUtc?.toUtc();
    final hasFutureCountdown = session != null &&
        session.isRunning &&
        !session.isComplete &&
        session.mode.isCountdown &&
        deadline != null &&
        deadline.isAfter(_clock().toUtc());

    if (!hasFutureCountdown) {
      await _cancelIfNeeded(force: true);
      _onHintChanged(null);
      return;
    }

    final enabled = await _service.areNotificationsEnabled();
    if (!enabled) {
      await _cancelIfNeeded(force: true);
      _onHintChanged(focusSessionNotificationsDisabledHint);
      return;
    }

    _onHintChanged(null);
    if (!_isBackground) {
      // Foreground countdowns are completed by the live timer. Cancelling
      // here prevents a scheduled alert appearing over the completed screen.
      await _cancelIfNeeded(force: true);
      return;
    }

    if (_hasScheduledNotification &&
        _scheduledMode == session.mode &&
        _scheduledEndAtUtc == deadline) {
      return;
    }

    await _cancelIfNeeded(force: false);
    await _service.scheduleCompletion(
      mode: session.mode,
      endsAtUtc: deadline!,
    );
    _hasScheduledNotification = true;
    _scheduledMode = session.mode;
    _scheduledEndAtUtc = deadline;
  }

  Future<void> _cancelIfNeeded({required bool force}) async {
    if (force || _hasScheduledNotification) {
      await _service.cancelCompletion();
    }
    _hasScheduledNotification = false;
    _scheduledMode = null;
    _scheduledEndAtUtc = null;
  }

  Future<void> dispose() async {
    _disposed = true;
    await _operations;
  }
}

class FocusSessionNotificationCoordinator extends ConsumerStatefulWidget {
  const FocusSessionNotificationCoordinator({
    required this.child,
    super.key,
  });

  final Widget child;

  @override
  ConsumerState<FocusSessionNotificationCoordinator> createState() =>
      _FocusSessionNotificationCoordinatorState();
}

class _FocusSessionNotificationCoordinatorState
    extends ConsumerState<FocusSessionNotificationCoordinator>
    with WidgetsBindingObserver {
  late final FocusSessionNotificationScheduler _scheduler;

  @override
  void initState() {
    super.initState();
    _scheduler = FocusSessionNotificationScheduler(
      service: ref.read(focusSessionNotificationServiceProvider),
      onHintChanged: (message) {
        if (!mounted) return;
        if (message == null) {
          ref.read(focusSessionNotificationHintProvider.notifier).clear();
        } else {
          ref.read(focusSessionNotificationHintProvider.notifier).show(message);
        }
      },
    );
    WidgetsBinding.instance.addObserver(this);
    unawaited(_scheduler.onLifecycleChanged(AppLifecycleState.resumed));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_scheduler.restore(ref.read(focusSessionProvider)));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(_scheduler.onLifecycleChanged(state));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<FocusSessionState>(
      focusSessionProvider,
      (previous, next) {
        unawaited(
          _scheduler.onSessionChanged(previous: previous, next: next),
        );
      },
    );
    return widget.child;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_scheduler.dispose());
    super.dispose();
  }
}

Future<void> startFocusSessionWithNotificationPermission(
  BuildContext context,
  WidgetRef ref,
) async {
  final session = ref.read(focusSessionProvider);
  final service = ref.read(focusSessionNotificationServiceProvider);

  if (session.mode.isCountdown) {
    try {
      final enabled = await service.areNotificationsEnabled();
      if (!enabled && await service.shouldRequestNotificationPermission()) {
        if (!context.mounted) return;
        final shouldRequest = await showDialog<bool>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: const Text('Allow session alerts?'),
                content: const Text(
                  'Allow notifications so FocusOra can alert you when this timer ends in the background.',
                ),
                actions: <Widget>[
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: const Text('Not now'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    child: const Text('Continue'),
                  ),
                ],
              ),
            ) ??
            false;
        if (!context.mounted) return;

        if (shouldRequest) {
          final granted = await service.requestNotificationPermission();
          if (!granted) {
            ref.read(focusSessionNotificationHintProvider.notifier).show();
          }
        } else {
          await service.markNotificationPermissionHandled();
          ref.read(focusSessionNotificationHintProvider.notifier).show();
        }
      } else if (!enabled) {
        ref.read(focusSessionNotificationHintProvider.notifier).show();
      } else {
        ref.read(focusSessionNotificationHintProvider.notifier).clear();
      }
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not request notification permission: $error');
      debugPrintStack(stackTrace: stackTrace);
      ref.read(focusSessionNotificationHintProvider.notifier).show();
    }
  }

  await ref.read(focusSessionProvider.notifier).start();
}
