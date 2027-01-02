import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../application/focus_journey_controller.dart';
import '../application/focus_journey_engine.dart';
import '../application/focus_session_controller.dart';
import '../application/focus_session_notification_service.dart';
import '../domain/focus_journey_models.dart';
import '../domain/focus_session_models.dart';
import '../domain/focus_session_repository.dart';
import 'focus_mountain_route.dart';

const MethodChannel _focusSessionSystemUiChannel = MethodChannel(
  'com.anshumank.focusora/focus_preview_system_ui',
);

class FocusMountainSessionPage extends ConsumerStatefulWidget {
  const FocusMountainSessionPage({super.key});

  @override
  ConsumerState<FocusMountainSessionPage> createState() =>
      _FocusMountainSessionPageState();
}

class _FocusMountainSessionPageState
    extends ConsumerState<FocusMountainSessionPage>
    with TickerProviderStateMixin {
  bool _busy = false;
  bool _internalLegacyTransition = false;
  double? _pulseCheckpoint;
  late final AnimationController _checkpointPulseController;
  late final AnimationController _movingDotPulseController;
  Future<void>? _systemConfigurationRestore;

  @override
  void initState() {
    super.initState();
    _checkpointPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    _movingDotPulseController = AnimationController(
      vsync: this,
      duration: focusMountainMovingDotHalfCycle,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final journey = ref.read(focusJourneyProvider);
      _syncMovingDot(journey);
      unawaited(_enterLandscapeImmersiveMode());
      if (journey.phase == FocusJourneyPhase.ended) {
        unawaited(_recoverEndedJourney());
      }
    });
  }

  Future<void> _enterLandscapeImmersiveMode() async {
    await _setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } catch (error, stackTrace) {
      debugPrint('FocusOra immersive mode failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
    try {
      await _focusSessionSystemUiChannel.invokeMethod<void>(
        'enterImmersiveSticky',
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra native immersive mode failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _restoreSystemConfiguration() =>
      _systemConfigurationRestore ??= _performSystemConfigurationRestore();

  Future<void> _performSystemConfigurationRestore() async {
    try {
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: const <SystemUiOverlay>[
          SystemUiOverlay.top,
          SystemUiOverlay.bottom,
        ],
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra system bars restore failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
    try {
      await _focusSessionSystemUiChannel.invokeMethod<void>('restoreSystemUi');
    } catch (error, stackTrace) {
      debugPrint('FocusOra native system UI restore failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
    await _setPreferredOrientations(DeviceOrientation.values);
  }

  Future<void> _setPreferredOrientations(
    List<DeviceOrientation> orientations,
  ) async {
    try {
      await SystemChrome.setPreferredOrientations(orientations);
    } catch (error, stackTrace) {
      debugPrint('FocusOra orientation update failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  void _syncMovingDot(FocusJourneyState journey) {
    if (journey.phase == FocusJourneyPhase.focusRunning) {
      if (!_movingDotPulseController.isAnimating) {
        _movingDotPulseController.repeat(reverse: true);
      }
    } else {
      _movingDotPulseController.stop();
      _movingDotPulseController.value = 0;
    }
  }

  void _syncJourneyAnimation(
    FocusJourneyState previous,
    FocusJourneyState next,
  ) {
    _syncMovingDot(next);
    final now = ref.read(focusJourneyClockProvider)().toUtc();
    final previousProgress = previous.progressAt(now);
    final nextProgress = next.progressAt(now);
    final crossed = next.checkpointThresholds.where(
      (threshold) =>
          previousProgress < threshold && nextProgress >= threshold,
    );
    if (crossed.isNotEmpty && next.phase == FocusJourneyPhase.focusRunning) {
      _pulseCheckpoint = crossed.last;
      _checkpointPulseController.forward(from: 0);
    } else if (!next.isRunning) {
      _checkpointPulseController.stop();
      _checkpointPulseController.value = 0;
      _pulseCheckpoint = null;
    }
  }

  Future<void> _startReadyPhase() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      var journey = ref.read(focusJourneyProvider);
      final journeyController = ref.read(focusJourneyProvider.notifier);
      if (journey.phase == FocusJourneyPhase.summitReady) {
        await journeyController.prepareSummitBreak();
        journey = ref.read(focusJourneyProvider);
      }
      if (journey.phase != FocusJourneyPhase.focusReady &&
          journey.phase != FocusJourneyPhase.breakReady) {
        return;
      }

      final isBreak = journey.phase == FocusJourneyPhase.breakReady;
      final phaseMode = isBreak
          ? (journey.isSummitBreak ? FocusMode.longBreak : FocusMode.shortBreak)
          : switch (journey.config.mode) {
              FocusJourneyMode.pomodoro => FocusMode.pomodoro,
              FocusJourneyMode.deepFocus => FocusMode.deepFocus,
              FocusJourneyMode.custom => FocusMode.custom,
              FocusJourneyMode.stopwatch => FocusMode.stopwatch,
            };
      final durationSeconds = isBreak
          ? (journey.isSummitBreak
              ? journey.config.summitBreakMinutes * 60
              : journey.config.breakSeconds)
          : journey.config.focusSeconds;

      await ref.read(focusSessionProvider.notifier).configureJourneyPhase(
            mode: phaseMode,
            durationSeconds: durationSeconds,
          );
      if (!mounted) return;
      _internalLegacyTransition = true;
      try {
        await startFocusSessionWithNotificationPermission(context, ref);
      } finally {
        _internalLegacyTransition = false;
      }
      if (!mounted) return;
      await journeyController.start();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not start this phase: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not start this phase.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pausePhase() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (ref.read(focusSessionProvider).isRunning) {
        _internalLegacyTransition = true;
        try {
          await ref.read(focusSessionProvider.notifier).pause();
        } finally {
          _internalLegacyTransition = false;
        }
      }
      await ref.read(focusJourneyProvider.notifier).pause();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not pause: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not pause this phase.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resumePhase({bool resumeFocus = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final journey = ref.read(focusJourneyProvider);
      final legacy = ref.read(focusSessionProvider.notifier);
      final controller = ref.read(focusJourneyProvider.notifier);
      if (resumeFocus) {
        _internalLegacyTransition = true;
        try {
          await legacy.start();
        } finally {
          _internalLegacyTransition = false;
        }
        await controller.resumeStopwatch();
      } else if (journey.config.isStopwatch &&
          (journey.phase == FocusJourneyPhase.breakRunning ||
              journey.phase == FocusJourneyPhase.breakPaused)) {
        await controller.start();
      } else {
        _internalLegacyTransition = true;
        try {
          await legacy.start();
        } finally {
          _internalLegacyTransition = false;
        }
        await controller.start();
      }
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not resume: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not resume this phase.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startStopwatchBreak() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (ref.read(focusSessionProvider).isRunning) {
        _internalLegacyTransition = true;
        try {
          await ref.read(focusSessionProvider.notifier).pause();
        } finally {
          _internalLegacyTransition = false;
        }
      }
      await ref.read(focusJourneyProvider.notifier).startStopwatchBreak();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not start Stopwatch break: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not start the break.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _skipBreak() async {
    final journey = ref.read(focusJourneyProvider);
    if (_busy ||
        journey.phase != FocusJourneyPhase.breakReady ||
        journey.isSummitBreak ||
        !journey.config.canSkipRegularBreak) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(focusJourneyProvider.notifier).skipBreak();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not skip break: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not skip this break.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _repeatJourney() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(focusJourneyProvider.notifier).repeat();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not repeat the journey: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not repeat this journey.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _endSession() async {
    if (_busy) return;
    final journey = ref.read(focusJourneyProvider);
    if (journey.sessionStartedAtUtc == null ||
        journey.phase == FocusJourneyPhase.ended ||
        journey.phase == FocusJourneyPhase.summitReady) {
      return;
    }
    final now = ref.read(focusJourneyClockProvider)().toUtc();
    final recordedFocus = journey.totalFocusedSecondsAt(now);
    final recordedBreaks = journey.totalBreakSeconds +
        ((journey.phase == FocusJourneyPhase.breakRunning ||
                journey.phase == FocusJourneyPhase.breakPaused)
            ? journey.phaseElapsedAt(now)
            : 0);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('End this session?'),
        content: Text(
          'Recorded focus: ${_formatTime(recordedFocus)}\n'
          'Recorded breaks: ${_formatTime(recordedBreaks)}\n\n'
          'This session will be saved in your history.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep focusing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('End session'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() => _busy = true);
    try {
      _internalLegacyTransition = true;
      try {
        final sessionController = ref.read(focusSessionProvider.notifier);
        await sessionController.endSession();
        if (ref.read(focusSessionProvider).isComplete) {
          await sessionController.reset();
        } else {
          await sessionController.discardJourneyPhase();
        }
      } finally {
        _internalLegacyTransition = false;
      }
      await ref.read(focusJourneyProvider.notifier).endSession();
      await ref.read(focusJourneyProvider.notifier).dismiss();
      await _restoreSystemConfiguration();
      if (mounted) context.go('/focus');
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the ended session: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not save this session.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recoverEndedJourney() async {
    if (_busy) return;
    _busy = true;
    try {
      final sessionController = ref.read(focusSessionProvider.notifier);
      if (ref.read(focusSessionProvider).isComplete) {
        await sessionController.reset();
      } else {
        await sessionController.discardJourneyPhase();
      }
      await ref.read(focusJourneyProvider.notifier).dismiss();
      await _restoreSystemConfiguration();
      if (mounted) context.go('/focus');
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not recover an ended journey: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _busy = false;
    }
  }

  Future<void> _done() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (ref.read(focusSessionProvider).isComplete) {
        await ref.read(focusSessionProvider.notifier).reset();
      }
      await ref.read(focusJourneyProvider.notifier).dismiss();
      await _restoreSystemConfiguration();
      if (mounted) context.go('/home');
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not finish the session: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not close this session.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showSessionNote() async {
    final session = ref.read(focusSessionProvider);
    if (session.sessionStartedAtUtc == null || session.isComplete) return;
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _FocusMountainSessionNoteDialog(
        initialNote: session.note ?? '',
      ),
    );
    if (!mounted || note == null) return;
    try {
      await ref.read(focusSessionProvider.notifier).saveSessionNote(note);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save session note: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not save this session note.');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _formatTime(int seconds) {
    final safe = math.max(0, seconds);
    final minutes = safe ~/ 60;
    final remainder = safe % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${remainder.toString().padLeft(2, '0')}';
  }

  String _formatHours(int seconds) {
    final minutes = math.max(0, seconds) ~/ 60;
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return hours > 0
        ? '${hours.toString()}H ${remainder.toString()}M'
        : '$minutes MINUTES';
  }

  String _currentLandmark(FocusJourneyState journey, DateTime now) {
    if (journey.progressAt(now) >= 1) return 'THE SUMMIT';
    final completed = journey.checkpointsAt(now)
        .where((checkpoint) => checkpoint.completed)
        .toList(growable: false);
    return completed.isEmpty
        ? 'THE VALLEY'
        : completed.last.name.toUpperCase();
  }

  String? _nextLandmark(FocusJourneyState journey, DateTime now) {
    if (journey.progressAt(now) >= 1) return null;
    return journey.nextCheckpointAt(now).name.toUpperCase();
  }

  bool _summitBreakAvailable(FocusJourneyState journey) {
    if (journey.config.summitBreakMinutes <= 0) return false;
    final ordinaryBreakCount = journey.config.isStopwatch ||
            journey.config.breakSeconds == 0
        ? 0
        : math.max(0, journey.config.rounds - 1);
    return journey.completedBreaks <= ordinaryBreakCount;
  }

  int _todayFocusedSeconds(
    List<FocusSessionRecord> records,
    FocusJourneyState journey,
    DateTime now,
  ) {
    final localNow = now.toLocal();
    final midnightUtc =
        DateTime(localNow.year, localNow.month, localNow.day).toUtc();
    var total = 0;
    for (final record in records) {
      if (record.completedAtUtc.toUtc().isBefore(midnightUtc) ||
          record.mode.isBreak) {
        continue;
      }
      total += record.durationSeconds;
    }
    if (journey.config.isStopwatch &&
        journey.phase != FocusJourneyPhase.ended) {
      total += journey.totalFocusedSecondsAt(now);
    } else if (!journey.config.isStopwatch &&
        (journey.phase == FocusJourneyPhase.focusRunning ||
            journey.phase == FocusJourneyPhase.focusPaused)) {
      total += journey.phaseElapsedAt(now);
    }
    return total;
  }

  List<double> _focusProgress(
    FocusJourneyState journey,
    DateTime now,
  ) {
    final count = journey.config.isStopwatch ? 4 : journey.config.rounds;
    final result = <double>[];
    if (journey.config.isStopwatch) {
      final elapsed = journey.climbFocusedSeconds +
          ((journey.phase == FocusJourneyPhase.focusRunning ||
                  journey.phase == FocusJourneyPhase.focusPaused)
              ? journey.phaseElapsedAt(now)
              : 0);
      const segmentSeconds = FocusJourneyEngine.stopwatchCheckpointSeconds;
      for (var index = 0; index < count; index++) {
        result.add(
          ((elapsed - index * segmentSeconds) / segmentSeconds)
              .clamp(0.0, 1.0)
              .toDouble(),
        );
      }
      return result;
    }

    final isFocusPhase = journey.phase == FocusJourneyPhase.focusRunning ||
        journey.phase == FocusJourneyPhase.focusPaused;
    final activeFraction = isFocusPhase
        ? (journey.phaseElapsedAt(now) / journey.config.focusSeconds)
            .clamp(0.0, 1.0)
            .toDouble()
        : 0.0;
    for (var index = 0; index < count; index++) {
      if (index < journey.completedFocusBlocks) {
        result.add(1);
      } else if (index == journey.completedFocusBlocks && isFocusPhase) {
        result.add(activeFraction);
      } else {
        result.add(0);
      }
    }
    return result;
  }

  List<double> _breakProgress(FocusJourneyState journey, DateTime now) {
    return journey.breakStatuses.map((status) {
      if (status == FocusJourneyBarState.completed ||
          status == FocusJourneyBarState.skipped) {
        return 1.0;
      }
      if (status == FocusJourneyBarState.active &&
          !journey.config.isStopwatch &&
          (journey.phase == FocusJourneyPhase.breakRunning ||
              journey.phase == FocusJourneyPhase.breakPaused)) {
        return (journey.phaseElapsedAt(now) /
                math.max(1, journey.currentBreakDurationSeconds))
            .clamp(0.0, 1.0)
            .toDouble();
      }
      return 0.0;
    }).toList(growable: false);
  }

  List<_SessionAction> _buildActions(FocusJourneyState journey) {
    final actions = <_SessionAction>[];
    switch (journey.phase) {
      case FocusJourneyPhase.focusRunning:
        actions.add(_SessionAction(
          key: const ValueKey<String>('focus-session-pause'),
          label: 'Pause',
          icon: Icons.pause_rounded,
          onPressed: _pausePhase,
        ));
        if (journey.config.isStopwatch) {
          actions.add(_SessionAction(
            key: const ValueKey<String>('focus-session-start-break'),
            label: 'Start Break',
            icon: Icons.coffee_rounded,
            onPressed: _startStopwatchBreak,
          ));
        }
        actions.add(_endAction());
        break;
      case FocusJourneyPhase.focusPaused:
        actions.add(_SessionAction(
          key: const ValueKey<String>('focus-session-resume'),
          label: 'Resume',
          icon: Icons.play_arrow_rounded,
          onPressed: _resumePhase,
        ));
        if (journey.config.isStopwatch) {
          actions.add(_SessionAction(
            key: const ValueKey<String>('focus-session-start-break'),
            label: 'Start Break',
            icon: Icons.coffee_rounded,
            onPressed: _startStopwatchBreak,
          ));
        }
        actions.add(_endAction());
        break;
      case FocusJourneyPhase.focusReady:
        actions.add(_SessionAction(
          key: const ValueKey<String>('focus-session-start-focus'),
          label: 'Start Focus',
          icon: Icons.play_arrow_rounded,
          onPressed: _startReadyPhase,
        ));
        if (journey.sessionStartedAtUtc != null) actions.add(_endAction());
        break;
      case FocusJourneyPhase.breakReady:
        actions.add(_SessionAction(
          key: const ValueKey<String>('focus-session-start-break'),
          label: 'Start Break',
          icon: Icons.coffee_rounded,
          onPressed: _startReadyPhase,
        ));
        if (!journey.isSummitBreak && journey.config.canSkipRegularBreak) {
          actions.add(_SessionAction(
            key: const ValueKey<String>('focus-session-skip-break'),
            label: 'Skip',
            icon: Icons.fast_forward_rounded,
            onPressed: _skipBreak,
          ));
        }
        actions.add(_endAction());
        break;
      case FocusJourneyPhase.breakRunning:
        actions.add(_SessionAction(
          key: const ValueKey<String>('focus-session-pause'),
          label: 'Pause',
          icon: Icons.pause_rounded,
          onPressed: _pausePhase,
        ));
        if (journey.config.isStopwatch && !journey.isSummitBreak) {
          actions.add(_SessionAction(
            key: const ValueKey<String>('focus-session-resume-focus'),
            label: 'Resume Focus',
            icon: Icons.play_arrow_rounded,
            onPressed: () => _resumePhase(resumeFocus: true),
          ));
        }
        actions.add(_endAction());
        break;
      case FocusJourneyPhase.breakPaused:
        actions.add(_SessionAction(
          key: const ValueKey<String>('focus-session-resume'),
          label: 'Resume',
          icon: Icons.play_arrow_rounded,
          onPressed: _resumePhase,
        ));
        if (journey.config.isStopwatch && !journey.isSummitBreak) {
          actions.add(_SessionAction(
            key: const ValueKey<String>('focus-session-resume-focus'),
            label: 'Resume Focus',
            icon: Icons.play_arrow_rounded,
            onPressed: () => _resumePhase(resumeFocus: true),
          ));
        }
        actions.add(_endAction());
        break;
      case FocusJourneyPhase.summitReady:
        if (_summitBreakAvailable(journey)) {
          actions.add(_SessionAction(
            key: const ValueKey<String>('focus-session-start-summit-break'),
            label: 'Start ${journey.config.summitBreakMinutes}m Break',
            icon: Icons.coffee_rounded,
            onPressed: _startReadyPhase,
          ));
        }
        actions.add(_SessionAction(
          key: const ValueKey<String>('focus-session-repeat'),
          label: 'Repeat',
          icon: Icons.replay_rounded,
          onPressed: _repeatJourney,
        ));
        actions.add(_SessionAction(
          key: const ValueKey<String>('focus-session-done'),
          label: 'Done',
          icon: Icons.check_rounded,
          onPressed: _done,
        ));
        break;
      case FocusJourneyPhase.ended:
        actions.add(_SessionAction(
          key: const ValueKey<String>('focus-session-repeat'),
          label: 'Repeat',
          icon: Icons.replay_rounded,
          onPressed: _repeatJourney,
        ));
        actions.add(_SessionAction(
          key: const ValueKey<String>('focus-session-done'),
          label: 'Done',
          icon: Icons.check_rounded,
          onPressed: _recoverEndedJourney,
        ));
        break;
    }
    return actions;
  }

  _SessionAction _endAction() => _SessionAction(
        key: const ValueKey<String>('focus-session-end'),
        label: 'End Session',
        icon: Icons.close_rounded,
        onPressed: _endSession,
        danger: true,
      );

  @override
  void dispose() {
    _checkpointPulseController.dispose();
    _movingDotPulseController.dispose();
    unawaited(_restoreSystemConfiguration());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<FocusJourneyState>(focusJourneyProvider, (previous, next) {
      if (previous != null) _syncJourneyAnimation(previous, next);
    });
    ref.listen<FocusSessionState>(focusSessionProvider, (previous, next) {
      if (previous == null || next.sessionStartedAtUtc == null) return;
      if (ref.read(focusSessionProvider.notifier).isAdoptingRepositoryState) {
        return;
      }
      unawaited(_syncLegacySessionTransition(previous, next));
    });

    final journey = ref.watch(focusJourneyProvider);
    final now = ref.watch(focusJourneyClockProvider)().toUtc();
    final records = ref.watch(recentFocusSessionsProvider).maybeWhen(
          data: (value) => value,
          orElse: () => const <FocusSessionRecord>[],
        );
    final progress = journey.progressAt(now);
    final altitudeMeters = journey.altitudeMetersAt(now).round();
    final isBreak = journey.phase == FocusJourneyPhase.breakReady ||
        journey.phase == FocusJourneyPhase.breakRunning ||
        journey.phase == FocusJourneyPhase.breakPaused;
    final isSummit = journey.phase == FocusJourneyPhase.summitReady;
    final isEnded = journey.phase == FocusJourneyPhase.ended;
    final timerText = isEnded ? '--:--' : _formatTime(journey.timerSecondsAt(now));
    final todayFocused = _todayFocusedSeconds(records, journey, now);
    final currentLandmark = _currentLandmark(journey, now);
    final nextLandmark = _nextLandmark(journey, now);
    final checkpoints = journey.checkpointsAt(now)
        .map((checkpoint) => FocusMountainCheckpoint(
              name: checkpoint.name,
              progress: checkpoint.progress,
            ))
        .toList(growable: false);
    final nextCheckpointIndex =
        checkpoints.indexWhere((checkpoint) => progress < checkpoint.progress);
    final focusProgress = _focusProgress(journey, now);
    final breakProgress = _breakProgress(journey, now);
    final actionSpecs = _buildActions(journey);
    final storageWarning = ref.watch(storageWarningProvider);

    return Scaffold(
      key: const ValueKey<String>('focus-session-screen'),
      backgroundColor: const Color(0xFF061020),
      body: LayoutBuilder(
        builder: (context, viewportConstraints) {
          final viewportSize = Size(
            viewportConstraints.maxWidth,
            viewportConstraints.maxHeight,
          );
          final routeGeometry = FocusMountainRouteGeometry(viewportSize);
          final peakInDestination = routeGeometry.transform
              .imagePointToViewport(focusMountainSummitImagePoint);
          final valleyInDestination = routeGeometry.pointAtWaypoint(
            FocusMountainRoute.valleyPointIndex,
          );
          final safePadding = MediaQuery.paddingOf(context);
          final safeWidth =
              (viewportSize.width - safePadding.horizontal).toDouble();
          final safeHeight =
              (viewportSize.height - safePadding.vertical).toDouble();
          final sideInset = math.max(18.0, safeWidth * .05).toDouble();
          final rightInset = safeWidth < 900 ? 8.0 : sideInset;
          final contentWidth = safeWidth - sideInset - rightInset;
          final panelScale =
              (safeHeight / 480.0).clamp(.84, 1.0).toDouble();
          final leftWidth = contentWidth * .54 * panelScale;
          final leftPanelHeight = (safeHeight * .62 + 10) * panelScale;
          final topInset = math.max(9.0, safeHeight * .022).toDouble();
          final bottomInset = math.max(10.0, safeHeight * .025).toDouble();
          final leftPanelRect = Rect.fromLTWH(
            safePadding.left + sideInset,
            safePadding.top + topInset,
            leftWidth,
            leftPanelHeight,
          );
          final bottomRowRect = Rect.fromLTWH(
            safePadding.left + sideInset,
            safePadding.top + safeHeight - bottomInset - 56,
            contentWidth,
            56,
          );
          final topActionSize = safeWidth < 900 ? 40.0 : 46.0;
          const topActionGap = 6.0;
          final topActionLeft =
              safePadding.left + safeWidth - rightInset - topActionSize;
          final historyRect = Rect.fromLTWH(
            topActionLeft - topActionGap - topActionSize,
            safePadding.top + topInset,
            topActionSize,
            topActionSize,
          );
          final noteRect = Rect.fromLTWH(
            topActionLeft,
            safePadding.top + topInset,
            topActionSize,
            topActionSize,
          );
          const dotSize = 10.0;
          const summitLabelHeight = 48.0;
          const summitLabelGap = 7.0;
          final summitLabelLeft =
              peakInDestination.dx + dotSize / 2 + summitLabelGap;
          final summitLabelWidth = math
              .min(112.0, viewportSize.width - summitLabelLeft - 6)
              .clamp(94.0, 112.0)
              .toDouble();
          final summitLabelTop = (peakInDestination.dy - summitLabelHeight / 2)
              .clamp(
                safePadding.top + 4,
                viewportSize.height - summitLabelHeight - 5,
              )
              .toDouble();
          final summitLabelRect = Rect.fromLTWH(
            summitLabelLeft,
            summitLabelTop,
            summitLabelWidth,
            summitLabelHeight,
          );
          final blockedLabelRects = <Rect>[
            leftPanelRect,
            bottomRowRect,
            historyRect,
            noteRect,
            summitLabelRect,
          ];
          const valleyLabelSize = Size(112, 38);
          final valleyLabelAnchor = routeGeometry.points.firstWhere(
            (point) =>
                point.dy - valleyLabelSize.height / 2 >
                    leftPanelRect.bottom + 1 &&
                point.dy + valleyLabelSize.height / 2 <
                    bottomRowRect.top - 1,
            orElse: () => valleyInDestination,
          );
          final valleyLabelRect = FocusMountainRoute.tryPlaceLabel(
                anchor: valleyLabelAnchor,
                labelSize: valleyLabelSize,
                viewportSize: viewportSize,
                blockedRects: blockedLabelRects,
                occupiedRects: const <Rect>[],
                offsets: <Offset>[
                  Offset(12, -valleyLabelSize.height / 2),
                  Offset(
                    -valleyLabelSize.width - 12,
                    -valleyLabelSize.height / 2,
                  ),
                  Offset(12, 12),
                  Offset(-valleyLabelSize.width - 12, 12),
                ],
              ) ??
              Rect.fromLTWH(
                (leftPanelRect.right + 8)
                    .clamp(5.0, viewportSize.width - valleyLabelSize.width - 5)
                    .toDouble(),
                (valleyInDestination.dy - valleyLabelSize.height / 2)
                    .clamp(5.0, viewportSize.height - valleyLabelSize.height - 5)
                    .toDouble(),
                valleyLabelSize.width,
                valleyLabelSize.height,
              );
          final checkpointLabelPlacements =
              FocusMountainRoute.layoutCheckpointLabels(
            checkpoints: checkpoints,
            progress: progress,
            geometry: routeGeometry,
            viewportSize: viewportSize,
            blockedRects: blockedLabelRects,
            reservedRects: <Rect>[valleyLabelRect, summitLabelRect],
          );

          return Stack(
            key: const ValueKey<String>('focus-session-viewport'),
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                'assets/images/focus_mountain.png',
                key: const ValueKey<String>('focus-session-mountain-background'),
                fit: BoxFit.cover,
                alignment: Alignment.center,
                filterQuality: FilterQuality.high,
              ),
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        stops: <double>[0, .40, .72, 1],
                        colors: <Color>[
                          Color(0x78071022),
                          Color(0x35071022),
                          Color(0x12071022),
                          Color(0x05071022),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: <double>[0, .55, 1],
                        colors: <Color>[
                          Color(0x12050B18),
                          Color(0x08050B18),
                          Color(0x18050B18),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: Listenable.merge(<Listenable>[
                      _checkpointPulseController,
                      _movingDotPulseController,
                    ]),
                    builder: (context, _) => CustomPaint(
                      key: const ValueKey<String>('focus-session-route-painter'),
                      painter: FocusMountainRoutePainter(
                        geometry: routeGeometry,
                        progress: progress,
                        checkpoints: checkpoints,
                        pulseCheckpoint: _pulseCheckpoint,
                        pulseValue: _checkpointPulseController.value,
                        movingDotPulse: _movingDotPulseController.value,
                        debugPoints: false,
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, safeConstraints) {
                    final width = safeConstraints.maxWidth;
                    final height = safeConstraints.maxHeight;
                    final sideInset = math.max(18.0, width * .05).toDouble();
                    final localRightInset = width < 900 ? 8.0 : sideInset;
                    final contentWidth =
                        (width - sideInset - localRightInset).toDouble();
                    final localPanelScale =
                        (height / 480.0).clamp(.84, 1.0).toDouble();
                    final localLeftWidth =
                        contentWidth * .54 * localPanelScale;
                    final localLeftPanelHeight =
                        (height * .62 + 10) * localPanelScale;
                    final isTabletLayout = width >= 900;
                    final detailFontSize = isTabletLayout ? 16.0 : 13.0;
                    final logoRatio = (.17 -
                            ((viewportSize.width - 640) / 640) * .055)
                        .clamp(.115, .17)
                        .toDouble();
                    final logoWidth = viewportSize.width * logoRatio;
                    final timerWidth = viewportSize.width * .23;
                    final timerFontSize =
                        (timerWidth * .44).clamp(50.0, 118.0).toDouble();

                    return Padding(
                      padding: EdgeInsets.fromLTRB(
                        sideInset,
                        math.max(9.0, height * .022).toDouble(),
                        localRightInset,
                        math.max(10.0, height * .025).toDouble(),
                      ),
                      child: Stack(
                        children: <Widget>[
                          Positioned(
                            left: 0,
                            top: 0,
                            width: localLeftWidth,
                            height: localLeftPanelHeight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.topLeft,
                              child: SizedBox(
                                key: const ValueKey<String>(
                                  'focus-session-left-content',
                                ),
                                width: localLeftWidth,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    _FocusOraHorizontalLockup(
                                      overallWidth: logoWidth,
                                    ),
                                    SizedBox(height: isTabletLayout ? 9 : 5),
                                    Text(
                                      isBreak ? 'BREAK' : (isSummit ? 'SUMMIT' : 'FOCUS'),
                                      key: const ValueKey<String>(
                                        'focus-session-phase-label',
                                      ),
                                      style: TextStyle(
                                        color: const Color(0xFFE4C990),
                                        fontFamily: 'monospace',
                                        fontSize: isTabletLayout ? 16 : 13,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing:
                                            isTabletLayout ? 4.6 : 3.4,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    SizedBox(
                                      key: const ValueKey<String>(
                                        'focus-session-timer-layout',
                                      ),
                                      width: timerWidth,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          timerText,
                                          key: const ValueKey<String>(
                                            'focus-session-timer',
                                          ),
                                          maxLines: 1,
                                          style: TextStyle(
                                            color: const Color(0xFFF9F5E9),
                                            fontFamily: 'Inter',
                                            fontSize: timerFontSize,
                                            fontWeight: FontWeight.w400,
                                            height: .98,
                                            letterSpacing: -3.2,
                                            shadows: const <Shadow>[
                                              Shadow(
                                                color: Color(0x99E7D7AE),
                                                blurRadius: 19,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(height: isTabletLayout ? 11 : 7),
                                    _FocusProgressSegments(
                                      width: viewportSize.width * .30,
                                      focusProgress: focusProgress,
                                      breakProgress: breakProgress,
                                    ),
                                    SizedBox(height: isTabletLayout ? 17 : 11),
                                    _FocusDetailLine(
                                      icon: Icons.access_time_rounded,
                                      label: 'TODAY FOCUSED',
                                      value: _formatHours(todayFocused),
                                      fontSize: detailFontSize,
                                    ),
                                    SizedBox(height: isTabletLayout ? 9 : 6),
                                    _FocusDetailLine(
                                      icon: Icons.place_outlined,
                                      label: 'CURRENT',
                                      value: currentLandmark,
                                      fontSize: detailFontSize,
                                    ),
                                    SizedBox(height: isTabletLayout ? 9 : 6),
                                    _FocusDetailLine(
                                      icon: Icons.terrain_rounded,
                                      label: 'ALTITUDE',
                                      value: '$altitudeMeters M',
                                      fontSize: detailFontSize,
                                    ),
                                    SizedBox(height: isTabletLayout ? 9 : 6),
                                    _FocusDetailLine(
                                      icon: Icons.arrow_forward_rounded,
                                      label: 'NEXT',
                                      value: nextLandmark ?? '—',
                                      fontSize: detailFontSize,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 0,
                            right: topActionSize + topActionGap,
                            child: _SessionTopIconButton(
                              key: const ValueKey<String>('focus-session-history-button'),
                              icon: Icons.history_rounded,
                              tooltip: 'Focus history',
                              onPressed: () => context.go('/history'),
                              size: topActionSize,
                            ),
                          ),
                          Positioned(
                            top: 0,
                            right: 0,
                            child: _SessionTopIconButton(
                              key: const ValueKey<String>('focus-session-note-button'),
                              icon: Icons.sticky_note_2_outlined,
                              tooltip: 'Session note',
                              onPressed: _showSessionNote,
                              size: topActionSize,
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: 56,
                            child: Row(
                              key: const ValueKey<String>('focus-session-bottom-controls'),
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                for (var index = 0; index < actionSpecs.length; index++) ...<Widget>[
                                  if (index > 0) SizedBox(width: isTabletLayout ? 13 : 9),
                                  _SessionActionButton(
                                    action: actionSpecs[index],
                                    isTabletLayout: isTabletLayout,
                                    enabled: !_busy,
                                  ),
                                ],
                                SizedBox(width: isTabletLayout ? 22 : 14),
                                Expanded(
                                  child: Text(
                                    'Neither the future nor the past weighs upon you, but always the present.',
                                    key: const ValueKey<String>('focus-session-quote'),
                                    textAlign: TextAlign.left,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: const Color(0xFFF0DFC0),
                                      fontFamily: 'serif',
                                      fontSize: isTabletLayout ? 16 : 12,
                                      fontStyle: FontStyle.italic,
                                      height: 1.3,
                                      shadows: const <Shadow>[
                                        Shadow(
                                          color: Color(0x99000000),
                                          blurRadius: 7,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (storageWarning != null ||
                              journey.persistenceError != null ||
                              ref.watch(focusSessionProvider).persistenceError != null)
                            Positioned(
                              left: 0,
                              right: 0,
                              top: localLeftPanelHeight + 4,
                              child: Text(
                                journey.persistenceError ??
                                    ref.read(focusSessionProvider).persistenceError ??
                                    storageWarning!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFFFD08A),
                                  fontSize: 10,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Positioned.fromRect(
                rect: valleyLabelRect,
                child: FocusMountainRouteLabel(
                  key: const ValueKey<String>('focus-session-valley-label'),
                  title: 'THE VALLEY',
                  altitude: '1180 M',
                  isCurrent: progress < (checkpoints.isEmpty ? 1 : checkpoints.first.progress),
                ),
              ),
              for (final placement in checkpointLabelPlacements)
                Positioned.fromRect(
                  rect: placement.rect,
                  child: FocusMountainCheckpointNameLabel(
                    key: ValueKey<String>(
                      'focus-session-checkpoint-label-${placement.checkpointIndex}',
                    ),
                    name: placement.checkpoint.name,
                    isCompleted: progress >= placement.checkpoint.progress,
                    isNext: placement.checkpointIndex == nextCheckpointIndex,
                  ),
                ),
              Positioned(
                key: const ValueKey<String>('focus-session-moving-dot-position'),
                left: routeGeometry.pointAtProgress(progress).dx - 5,
                top: routeGeometry.pointAtProgress(progress).dy - 5,
                child: const SizedBox(
                  key: ValueKey<String>('focus-session-moving-dot'),
                  width: 10,
                  height: 10,
                ),
              ),
              Positioned(
                left: peakInDestination.dx - dotSize / 2,
                top: peakInDestination.dy - dotSize / 2,
                child: const _SummitPeakDot(),
              ),
              Positioned(
                left: peakInDestination.dx + dotSize / 2,
                top: peakInDestination.dy + dotSize / 2,
                width: math.max(
                  0.0,
                  summitLabelLeft - (peakInDestination.dx + dotSize / 2),
                ),
                height: math.max(
                  1.3,
                  summitLabelTop + summitLabelHeight / 2 -
                      (peakInDestination.dy + dotSize / 2),
                ),
                child: const CustomPaint(
                  key: ValueKey<String>('focus-session-summit-connector'),
                  painter: _SummitConnectorPainter(),
                ),
              ),
              Positioned(
                left: summitLabelLeft,
                top: summitLabelTop,
                width: summitLabelWidth,
                height: summitLabelHeight,
                child: const _SummitLabel(),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _syncLegacySessionTransition(
    FocusSessionState previous,
    FocusSessionState next,
  ) async {
    if (_internalLegacyTransition) return;
    final controller = ref.read(focusJourneyProvider.notifier);
    if (!previous.isComplete && next.isComplete) {
      await controller.refresh();
      final journey = ref.read(focusJourneyProvider);
      // The journey deadline is authoritative for timed phases. A legacy
      // countdown can complete earlier because of a stale/mismatched mirror;
      // that natural expiry must only refresh the journey, not end it.
      final endedEarly = !next.mode.isCountdown ||
          next.elapsedSeconds < next.durationSeconds;
      if (endedEarly && journey.isRunning) {
        await controller.endSession();
      }
      return;
    }
    if (previous.isRunning && !next.isRunning && !next.isComplete) {
      await controller.pause();
      return;
    }
    if (!previous.isRunning && next.isRunning) {
      final phase = ref.read(focusJourneyProvider).phase;
      if (phase == FocusJourneyPhase.focusReady ||
          phase == FocusJourneyPhase.focusPaused ||
          phase == FocusJourneyPhase.breakReady ||
          phase == FocusJourneyPhase.breakPaused) {
        await controller.start();
      }
    }
  }
}

class _SessionAction {
  const _SessionAction({
    required this.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.danger = false,
  });

  final Key key;
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool danger;
}

class _SessionActionButton extends StatelessWidget {
  const _SessionActionButton({
    required this.action,
    required this.isTabletLayout,
    required this.enabled,
  });

  final _SessionAction action;
  final bool isTabletLayout;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final foreground = action.danger
        ? const Color(0xFFE7B9BC)
        : const Color(0xFFF7F1E3);
    final side = action.danger
        ? const Color(0xB9BD858B)
        : const Color(0xD9E7D9BD);
    final background = action.danger
        ? const Color(0x44311B28)
        : const Color(0x33131D2D);
    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(32)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: action.danger
                ? const Color(0x55B67D8A)
                : const Color(0x55DCCBA6),
            blurRadius: 14,
            spreadRadius: 0,
          ),
        ],
      ),
      child: OutlinedButton.icon(
        key: action.key,
        onPressed: enabled ? action.onPressed : null,
        icon: Icon(action.icon, size: isTabletLayout ? 20 : 17),
        label: Text(action.label),
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          backgroundColor: background,
          disabledForegroundColor: foreground.withAlpha(110),
          side: BorderSide(color: side),
          minimumSize: Size(0, isTabletLayout ? 52 : 46),
          padding: EdgeInsets.symmetric(
            horizontal: isTabletLayout ? 21 : 15,
          ),
          textStyle: TextStyle(
            fontFamily: 'Inter',
            fontSize: isTabletLayout ? 16 : 14,
            fontWeight: FontWeight.w600,
          ),
          shape: const StadiumBorder(),
        ),
      ),
    );
  }
}

class _SessionTopIconButton extends StatelessWidget {
  const _SessionTopIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.size,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        foregroundColor: const Color(0xFFF4EAD5),
        backgroundColor: const Color(0x66071120),
        minimumSize: Size(size, size),
        maximumSize: Size(size, size),
        padding: EdgeInsets.zero,
      ),
      icon: Icon(icon, size: 21),
    );
  }
}

class _FocusMountainSessionNoteDialog extends StatefulWidget {
  const _FocusMountainSessionNoteDialog({required this.initialNote});

  final String initialNote;

  @override
  State<_FocusMountainSessionNoteDialog> createState() =>
      _FocusMountainSessionNoteDialogState();
}

class _FocusMountainSessionNoteDialogState
    extends State<_FocusMountainSessionNoteDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Session note'),
      content: TextField(
        key: const ValueKey<String>('focus-session-note-input'),
        controller: _controller,
        autofocus: true,
        maxLength: 500,
        maxLines: 4,
        minLines: 3,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          hintText: 'What did you work on or learn?',
          border: OutlineInputBorder(),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Save note'),
        ),
      ],
    );
  }
}
/// Builds the horizontal lockup from the original transparent PNG.
/// Source pixels remain unchanged; each crop contains the complete visible
/// artwork with transparent margins so no glyph is cut off.
class _FocusOraHorizontalLockup extends StatelessWidget {
  const _FocusOraHorizontalLockup({required this.overallWidth});

  final double overallWidth;

  @override
  Widget build(BuildContext context) {
    final gap = (overallWidth * .035).clamp(7.0, 12.0).toDouble();
    final wordmarkWidth = (overallWidth - gap) / 1.24;
    final symbolWidth = wordmarkWidth * .24;

    return SizedBox(
      key: const ValueKey<String>('focus-session-logo-lockup'),
      width: overallWidth,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          _LogoImageCrop(
            key: const ValueKey<String>('focus-session-logo-symbol'),
            width: symbolWidth,
            crop: const Rect.fromLTRB(.20, .02, .80, .60),
          ),
          SizedBox(width: gap),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _LogoImageCrop(
                key: const ValueKey<String>('focus-session-logo-wordmark'),
                width: wordmarkWidth,
                crop: const Rect.fromLTRB(.02, .64, .98, .88),
              ),
              const SizedBox(height: 2),
              _LogoImageCrop(
                key: const ValueKey<String>('focus-session-logo-tagline'),
                width: wordmarkWidth * .98,
                crop: const Rect.fromLTRB(.14, .905, .86, .985),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LogoImageCrop extends StatelessWidget {
  const _LogoImageCrop({
    super.key,
    required this.width,
    required this.crop,
  });

  final double width;
  final Rect crop;

  @override
  Widget build(BuildContext context) {
    const sourceWidth = 1026.0;
    const sourceHeight = 864.0;
    final fullImageWidth = width / crop.width;
    final fullImageHeight = fullImageWidth * sourceHeight / sourceWidth;
    final cropHeight = fullImageHeight * crop.height;

    return ClipRect(
      child: SizedBox(
        width: width,
        height: cropHeight,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: <Widget>[
            Positioned(
              left: -fullImageWidth * crop.left,
              top: -fullImageHeight * crop.top,
              width: fullImageWidth,
              height: fullImageHeight,
              child: Image.asset(
                'assets/branding/focusora-logo.png',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FocusProgressSegments extends StatelessWidget {
  const _FocusProgressSegments({
    required this.width,
    required this.focusProgress,
    required this.breakProgress,
  });

  final double width;
  final List<double> focusProgress;
  final List<double> breakProgress;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var index = 0; index < focusProgress.length; index++) {
      if (index > 0 && index - 1 < breakProgress.length) {
        children.add(
          Expanded(
            flex: 2,
            child: _BreakSegment(
              key: ValueKey<String>('focus-session-progress-break-${index - 1}'),
              progress: breakProgress[index - 1],
            ),
          ),
        );
      }
      children.add(
        Expanded(
          flex: 10,
          child: _FocusSegment(
            key: ValueKey<String>('focus-session-progress-focus-$index'),
            progress: focusProgress[index],
          ),
        ),
      );
    }
    for (var index = focusProgress.length - 1;
        index < breakProgress.length;
        index++) {
      if (index >= 0) {
        children.add(
          Expanded(
            flex: 2,
            child: _BreakSegment(
              key: ValueKey<String>('focus-session-progress-break-$index'),
              progress: breakProgress[index],
            ),
          ),
        );
      }
    }
    return SizedBox(
      key: const ValueKey<String>('focus-session-progress-bar'),
      width: width,
      height: 8,
      child: Row(
        key: const ValueKey<String>('focus-session-progress-row'),
        crossAxisAlignment: CrossAxisAlignment.center,
        children: children,
      ),
    );
  }
}

class _FocusSegment extends StatelessWidget {
  const _FocusSegment({super.key, required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 7,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: const Color(0x805D6877),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: progress,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFE4C17D),
              borderRadius: BorderRadius.circular(5),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x668D7445),
                  blurRadius: 7,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BreakSegment extends StatelessWidget {
  const _BreakSegment({super.key, required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 5,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: const Color(0xA0A7ADBA),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: progress.clamp(0.0, 1.0).toDouble(),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFD7BC83),
              borderRadius: BorderRadius.circular(5),
              boxShadow: const <BoxShadow>[
                BoxShadow(color: Color(0x66907A4F), blurRadius: 5),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FocusDetailLine extends StatelessWidget {
  const _FocusDetailLine({
    required this.icon,
    required this.label,
    required this.value,
    required this.fontSize,
  });

  final IconData icon;
  final String label;
  final String value;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final textStyle = TextStyle(
      color: const Color(0xFFE3E4E8),
      fontFamily: 'monospace',
      fontSize: fontSize,
      fontWeight: FontWeight.w500,
      letterSpacing: 1.0,
      height: 1.2,
    );

    return Row(
      key: ValueKey<String>('focus-session-info-$label'),
      children: <Widget>[
        Icon(
          icon,
          color: const Color(0xFFD7BC83),
          size: fontSize + 2,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: '$label: ',
                  style: textStyle.copyWith(
                    color: const Color(0xFFCCD0D8),
                    fontWeight: FontWeight.w400,
                  ),
                ),
                TextSpan(
                  text: value,
                  style: textStyle.copyWith(
                    color: const Color(0xFFF8F5ED),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _SummitPeakDot extends StatelessWidget {
  const _SummitPeakDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('focus-session-summit-peak-dot'),
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: const Color(0xFFFFE7B2),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFFFF8E8), width: 1.2),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0xCCF4C879),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
    );
  }
}

class _SummitConnectorPainter extends CustomPainter {
  const _SummitConnectorPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xD5E8D5B0)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .3);
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, size.height);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SummitConnectorPainter oldDelegate) => false;
}

class _SummitLabel extends StatelessWidget {
  const _SummitLabel();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(7),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 7, sigmaY: 7),
        child: Container(
          key: const ValueKey<String>('focus-session-summit-label'),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0x88414B5C),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: const Color(0x8899A8BD)),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x55000000),
                blurRadius: 9,
              ),
            ],
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'THE SUMMIT',
                maxLines: 1,
                style: TextStyle(
                  color: Color(0xFFF3EADB),
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .25,
                  height: 1.05,
                ),
              ),
              SizedBox(height: 2),
              Text(
                '3400 M',
                maxLines: 1,
                style: TextStyle(
                  color: Color(0xFFE0DFDA),
                  fontFamily: 'monospace',
                  fontSize: 12,
                  letterSpacing: .25,
                  height: 1.05,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
