import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/focusora_reference_ui.dart';
import '../application/focus_journey_controller.dart';
import '../application/focus_journey_engine.dart';
import '../application/focus_session_controller.dart';
import '../application/focus_session_notification_service.dart';
import '../domain/focus_journey_models.dart';
import '../domain/focus_session_models.dart';
import '../domain/focus_session_repository.dart';
import 'focus_mountain_route.dart';

const MethodChannel _mountainSystemUiChannel = MethodChannel(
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
  late final AnimationController _dotPulse;
  Future<void>? _restoreFuture;
  bool _busy = false;
  bool _internalLegacyTransition = false;

  @override
  void initState() {
    super.initState();
    _dotPulse = AnimationController(
      vsync: this,
      duration: focusMountainMovingDotHalfCycle,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncDotPulse(ref.read(focusJourneyProvider));
      unawaited(_enterImmersiveLandscape());
    });
  }

  Future<void> _enterImmersiveLandscape() async {
    try {
      await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await _mountainSystemUiChannel.invokeMethod<void>('enterImmersiveSticky');
    } catch (error, stackTrace) {
      debugPrint('FocusOra immersive focus display failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _restoreDisplay() =>
      _restoreFuture ??= _performDisplayRestore();

  Future<void> _performDisplayRestore() async {
    try {
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: const <SystemUiOverlay>[
          SystemUiOverlay.top,
          SystemUiOverlay.bottom,
        ],
      );
      await _mountainSystemUiChannel.invokeMethod<void>('restoreSystemUi');
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    } catch (error, stackTrace) {
      debugPrint('FocusOra display restoration failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  void _syncDotPulse(FocusJourneyState state) {
    if (state.phase == FocusJourneyPhase.focusRunning) {
      if (!_dotPulse.isAnimating) _dotPulse.repeat(reverse: true);
    } else if (_dotPulse.isAnimating) {
      _dotPulse.stop();
      _dotPulse.value = 0;
    }
  }

  Future<void> _startReadyPhase() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      var state = ref.read(focusJourneyProvider);
      final journeyController = ref.read(focusJourneyProvider.notifier);
      if (state.phase == FocusJourneyPhase.summitReady) {
        await journeyController.prepareSummitBreak();
        state = ref.read(focusJourneyProvider);
      }
      if (state.phase != FocusJourneyPhase.focusReady &&
          state.phase != FocusJourneyPhase.breakReady) {
        return;
      }

      final isBreak = state.phase == FocusJourneyPhase.breakReady;
      final phaseMode = isBreak
          ? (state.isSummitBreak ? FocusMode.longBreak : FocusMode.shortBreak)
          : switch (state.config.mode) {
              FocusJourneyMode.pomodoro => FocusMode.pomodoro,
              FocusJourneyMode.deepFocus => FocusMode.deepFocus,
              FocusJourneyMode.custom => FocusMode.custom,
              FocusJourneyMode.stopwatch => FocusMode.stopwatch,
            };
      final durationSeconds = isBreak
          ? (state.isSummitBreak
              ? state.config.summitBreakMinutes * 60
              : state.config.breakSeconds)
          : state.config.focusSeconds;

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
      debugPrint('FocusOra could not start stopwatch break: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not start the break.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _skipBreak() async {
    final state = ref.read(focusJourneyProvider);
    if (_busy ||
        state.phase != FocusJourneyPhase.breakReady ||
        state.isSummitBreak ||
        !state.config.canSkipRegularBreak) {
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

  Future<void> _repeat() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final state = ref.read(focusJourneyProvider);
      final controller = ref.read(focusJourneyProvider.notifier);
      if (state.phase == FocusJourneyPhase.summitReady) {
        await controller.repeat();
      } else if (state.phase == FocusJourneyPhase.ended) {
        await controller.startNewSession();
      }
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not prepare another climb: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not prepare another climb.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _endSession() async {
    if (_busy) return;
    final state = ref.read(focusJourneyProvider);
    if (state.sessionStartedAtUtc == null ||
        state.phase == FocusJourneyPhase.ended) {
      return;
    }
    final now = ref.read(focusJourneyClockProvider)().toUtc();
    final recordedFocus = state.totalFocusedSecondsAt(now);
    final recordedBreaks = state.totalBreakSeconds +
        ((state.phase == FocusJourneyPhase.breakRunning ||
                state.phase == FocusJourneyPhase.breakPaused)
            ? state.phaseElapsedAt(now)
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
        await ref.read(focusSessionProvider.notifier).endSession();
      } finally {
        _internalLegacyTransition = false;
      }
      await ref.read(focusJourneyProvider.notifier).endSession();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save ended session: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not save this session.');
    } finally {
      if (mounted) setState(() => _busy = false);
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
      await _restoreDisplay();
      if (mounted) context.go('/home');
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not close journey: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Could not close this session.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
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
    final remainingMinutes = minutes % 60;
    return hours > 0
        ? '${hours.toString()}H ${remainingMinutes.toString()}M'
        : '$minutes MINUTES';
  }

  String _currentCheckpoint(FocusJourneyState state, DateTime now) {
    final progress = state.progressAt(now);
    if (progress >= 1) return 'THE SUMMIT';
    final completed =
        state.checkpointsAt(now).where((checkpoint) => checkpoint.completed);
    final values = completed.toList();
    return values.isEmpty ? 'THE VALLEY' : values.last.name.toUpperCase();
  }

  String? _nextCheckpoint(FocusJourneyState state, DateTime now) {
    if (state.progressAt(now) >= 1) return null;
    return state.nextCheckpointAt(now).name.toUpperCase();
  }

  bool _summitBreakAvailable(FocusJourneyState state) {
    if (state.config.summitBreakMinutes <= 0) return false;
    final ordinaryBreakCount = state.config.isStopwatch ||
            state.config.breakSeconds == 0
        ? 0
        : math.max(0, state.config.rounds - 1);
    return state.completedBreaks <= ordinaryBreakCount;
  }

  int _todayFocusedSeconds(
    List<FocusSessionRecord> records,
    FocusJourneyState state,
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
    if (state.config.isStopwatch &&
        state.phase != FocusJourneyPhase.ended) {
      total += state.totalFocusedSecondsAt(now).floor();
    } else if (!state.config.isStopwatch &&
        (state.phase == FocusJourneyPhase.focusRunning ||
            state.phase == FocusJourneyPhase.focusPaused)) {
      total += state.phaseElapsedAt(now);
    }
    return total;
  }

  @override
  void dispose() {
    _dotPulse.dispose();
    unawaited(_restoreDisplay());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<FocusJourneyState>(focusJourneyProvider, (previous, next) {
      _syncDotPulse(next);
      if (previous != null &&
          previous.isRunning &&
          !next.isRunning &&
          (next.phase == FocusJourneyPhase.breakReady ||
              next.phase == FocusJourneyPhase.focusReady ||
              next.phase == FocusJourneyPhase.summitReady)) {
        final legacy = ref.read(focusSessionProvider);
        if (legacy.isRunning && legacy.mode.isCountdown) {
          unawaited(
            ref.read(focusSessionProvider.notifier)
                .completeJourneyCountdownPhase(
                  suppressCompletionNotification: !(
                    previous.phase == FocusJourneyPhase.focusRunning &&
                    next.phase == FocusJourneyPhase.summitReady
                  ),
                ),
          );
        }
      }
    });
    ref.listen<FocusSessionState>(focusSessionProvider, (previous, next) {
      if (previous == null || next.sessionStartedAtUtc == null) return;
      unawaited(_syncLegacyTransition(previous, next));
    });

    final journey = ref.watch(focusJourneyProvider);
    final now = ref.watch(focusJourneyClockProvider)().toUtc();
    final records = ref.watch(recentFocusSessionsProvider).maybeWhen(
          data: (value) => value,
          orElse: () => const <FocusSessionRecord>[],
        );
    final storageWarning = ref.watch(storageWarningProvider);
    final todayFocused = _todayFocusedSeconds(records, journey, now);
    final progress = journey.progressAt(now);
    final altitude = journey.altitudeMetersAt(now).round();
    final isBreak = journey.phase == FocusJourneyPhase.breakReady ||
        journey.phase == FocusJourneyPhase.breakRunning ||
        journey.phase == FocusJourneyPhase.breakPaused;
    final timerSeconds = journey.config.isStopwatch && isBreak
        ? journey.phaseElapsedAt(now)
        : journey.timerSecondsAt(now);
    final isSummit = journey.phase == FocusJourneyPhase.summitReady ||
        journey.phase == FocusJourneyPhase.ended;
    final current = _currentCheckpoint(journey, now);
    final next = _nextCheckpoint(journey, now);
    final routeCheckpoints = journey.checkpointsAt(now)
        .map((item) => FocusMountainCheckpoint(
              name: item.name,
              progress: item.progress,
            ))
        .toList(growable: false);

    return Scaffold(
      backgroundColor: const Color(0xFF061020),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = Size(constraints.maxWidth, constraints.maxHeight);
          final padding = MediaQuery.paddingOf(context);
          final safeWidth = viewport.width - padding.horizontal;
          final safeHeight = viewport.height - padding.vertical;
          final geometry = FocusMountainRouteGeometry(viewport);
          final summit = geometry.transform
              .imagePointToViewport(focusMountainSummitImagePoint);
          final valley =
              geometry.pointAtWaypoint(FocusMountainRoute.valleyPointIndex);
          final sideInset = math.max(12.0, safeWidth * .035).toDouble();
          final rightInset = math.max(9.0, safeWidth * .025).toDouble();
          final panelWidth =
              math.max(220.0, safeWidth * .43).toDouble();
          final panelHeight = math
              .max(160.0, safeHeight * .62 * (safeHeight / 480).clamp(.78, 1.0))
              .toDouble();
          final topInset = math.max(8.0, safeHeight * .02).toDouble();
          final bottomInset = math.max(9.0, safeHeight * .02).toDouble();
          final controlsHeight =
              math.min(64.0, safeHeight * .23).toDouble();
          final panelRect = Rect.fromLTWH(
            padding.left + sideInset,
            padding.top + topInset,
            panelWidth,
            panelHeight,
          );
          final controlsRect = Rect.fromLTWH(
            padding.left + sideInset,
            viewport.height - padding.bottom - bottomInset - controlsHeight,
            safeWidth - sideInset - rightInset,
            controlsHeight,
          );
          const summitSize = Size(114, 43);
          final summitRect = FocusMountainRoute.tryPlaceLabel(
                anchor: summit,
                labelSize: summitSize,
                viewportSize: viewport,
                blockedRects: <Rect>[panelRect, controlsRect],
                occupiedRects: const <Rect>[],
                offsets: const <Offset>[
                  Offset(12, -21),
                  Offset(12, 9),
                  Offset(-126, -21),
                  Offset(-126, 9),
                ],
              ) ??
              Rect.fromLTWH(
                (summit.dx + 12)
                    .clamp(5.0, viewport.width - summitSize.width - 5)
                    .toDouble(),
                (summit.dy - summitSize.height / 2)
                    .clamp(5.0, viewport.height - summitSize.height - 5)
                    .toDouble(),
                summitSize.width,
                summitSize.height,
              );
          const valleySize = Size(103, 43);
          final valleyRect = FocusMountainRoute.tryPlaceLabel(
                anchor: valley,
                labelSize: valleySize,
                viewportSize: viewport,
                blockedRects: <Rect>[panelRect, controlsRect],
                occupiedRects: <Rect>[summitRect],
                offsets: const <Offset>[
                  Offset(-114, -21),
                  Offset(12, -21),
                  Offset(-114, 10),
                  Offset(12, 10),
                ],
              ) ??
              Rect.fromLTWH(
                (panelRect.right + 8)
                    .clamp(5.0, viewport.width - valleySize.width - 5)
                    .toDouble(),
                (panelRect.bottom + 8)
                    .clamp(5.0, viewport.height - valleySize.height - 5)
                    .toDouble(),
                valleySize.width,
                valleySize.height,
              );
          final checkpointLabels = FocusMountainRoute.layoutCheckpointLabels(
            checkpoints: routeCheckpoints,
            progress: progress,
            geometry: geometry,
            viewportSize: viewport,
            blockedRects: <Rect>[panelRect, controlsRect],
            reservedRects: <Rect>[summitRect, valleyRect],
          );
          final timerSize = (safeWidth * .094).clamp(42.0, 90.0).toDouble();
          final detailSize = (safeHeight * .036).clamp(10.0, 15.0).toDouble();

          return Stack(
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
                        stops: <double>[0, .4, .72, 1],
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
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _dotPulse,
                    builder: (context, _) => CustomPaint(
                      key: const ValueKey<String>('focus-session-route-painter'),
                      painter: FocusMountainRoutePainter(
                        geometry: geometry,
                        progress: progress,
                        checkpoints: routeCheckpoints,
                        pulseCheckpoint: null,
                        pulseValue: 1,
                        movingDotPulse: _dotPulse.value,
                        debugPoints: false,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: summitRect,
                child: const FocusMountainRouteLabel(
                  title: 'THE SUMMIT',
                  altitude: '3400 M',
                ),
              ),
              Positioned.fromRect(
                rect: valleyRect,
                child: const FocusMountainRouteLabel(
                  title: 'THE VALLEY',
                  altitude: '1180 M',
                ),
              ),
              for (final placement in checkpointLabels)
                Positioned.fromRect(
                  rect: placement.rect,
                  child: FocusMountainCheckpointNameLabel(
                    name: placement.checkpoint.name,
                    isCompleted: progress >= placement.checkpoint.progress,
                    isNext: next == placement.checkpoint.name.toUpperCase(),
                  ),
                ),
              SafeArea(
                child: Stack(
                  children: <Widget>[
                    Positioned(
                      left: sideInset,
                      top: topInset,
                      width: panelWidth,
                      height: panelHeight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: panelWidth,
                          child: FocusOraReferencePanel(
                            key: const ValueKey<String>('focus-session-info-panel'),
                            padding: const EdgeInsets.fromLTRB(13, 9, 13, 10),
                            radius: 14,
                            fill: const Color(0xB60A1425),
                            borderColor: const Color(0x55D7C49B),
                            blurSigma: 10,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Image.asset(
                                      'assets/branding/focusora-mark.webp',
                                      width: 25,
                                      height: 25,
                                    ),
                                    const SizedBox(width: 7),
                                    const Text(
                                      'FocusOra',
                                      style: TextStyle(
                                        color: Color(0xFFF5EDE0),
                                        fontFamily: 'Inter',
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      'CLIMB ${journey.climbNumber}',
                                      style: const TextStyle(
                                        color: Color(0xFFDDD0B4),
                                        fontFamily: 'monospace',
                                        fontSize: 9,
                                        letterSpacing: .7,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isSummit ? 'SUMMIT' : (isBreak ? 'BREAK' : 'FOCUS'),
                                  key: const ValueKey<String>('focus-session-phase-label'),
                                  style: const TextStyle(
                                    color: Color(0xFFE2C78D),
                                    fontFamily: 'monospace',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 3,
                                  ),
                                ),
                                SizedBox(
                                  key: const ValueKey<String>('focus-session-timer-layout'),
                                  width: safeWidth * .31,
                                  child: FocusOraDigitalTimer(
                                    value: _formatTime(timerSeconds),
                                    fontSize: timerSize,
                                    label: isBreak ? 'Break timer' : 'Focus timer',
                                  ),
                                ),
                                const SizedBox(height: 7),
                                _JourneyBars(
                                  key: const ValueKey<String>('focus-session-progress-bars'),
                                  focusBars: _focusBars(journey, now),
                                  breakBars: _breakBars(journey, now),
                                  label: isBreak ? 'BREAK' : 'FOCUS',
                                ),
                                const SizedBox(height: 8),
                                _JourneyInfoLine(
                                  key: const ValueKey<String>('focus-session-today-focused'),
                                  icon: Icons.access_time_rounded,
                                  label: 'TODAY FOCUSED',
                                  value: _formatHours(todayFocused),
                                  fontSize: detailSize,
                                ),
                                const SizedBox(height: 5),
                                _JourneyInfoLine(
                                  key: const ValueKey<String>('focus-session-current'),
                                  icon: Icons.place_outlined,
                                  label: 'CURRENT',
                                  value: current,
                                  fontSize: detailSize,
                                ),
                                const SizedBox(height: 5),
                                _JourneyInfoLine(
                                  key: const ValueKey<String>('focus-session-altitude'),
                                  icon: Icons.terrain_rounded,
                                  label: 'ALTITUDE',
                                  value: '$altitude M',
                                  fontSize: detailSize,
                                ),
                                const SizedBox(height: 5),
                                _JourneyInfoLine(
                                  key: const ValueKey<String>('focus-session-next'),
                                  icon: Icons.arrow_forward_rounded,
                                  label: 'NEXT',
                                  value: next ?? '—',
                                  fontSize: detailSize,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: topInset,
                      right: rightInset,
                      child: Row(
                        children: <Widget>[
                          _TopIconButton(
                            key: const ValueKey<String>('focus-session-history-button'),
                            icon: Icons.history_rounded,
                            tooltip: 'Focus history',
                            onPressed: () => context.go('/history'),
                          ),
                          const SizedBox(width: 6),
                          _TopIconButton(
                            key: const ValueKey<String>('focus-session-note-button'),
                            icon: Icons.sticky_note_2_outlined,
                            tooltip: 'Session note',
                            onPressed: _showSessionNote,
                          ),
                          const SizedBox(width: 6),
                          _TopIconButton(
                            key: const ValueKey<String>('focus-session-close-button'),
                            icon: Icons.close_rounded,
                            tooltip: 'End session',
                            onPressed: _endSession,
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: sideInset,
                      right: rightInset,
                      bottom: bottomInset,
                      child: SizedBox(
                        key: const ValueKey<String>('focus-session-actions'),
                        height: controlsHeight,
                        child: _buildActions(journey),
                      ),
                    ),
                    if (storageWarning != null ||
                        journey.persistenceError != null ||
                        ref.watch(focusSessionProvider).persistenceError != null)
                      Positioned(
                        left: sideInset + panelWidth + 10,
                        right: rightInset,
                        top: topInset + 46,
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
                    const Positioned(
                      right: 18,
                      bottom: 9,
                      child: Text(
                        'RISE  •  FOCUS  •  ELEVATE',
                        style: TextStyle(
                          color: Color(0xAACFC6B6),
                          fontFamily: 'monospace',
                          fontSize: 8,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<double> _focusBars(FocusJourneyState journey, DateTime now) {
    final count = journey.config.isStopwatch ? 4 : journey.config.rounds;
    final bars = <double>[];
    if (journey.config.isStopwatch) {
      final elapsed = journey.focusSecondsAt(now);
      const segment = FocusJourneyEngine.stopwatchCheckpointSeconds;
      for (var index = 0; index < count; index++) {
        bars.add(
          ((elapsed - index * segment) / segment).clamp(0.0, 1.0).toDouble(),
        );
      }
      return bars;
    }
    final isFocus = journey.phase == FocusJourneyPhase.focusRunning ||
        journey.phase == FocusJourneyPhase.focusPaused;
    final active = isFocus
        ? (journey.phaseElapsedAt(now) / journey.config.focusSeconds)
            .clamp(0.0, 1.0)
            .toDouble()
        : 0.0;
    for (var index = 0; index < count; index++) {
      if (index < journey.completedFocusBlocks) {
        bars.add(1);
      } else if (index == journey.completedFocusBlocks && isFocus) {
        bars.add(active);
      } else {
        bars.add(0);
      }
    }
    return bars;
  }

  List<double> _breakBars(FocusJourneyState journey, DateTime now) {
    final bars = <double>[];
    for (final status in journey.breakStatuses) {
      if (status == FocusJourneyBarState.completed ||
          status == FocusJourneyBarState.skipped) {
        bars.add(1);
      } else if (status == FocusJourneyBarState.active &&
          (journey.phase == FocusJourneyPhase.breakRunning ||
              journey.phase == FocusJourneyPhase.breakPaused)) {
        // Stopwatch breaks have no fixed target duration. Their small bar
        // stays empty until the user explicitly resumes focus.
        bars.add(
          journey.config.isStopwatch
              ? 0
              : (journey.phaseElapsedAt(now) /
                      math.max(1, journey.currentBreakDurationSeconds))
                  .clamp(0.0, 1.0)
                  .toDouble(),
        );
      } else {
        bars.add(0);
      }
    }
    return bars;
  }

  Widget _buildActions(FocusJourneyState journey) {
    final actions = <Widget>[];
    switch (journey.phase) {
      case FocusJourneyPhase.focusRunning:
        actions.add(_action(
          key: const ValueKey<String>('focus-session-pause'),
          label: 'Pause',
          icon: Icons.pause_rounded,
          primary: true,
          onPressed: _busy ? null : _pausePhase,
        ));
        if (journey.config.isStopwatch) {
          actions.add(_action(
            key: const ValueKey<String>('focus-session-start-break'),
            label: 'Start Break',
            icon: Icons.coffee_rounded,
            onPressed: _busy ? null : _startStopwatchBreak,
          ));
        }
        actions.add(_endButton());
        break;
      case FocusJourneyPhase.focusPaused:
        actions.add(_action(
          key: const ValueKey<String>('focus-session-resume'),
          label: 'Resume',
          icon: Icons.play_arrow_rounded,
          primary: true,
          onPressed: _busy ? null : _resumePhase,
        ));
        if (journey.config.isStopwatch) {
          actions.add(_action(
            key: const ValueKey<String>('focus-session-start-break'),
            label: 'Start Break',
            icon: Icons.coffee_rounded,
            onPressed: _busy ? null : _startStopwatchBreak,
          ));
        }
        actions.add(_endButton());
        break;
      case FocusJourneyPhase.focusReady:
        actions.add(_action(
          key: const ValueKey<String>('focus-session-start-focus'),
          label: 'Start Focus',
          icon: Icons.play_arrow_rounded,
          primary: true,
          onPressed: _busy ? null : _startReadyPhase,
        ));
        if (journey.sessionStartedAtUtc != null) actions.add(_endButton());
        break;
      case FocusJourneyPhase.breakReady:
        actions.add(_action(
          key: const ValueKey<String>('focus-session-start-break'),
          label: journey.isSummitBreak ? 'Start Long Break' : 'Start Break',
          icon: Icons.play_arrow_rounded,
          primary: true,
          onPressed: _busy ? null : _startReadyPhase,
        ));
        if (!journey.isSummitBreak && journey.config.canSkipRegularBreak) {
          actions.add(_action(
            key: const ValueKey<String>('focus-session-skip-break'),
            label: 'Skip',
            icon: Icons.fast_forward_rounded,
            onPressed: _busy ? null : _skipBreak,
          ));
        }
        actions.add(_endButton());
        break;
      case FocusJourneyPhase.breakRunning:
        actions.add(_action(
          key: const ValueKey<String>('focus-session-pause'),
          label: 'Pause',
          icon: Icons.pause_rounded,
          primary: true,
          onPressed: _busy ? null : _pausePhase,
        ));
        if (journey.config.isStopwatch && !journey.isSummitBreak) {
          actions.add(_action(
            key: const ValueKey<String>('focus-session-resume-focus'),
            label: 'Resume Focus',
            icon: Icons.play_arrow_rounded,
            onPressed: _busy ? null : () => _resumePhase(resumeFocus: true),
          ));
        }
        actions.add(_endButton());
        break;
      case FocusJourneyPhase.breakPaused:
        actions.add(_action(
          key: const ValueKey<String>('focus-session-resume'),
          label: 'Resume',
          icon: Icons.play_arrow_rounded,
          primary: true,
          onPressed: _busy ? null : _resumePhase,
        ));
        if (journey.config.isStopwatch && !journey.isSummitBreak) {
          actions.add(_action(
            key: const ValueKey<String>('focus-session-resume-focus'),
            label: 'Resume Focus',
            icon: Icons.play_arrow_rounded,
            onPressed: _busy ? null : () => _resumePhase(resumeFocus: true),
          ));
        }
        actions.add(_endButton());
        break;
      case FocusJourneyPhase.summitReady:
        if (_summitBreakAvailable(journey)) {
          actions.add(_action(
            key: const ValueKey<String>('focus-session-start-summit-break'),
            label: 'Start ${journey.config.summitBreakMinutes}m Break',
            icon: Icons.coffee_rounded,
            onPressed: _busy ? null : _startReadyPhase,
          ));
        }
        actions.add(_action(
          key: const ValueKey<String>('focus-session-repeat'),
          label: 'Repeat',
          icon: Icons.replay_rounded,
          onPressed: _busy ? null : _repeat,
        ));
        actions.add(_action(
          key: const ValueKey<String>('focus-session-done'),
          label: 'Done',
          icon: Icons.check_rounded,
          primary: true,
          onPressed: _busy ? null : _done,
        ));
        break;
      case FocusJourneyPhase.ended:
        actions.add(_action(
          key: const ValueKey<String>('focus-session-repeat'),
          label: 'Repeat',
          icon: Icons.replay_rounded,
          onPressed: _busy ? null : _repeat,
        ));
        actions.add(_action(
          key: const ValueKey<String>('focus-session-done'),
          label: 'Done',
          icon: Icons.check_rounded,
          primary: true,
          onPressed: _busy ? null : _done,
        ));
        break;
    }
    if (actions.isEmpty) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var index = 0; index < actions.length; index++) ...<Widget>[
          if (index > 0) const SizedBox(width: 8),
          Expanded(child: actions[index]),
        ],
      ],
    );
  }

  Widget _endButton() => _action(
        key: const ValueKey<String>('focus-session-end'),
        label: 'End Session',
        icon: Icons.stop_rounded,
        danger: true,
        onPressed: _busy ? null : _endSession,
      );

  Widget _action({
    required Key key,
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    bool primary = false,
    bool danger = false,
  }) {
    final foreground = danger
        ? const Color(0xFFF0B9BE)
        : const Color(0xFFF5F0E7);
    final background = primary
        ? const Color(0xFF7B56C9)
        : danger
            ? const Color(0x883E1E2E)
            : const Color(0xA71B2737);
    return SizedBox(
      height: 52,
      child: FilledButton.icon(
        key: key,
        onPressed: onPressed,
        icon: Icon(icon, size: 19),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        style: FilledButton.styleFrom(
          foregroundColor: foreground,
          backgroundColor: background,
          disabledBackgroundColor: background.withAlpha(90),
          disabledForegroundColor: foreground.withAlpha(120),
          padding: const EdgeInsets.symmetric(horizontal: 9),
          shape: const StadiumBorder(),
          side: BorderSide(
            color: danger
                ? const Color(0x88D78C98)
                : primary
                    ? const Color(0xAAC9A8FF)
                    : const Color(0x88C7B994),
          ),
        ),
      ),
    );
  }

  Future<void> _syncLegacyTransition(
    FocusSessionState previous,
    FocusSessionState next,
  ) async {
    if (_internalLegacyTransition) return;
    final controller = ref.read(focusJourneyProvider.notifier);
    if (!previous.isComplete && next.isComplete) {
      await controller.refresh();
      if (ref.read(focusJourneyProvider).isRunning) {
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

class _JourneyInfoLine extends StatelessWidget {
  const _JourneyInfoLine({
    super.key,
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
  Widget build(BuildContext context) => Row(
        children: <Widget>[
          Icon(icon, size: fontSize + 1, color: const Color(0xFFE3C98F)),
          const SizedBox(width: 7),
          Text(
            '$label:',
            style: TextStyle(
              color: const Color(0xFFD4D9E2),
              fontFamily: 'monospace',
              fontSize: fontSize,
              letterSpacing: .3,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: const Color(0xFFF5F0E7),
                fontFamily: 'monospace',
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                letterSpacing: .25,
              ),
            ),
          ),
        ],
      );
}

class _JourneyBars extends StatelessWidget {
  const _JourneyBars({
    super.key,
    required this.focusBars,
    required this.breakBars,
    required this.label,
  });

  final List<double> focusBars;
  final List<double> breakBars;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFFE5D2A3),
                  fontFamily: 'monospace',
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              const Text(
                'FOCUS  •  BREAK',
                style: TextStyle(
                  color: Color(0xFFB9C2D0),
                  fontFamily: 'monospace',
                  fontSize: 7,
                  letterSpacing: .6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              for (var index = 0; index < focusBars.length; index++) ...<Widget>[
                if (index > 0) const SizedBox(width: 4),
                Expanded(
                  child: _JourneySegmentBar(
                    key: ValueKey<String>('focus-session-focus-bar-$index'),
                    value: focusBars[index],
                    height: 6,
                    isFocus: true,
                  ),
                ),
              ],
            ],
          ),
          if (breakBars.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                for (var index = 0; index < breakBars.length; index++) ...<Widget>[
                  if (index > 0) const SizedBox(width: 4),
                  Expanded(
                    child: _JourneySegmentBar(
                      key: ValueKey<String>('focus-session-break-bar-$index'),
                      value: breakBars[index],
                      height: 3,
                      isFocus: false,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      );
}

class _JourneySegmentBar extends StatelessWidget {
  const _JourneySegmentBar({
    super.key,
    required this.value,
    required this.height,
    required this.isFocus,
  });

  final double value;
  final double height;
  final bool isFocus;

  @override
  Widget build(BuildContext context) {
    final amount = value.clamp(0.0, 1.0).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            ColoredBox(
              color: isFocus
                  ? const Color(0x485B6878)
                  : const Color(0x3C93A7BC),
            ),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: amount,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: isFocus
                      ? const Color(0xFFE5C989)
                      : const Color(0xFF9DBAD2),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ],
        ),
      ),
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

class _TopIconButton extends StatelessWidget {
  const _TopIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          foregroundColor: const Color(0xFFF4EBDD),
          backgroundColor: const Color(0x66414B5C),
          minimumSize: const Size(40, 40),
          maximumSize: const Size(40, 40),
          padding: EdgeInsets.zero,
        ),
        icon: Icon(icon, size: 21),
      );
}
