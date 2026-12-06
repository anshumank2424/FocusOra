import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../../../core/widgets/focusora_brand_lockup.dart';
import '../../../core/widgets/focusora_horizon_visual.dart';
import '../../analytics/application/focus_analytics_provider.dart';
import '../../focus/application/focus_session_controller.dart';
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
    final goalProgress = (completedMinutes / goalMinutes).clamp(0.0, 1.0).toDouble();
    final percentage = (completedMinutes * 100 / goalMinutes).round();
    final hasUnfinishedSession = session.sessionStartedAtUtc != null && !session.isComplete;

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: CustomScrollView(
              key: const ValueKey<String>('focusora-home-dashboard'),
              slivers: <Widget>[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 13, 20, 30),
                  sliver: SliverList(
                  delegate: SliverChildListDelegate(
                    <Widget>[
                        _buildHeader(),
                        const SizedBox(height: 27),
                        Text(
                          _greeting,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                color: FocusOraColors.secondary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Ready to focus?',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontSize: 27,
                                height: 1.12,
                                letterSpacing: -0.9,
                              ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'One task at a time. One focused session at a time.',
                          style: TextStyle(color: FocusOraColors.textSecondary, fontSize: 13),
                        ),
                        if (storageWarning != null) ...<Widget>[
                          const SizedBox(height: 15),
                          _WarningCard(message: storageWarning),
                        ],
                        const SizedBox(height: 19),
                        const Padding(
                          padding: EdgeInsets.only(bottom: 10),
                          child: Text(
                            'YOUR FOCUS HORIZON',
                            style: TextStyle(
                              color: FocusOraColors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(18, 18, 18, 17),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: <Color>[
                                Color(0xFF24183D),
                                Color(0xFF171426),
                                Color(0xFF12111E),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(25),
                            border: Border.all(color: FocusOraColors.secondary.withAlpha(48)),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: FocusOraColors.primary.withAlpha(24),
                                blurRadius: 26,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: FocusOraColors.primary.withAlpha(45),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.wb_twilight_rounded,
                                        color: FocusOraColors.secondary, size: 19),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      hasUnfinishedSession
                                          ? 'ACTIVE SESSION'
                                          : 'NEXT SESSION',
                                      style: const TextStyle(
                                        color: FocusOraColors.textSecondary,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.15,
                                      ),
                                    ),
                                  ),
                                  if (hasUnfinishedSession)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: FocusOraColors.success.withAlpha(22),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(session.isRunning ? 'IN PROGRESS' : 'PAUSED',
                                        style: TextStyle(
                                          color: FocusOraColors.success,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.45,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                hasUnfinishedSession
                                    ? session.isRunning
                                        ? 'Your focus session is running.'
                                        : 'Ready to pick up where you left off?'
                                    : 'Give your attention one clear direction.',
                                style: const TextStyle(
                                  color: FocusOraColors.textPrimary,
                                  fontSize: 20,
                                  height: 1.22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.45,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                hasUnfinishedSession
                                    ? 'Your timer and progress are saved on this device.'
                                    : 'Choose a focus mode and start with a manageable block.',
                                style: const TextStyle(
                                  color: FocusOraColors.textSecondary,
                                  fontSize: 12,
                                  height: 1.45,
                                ),
                              ),
                              if (hasUnfinishedSession) ...<Widget>[
                                const SizedBox(height: 13),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withAlpha(10),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: FocusOraColors.secondary.withAlpha(40),
                                    ),
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Icon(
                                        session.isRunning
                                            ? Icons.play_circle_fill_rounded
                                            : Icons.pause_circle_filled_rounded,
                                        color: session.isRunning
                                            ? FocusOraColors.success
                                            : FocusOraColors.secondary,
                                        size: 19,
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              session.mode.label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: FocusOraColors.textPrimary,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              session.isRunning
                                                  ? 'Session in progress'
                                                  : 'Paused · ready to resume',
                                              style: const TextStyle(
                                                color: FocusOraColors.textSecondary,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        _formatTimer(
                                          session.mode.isCountdown
                                              ? session.remainingSeconds
                                              : session.elapsedSeconds,
                                        ),
                                        key: const ValueKey<String>(
                                          'dashboard-live-session-time',
                                        ),
                                        style: const TextStyle(
                                          color: FocusOraColors.textPrimary,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: <FontFeature>[
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              FocusOraHorizonVisual(
                                progress: hasUnfinishedSession
                                    ? session.durationSeconds <= 0
                                        ? 0
                                        : (session.elapsedSeconds / session.durationSeconds)
                                            .clamp(0.0, 1.0).toDouble()
                                    : goalProgress,
                                height: 92,
                              ),
                              const SizedBox(height: 13),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  key: const ValueKey<String>('dashboard-primary-focus-action'),
                                  onPressed: () => context.push(
                                    hasUnfinishedSession || session.isComplete ? '/focus' : '/focus?mode=deepFocus',
                                  ),
                                  icon: Icon(
                                    hasUnfinishedSession ? Icons.play_arrow_rounded : Icons.bolt_rounded,
                                    size: 20,
                                  ),
                                  label: Text(
                                    hasUnfinishedSession
                                        ? session.isRunning
                                            ? 'Return to focus session'
                                            : 'Resume paused session'
                                        : session.isComplete
                                            ? 'Choose a new focus mode'
                                            : 'Start a focus session',
                                  ),
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size.fromHeight(54),
                                    backgroundColor: FocusOraColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        _TodayFocusCard(
                          focusDuration: _formatDuration(todaySeconds),
                          completedMinutes: completedMinutes,
                          goalMinutes: goalMinutes,
                          progress: goalProgress,
                          percentage: percentage,
                          onEditGoal: () => _editDailyGoal(context, ref, goalMinutes),
                        ),
                        _DashboardKeepAlive(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                        const _SectionHeading(
                          title: 'Quick Start',
                          subtitle: 'Pick the rhythm that suits your work',
                        ),
                        const SizedBox(height: 12),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final cardWidth = (constraints.maxWidth - 12) / 2;
                            return Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: <Widget>[
                                _QuickModeCard(
                                  width: cardWidth,
                                  icon: Icons.timer_outlined,
                                  title: 'Pomodoro',
                                  subtitle: '25 min focus',
                                  iconBackground: const Color(0xFF512333),
                                  iconColor: const Color(0xFFFF8297),
                                  onTap: () => context.push('/pomodoro?mode=pomodoro'),
                                ),
                                _QuickModeCard(
                                  width: cardWidth,
                                  icon: Icons.waves_rounded,
                                  title: 'Deep Focus',
                                  subtitle: '50 min focus',
                                  iconBackground: const Color(0xFF202044),
                                  iconColor: const Color(0xFFB49AFF),
                                  onTap: () => context.push('/focus?mode=deepFocus'),
                                ),
                                _QuickModeCard(
                                  width: cardWidth,
                                  icon: Icons.tune_rounded,
                                  title: 'Custom',
                                  subtitle: 'Set your own',
                                  iconBackground: const Color(0xFF173B35),
                                  iconColor: const Color(0xFF55D8AA),
                                  onTap: () => context.push('/focus?mode=custom'),
                                ),
                                _QuickModeCard(
                                  width: cardWidth,
                                  icon: Icons.event_available_rounded,
                                  title: 'Plan',
                                  subtitle: 'Schedule a task',
                                  iconBackground: const Color(0xFF30234F),
                                  iconColor: const Color(0xFFC4A5FF),
                                  onTap: () => _openTaskEditor(context, ref, planned: true),
                                ),
                              ],
                            );
                          },
                        ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 26),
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
                            message: 'Your tasks could not be loaded. Reopen this screen and try again.',
                          ),
                          data: (items) {
                            final completed = items.where((task) => task.isCompleted).length;
                            if (items.isEmpty) {
                              return _EmptyTasksCard(
                                onAdd: () => _openTaskEditor(context, ref),
                              );
                            }
                            return _TasksCard(
                              tasks: items,
                              completedCount: completed,
                              onToggle: (task, value) => _toggleTask(context, ref, task, value),
                              onEdit: (task) => _openTaskEditor(context, ref, task: task),
                              onDelete: (task) => _deleteTask(context, ref, task),
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                        const Center(
                          child: Text(
                            'STAY FOCUSED. BUILD HABITS. ACHIEVE MORE.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: FocusOraColors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.05,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const FocusOraBottomNavigation(currentIndex: 0),
    );
  }

  Widget _buildHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 380;
        return Row(
          children: <Widget>[
            Flexible(
              child: FocusOraBrandLockup(
                key: const ValueKey<String>('focusora-brand-lockup'),
                iconSize: compact ? 32 : 37,
                fontSize: compact ? 20 : 22,
                spacing: compact ? 7 : 8,
              ),
            ),
            const Spacer(),
            if (compact)
              Semantics(
                label: 'Focus mode',
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: FocusOraColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withAlpha(20)),
                  ),
                  child: const Icon(
                    Icons.bolt_rounded,
                    color: FocusOraColors.secondary,
                    size: 18,
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: FocusOraColors.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withAlpha(20)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.bolt_rounded, color: FocusOraColors.secondary, size: 15),
                    SizedBox(width: 5),
                    Text(
                      'FOCUS MODE',
                      style: TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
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
      padding: const EdgeInsets.fromLTRB(19, 18, 19, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF19152A),
            FocusOraColors.surface,
            Color(0xFF11111D),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: FocusOraColors.secondary.withAlpha(32)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: FocusOraColors.primary.withAlpha(22),
            blurRadius: 26,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.wb_twilight_rounded,
                color: FocusOraColors.secondary,
                size: 17,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'TODAY’S FOCUS GOAL',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.15,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: FocusOraColors.primary.withAlpha(34),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: FocusOraColors.primary.withAlpha(65)),
                ),
                child: Text(
                  '$percentage% OF GOAL',
                  style: const TextStyle(
                    color: FocusOraColors.secondary,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      focusDuration,
                      key: const ValueKey<String>('today-focus-duration'),
                      style: const TextStyle(
                        fontSize: 31,
                        height: 1.05,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.1,
                        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'of ${_formatGoal(goalMinutes)} daily goal',
                      style: const TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: TextButton(
                  onPressed: onEditGoal,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    minimumSize: const Size(0, 38),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  child: const Text(
                    'Edit goal',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white.withAlpha(18),
              valueColor: const AlwaysStoppedAnimation<Color>(
                FocusOraColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 4),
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
              Flexible(
                child: Text(
                  '$completedMinutes / $goalMinutes min',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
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
        borderRadius: BorderRadius.circular(17),
        child: InkWell(
          key: ValueKey<String>('quick-start-${title.toLowerCase().replaceAll(' ', '-')}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(17),
          child: Container(
            constraints: const BoxConstraints(minHeight: 96),
            padding: const EdgeInsets.fromLTRB(13, 13, 12, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: Colors.white.withAlpha(18)),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: iconColor, size: 19),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: FocusOraColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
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

class _ResumeSessionCard extends StatelessWidget {
  const _ResumeSessionCard({required this.time, required this.label, required this.onTap});

  final String time;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.play_arrow_rounded),
      label: Text('$label · $time'),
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
