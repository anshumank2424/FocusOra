import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'focus_session_controller.dart';
import 'focus_journey_controller.dart';
import 'focus_session_end_alert_style.dart';
import 'focus_session_notification_style.dart';

export 'focus_session_end_alert_style.dart'
    show FocusSessionEndAlertStyle;
export 'focus_session_notification_style.dart'
    show FocusSessionNotificationStyle;
export 'focus_session_notification_content.dart'
    show focusSessionPauseActionId, focusSessionResumeActionId,
        focusSessionStopActionId, focusSessionStartBreakActionId,
        focusSessionNewSessionActionId, focusSessionStartFocusActionId;

enum FocusSessionNotificationIssue {
  permissionDenied,
  exactAlarmNotAllowed,
  initializationFailed,
  schedulingFailed,
}

class FocusSessionNotificationHintState {
  const FocusSessionNotificationHintState({
    required this.issue,
    this.errorText,
  });

  final FocusSessionNotificationIssue issue;
  final String? errorText;

  String get message => switch (issue) {
        FocusSessionNotificationIssue.permissionDenied =>
          'Notification permission is denied. Enable FocusOra notifications in Android Settings.',
        FocusSessionNotificationIssue.exactAlarmNotAllowed =>
          'Exact alarms are not allowed. Session alerts may be delayed until this is enabled.',
        FocusSessionNotificationIssue.initializationFailed =>
          'Notification initialization failed: ${errorText ?? 'Unknown error'}',
        FocusSessionNotificationIssue.schedulingFailed =>
          'Session alert scheduling failed: ${errorText ?? 'Unknown error'}',
      };
}

abstract interface class FocusSessionNotificationService {
  String? get initializationError;
  Future<void> initialize();

  void setNotificationTapHandler(void Function(String? actionId)? handler);

  Future<void> showOngoingSession({required FocusSessionState session});

  Future<void> showPausedSession({required FocusSessionState session});

  Future<void> showCompletion({
    required FocusSessionState session,
    required FocusSessionEndAlertStyle endAlertStyle,
  });

  FocusSessionEndAlertStyle get endAlertStyle;

  Future<void> setEndAlertStyle(FocusSessionEndAlertStyle style);

  FocusSessionNotificationStyle get notificationStyle;

  Future<void> setNotificationStyle(FocusSessionNotificationStyle style);

  Future<void> openEndAlertChannelSettings({
    required FocusSessionEndAlertStyle style,
  });

  Future<bool> areNotificationsEnabled();

  Future<bool> shouldRequestNotificationPermission();

  Future<bool> requestNotificationPermission();

  Future<void> markNotificationPermissionHandled();

  Future<bool> scheduleCompletion({
    required FocusSessionState session,
    required DateTime endsAtUtc,
    required FocusSessionEndAlertStyle endAlertStyle,
  });

  Future<bool> requestExactAlarmsPermission();

  Future<void> openNotificationSettings();

  Future<void> cancelCompletion();
}

class NoopFocusSessionNotificationService
    implements FocusSessionNotificationService {
  FocusSessionEndAlertStyle _endAlertStyle =
      FocusSessionEndAlertStyle.defaultStyle;
  FocusSessionNotificationStyle _notificationStyle =
      FocusSessionNotificationStyle.defaultStyle;

  @override
  FocusSessionEndAlertStyle get endAlertStyle => _endAlertStyle;

  @override
  FocusSessionNotificationStyle get notificationStyle => _notificationStyle;

  @override
  String? get initializationError => null;

  @override
  Future<void> initialize() async {}

  @override
  void setNotificationTapHandler(void Function(String? actionId)? handler) {}

  @override
  Future<void> showOngoingSession({required FocusSessionState session}) async {}

  @override
  Future<void> showPausedSession({required FocusSessionState session}) async {}

  @override
  Future<void> showCompletion({
    required FocusSessionState session,
    required FocusSessionEndAlertStyle endAlertStyle,
  }) async {}

  @override
  Future<void> setEndAlertStyle(FocusSessionEndAlertStyle style) async {
    _endAlertStyle = style;
  }

  @override
  Future<void> setNotificationStyle(FocusSessionNotificationStyle style) async {
    _notificationStyle = style;
  }

  @override
  Future<void> openEndAlertChannelSettings({
    required FocusSessionEndAlertStyle style,
  }) async {}

  @override
  Future<bool> areNotificationsEnabled() async => true;

  @override
  Future<bool> shouldRequestNotificationPermission() async => false;

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<void> markNotificationPermissionHandled() async {}

  @override
  Future<bool> scheduleCompletion({
    required FocusSessionState session,
    required DateTime endsAtUtc,
    required FocusSessionEndAlertStyle endAlertStyle,
  }) async => true;

  @override
  Future<bool> requestExactAlarmsPermission() async => true;

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<void> cancelCompletion() async {}
}

