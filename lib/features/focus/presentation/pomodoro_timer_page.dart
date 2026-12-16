import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_horizon_visual.dart';
import '../../../ui/widgets/flip_clock.dart' as split_flap;
import '../../analytics/application/focus_analytics_provider.dart';
import '../../focus/application/focus_session_controller.dart';
import '../../focus/application/focus_session_notification_service.dart';
import '../../tasks/domain/focus_task.dart';
import '../../tasks/domain/focus_task_repository.dart';

class PomodoroTimerPage extends ConsumerStatefulWidget {
  const PomodoroTimerPage({
    super.key,
    this.initialMode = FocusMode.pomodoro,
  });

  final FocusMode initialMode;

  @override
  ConsumerState<PomodoroTimerPage> createState() => _PomodoroTimerPageState();
}

class _PomodoroTimerPageState extends ConsumerState<PomodoroTimerPage> {
  static const _cycleModes = <FocusMode>[
    FocusMode.pomodoro,
    FocusMode.shortBreak,
    FocusMode.longBreak,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = ref.read(focusSessionProvider);
      // Do not erase a paused or completed session merely because the user
      // opened the Pomodoro screen. Fresh sessions use the requested entry mode.
      if (!current.isRunning && current.sessionStartedAtUtc == null) {
        unawaited(
          ref.read(focusSessionProvider.notifier).selectMode(widget.initialMode),
        );
      }
    });
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  String _formatFocusTime(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    return '${minutes}m';
  }

  String _timerLabel(FocusMode mode) => switch (mode) {
        FocusMode.pomodoro => 'Focus',
        FocusMode.shortBreak => 'Short Break',
        FocusMode.longBreak => 'Long Break',
        _ => mode.label,
      };

  String _statusMessage(FocusMode mode, bool complete, bool running) {
    if (complete) {
      return mode.isBreak
          ? 'Break complete. Return to focus when ready.'
          : 'Focus block complete. Take a short reset.';
    }
    return running ? 'Stay with one task.' : 'Let’s focus!';
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(focusSessionProvider);
    final analytics = ref.watch(focusAnalyticsProvider).maybeWhen(
          data: (value) => value,
          orElse: () => null,
        );
    final tasks = ref.watch(todayFocusTasksProvider).maybeWhen(
          data: (value) => value,
          orElse: () => <FocusTask>[],
        );
    final completedTasks = tasks.where((task) => task.isCompleted).length;
    final cycleMode = _cycleModes.contains(session.mode);
    final selectedMode = cycleMode ? session.mode : widget.initialMode;

    final progress = session.durationSeconds <= 0
        ? 0.0
        : (session.elapsedSeconds / session.durationSeconds)
            .clamp(0.0, 1.0)
            .toDouble();

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Pomodoro',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Column(
                children: <Widget>[
                  SegmentedButton<FocusMode>(
                    key: const ValueKey<String>('pomodoro-cycle-selector'),
                    showSelectedIcon: false,
                    segments: const <ButtonSegment<FocusMode>>[
                      ButtonSegment<FocusMode>(
                        value: FocusMode.pomodoro,
                        label: Text('Focus'),
                      ),
                      ButtonSegment<FocusMode>(
                        value: FocusMode.shortBreak,
                        label: Text('Short Break'),
                      ),
                      ButtonSegment<FocusMode>(
                        value: FocusMode.longBreak,
                        label: Text('Long Break'),
                      ),
                    ],
                    selected: <FocusMode>{selectedMode},
                    onSelectionChanged: session.isRunning
                        ? null
                        : (selection) => unawaited(
                              ref
                                  .read(focusSessionProvider.notifier)
                                  .selectMode(selection.first),
                            ),
                  ),
                  if (!cycleMode) ...<Widget>[
                    const SizedBox(height: 15),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: FocusOraColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withAlpha(20)),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.info_outline_rounded,
                            color: FocusOraColors.secondary,
                            size: 18,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'A ${session.mode.label} timer is already selected.',
                              style: const TextStyle(
                                color: FocusOraColors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => context.push('/focus'),
                            child: const Text('Open'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 19, 18, 20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Color(0xFF211936),
                          Color(0xFF171523),
                          Color(0xFF12111D),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(27),
                      border: Border.all(
                        color: FocusOraColors.secondary.withAlpha(42),
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: FocusOraColors.primary.withAlpha(22),
                          blurRadius: 26,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      children: <Widget>[
                        FocusOraHorizonVisual(
                          progress: progress,
                          height: 126,
                        ),
                        const SizedBox(height: 7),
                        Text(
                          _timerLabel(session.mode),
                          style: const TextStyle(
                            color: FocusOraColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          session.mode == FocusMode.stopwatch
                              ? 'TIME ELAPSED'
                              : 'TIME REMAINING',
                          key: const ValueKey<String>('pomodoro-time-label'),
                          style: const TextStyle(
                            color: FocusOraColors.secondary,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Builder(
                          builder: (context) {
                            final timerSeconds = session.mode == FocusMode.stopwatch
                                ? session.elapsedSeconds
                                : session.remainingSeconds;
                            return Semantics(
                              key: const ValueKey<String>('pomodoro-countdown'),
                              label: 'Pomodoro timer',
                              value: _formatTime(timerSeconds),
                              child: ExcludeSemantics(
                                child: MediaQuery(
                                  data: MediaQuery.of(context).copyWith(
                                    textScaler: TextScaler.noScaling,
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: split_flap.FlipClock(
                                      minutes: timerSeconds ~/ 60,
                                      seconds: timerSeconds % 60,
                                      fontSize: 52,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _statusMessage(
                            session.mode,
                            session.isComplete,
                            session.isRunning,
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: FocusOraColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const FocusSessionNotificationHint(),
                        const SizedBox(height: 17),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            SizedBox(
                              width: 68,
                              height: 68,
                              child: FilledButton(
                                key: const ValueKey<String>('pomodoro-play-pause'),
                                onPressed: !cycleMode
                                    ? () => context.push('/focus')
                                    : () {
                                        final controller =
                                            ref.read(focusSessionProvider.notifier);
                                        if (session.isRunning) {
                                          unawaited(controller.pause());
                                        } else {
                                          unawaited(() async {
                                            await startFocusSessionWithNotificationPermission(
                                              context,
                                              ref,
                                            );
                                            if (context.mounted &&
                                                ref.read(focusSessionProvider).isRunning) {
                                              context.push('/focus');
                                            }
                                          }());
                                        }
                                      },
                                style: FilledButton.styleFrom(
                                  shape: const CircleBorder(),
                                  padding: EdgeInsets.zero,
                                  backgroundColor: FocusOraColors.primary,
                                ),
                                child: Icon(
                                  session.isRunning
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  size: 34,
                                ),
                              ),
                            ),
                            const SizedBox(width: 21),
                            IconButton(
                              key: const ValueKey<String>('pomodoro-reset'),
                              tooltip: 'Reset timer',
                              onPressed: cycleMode && !session.isRunning
                                  ? () => unawaited(
                                        ref
                                            .read(focusSessionProvider.notifier)
                                            .reset(),
                                      )
                                  : null,
                              icon: const Icon(Icons.replay_rounded),
                              iconSize: 26,
                              color: FocusOraColors.textPrimary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (session.persistenceError != null) ...<Widget>[
                    const SizedBox(height: 11),
                    Text(
                      session.persistenceError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: FocusOraColors.accent,
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  _TodaySummaryCard(
                    sessions: analytics?.todaySessions ?? 0,
                    focusTime: _formatFocusTime(
                      analytics?.todayFocusSeconds ?? 0,
                    ),
                    completedTasks: completedTasks,
                    totalTasks: tasks.length,
                  ),
                  const SizedBox(height: 17),
                  TextButton.icon(
                    onPressed: () => context.push('/history'),
                    icon: const Icon(Icons.history_rounded, size: 17),
                    label: const Text('View session history'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TodaySummaryCard extends StatelessWidget {
  const _TodaySummaryCard({
    required this.sessions,
    required this.focusTime,
    required this.completedTasks,
    required this.totalTasks,
  });

  final int sessions;
  final String focusTime;
  final int completedTasks;
  final int totalTasks;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('pomodoro-today-summary'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white.withAlpha(18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Today',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _SummaryValue(
                  label: 'Sessions',
                  value: sessions.toString(),
                ),
              ),
              Expanded(
                child: _SummaryValue(
                  label: 'Focus Time',
                  value: focusTime,
                ),
              ),
              Expanded(
                child: _SummaryValue(
                  label: 'Tasks',
                  value: '$completedTasks/$totalTasks',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            color: FocusOraColors.textSecondary,
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
      ],
    );
  }
}
