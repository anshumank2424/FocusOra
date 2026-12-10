import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../../../core/widgets/focusora_horizon_visual.dart';
import '../../analytics/application/focus_analytics_provider.dart';
import '../../focus/application/focus_session_controller.dart';
import '../../focus/application/focus_session_notification_service.dart';
import '../../focus/domain/focus_session_repository.dart';
import '../../tasks/domain/focus_task.dart';
import '../../tasks/domain/focus_task_repository.dart';
import '../application/daily_focus_goal_provider.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    return '${minutes}m';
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

  Future<void> _editDailyGoal(
    BuildContext context,
    WidgetRef ref,
    int currentMinutes,
  ) async {
    final selected = await showDialog<int>(
      context: context,
      builder: (_) => _DailyGoalDialog(initialMinutes: currentMinutes),
    );
    if (!context.mounted || selected == null) return;
    try {
      await saveDailyFocusGoalMinutes(context, ref, selected);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save your daily goal.')),
        );
      }
    }
  }

  Future<void> _openTaskEditor(
    BuildContext context,
    WidgetRef ref, {
    FocusTask? task,
    bool planned = false,
  }) async {
    final result = await showDialog<FocusTask>(
      context: context,
      builder: (_) => _TaskEditorDialog(
        existingTask: task,
        startWithSchedule: planned,
      ),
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
    } catch (error) {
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

    final goalMinutes = dailyGoal.maybeWhen(
      data: (minutes) => minutes,
      orElse: () => defaultDailyFocusGoalMinutes,
    );
    final todaySeconds = analytics.maybeWhen(
      data: (summary) => summary.todayFocusSeconds,
      orElse: () => 0,
    );
    final completedMinutes = todaySeconds ~/ 60;
    final goalProgress =
        (completedMinutes / goalMinutes).clamp(0.0, 1.0).toDouble();
    final percentage = (completedMinutes * 100 / goalMinutes).round();
    final hasUnfinishedSession =
        session.sessionStartedAtUtc != null && !session.isComplete;

    final timerSeconds = hasUnfinishedSession
        ? session.mode.isCountdown
            ? session.remainingSeconds
            : session.elapsedSeconds
        : FocusMode.pomodoro.defaultDurationSeconds;
    final timerCaption = hasUnfinishedSession
        ? session.mode.isCountdown
            ? 'TIME REMAINING'
            : 'TIME ELAPSED'
        : 'READY WHEN YOU ARE';
    final heroProgress = hasUnfinishedSession && session.durationSeconds > 0
        ? (session.elapsedSeconds / session.durationSeconds)
            .clamp(0.0, 1.0)
            .toDouble()
        : 0.0;

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 380;
                final horizontalPadding = constraints.maxWidth < 360
                    ? 16.0
                    : constraints.maxWidth >= 620
                        ? 30.0
                        : 20.0;

                return CustomScrollView(
                  key: const ValueKey<String>('focusora-home-dashboard'),
                  slivers: <Widget>[
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        12,
                        horizontalPadding,
                        26,
                      ),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate(
                          <Widget>[
                            _buildHeader(context: context, ref: ref, compact: compact),
                            SizedBox(height: compact ? 22 : 27),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '$_greeting 👋',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        color: FocusOraColors.textPrimary,
                                        fontSize: compact ? 25 : 28,
                                        height: 1.12,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.8,
                                      ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Ready to focus?',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        color: FocusOraColors.secondary,
                                        fontSize: compact ? 17 : 19,
                                        fontWeight: FontWeight.w500,
                                      ),
                                ),
                              ],
                            ),
                            if (storageWarning != null) ...<Widget>[
                              const SizedBox(height: 15),
                              _WarningCard(message: storageWarning),
                            ],
                            SizedBox(height: compact ? 18 : 22),
                            _FocusHeroCard(
                              modeLabel: hasUnfinishedSession
                                  ? session.mode.label
                                  : 'Pomodoro · 25 min focus',
                              timerValue: _formatTimer(timerSeconds),
                              timerCaption: timerCaption,
                              isActive: hasUnfinishedSession,
                              isRunning: session.isRunning,
                              progress: heroProgress,
                              buttonLabel: hasUnfinishedSession
                                  ? session.isRunning
                                      ? 'Return to session'
                                      : 'Resume session'
                                  : 'Start Focus',
                              onPressed: () =>
                                  _handlePrimaryFocusAction(context, ref),
                            ),
                            SizedBox(height: compact ? 22 : 26),
                            _DashboardKeepAlive(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      const Expanded(
                                        child: Text(
                                          'Quick Start',
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800,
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
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  LayoutBuilder(
                                    builder: (context, cardConstraints) {
                                      final columns =
                                          cardConstraints.maxWidth >= 540 ? 4 : 2;
                                      const spacing = 12.0;
                                      final cardWidth =
                                          (cardConstraints.maxWidth -
                                                  spacing * (columns - 1)) /
                                              columns;

                                      return Wrap(
                                        spacing: spacing,
                                        runSpacing: spacing,
                                        children: <Widget>[
                                          _QuickModeCard(
                                            width: cardWidth,
                                            icon: Icons.timer_outlined,
                                            title: 'Pomodoro',
                                            subtitle: '25 min focus',
                                            iconBackground:
                                                const Color(0xFF512333),
                                            iconColor: const Color(0xFFFF8297),
                                            onTap: () => context
                                                .push('/pomodoro?mode=pomodoro'),
                                          ),
                                          _QuickModeCard(
                                            width: cardWidth,
                                            icon: Icons.waves_rounded,
                                            title: 'Deep Focus',
                                            subtitle: '50 min focus',
                                            iconBackground:
                                                const Color(0xFF202044),
                                            iconColor: const Color(0xFFB49AFF),
                                            onTap: () => context
                                                .push('/focus?mode=deepFocus'),
                                          ),
                                          _QuickModeCard(
                                            width: cardWidth,
                                            icon: Icons.tune_rounded,
                                            title: 'Custom',
                                            subtitle: 'Set your own',
                                            iconBackground:
                                                const Color(0xFF173B35),
                                            iconColor: const Color(0xFF55D8AA),
                                            onTap: () => context
                                                .push('/focus?mode=custom'),
                                          ),
                                          _QuickModeCard(
                                            width: cardWidth,
                                            icon: Icons.event_available_rounded,
                                            title: 'Plan',
                                            subtitle: 'Schedule a task',
                                            iconBackground:
                                                const Color(0xFF30234F),
                                            iconColor: const Color(0xFFC4A5FF),
                                            onTap: () => _openTaskEditor(
                                              context,
                                              ref,
                                              planned: true,
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 22),
                            _TodayFocusCard(
                              focusDuration: _formatDuration(todaySeconds),
                              completedMinutes: completedMinutes,
                              goalMinutes: goalMinutes,
                              progress: goalProgress,
                              percentage: percentage,
                              onEditGoal: () =>
                                  _editDailyGoal(context, ref, goalMinutes),
                            ),
                            const SizedBox(height: 25),
                            Row(
                              children: <Widget>[
                                const Expanded(
                                  child: _SectionHeading(
                                    title: 'Today’s Tasks',
                                    subtitle: 'Turn your plan into small wins',
                                  ),
                                ),
                                TextButton.icon(
                                  key: const ValueKey<String>('add-focus-task'),
                                  onPressed: () => _openTaskEditor(context, ref),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text('Add'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            tasks.when(
                              loading: () => const _TasksLoadingCard(),
                              error: (_, _) => const _WarningCard(
                                message:
                                    'Your tasks could not be loaded. Reopen this screen and try again.',
                              ),
                              data: (items) {
                                final completed = items
                                    .where((task) => task.isCompleted)
                                    .length;
                                if (items.isEmpty) {
                                  return _EmptyTasksCard(
                                    onAdd: () => _openTaskEditor(context, ref),
                                  );
                                }
                                return _TasksCard(
                                  tasks: items,
                                  completedCount: completed,
                                  onToggle: (task, value) =>
                                      _toggleTask(context, ref, task, value),
                                  onEdit: (task) =>
                                      _openTaskEditor(context, ref, task: task),
                                  onDelete: (task) =>
                                      _deleteTask(context, ref, task),
                                );
                              },
                            ),
                            const SizedBox(height: 24),
                            Row(
                              children: <Widget>[
                                Expanded(child: Divider(color: Colors.white.withAlpha(18))),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 9),
                                  child: Icon(
                                    Icons.auto_awesome_rounded,
                                    color: FocusOraColors.primary,
                                    size: 18,
                                  ),
                                ),
                                const Flexible(
                                  child: Text(
                                    'Stay focused. Build habits. Achieve more.',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: FocusOraColors.textSecondary,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Expanded(child: Divider(color: Colors.white.withAlpha(18))),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      bottomNavigationBar: const FocusOraBottomNavigation(currentIndex: 0),
    );
  }

  Future<void> _handlePrimaryFocusAction(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final session = ref.read(focusSessionProvider);
    final hasUnfinishedSession =
        session.sessionStartedAtUtc != null && !session.isComplete;

    try {
      if (!hasUnfinishedSession) {
        await ref
            .read(focusSessionProvider.notifier)
            .selectMode(FocusMode.pomodoro);
        if (!context.mounted) return;
      } else if (session.isRunning) {
        if (context.mounted) router.push('/focus');
        return;
      }

      await startFocusSessionWithNotificationPermission(context, ref);
      if (!context.mounted) return;
      if (ref.read(focusSessionProvider).isRunning) {
        router.push('/focus');
      }
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not start the Home session: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (context.mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Could not start your focus session. Please try again.'),
          ),
        );
      }
    }
  }
  Widget _buildHeader({
    required BuildContext context,
    required WidgetRef ref,
    required bool compact,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final compactHeader = constraints.maxWidth < 430 || textScale > 1.25;
        final tightHeader = constraints.maxWidth < 340 || textScale > 1.6;

        return Row(
          children: <Widget>[
            Expanded(
              child: Row(
                key: const ValueKey<String>('focusora-brand-lockup'),
                children: <Widget>[
                  Image.asset(
                    'assets/branding/focusora-mark.webp',
                    key: const ValueKey<String>('focusora-brand-mark'),
                    width: tightHeader ? 30 : compactHeader ? 36 : 50,
                    height: tightHeader ? 30 : compactHeader ? 36 : 50,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                  SizedBox(width: tightHeader ? 5 : 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'FocusOra',
                            maxLines: 1,
                            style: TextStyle(
                              color: FocusOraColors.textPrimary,
                              fontSize: tightHeader ? 17 : compactHeader ? 19 : 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.75,
                              height: 1,
                            ),
                          ),
                          if (!tightHeader) ...<Widget>[
                            const SizedBox(height: 4),
                            const Text(
                              'Focus. Achieve. Grow.',
                              maxLines: 1,
                              style: TextStyle(
                                color: FocusOraColors.textSecondary,
                                fontSize: 10,
                                letterSpacing: 0.05,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: tightHeader ? 3 : 7),
            Material(
              color: FocusOraColors.surfaceRaised,
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                key: const ValueKey<String>('home-focus-mode-action'),
                onTap: () => context.push('/focus'),
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: compactHeader ? 9 : 14,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.filter_alt_rounded,
                        color: FocusOraColors.primary,
                        size: compactHeader ? 17 : 19,
                      ),
                      if (!compactHeader) ...<Widget>[
                        const SizedBox(width: 7),
                        const Text(
                          'Focus Mode',
                          style: TextStyle(
                            color: FocusOraColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(width: tightHeader ? 1 : 4),
            IconButton(
              key: const ValueKey<String>('home-notification-settings'),
              tooltip: 'Notification settings',
              onPressed: () => _openNotificationSettings(context, ref),
              icon: const Icon(Icons.notifications_none_rounded),
              color: FocusOraColors.textPrimary,
              iconSize: compactHeader ? 22 : 26,
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: BoxConstraints.tightFor(
                width: compactHeader ? 32 : 36,
                height: 40,
              ),
            ),
          ],
        );
      },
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
}

class _FocusHeroCard extends StatelessWidget {
  const _FocusHeroCard({
    required this.modeLabel,
    required this.timerValue,
    required this.timerCaption,
    required this.isActive,
    required this.isRunning,
    required this.progress,
    required this.buttonLabel,
    required this.onPressed,
  });

  final String modeLabel;
  final String timerValue;
  final String timerCaption;
  final bool isActive;
  final bool isRunning;
  final double progress;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final compact = constraints.maxWidth < 390;
        final heroHeight = textScale > 1.5
            ? constraints.maxWidth < 390
                ? 350.0
                : 390.0
            : compact
                ? 276.0
                : constraints.maxWidth < 540
                    ? 305.0
                    : 340.0;
        final timerFontSize =
            (constraints.maxWidth * 0.115).clamp(54.0, 78.0);
        final buttonWidth =
            (constraints.maxWidth * 0.62).clamp(220.0, 410.0);

        return SizedBox(
          key: const ValueKey<String>('home-focus-horizon-hero'),
          width: double.infinity,
          height: heroHeight,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              CustomPaint(
                painter: _FocusHeroPainter(progress: progress),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  8,
                  heroHeight * 0.22,
                  8,
                  heroHeight * 0.035,
                ),
                child: Column(
                  children: <Widget>[
                    Center(
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth - 24,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xD0090618),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: FocusOraColors.primary.withAlpha(70),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: FocusOraColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Flexible(
                              child: Text(
                                isActive ? modeLabel : 'Focus Horizon',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textScaler: TextScaler.noScaling,
                                style: const TextStyle(
                                  color: FocusOraColors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (isActive) ...<Widget>[
                              const SizedBox(width: 7),
                              Text(
                                isRunning ? 'LIVE' : 'PAUSED',
                                textScaler: TextScaler.noScaling,
                                style: const TextStyle(
                                  color: FocusOraColors.secondary,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 11),
                    SizedBox(
                      width: constraints.maxWidth,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          timerValue,
                          key: const ValueKey<String>('dashboard-home-timer'),
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            color: FocusOraColors.textPrimary,
                            fontSize: timerFontSize,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -2.4,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (isActive) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        timerCaption,
                        style: const TextStyle(
                          color: FocusOraColors.textSecondary,
                          fontSize: 9,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                    const Spacer(),
                    SizedBox(
                      width: buttonWidth,
                      height: compact ? 54 : 60,
                      child: FilledButton.icon(
                        key: const ValueKey<String>('dashboard-primary-focus-action'),
                        onPressed: onPressed,
                        icon: Icon(
                          isActive && isRunning
                              ? Icons.open_in_new_rounded
                              : Icons.play_arrow_rounded,
                          size: 25,
                        ),
                        label: Text(
                          buttonLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF650DEB),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(32),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FocusHeroPainter extends CustomPainter {
  const _FocusHeroPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final bounds = Offset.zero & size;

    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF100522),
            Color(0xFF200044),
            Color(0xFF11091F),
            Color(0xFF080711),
          ],
          stops: <double>[0, 0.43, 0.78, 1],
        ).createShader(bounds),
    );

    final sunCenter = Offset(size.width * 0.5, size.height * 0.37);
    final glowRadius = size.width * 0.46;
    canvas.drawCircle(
      sunCenter,
      glowRadius,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFF9C24FF).withAlpha(115),
            FocusOraColors.primary.withAlpha(48),
            Colors.transparent,
          ],
          stops: const <double>[0, 0.48, 1],
        ).createShader(
          Rect.fromCircle(center: sunCenter, radius: glowRadius),
        ),
    );

    // A few static highlights only; no particle animation or extra asset.
    const stars = <Offset>[
      Offset(0.08, 0.18),
      Offset(0.19, 0.28),
      Offset(0.88, 0.17),
      Offset(0.78, 0.25),
    ];
    for (var i = 0; i < stars.length; i++) {
      final point = Offset(
        size.width * stars[i].dx,
        size.height * stars[i].dy,
      );
      canvas.drawCircle(
        point,
        i == 2 ? 1.5 : 1.0,
        Paint()..color = FocusOraColors.secondary.withAlpha(135),
      );
    }

    final sunRadius = size.width * 0.065;
    canvas.drawCircle(
      sunCenter,
      sunRadius,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFFFFD2FF),
            Color(0xFFDF89FF),
            Color(0xFF9B37F4),
          ],
        ).createShader(
          Rect.fromCircle(center: sunCenter, radius: sunRadius),
        ),
    );

    final farMountain = Path()
      ..moveTo(0, size.height * 0.60)
      ..lineTo(size.width * 0.08, size.height * 0.51)
      ..lineTo(size.width * 0.19, size.height * 0.59)
      ..lineTo(size.width * 0.30, size.height * 0.47)
      ..lineTo(size.width * 0.42, size.height * 0.59)
      ..lineTo(size.width * 0.56, size.height * 0.48)
      ..lineTo(size.width * 0.68, size.height * 0.59)
      ..lineTo(size.width * 0.83, size.height * 0.49)
      ..lineTo(size.width, size.height * 0.59)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      farMountain,
      Paint()..color = const Color(0xFF25114B),
    );

    final horizon = Path()
      ..moveTo(-size.width * 0.08, size.height * 0.70)
      ..cubicTo(
        size.width * 0.20,
        size.height * 0.30,
        size.width * 0.80,
        size.height * 0.30,
        size.width * 1.08,
        size.height * 0.70,
      );
    canvas.drawPath(
      horizon,
      Paint()
        ..color = const Color(0xFFB144FF).withAlpha(125)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawPath(
      horizon,
      Paint()
        ..shader = const LinearGradient(
          colors: <Color>[
            Color(0xFF8527F5),
            Color(0xFFF2BFFF),
            Color(0xFF8527F5),
          ],
        ).createShader(bounds)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    final nearMountain = Path()
      ..moveTo(0, size.height * 0.66)
      ..lineTo(size.width * 0.10, size.height * 0.59)
      ..lineTo(size.width * 0.24, size.height * 0.72)
      ..lineTo(size.width * 0.37, size.height * 0.62)
      ..lineTo(size.width * 0.53, size.height * 0.75)
      ..lineTo(size.width * 0.67, size.height * 0.61)
      ..lineTo(size.width * 0.82, size.height * 0.70)
      ..lineTo(size.width, size.height * 0.61)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      nearMountain,
      Paint()..color = const Color(0xFF100B28),
    );

    final foreground = Path()
      ..moveTo(0, size.height * 0.79)
      ..cubicTo(
        size.width * 0.24,
        size.height * 0.70,
        size.width * 0.39,
        size.height * 0.86,
        size.width * 0.58,
        size.height * 0.79,
      )
      ..cubicTo(
        size.width * 0.78,
        size.height * 0.72,
        size.width * 0.91,
        size.height * 0.80,
        size.width,
        size.height * 0.75,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      foreground,
      Paint()..color = const Color(0xFF080711).withAlpha(245),
    );

    final safeProgress = progress.clamp(0.0, 1.0).toDouble();
    if (safeProgress > 0) {
      final metrics = horizon.computeMetrics().toList(growable: false);
      if (metrics.isNotEmpty) {
        canvas.drawPath(
          metrics.first.extractPath(0, metrics.first.length * safeProgress),
          Paint()
            ..color = const Color(0xFFF2BFFF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FocusHeroPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _DashboardKeepAlive extends StatefulWidget {
  const _DashboardKeepAlive({required this.child});

  final Widget child;

  @override
  State<_DashboardKeepAlive> createState() => _DashboardKeepAliveState();
}

class _DashboardKeepAliveState extends State<_DashboardKeepAlive>
    with AutomaticKeepAliveClientMixin<_DashboardKeepAlive> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _TodayFocusCard extends StatelessWidget {
  const _TodayFocusCard({
    required this.focusDuration,
    required this.completedMinutes,
    required this.goalMinutes,
    required this.progress,
    required this.percentage,
    required this.onEditGoal,
  });

  final String focusDuration;
  final int completedMinutes;
  final int goalMinutes;
  final double progress;
  final int percentage;
  final VoidCallback onEditGoal;

  String _formatGoal(int minutes) {
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    if (remainder == 0) return '$hours h';
    return '$hours h $remainder m';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF17102D),
            Color(0xFF100D20),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: FocusOraColors.secondary.withAlpha(38)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: FocusOraColors.primary.withAlpha(16),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.bar_chart_rounded,
                color: FocusOraColors.primary,
                size: 34,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Your Progress',
                      style: TextStyle(
                        color: FocusOraColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Small steps, big results!',
                      style: TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: FocusOraColors.primary.withAlpha(32),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Text(
                  '$percentage% of Goal',
                  style: const TextStyle(
                    color: FocusOraColors.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final showSideBySide = constraints.maxWidth >= 390 &&\n                  MediaQuery.textScalerOf(context).scale(1) <= 1.3;
              final timeSummary = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    focusDuration,
                    key: const ValueKey<String>('today-focus-duration'),
                    style: const TextStyle(
                      color: FocusOraColors.textPrimary,
                      fontSize: 29,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      fontFeatures: <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'of ${_formatGoal(goalMinutes)} daily goal',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              );
              final graph = FocusOraHorizonVisual(
                progress: progress,
                height: 70,
              );

              if (showSideBySide) {
                return SizedBox(
                  height: 76,
                  child: Row(
                    children: <Widget>[
                      Expanded(flex: 4, child: timeSummary),
                      Container(
                        width: 1,
                        height: 64,
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        color: FocusOraColors.secondary.withAlpha(32),
                      ),
                      Expanded(flex: 6, child: graph),
                    ],
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  timeSummary,
                  const SizedBox(height: 8),
                  graph,
                ],
              );
            },
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onEditGoal,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 30),
              ),
              child: const Text('Edit goal'),
            ),
          ),
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'TODAY',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              Text(
                '$completedMinutes / $goalMinutes min',
                style: const TextStyle(
                  color: FocusOraColors.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  fontFeatures: <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: const TextStyle(
            color: FocusOraColors.textSecondary,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class _QuickModeCard extends StatelessWidget {
  const _QuickModeCard({
    required this.width,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.iconBackground,
    required this.iconColor,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color iconBackground;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Material(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          key: ValueKey<String>(
            'quick-start-${title.toLowerCase().replaceAll(' ', '-')}',
          ),
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            constraints: const BoxConstraints(minHeight: 124),
            padding: const EdgeInsets.fromLTRB(9, 13, 9, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: FocusOraColors.secondary.withAlpha(22)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, color: iconColor, size: 23),
                ),
                const SizedBox(height: 9),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 10,
                    height: 1.15,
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
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 5),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white.withAlpha(17)),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Tasks for today',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '$completedCount/${tasks.length} completed',
                style: const TextStyle(
                  color: FocusOraColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ...tasks.map(
            (task) => _TaskRow(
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

typedef ValueChanged1<T> = void Function(T value);
typedef ValueChanged2<T, U> = void Function(T value, U second);

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.task,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final FocusTask task;
  final ValueChanged1<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String _timeLabel() {
    final planned = task.plannedAtUtc;
    if (planned == null) return '${task.estimatedMinutes}m';
    final local = planned.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '${task.estimatedMinutes}m · $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Checkbox(
          value: task.isCompleted,
          onChanged: (value) {
            if (value != null) onToggle(value);
          },
          activeColor: FocusOraColors.primary,
          side: BorderSide(color: Colors.white.withAlpha(70)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        Expanded(
          child: InkWell(
            onTap: onEdit,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      decoration: task.isCompleted
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                      color: task.isCompleted
                          ? FocusOraColors.textSecondary
                          : FocusOraColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    task.category,
                    style: const TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Text(
          _timeLabel(),
          style: const TextStyle(
            color: FocusOraColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') onEdit();
            if (value == 'delete') onDelete();
          },
          itemBuilder: (_) => const <PopupMenuEntry<String>>[
            PopupMenuItem<String>(value: 'edit', child: Text('Edit')),
            PopupMenuItem<String>(value: 'delete', child: Text('Delete')),
          ],
          icon: const Icon(
            Icons.more_horiz_rounded,
            color: FocusOraColors.textSecondary,
            size: 18,
          ),
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }
}

class _EmptyTasksCard extends StatelessWidget {
  const _EmptyTasksCard({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(17)),
      ),
      child: Column(
        children: <Widget>[
          const Icon(Icons.checklist_rounded, color: FocusOraColors.secondary, size: 25),
          const SizedBox(height: 7),
          const Text(
            'No tasks planned yet',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
          const SizedBox(height: 3),
          const Text(
            'Add one small task to get started.',
            style: TextStyle(color: FocusOraColors.textSecondary, fontSize: 10),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: onAdd, child: const Text('Add your first task')),
        ],
      ),
    );
  }
}

class _TasksLoadingCard extends StatelessWidget {
  const _TasksLoadingCard();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(20),
      child: Center(
        child: SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: FocusOraColors.accent.withAlpha(18),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: FocusOraColors.accent.withAlpha(48)),
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: FocusOraColors.accent,
          fontSize: 11,
          height: 1.4,
        ),
      ),
    );
  }
}

class _DailyGoalDialog extends StatefulWidget {
  const _DailyGoalDialog({required this.initialMinutes});

  final int initialMinutes;

  @override
  State<_DailyGoalDialog> createState() => _DailyGoalDialogState();
}

class _DailyGoalDialogState extends State<_DailyGoalDialog> {
  late double _minutes;

  @override
  void initState() {
    super.initState();
    _minutes = widget.initialMinutes.toDouble();
  }

  String get _label {
    final minutes = _minutes.round();
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return remainder == 0 ? '$hours hours' : '$hours h $remainder m';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Daily focus goal'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            _label,
            style: const TextStyle(
              color: FocusOraColors.secondary,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          Slider(
            min: 60,
            max: 720,
            divisions: 22,
            value: _minutes,
            label: _label,
            onChanged: (value) => setState(() => _minutes = value),
          ),
          const Text(
            'Choose between 1 and 12 hours. This goal only tracks completed focus sessions.',
            style: TextStyle(
              color: FocusOraColors.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _minutes.round()),
          child: const Text('Save goal'),
        ),
      ],
    );
  }
}

class _TaskEditorDialog extends StatefulWidget {
  const _TaskEditorDialog({
    this.existingTask,
    this.startWithSchedule = false,
  });

  final FocusTask? existingTask;
  final bool startWithSchedule;

  @override
  State<_TaskEditorDialog> createState() => _TaskEditorDialogState();
}

class _TaskEditorDialogState extends State<_TaskEditorDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _minutesController;
  late String _category;
  late bool _scheduled;
  DateTime? _plannedAt;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final task = widget.existingTask;
    _titleController = TextEditingController(text: task?.title ?? '');
    _minutesController = TextEditingController(
      text: (task?.estimatedMinutes ?? 45).toString(),
    );
    _category = task?.category ?? 'Study';
    _scheduled = widget.startWithSchedule || task?.plannedAtUtc != null;
    _plannedAt = task?.plannedAtUtc?.toLocal();
    if (_scheduled && _plannedAt == null) {
      _plannedAt = DateTime.now().add(const Duration(minutes: 30));
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _minutesController.dispose();
    super.dispose();
  }

  Future<void> _chooseTime() async {
    final initial = TimeOfDay.fromDateTime(
      _plannedAt ?? DateTime.now().add(const Duration(minutes: 30)),
    );
    final selected = await showTimePicker(context: context, initialTime: initial);
    if (!mounted || selected == null) return;
    final now = DateTime.now();
    setState(() {
      _plannedAt = DateTime(
        now.year,
        now.month,
        now.day,
        selected.hour,
        selected.minute,
      );
      _scheduled = true;
    });
  }

  void _save() {
    final title = _titleController.text.trim();
    final minutes = int.tryParse(_minutesController.text.trim());
    if (title.isEmpty) {
      setState(() => _validationError = 'Enter a task name.');
      return;
    }
    if (minutes == null || minutes < 1 || minutes > 600) {
      setState(() => _validationError = 'Duration must be between 1 and 600 minutes.');
      return;
    }

    final now = DateTime.now().toUtc();
    final existing = widget.existingTask;
    Navigator.pop(
      context,
      FocusTask(
        id: existing?.id,
        title: title,
        category: _category,
        estimatedMinutes: minutes,
        dayKey: existing?.dayKey ?? FocusTask.dayKeyFor(DateTime.now()),
        isCompleted: existing?.isCompleted ?? false,
        plannedAtUtc:
            _scheduled ? (_plannedAt ?? DateTime.now().add(const Duration(minutes: 30))).toUtc() : null,
        createdAtUtc: existing?.createdAtUtc ?? now,
        updatedAtUtc: now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existingTask == null ? 'Add a task' : 'Edit task'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _titleController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 70,
              decoration: const InputDecoration(
                labelText: 'Task name',
                hintText: 'e.g. Math problem set',
                counterText: '',
              ),
              onChanged: (_) {
                if (_validationError != null) {
                  setState(() => _validationError = null);
                }
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _minutesController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Estimated duration (minutes)',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem(value: 'Study', child: Text('Study')),
                DropdownMenuItem(value: 'Homework', child: Text('Homework')),
                DropdownMenuItem(value: 'Reading', child: Text('Reading')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Schedule this task'),
              subtitle: const Text('Save a planned time; reminders are not enabled yet.'),
              value: _scheduled,
              onChanged: (value) {
                setState(() {
                  _scheduled = value;
                  _plannedAt ??= DateTime.now().add(const Duration(minutes: 30));
                });
              },
            ),
            if (_scheduled)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _chooseTime,
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text(
                    _plannedAt == null
                        ? 'Choose time'
                        : TimeOfDay.fromDateTime(_plannedAt!).format(context),
                  ),
                ),
              ),
            if (_validationError != null) ...<Widget>[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _validationError!,
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Save task'),
        ),
      ],
    );
  }
}