final focusSessionNotificationServiceProvider =
    Provider<FocusSessionNotificationService>(
  (ref) => NoopFocusSessionNotificationService(),
);

final focusSessionEndAlertStyleProvider =
    NotifierProvider<FocusSessionEndAlertStyleController,
        FocusSessionEndAlertStyle>(
  FocusSessionEndAlertStyleController.new,
);

class FocusSessionEndAlertStyleController
    extends Notifier<FocusSessionEndAlertStyle> {
  @override
  FocusSessionEndAlertStyle build() =>
      ref.read(focusSessionNotificationServiceProvider).endAlertStyle;

  Future<void> select(FocusSessionEndAlertStyle style) async {
    await ref.read(focusSessionNotificationServiceProvider).setEndAlertStyle(style);
    state = style;
  }
}

final focusSessionNotificationStyleProvider =
    NotifierProvider<FocusSessionNotificationStyleController,
        FocusSessionNotificationStyle>(
  FocusSessionNotificationStyleController.new,
);

class FocusSessionNotificationStyleController
    extends Notifier<FocusSessionNotificationStyle> {
  @override
  FocusSessionNotificationStyle build() =>
      ref.read(focusSessionNotificationServiceProvider).notificationStyle;

  Future<void> select(FocusSessionNotificationStyle style) async {
    final service = ref.read(focusSessionNotificationServiceProvider);
    await service.setNotificationStyle(style);
    state = style;

    // Re-post only the ongoing notification. The completion alert's channel,
    // sound and vibration configuration are deliberately untouched.
    final session = ref.read(focusSessionProvider);
    if (session.isRunning) {
      await service.showOngoingSession(session: session);
    }
  }
}

final focusSessionNotificationHintProvider =
    NotifierProvider<FocusSessionNotificationHintController,
        FocusSessionNotificationHintState?>(
  FocusSessionNotificationHintController.new,
);

class FocusSessionNotificationHintController
    extends Notifier<FocusSessionNotificationHintState?> {
  @override
  FocusSessionNotificationHintState? build() => null;

  void show(
    FocusSessionNotificationIssue issue, {
    String? errorText,
  }) {
    state = FocusSessionNotificationHintState(
      issue: issue,
      errorText: errorText,
    );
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            hint.message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.secondary,
                  fontSize: 11,
                  height: 1.35,
                ),
          ),
          TextButton(
            onPressed: () async {
              final service = ref.read(focusSessionNotificationServiceProvider);
              try {
                if (hint.issue ==
                    FocusSessionNotificationIssue.exactAlarmNotAllowed) {
                  await service.requestExactAlarmsPermission();
                } else {
                  await service.openNotificationSettings();
                }
              } catch (error, stackTrace) {
                debugPrint('FocusOra could not open notification settings: $error');
                debugPrintStack(stackTrace: stackTrace);
                ref
                    .read(focusSessionNotificationHintProvider.notifier)
                    .show(
                      FocusSessionNotificationIssue.schedulingFailed,
                      errorText: error.toString(),
                    );
              }
            },
            child: const Text('Open settings'),
          ),
        ],
      ),
    );
  }
}

class FocusSessionNotificationScheduler {
  FocusSessionNotificationScheduler({
    required this.service,
    required this.onHintChanged,
    DateTime Function()? clock,
    this.endAlertStyle = FocusSessionEndAlertStyle.defaultStyle,
  }) : _clock = clock ?? DateTime.now;

  final FocusSessionNotificationService service;
  final ValueChanged<FocusSessionNotificationHintState?> onHintChanged;
  final DateTime Function() _clock;
  FocusSessionEndAlertStyle endAlertStyle;
  FocusSessionEndAlertStyle? _scheduledEndAlertStyle;

