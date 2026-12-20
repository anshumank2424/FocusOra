import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_brand_lockup.dart';
import '../../../core/widgets/focusora_reference_ui.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../../analytics/application/focus_analytics_provider.dart';
import '../../focus/application/focus_session_controller.dart';
import '../../focus/application/focus_session_durations.dart';
import '../../focus/application/focus_session_notification_service.dart';
import '../../focus/domain/focus_session_repository.dart';
import '../../tasks/domain/focus_task.dart';
import '../../tasks/domain/focus_task_repository.dart';
import '../../tasks/presentation/focus_task_editor_dialog.dart';
import '../application/daily_focus_goal_provider.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _formatTimer(int seconds) {
    final safeSeconds = seconds < 0 ? 0 : seconds;
    final hours = safeSeconds ~/ 3600;
    final minutes = (safeSeconds % 3600) ~/ 60;
    final remainder = safeSeconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${remainder.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:'
        '${remainder.toString().padLeft(2, '0')}';
  }

  String _formatFocusTime(int seconds) {
    final totalMinutes = seconds < 0 ? 0 : seconds ~/ 60;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (hours > 0) return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    return '${totalMinutes}m';
  }

  Future<void> _addTask(BuildContext context, WidgetRef ref) async {
    final task = await showFocusTaskEditorDialog(context);
    if (!context.mounted || task == null) return;
    try {
      await ref.read(focusTaskRepositoryProvider).createTask(task);
      if (!context.mounted) return;
      ref.invalidate(todayFocusTasksProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task added to today’s plan.')),
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not create the home task: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not add this task.')),
      );
    }
  }

  Future<void> _toggleTask(
    BuildContext context,
    WidgetRef ref,
    FocusTask task,
    bool completed,
  ) async {
    if (task.id == null) return;
    try {
      await ref.read(focusTaskRepositoryProvider).updateTask(
            task.copyWith(
              isCompleted: completed,
              updatedAtUtc: DateTime.now().toUtc(),
            ),
          );
      if (!context.mounted) return;
      ref.invalidate(todayFocusTasksProvider);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not update the home task: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update this task.')),
      );
    }
  }

  String _compactNumber(int value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}m';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}k';
    }
    return value.toString();
  }

  Future<void> _openFocus(BuildContext context, WidgetRef ref) async {
    final session = ref.read(focusSessionProvider);
    final hasActiveSession =
        session.sessionStartedAtUtc != null && !session.isComplete;
    if (!hasActiveSession) {
      context.go('/focus-setup');
      return;
    }
    if (!session.isRunning) {
      await startFocusSessionWithNotificationPermission(context, ref);
    }
    if (!context.mounted) return;
    context.go('/focus');
  }

  Future<void> _toggleHomeTimer(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final session = ref.read(focusSessionProvider);
    final hasActiveSession =
        session.sessionStartedAtUtc != null && !session.isComplete;
    if (!hasActiveSession) {
      context.go('/focus-setup');
      return;
    }
    if (session.isRunning) {
      await ref.read(focusSessionProvider.notifier).pause();
      return;
    }
    await startFocusSessionWithNotificationPermission(context, ref);
    if (!context.mounted) return;
    context.go('/focus');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analytics = ref.watch(focusAnalyticsProvider);
    final dailyGoal = ref.watch(dailyFocusGoalMinutesProvider);
    final durations = ref.watch(focusSessionDurationsProvider).maybeWhen(
          data: (value) => value,
          orElse: () => defaultFocusSessionDurations,
        );
    final tasksAsync = ref.watch(todayFocusTasksProvider);
    final session = ref.watch(focusSessionProvider);
    final storageWarning = ref.watch(storageWarningProvider);
    final summary = analytics.maybeWhen(
      data: (value) => value,
      orElse: () => null,
    );
    final todayTasks = tasksAsync.maybeWhen(
      data: (items) => items,
      orElse: () => <FocusTask>[],
    );
    final activeTasks = todayTasks
        .where((task) => !task.isCompleted)
        .take(3)
        .toList(growable: false);
    final completedTaskCount =
        todayTasks.where((task) => task.isCompleted).length;
    final goalMinutes = dailyGoal.maybeWhen(
      data: (minutes) => minutes,
      orElse: () => defaultDailyFocusGoalMinutes,
    ).clamp(1, 1440).toInt();
    final completedMinutes = (summary?.todayFocusSeconds ?? 0) ~/ 60;
    final progress = (completedMinutes / goalMinutes).clamp(0.0, 1.0).toDouble();
    final percentage = (progress * 100).round();
    final hasActiveSession =
        session.sessionStartedAtUtc != null && !session.isComplete;
    final timerSeconds = hasActiveSession
        ? session.mode.isCountdown
            ? session.remainingSeconds
            : session.elapsedSeconds
        : durations.pomodoroMinutes * 60;
    final timerValue = _formatTimer(timerSeconds);
    final timerStatus = !hasActiveSession
        ? 'Pomodoro · ${durations.pomodoroMinutes} min'
        : session.isRunning
            ? 'Focus in progress'
            : 'Session paused';

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const Positioned.fill(
            child: Image.asset(
              'assets/images/bg_home.webp',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: <double>[0, .45, .78, 1],
                  colors: <Color>[
                    Color(0x12080518),
                    Color(0x50080518),
                    Color(0xC9080711),
                    Color(0xFF080711),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  key: const ValueKey<String>('focusora-home-dashboard'),
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 104),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Expanded(
                            child: FocusOraBrandLockup(
                              key: ValueKey<String>('focusora-brand-lockup'),
                              iconSize: 34,
                              fontSize: 20,
                              taglineFontSize: 9,
                              spacing: 8,
                              showDivider: false,
                              tagline: 'Focus. Achieve. Grow.',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            key: const ValueKey<String>('home-premium-shortcut'),
                            onPressed: () => context.go('/settings'),
                            tooltip: 'FocusOra settings',
                            icon: const Icon(
                              Icons.workspace_premium_rounded,
                              color: Color(0xFFFFC85A),
                              size: 24,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        '$_greeting 👋',
                        style: const TextStyle(
                          color: FocusOraColors.textSecondary,
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        "Let's Focus",
                        key: ValueKey<String>('home-greeting-title'),
                        style: TextStyle(
                          color: FocusOraColors.textPrimary,
                          fontFamily: 'Inter',
                          fontSize: 25,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.7,
                        ),
                      ),
                      const SizedBox(height: 17),
                      FocusOraReferencePanel(
                        key: const ValueKey<String>('dashboard-home-timer'),
                        radius: 23,
                        padding: const EdgeInsets.fromLTRB(17, 15, 12, 14),
                        fill: const Color(0xD4100B23),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  const Text(
                                    'FOCUS TIME',
                                    style: TextStyle(
                                      color: Color(0xFFC9B3E8),
                                      fontFamily: 'Inter',
                                      fontSize: 10,
                                      letterSpacing: 1.2,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  FocusOraDigitalTimer(
                                    value: timerValue,
                                    fontSize: 43,
                                    label: 'Home focus timer',
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    timerStatus,
                                    style: const TextStyle(
                                      color: FocusOraColors.textSecondary,
                                      fontFamily: 'Inter',
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                key: const ValueKey<String>('home-session-toggle'),
                                customBorder: const CircleBorder(),
                                onTap: () => _toggleHomeTimer(context, ref),
                                child: Ink(
                                  width: 48,
                                  height: 48,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: <Color>[
                                        Color(0xFF9B38F2),
                                        Color(0xFF6416D4),
                                      ],
                                    ),
                                    boxShadow: <BoxShadow>[
                                      BoxShadow(
                                        color: Color(0x666D28D9),
                                        blurRadius: 17,
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    hasActiveSession && session.isRunning
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 25,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        key: const ValueKey<String>('daily-focus-goal-progress'),
                        borderRadius: BorderRadius.circular(17),
                        onTap: () => context.go('/settings'),
                        child: FocusOraReferencePanel(
                          radius: 17,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          fill: const Color(0xC8110B26),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  const Icon(
                                    Icons.calendar_month_rounded,
                                color: Color(0xFFC99BFF),
                                size: 19,
                              ),
                              const SizedBox(width: 9),
                              const Expanded(
                                child: Text(
                                  'Daily Goal',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: FocusOraColors.textPrimary,
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '$completedMinutes / $goalMinutes min',
                                    style: const TextStyle(
                                      color: FocusOraColors.textSecondary,
                                      fontFamily: 'Inter',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '$percentage%',
                                style: const TextStyle(
                                  color: Color(0xFFD8B5FF),
                                  fontFamily: 'Inter',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 9),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              key: const ValueKey<String>('home-progress-bar'),
                              value: progress,
                              minHeight: 5,
                              backgroundColor: Colors.white.withAlpha(24),
                              valueColor:
                                  const AlwaysStoppedAnimation<Color>(
                                Color(0xFF9945F0),
                              ),
                            ),
                          ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 13),
                      FocusOraReferenceButton(
                        key: const ValueKey<String>(
                          'dashboard-primary-focus-action',
                        ),
                        label: hasActiveSession
                            ? session.isRunning
                                ? 'Continue Focus'
                                : 'Resume Focus'
                            : 'Quick Start',
                        onPressed: () => _openFocus(context, ref),
                        height: 50,
                      ),
                      const SizedBox(height: 14),
                      FocusOraReferencePanel(
                        key: const ValueKey<String>('home-reference-progress'),
                        radius: 19,
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 13),
                        fill: const Color(0xD4100B23),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                const Expanded(
                                  child: Text(
                                    'Your Productivity',
                                    style: TextStyle(
                                      color: FocusOraColors.textPrimary,
                                      fontFamily: 'Inter',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => context.go('/analytics'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFFC99BFF),
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(40, 28),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text(
                                    'See All →',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: FocusOraReferenceMetric(
                                    label: 'Day Streak',
                                    value: (summary?.currentStreakDays ?? 0)
                                        .toString(),
                                    icon: Icons.local_fire_department_rounded,
                                    accent: const Color(0xFFFF8A50),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: FocusOraReferenceMetric(
                                    label: 'XP',
                                    value: _compactNumber(summary?.totalXp ?? 0),
                                    icon: Icons.workspace_premium_rounded,
                                    accent: const Color(0xFFFFC85A),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: FocusOraReferenceMetric(
                                    label: 'Focus Time',
                                    value: _formatFocusTime(
                                      summary?.todayFocusSeconds ?? 0,
                                    ),
                                    icon: Icons.timer_rounded,
                                    accent: const Color(0xFFC79AFF),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 15),
                      FocusOraReferencePanel(
                        key: const ValueKey<String>('home-tasks-preview'),
                        radius: 19,
                        padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
                        fill: const Color(0xD4100B23),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                const Expanded(
                                  child: Text(
                                    'Tasks',
                                    style: TextStyle(
                                      color: FocusOraColors.textPrimary,
                                      fontFamily: 'Inter',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  key: const ValueKey<String>('home-add-task'),
                                  onPressed: () => _addTask(context, ref),
                                  icon: const Icon(Icons.add_rounded, size: 15),
                                  label: const Text('Add Task'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFFC99BFF),
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(40, 28),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    textStyle: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (tasksAsync.isLoading && todayTasks.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Center(
                                  child: SizedBox(
                                    width: 17,
                                    height: 17,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: FocusOraColors.secondary,
                                    ),
                                  ),
                                ),
                              )
                            else if (activeTasks.isEmpty)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 7, 4, 9),
                                child: Text(
                                  completedTaskCount > 0
                                      ? 'All planned tasks are complete.'
                                      : 'Add a task to start your day.',
                                  style: const TextStyle(
                                    color: FocusOraColors.textSecondary,
                                    fontFamily: 'Inter',
                                    fontSize: 10,
                                  ),
                                ),
                              )
                            else ...<Widget>[
                              for (var index = 0;
                                  index < activeTasks.length;
                                  index++) ...<Widget>[
                                if (index > 0)
                                  Divider(
                                    height: 1,
                                    indent: 37,
                                    color: Colors.white.withAlpha(17),
                                  ),
                                Row(
                                  children: <Widget>[
                                    SizedBox(
                                      width: 31,
                                      height: 36,
                                      child: Checkbox(
                                        key: ValueKey<String>(
                                          'home-task-checkbox-${activeTasks[index].id}',
                                        ),
                                        value: false,
                                        onChanged: (value) {
                                          if (value != null) {
                                            _toggleTask(
                                              context,
                                              ref,
                                              activeTasks[index],
                                              value,
                                            );
                                          }
                                        },
                                        activeColor: FocusOraColors.success,
                                        checkColor: const Color(0xFF08150F),
                                        side: BorderSide(
                                          color: Colors.white.withAlpha(86),
                                          width: 1.3,
                                        ),
                                        shape: const CircleBorder(),
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: InkWell(
                                        key: ValueKey<String>(
                                          'home-task-open-${activeTasks[index].id}',
                                        ),
                                        onTap: () => context.go('/tasks'),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                activeTasks[index].title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: FocusOraColors.textPrimary,
                                                  fontFamily: 'Inter',
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                activeTasks[index].category,
                                                maxLines: 1,
                                                style: const TextStyle(
                                                  color: FocusOraColors.textSecondary,
                                                  fontFamily: 'Inter',
                                                  fontSize: 8,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${activeTasks[index].estimatedMinutes}m',
                                      style: const TextStyle(
                                        color: FocusOraColors.textSecondary,
                                        fontFamily: 'Inter',
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                            if (completedTaskCount > 0) ...<Widget>[
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  key: const ValueKey<String>(
                                    'home-completed-task-summary',
                                  ),
                                  onPressed: () => context.go('/tasks'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: FocusOraColors.secondary,
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(40, 25),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    'Completed Tasks · $completedTaskCount',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 9,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (storageWarning != null) ...<Widget>[
                        const SizedBox(height: 12),
                        FocusOraReferencePanel(
                          radius: 14,
                          fill: const Color(0x443A1528),
                          child: Text(
                            storageWarning,
                            style: const TextStyle(
                              color: Color(0xFFFFA4B3),
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const FocusOraBottomNavigation(currentIndex: 0),
    );
  }
}
