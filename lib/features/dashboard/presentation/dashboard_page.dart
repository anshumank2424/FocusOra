import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../analytics/application/focus_analytics_provider.dart';
import '../../focus/application/focus_session_controller.dart';
import '../../focus/application/focus_session_notification_service.dart';
import '../../focus/domain/focus_session_repository.dart';
import '../../tasks/domain/focus_task.dart';
import '../../tasks/domain/focus_task_repository.dart';
import '../../tasks/presentation/focus_task_editor_dialog.dart';
import '../../tasks/presentation/focus_task_tile.dart';
import '../application/daily_focus_goal_provider.dart';

import '../../../core/widgets/focusora_brand_lockup.dart';
import '../../../core/widgets/focusora_reference_ui.dart';
import '../../../core/theme/focusora_colors.dart';
import '../../../ui/app_colors.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _formatDuration(int seconds) {
    final safeSeconds = seconds < 0 ? 0 : seconds;
    final hours = safeSeconds ~/ 3600;
    final minutes = (safeSeconds % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    }
    return '${minutes}m';
  }

  String _formatGoal(int minutes) {
    final safeMinutes = minutes < 0 ? 0 : minutes;
    final hours = safeMinutes ~/ 60;
    final remainder = safeMinutes % 60;
    if (remainder == 0) return '$hours h';
    if (hours == 0) return '$remainder min';
    return '$hours h $remainder m';
  }

  String _formatTimer(int seconds) {
    final safeSeconds = seconds < 0 ? 0 : seconds;
    final hours = safeSeconds ~/ 3600;
    final minutes = (safeSeconds % 3600) ~/ 60;
    final remainder = safeSeconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  Future<void> _openTaskEditor(
    BuildContext context,
    WidgetRef ref, {
    FocusTask? task,
    bool planned = false,
  }) async {
    final result = await showFocusTaskEditorDialog(
      context,
      existingTask: task,
      startWithSchedule: planned,
    );
    if (!context.mounted || result == null) return;

    try {
      final repository = ref.read(focusTaskRepositoryProvider);
      if (task?.id == null) {
        await repository.createTask(result);
      } else {
        await repository.updateTask(result);
      }
      if (!context.mounted) return;
      ref.invalidate(todayFocusTasksProvider);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the task: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save this task.')),
        );
      }
    }
  }

  Future<void> _deleteTask(
    BuildContext context,
    WidgetRef ref,
    FocusTask task,
  ) async {
    final id = task.id;
    if (id == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('Remove "${task.title}" from today’s plan?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!context.mounted || confirm != true) return;

    try {
      await ref.read(focusTaskRepositoryProvider).deleteTask(id);
      if (!context.mounted) return;
      ref.invalidate(todayFocusTasksProvider);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not delete the task: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete this task.')),
        );
      }
    }
  }

  Future<void> _toggleTask(
    BuildContext context,
    WidgetRef ref,
    FocusTask task,
    bool completed,
  ) async {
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
      debugPrint('FocusOra could not update the task: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this task.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analytics = ref.watch(focusAnalyticsProvider);
    final dailyGoal = ref.watch(dailyFocusGoalMinutesProvider);
    final tasks = ref.watch(todayFocusTasksProvider);
    final session = ref.watch(focusSessionProvider);
    final storageWarning = ref.watch(storageWarningProvider);

    final summary = analytics.maybeWhen(data: (value) => value, orElse: () => null);
    final goalMinutes = dailyGoal.maybeWhen(
      data: (minutes) => minutes,
      orElse: () => defaultDailyFocusGoalMinutes,
    );
    final todaySeconds = summary?.todayFocusSeconds ?? 0;
    final completedMinutes = todaySeconds ~/ 60;
    final goalProgress = goalMinutes <= 0
        ? 0.0
        : (completedMinutes / goalMinutes).clamp(0.0, 1.0).toDouble();
    final percentage = goalMinutes <= 0
        ? 0
        : (completedMinutes * 100 / goalMinutes).round();
    final hasUnfinishedSession =
        session.sessionStartedAtUtc != null && !session.isComplete;
    final timerSeconds = hasUnfinishedSession
        ? session.mode.isCountdown
            ? session.remainingSeconds
            : session.elapsedSeconds
        : FocusMode.pomodoro.defaultDurationSeconds;
    final timerLabel = _formatTimer(timerSeconds);
    final trendSeconds = summary?.dailyBreakdown
            .map((day) => day.focusSeconds)
            .toList(growable: false) ??
        const <int>[];

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      extendBody: true,
      body: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 330,
            child: Image.asset(
              'assets/images/art_home.webp',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              filterQuality: FilterQuality.high,
              errorBuilder: (_, _, _) =>
                  const ColoredBox(color: FocusOraColors.background),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: <double>[0, .29, .52, 1],
                  colors: <Color>[
                    Color(0x12080518),
                    Color(0x88080518),
                    Color(0xE9080711),
                    Color(0xFF080711),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: SingleChildScrollView(
                  key: const ValueKey<String>('focusora-home-dashboard'),
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 105),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _buildHeader(context: context, ref: ref),
                      const SizedBox(height: 19),
                      Text(
                        _greeting[0].toUpperCase() + _greeting.substring(1),
                        style: const TextStyle(
                          color: FocusOraColors.textPrimary,
                          fontFamily: 'Inter',
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          Expanded(
                            child: FocusOraDigitalTimer(
                              value: timerLabel,
                              fontSize: 51,
                              label: 'Home focus timer',
                            ),
                          ),
                          const SizedBox(width: 12),
                          FocusOraReferencePanel(
                            radius: 23,
                            padding: const EdgeInsets.all(2),
                            fill: const Color(0xBB211444),
                            child: IconButton(
                              key: const ValueKey<String>('home-session-toggle'),
                              tooltip: hasUnfinishedSession
                                  ? session.isRunning
                                      ? 'Pause session'
                                      : 'Resume session'
                                  : 'Open focus setup',
                              onPressed: () async {
                                if (hasUnfinishedSession) {
                                  if (!session.isRunning) {
                                    await startFocusSessionWithNotificationPermission(
                                      context,
                                      ref,
                                    );
                                  }
                                  if (context.mounted) context.go('/focus');
                                } else {
                                  context.go('/focus-setup');
                                }
                              },
                              icon: Icon(
                                hasUnfinishedSession && !session.isRunning
                                    ? Icons.play_arrow_rounded
                                    : Icons.pause_rounded,
                                color: Colors.white,
                                size: 23,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      FocusOraReferencePanel(
                        key: const ValueKey<String>('home-daily-goal-panel'),
                        radius: 15,
                        padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
                        fill: const Color(0xD5100B22),
                        child: Column(
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                const Icon(
                                  Icons.calendar_month_rounded,
                                  color: Color(0xFFD6B3FF),
                                  size: 17,
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'Daily Goal',
                                    style: TextStyle(
                                      color: FocusOraColors.textPrimary,
                                      fontFamily: 'Inter',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '\${completedMinutes} / $goalMinutes min',
                                  style: const TextStyle(
                                    color: FocusOraColors.textSecondary,
                                    fontFamily: 'Inter',
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: goalProgress,
                                minHeight: 6,
                                backgroundColor: Colors.white.withAlpha(23),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFF9E45F5),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      FocusOraReferenceButton(
                        key: const ValueKey<String>('dashboard-primary-focus-action'),
                        label: hasUnfinishedSession
                            ? session.isRunning
                                ? 'Continue Focus'
                                : 'Resume Focus'
                            : 'Start Focus',
                        onPressed: () => _handlePrimaryFocusAction(context, ref),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: FocusOraReferenceMetric(
                              label: 'XP',
                              value: _compactNumber(summary?.totalXp ?? 0),
                              icon: Icons.workspace_premium_rounded,
                              accent: const Color(0xFFFFC85A),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FocusOraReferenceMetric(
                              label: 'Streak',
                              value: '\${summary?.currentStreakDays ?? 0} 🔥',
                              icon: Icons.local_fire_department_rounded,
                              accent: const Color(0xFFFF8A50),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FocusOraReferenceMetric(
                              label: 'Sessions',
                              value: (summary?.totalSessions ?? 0).toString(),
                              icon: Icons.timer_rounded,
                              accent: const Color(0xFFC79AFF),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      FocusOraReferencePanel(
                        key: const ValueKey<String>('home-reference-progress'),
                        radius: 18,
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                const Expanded(
                                  child: Text(
                                    'Your Progress',
                                    style: TextStyle(
                                      color: FocusOraColors.textPrimary,
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  '+$percentage%',
                                  style: const TextStyle(
                                    color: Color(0xFFC88DFF),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '$percentage% of today’s goal',
                              style: const TextStyle(
                                color: FocusOraColors.textSecondary,
                                fontSize: 10,
                              ),
                            ),
                            const SizedBox(height: 7),
                            FocusOraReferenceSparkline(
                              key: const ValueKey<String>('home-progress-sparkline'),
                              values: trendSeconds,
                              height: 45,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 17),
                      Row(
                        children: <Widget>[
                          const Expanded(
                            child: Text(
                              'Today’s Tasks',
                              style: TextStyle(
                                color: FocusOraColors.textPrimary,
                                fontFamily: 'Inter',
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            key: const ValueKey<String>('add-focus-task'),
                            onPressed: () => _openTaskEditor(context, ref),
                            icon: const Icon(Icons.add_rounded, size: 17),
                            label: const Text('Add'),
                          ),
                        ],
                      ),
                      if (storageWarning != null) ...<Widget>[
                        _WarningCard(message: storageWarning),
                        const SizedBox(height: 8),
                      ],
                      tasks.when(
                        loading: () => const _TasksLoadingCard(),
                        error: (_, _) => const _WarningCard(
                          message: 'Your tasks could not be loaded.',
                        ),
                        data: (items) {
                          if (items.isEmpty) {
                            return _EmptyTasksCard(
                              onAdd: () => _openTaskEditor(context, ref),
                            );
                          }
                          return _TasksCard(
                            tasks: items.take(3).toList(growable: false),
                            completedCount:
                                items.where((task) => task.isCompleted).length,
                            onToggle: (task, value) =>
                                _toggleTask(context, ref, task, value),
                            onEdit: (task) =>
                                _openTaskEditor(context, ref, task: task),
                            onDelete: (task) => _deleteTask(context, ref, task),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      _buildQuickStart(context, ref),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _FloatingBottomNavigation(
        onHome: () => context.go('/home'),
        onTasks: () => context.go('/tasks'),
        onFocus: () => context.go('/focus-setup'),
        onAnalytics: () => context.go('/analytics'),
        onSettings: () => context.go('/settings'),
      ),
    );
  }

  String _compactNumber(int value) {
    if (value >= 1000000) return '\${(value / 1000000).toStringAsFixed(1)}m';
    if (value >= 1000) return '\${(value / 1000).toStringAsFixed(1)}k';
    return value.toString();
  }

  Widget _buildGreeting() {
    return Text(
      'Ready to focus?',
      style: const TextStyle(
        color: FocusOraColors.textSecondary,
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  Widget _buildHeader({
    required BuildContext context,
    required WidgetRef ref,
  }) {
    return Row(
      children: <Widget>[
        const Expanded(
          child: FocusOraBrandLockup(
            key: ValueKey<String>('focusora-brand-lockup'),
            iconSize: 34,
            fontSize: 20,
            taglineFontSize: 9,
            spacing: 8,
            showDivider: false,
            fontWeight: FontWeight.w700,
          ),
        ),
        IconButton(
          key: const ValueKey<String>('home-notification-settings'),
          onPressed: () => _openNotificationSettings(context, ref),
          tooltip: 'Notification settings',
          icon: const Icon(Icons.notifications_none_rounded),
          color: FocusOraColors.textPrimary,
        ),
        IconButton(
          key: const ValueKey<String>('home-premium-shortcut'),
          onPressed: () => context.go('/settings'),
          tooltip: 'FocusOra settings',
          icon: const Icon(Icons.workspace_premium_rounded),
          color: const Color(0xFFFFC85A),
        ),
      ],
    );
  }

  Future<void> _openNotificationSettings(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      await ref
          .read(focusSessionNotificationServiceProvider)
          .openNotificationSettings();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not open notification settings: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open notification settings.'),
        ),
      );
    }
  }

  Widget _buildQuickStart(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text(
                'Quick Start',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.35,
                ),
              ),
            ),
            TextButton.icon(
              key: const ValueKey<String>('home-see-all-focus-modes'),
              onPressed: () => context.push('/focus'),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded, size: 17),
              label: const Text('See all'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.lavender,
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: _QuickModeCard(
                icon: Icons.timer_outlined,
                title: 'Pomodoro',
                subtitle: '25 min focus',
                iconColor: AppColors.pomodoro,
                iconBackground: const Color(0x4DF43F5E),
                onTap: () => context.push('/pomodoro?mode=pomodoro'),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _QuickModeCard(
                icon: Icons.water_drop_rounded,
                title: 'Deep Focus',
                subtitle: '50 min focus',
                iconColor: AppColors.deepFocus,
                iconBackground: const Color(0x4D3B82F6),
                onTap: () => context.push('/focus?mode=deepFocus'),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _QuickModeCard(
                icon: Icons.tune_rounded,
                title: 'Custom',
                subtitle: 'Set your own',
                iconColor: AppColors.custom,
                iconBackground: const Color(0x4D22C55E),
                onTap: () => context.push('/focus?mode=custom'),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _QuickModeCard(
                icon: Icons.calendar_month_rounded,
                title: 'Plan',
                subtitle: 'Schedule it…',
                iconColor: AppColors.plan,
                iconBackground: const Color(0x4D8B5CF6),
                onTap: () => _openTaskEditor(context, ref, planned: true),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _handlePrimaryFocusAction(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final session = ref.read(focusSessionProvider);
    final hasUnfinishedSession =
        session.sessionStartedAtUtc != null && !session.isComplete;
    if (!hasUnfinishedSession) {
      context.go('/focus-setup');
      return;
    }
    if (!session.isRunning) {
      await startFocusSessionWithNotificationPermission(context, ref);
    }
    if (!context.mounted) return;
    context.go('/focus');
  }
}

class _FocusHero extends StatelessWidget {
  const _FocusHero({
    required this.height,
    required this.timerValue,
    required this.modeLabel,
    required this.isActive,
    required this.isRunning,
    required this.buttonLabel,
    required this.onPressed,
  });

  final double height;
  final String timerValue;
  final String modeLabel;
  final bool isActive;
  final bool isRunning;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          // The glowing horizon is the only geometry added over bg_home.webp.
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                key: const ValueKey<String>('home-horizon-arc'),
                painter: _HomeHorizonArcPainter(),
              ),
            ),
          ),
          Positioned(
            top: height * 0.20,
            left: 0,
            right: 0,
            child: Center(
              child: _GlassSurface(
                radius: 999,
                fill: const Color(0xB3090618),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.primaryHi,
                          shape: BoxShape.circle,
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: AppColors.primaryHi,
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 9),
                      Flexible(
                        child: Text(
                          isActive ? modeLabel : 'Focus Horizon',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textMain,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: height * 0.39,
            left: 10,
            right: 10,
            child: SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  timerValue,
                  key: const ValueKey<String>('dashboard-home-timer'),
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textMain,
                    fontSize: 64,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -2.8,
                    shadows: <Shadow>[
                      Shadow(
                        color: Color(0x80E9D5FF),
                        blurRadius: 18,
                      ),
                    ],
                    fontFeatures: <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: height * 0.69,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: (screenWidth * 0.55).clamp(190.0, 300.0).toDouble(),
                height: 46,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x99620FEA),
                        blurRadius: 28,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          AppColors.primaryHi,
                          AppColors.primary,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: FilledButton.icon(
                      key: const ValueKey<String>(
                        'dashboard-primary-focus-action',
                      ),
                      onPressed: onPressed,
                      icon: Icon(
                        isActive && isRunning
                            ? Icons.open_in_new_rounded
                            : Icons.play_arrow_rounded,
                        size: 21,
                      ),
                      label: Text(
                        buttonLabel,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        foregroundColor: AppColors.textMain,
                        shadowColor: Colors.transparent,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeHorizonArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = Path()
      ..moveTo(-size.width * 0.08, size.height * 0.68)
      ..quadraticBezierTo(
        size.width * 0.5,
        -size.height * 0.52,
        size.width * 1.08,
        size.height * 0.68,
      );

    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.lavenderHi.withAlpha(110)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.lavenderHi
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _HomeHorizonArcPainter oldDelegate) => false;
}

class _QuickModeCard extends StatelessWidget {
  const _QuickModeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.iconColor,
    required this.iconBackground,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color iconColor;
  final Color iconBackground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final cardHeight = 98 + ((textScale - 1).clamp(0.0, 2.0) * 18);

    return _GlassSurface(
      radius: 20,
      child: InkWell(
        key: ValueKey<String>(
          'quick-start-${title.toLowerCase().replaceAll(' ', '-')}',
        ),
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: cardHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: iconColor, size: 23),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      maxLines: 1,
                      style: const TextStyle(
                        color: AppColors.textMain,
                        fontSize: 14,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      subtitle,
                      maxLines: 1,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        height: 1.1,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.focusDuration,
    required this.goalLabel,
    required this.percentage,
    required this.progress,
    required this.trendSeconds,
  });

  final String focusDuration;
  final String goalLabel;
  final int percentage;
  final double progress;
  final List<int> trendSeconds;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final detailHeight = (48.0 +
            ((textScale - 1).clamp(0.0, 2.0) * 34.0))
        .toDouble();

    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: const <Widget>[
        Text(
          'Your Progress',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.textMain,
            fontSize: 16,
            height: 1.05,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 3),
        Text(
          'Small steps, big results!',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 11,
            height: 1.1,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
    final goalPill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0x337C3AED),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.glassLine),
      ),
      child: Text(
        '$percentage% of Goal',
        maxLines: 1,
        softWrap: false,
        style: const TextStyle(
          color: AppColors.textMain,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return _GlassSurface(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(15, 12, 14, 12),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0x247C3AED),
          Color(0x12120D29),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 320 || textScale > 1.25;
              final brandIcon = const Icon(
                Icons.bar_chart_rounded,
                color: AppColors.primaryHi,
                size: 25,
              );
              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        brandIcon,
                        const SizedBox(width: 9),
                        Expanded(child: heading),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: goalPill,
                    ),
                  ],
                );
              }

              return Row(
                children: <Widget>[
                  brandIcon,
                  const SizedBox(width: 9),
                  Expanded(child: heading),
                  goalPill,
                ],
              );
            },
          ),
          const SizedBox(height: 11),
          SizedBox(
            height: detailHeight,
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 112,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          focusDuration,
                          key: const ValueKey<String>('today-focus-duration'),
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            color: AppColors.textMain,
                            fontSize: 26,
                            height: 1,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.7,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'of $goalLabel daily goal',
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10.5,
                            height: 1.1,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(vertical: 2),
                  color: AppColors.glassLine,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: KeyedSubtree(
                    key: const ValueKey<String>('daily-focus-goal-progress'),
                    child: CustomPaint(
                      key: const ValueKey<String>('home-progress-sparkline'),
                      painter: _ProgressSparklinePainter(trendSeconds),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressSparklinePainter extends CustomPainter {
  const _ProgressSparklinePainter(this.values);

  final List<int> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final safeValues = values.isEmpty ? const <int>[0, 0, 0, 0, 0, 0, 0] : values;
    final maxValue = safeValues.fold<int>(
      0,
      (maximum, value) => value > maximum ? value : maximum,
    );
    final span = maxValue <= 0 ? 1 : maxValue;
    final points = <Offset>[];
    for (var index = 0; index < safeValues.length; index++) {
      final x = safeValues.length <= 1
          ? size.width / 2
          : index * size.width / (safeValues.length - 1);
      final normalized = safeValues[index] / span;
      final y = size.height * (0.82 - normalized * 0.58);
      points.add(Offset(x, y));
    }

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var index = 1; index < points.length; index++) {
      final previous = points[index - 1];
      final current = points[index];
      final controlX = (previous.dx + current.dx) / 2;
      line.cubicTo(controlX, previous.dy, controlX, current.dy, current.dx, current.dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            AppColors.primaryHi.withAlpha(48),
            AppColors.primaryHi.withAlpha(0),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.primaryHi
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ProgressSparklinePainter oldDelegate) =>
      oldDelegate.values != values;
}

class _TasksCard extends StatelessWidget {
  const _TasksCard({
    required this.tasks,
    required this.completedCount,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final List<FocusTask> tasks;
  final int completedCount;
  final ValueChanged2<FocusTask, bool> onToggle;
  final ValueChanged1<FocusTask> onEdit;
  final ValueChanged1<FocusTask> onDelete;

  @override
  Widget build(BuildContext context) {
    return _GlassSurface(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Tasks for today',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '$completedCount/${tasks.length} completed',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...tasks.map(
            (task) => FocusTaskTile(
              key: ValueKey<String>('home-focus-task-${task.id}'),
              task: task,
              onToggle: (value) => onToggle(task, value),
              onEdit: () => onEdit(task),
              onDelete: () => onDelete(task),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTasksCard extends StatelessWidget {
  const _EmptyTasksCard({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return _GlassSurface(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
      child: Column(
        children: <Widget>[
          const Icon(
            Icons.checklist_rounded,
            color: AppColors.lavender,
            size: 25,
          ),
          const SizedBox(height: 9),
          const Text(
            'No tasks planned yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textMain,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Add one small task to get started.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onAdd,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.lavender,
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            child: const Text('Add your first task'),
          ),
        ],
      ),
    );
  }
}

class _TasksLoadingCard extends StatelessWidget {
  const _TasksLoadingCard();

  @override
  Widget build(BuildContext context) {
    return const _GlassSurface(
      radius: 24,
      padding: EdgeInsets.all(22),
      child: Center(
        child: SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.lavender,
          ),
        ),
      ),
    );
  }
}

class _WarningCard extends StatelessWidget {
  const _WarningCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return _GlassSurface(
      radius: 16,
      fill: const Color(0x332D1720),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          message,
          style: const TextStyle(
            color: Color(0xFFFFA2B0),
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ),
    );
  }
}

class _TaglineRow extends StatelessWidget {
  const _TaglineRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Divider(color: Colors.white.withAlpha(22), thickness: 1),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 9),
          child: Icon(
            Icons.auto_awesome_rounded,
            color: AppColors.primaryHi,
            size: 18,
          ),
        ),
        const Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Stay focused. Build habits. Achieve more.',
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        Expanded(
          child: Divider(color: Colors.white.withAlpha(22), thickness: 1),
        ),
      ],
    );
  }
}

class _FloatingBottomNavigation extends StatelessWidget {
  const _FloatingBottomNavigation({
    required this.onHome,
    required this.onFocus,
    required this.onAnalytics,
    required this.onSettings,
  });

  final VoidCallback onHome;
  final VoidCallback onFocus;
  final VoidCallback onAnalytics;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: _GlassSurface(
          key: const ValueKey<String>('focusora-bottom-navigation'),
          radius: 28,
          fill: const Color(0xD9100C20),
          child: SizedBox(
            height: 68,
            child: Row(
              children: <Widget>[
                Expanded(child: _NavigationItem(icon: Icons.home_rounded, label: 'Home', selected: true, onTap: onHome)),
                Expanded(child: _NavigationItem(icon: Icons.bar_chart_rounded, label: 'Analytics', onTap: onAnalytics)),
                Expanded(child: _NavigationItem(icon: Icons.check_circle_outline_rounded, label: 'Tasks', onTap: onTasks)),
                Expanded(child: _NavigationItem(icon: Icons.settings_rounded, label: 'Settings', onTap: onSettings)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.lavenderHi : AppColors.textMuted;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.only(top: 7, bottom: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 23,
                color: color,
                shadows: selected
                    ? const <Shadow>[
                        Shadow(color: AppColors.primaryHi, blurRadius: 12),
                      ]
                    : null,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  height: 1,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: selected ? 24 : 0,
                height: 3,
                decoration: BoxDecoration(
                  color: selected ? AppColors.lavender : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: selected
                      ? const <BoxShadow>[
                          BoxShadow(
                            color: AppColors.primaryHi,
                            blurRadius: 8,
                          ),
                        ]
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassSurface extends StatelessWidget {
  const _GlassSurface({
    super.key,
    required this.child,
    this.radius = 20,
    this.fill = AppColors.glassFill,
    this.gradient,
    this.padding,
  });

  final Widget child;
  final double radius;
  final Color fill;
  final Gradient? gradient;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(radius),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: AppColors.glassLine, width: 1),
          ),
          child: Stack(
            children: <Widget>[
              if (gradient != null)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: gradient,
                      borderRadius: BorderRadius.circular(radius),
                    ),
                  ),
                ),
              if (padding == null)
                child
              else
                Padding(padding: padding!, child: child),
            ],
          ),
        ),
      ),
    );
  }
}

typedef ValueChanged1<T> = void Function(T value);
typedef ValueChanged2<T, U> = void Function(T value, U second);