  Future<void> _operations = Future<void>.value();
  FocusSessionState? _latestState;
  bool _isBackground = false;
  bool _disposed = false;
  bool _hasScheduledNotification = false;
  bool _showForegroundCompletion = false;
  bool _scheduledExact = false;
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
    if (previous != null && !previous.isComplete && next.isComplete) {
      _showForegroundCompletion =
          !_isBackground && !next.suppressCompletionNotification;
    }
    if (previous != null &&
        previous.isRunning == next.isRunning &&
        previous.isComplete == next.isComplete &&
        previous.mode == next.mode &&
        previous.durationSeconds == next.durationSeconds &&
        previous.taskTitle == next.taskTitle &&
        previous.note == next.note &&
        previous.countdownEndsAtUtc == next.countdownEndsAtUtc) {
      return Future<void>.value();
    }
    _latestState = next;
    return _enqueueSync();
  }

  Future<void> onEndAlertStyleChanged(FocusSessionEndAlertStyle style) {
    if (endAlertStyle == style) return Future<void>.value();
    endAlertStyle = style;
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
      onHintChanged(
        FocusSessionNotificationHintState(
          issue: FocusSessionNotificationIssue.schedulingFailed,
          errorText: error.toString(),
        ),
      );
    });
    return _operations;
  }

  Future<void> _synchronize() async {
    final initializationError = service.initializationError;
    if (initializationError != null) {
      onHintChanged(
        FocusSessionNotificationHintState(
          issue: FocusSessionNotificationIssue.initializationFailed,
          errorText: initializationError,
        ),
      );
      return;
    }

    final session = _latestState;
    if (session != null && session.isComplete) {
      if (_isBackground && _hasScheduledNotification) {
        // The OS end alert shares the notification ID and will replace the
        // ongoing notification when the alarm is delivered.
        onHintChanged(null);
        return;
      }

      if (_showForegroundCompletion) {
        _showForegroundCompletion = false;
        await _cancelIfNeeded(force: true);
        final enabled = await service.areNotificationsEnabled();
        if (enabled) {
          await service.showCompletion(
            session: session,
            endAlertStyle: endAlertStyle,
          );
        } else {
          onHintChanged(
            const FocusSessionNotificationHintState(
              issue: FocusSessionNotificationIssue.permissionDenied,
            ),
          );
          return;
        }
      }

      // Keep a delivered or restored completion notification visible until a
      // new session starts or the user resets the completed session.
      onHintChanged(null);
      return;
    }

    final hasActiveSession = session != null &&
        session.sessionStartedAtUtc != null &&
        !session.isComplete;
    if (!hasActiveSession) {
      await _cancelIfNeeded(force: true);
      onHintChanged(null);
      return;
    }

    final enabled = await service.areNotificationsEnabled();
    if (!enabled) {
      await _cancelIfNeeded(force: true);
      onHintChanged(
        const FocusSessionNotificationHintState(
          issue: FocusSessionNotificationIssue.permissionDenied,
        ),
      );
      return;
    }

    if (!session.isRunning) {
      // A pause replaces both the scheduled end alert and the running
      // chronometer notification with a static notification using the same ID.
      await _cancelIfNeeded(force: true);
      await service.showPausedSession(session: session);
      onHintChanged(null);
      return;
    }

    if (!session.mode.isCountdown) {
      // Stopwatch sessions have no scheduled end alert.
      await _cancelIfNeeded(force: false);
      await service.showOngoingSession(session: session);
      onHintChanged(null);
      return;
    }

    final deadline = session.countdownEndsAtUtc?.toUtc();
    if (deadline == null || !deadline.isAfter(_clock().toUtc())) {
      await _cancelIfNeeded(force: true);
      onHintChanged(null);
      return;
    }

    final shouldSchedule = !_hasScheduledNotification ||
        !_scheduledExact ||
        _scheduledMode != session.mode ||
        _scheduledEndAtUtc != deadline ||
        _scheduledEndAlertStyle != endAlertStyle;

    if (shouldSchedule) {
      await _cancelIfNeeded(force: false);
      try {
        final exactScheduleUsed = await service.scheduleCompletion(
          session: session,
          endsAtUtc: deadline,
          endAlertStyle: endAlertStyle,
        );
        _hasScheduledNotification = true;
        _scheduledExact = exactScheduleUsed;
        _scheduledMode = session.mode;
        _scheduledEndAtUtc = deadline;
        _scheduledEndAlertStyle = endAlertStyle;
        onHintChanged(
          exactScheduleUsed
              ? null
              : const FocusSessionNotificationHintState(
                  issue: FocusSessionNotificationIssue.exactAlarmNotAllowed,
                ),
        );
      } catch (_) {
        // Keep the live session visible even when its end alert could not be
        // scheduled. The scheduler error is still surfaced by _enqueueSync.
        await service.showOngoingSession(session: session);
        rethrow;
      }
    } else {
      onHintChanged(null);
    }

    // This is posted after scheduling. The end alarm uses the exact same ID,
    // so Android replaces this ongoing notification when it fires.
    await service.showOngoingSession(session: session);
  }

  Future<void> _cancelIfNeeded({required bool force}) async {
    if (force || _hasScheduledNotification) {
      await service.cancelCompletion();
    }
    _hasScheduledNotification = false;
    _scheduledExact = false;
    _scheduledMode = null;
    _scheduledEndAtUtc = null;
    _scheduledEndAlertStyle = null;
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
  Timer? _foregroundSessionSyncTimer;
  Future<void>? _syncInProgress;

  @override
  void initState() {
    super.initState();
    _scheduler = FocusSessionNotificationScheduler(
      service: ref.read(focusSessionNotificationServiceProvider),
      endAlertStyle: ref.read(focusSessionEndAlertStyleProvider),
      onHintChanged: (message) {
        if (!mounted) return;
        if (message == null) {
          ref.read(focusSessionNotificationHintProvider.notifier).clear();
        } else {
          ref
              .read(focusSessionNotificationHintProvider.notifier)
              .show(message.issue, errorText: message.errorText);
        }
      },
    );
    WidgetsBinding.instance.addObserver(this);
    _foregroundSessionSyncTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) {
        if (!mounted ||
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) {
          return;
        }
        unawaited(_syncPersistedState());
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_restoreSessionAfterResume());
    });
  }

  Future<void> _syncPersistedState() {
    return _syncInProgress ??= _readPersistedState().whenComplete(() {
      _syncInProgress = null;
    });
  }

  Future<void> _readPersistedState() async {
    try {
      // Adopt the journey first so a notification action is never replayed
      // against an older journey by a foreground session listener.
      await ref.read(focusJourneyProvider.notifier).syncFromRepository();
      if (!mounted) return;
      await ref.read(focusSessionProvider.notifier).syncFromRepository();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not sync its saved session: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _restoreSessionAfterResume() async {
    try {
      await _syncPersistedState();
      if (!mounted) return;
      await _scheduler.onLifecycleChanged(AppLifecycleState.resumed);
      await _scheduler.restore(ref.read(focusSessionProvider));
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not refresh its session on resume: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_restoreSessionAfterResume());
    } else {
      unawaited(_scheduler.onLifecycleChanged(state));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<FocusSessionEndAlertStyle>(
      focusSessionEndAlertStyleProvider,
      (previous, next) {
        unawaited(_scheduler.onEndAlertStyleChanged(next));
      },
    );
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
    _foregroundSessionSyncTimer?.cancel();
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
    final initializationError = service.initializationError;
    if (initializationError != null) {
      ref.read(focusSessionNotificationHintProvider.notifier).show(
            FocusSessionNotificationIssue.initializationFailed,
            errorText: initializationError,
          );
    } else {
      try {
        final enabled = await service.areNotificationsEnabled();
        if (!context.mounted) return;

        if (!enabled) {
          final shouldRequest =
              await service.shouldRequestNotificationPermission();
          if (!context.mounted) return;

          if (shouldRequest) {
            // This helper is called only from the user's Start button. Request
            // the Android runtime permission directly, without a second app
            // confirmation dialog that can suppress the system prompt.
            final granted = await service.requestNotificationPermission();
            if (!context.mounted) return;
            if (granted) {
              ref.read(focusSessionNotificationHintProvider.notifier).clear();
            } else {
              ref.read(focusSessionNotificationHintProvider.notifier).show(
                    FocusSessionNotificationIssue.permissionDenied,
                  );
            }
          } else {
            ref.read(focusSessionNotificationHintProvider.notifier).show(
                  FocusSessionNotificationIssue.permissionDenied,
                );
          }
        } else {
          ref.read(focusSessionNotificationHintProvider.notifier).clear();
        }
      } catch (error, stackTrace) {
        debugPrint('FocusOra could not request notification permission: $error');
        debugPrintStack(stackTrace: stackTrace);
        if (!context.mounted) return;
        ref.read(focusSessionNotificationHintProvider.notifier).show(
              FocusSessionNotificationIssue.schedulingFailed,
              errorText: error.toString(),
            );
      }
    }
  }

  if (!context.mounted) return;
  await ref.read(focusSessionProvider.notifier).start();
}
