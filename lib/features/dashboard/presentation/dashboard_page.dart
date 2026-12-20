import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_brand_lockup.dart';
import '../../../core/widgets/focusora_reference_ui.dart';
import '../../analytics/application/focus_analytics_provider.dart';
import '../../analytics/domain/focus_analytics.dart' show FocusAnalyticsSummary;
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
    final summary = analytics.maybeWhen(data: (value) => value, orElse: () => null);
    final todayTasks = tasksAsync.maybeWhen(
      data: (items) => items,
      orElse: () => <FocusTask>[],
    );
    final activeTasks = todayTasks.where((task) => !task.isCompleted).take(3).toList();
    final completedTaskCount = todayTasks.where((task) => task.isCompleted).length;
    final goalMinutes = dailyGoal.maybeWhen(
      data: (minutes) => minutes,
      orElse: () => defaultDailyFocusGoalMinutes,
    ).clamp(1, 1440).toInt();
    final completedMinutes = (summary?.todayFocusSeconds ?? 0) ~/ 60;
    final progress = (completedMinutes / goalMinutes).clamp(0.0, 1.0).toDouble();
    final percentage = (progress * 100).round();
    final hasActiveSession = session.sessionStartedAtUtc != null && !session.isComplete;
    final timerSeconds = hasActiveSession
        ? (session.mode.isCountdown ? session.remainingSeconds : session.elapsedSeconds)
        : durations.pomodoroMinutes * 60;
    final timerValue = _formatTimer(timerSeconds);
    final modeLabel = hasActiveSession ? session.mode.label : 'Focus Horizon';
    final buttonLabel = !hasActiveSession
        ? 'Start Focus'
        : session.isRunning
            ? 'Return to Focus'
            : 'Resume Focus';
    final sparklineValues = summary?.dailyBreakdown
            .map((day) => day.focusSeconds)
            .toList(growable: false) ??
        const <int>[];

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(
            child: Image.asset(
              'assets/images/bg_home.webp',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final height = MediaQuery.sizeOf(context).height;
                    final widthScale = constraints.maxWidth / 390;
                    final heightScale = height / 844;
                    final scale = (widthScale < heightScale ? widthScale : heightScale)
                        .clamp(.72, 1.0)
                        .toDouble();
                    return SingleChildScrollView(
                      key: const ValueKey<String>('focusora-home-dashboard'),
                      padding: EdgeInsets.fromLTRB(16 * scale, 10 * scale, 16 * scale, 108 * scale),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _buildHomeHeader(context, ref, scale),
                          SizedBox(height: 22 * scale),
                          _buildHomeGreeting(scale),
                          SizedBox(height: 3 * scale),
                          _HomeHero(
                            key: const ValueKey<String>('dashboard-home-hero'),
                            height: height * .36,
                            scale: scale,
                            timerValue: timerValue,
                            modeLabel: modeLabel,
                            buttonLabel: buttonLabel,
                            onPressed: () => _openFocus(context, ref),
                          ),
                          SizedBox(height: 8 * scale),
                          _buildQuickStart(context, ref, durations, scale),
                          SizedBox(height: 20 * scale),
                          _buildProgressCard(
                            scale: scale,
                            completedMinutes: completedMinutes,
                            goalMinutes: goalMinutes,
                            progress: progress,
                            percentage: percentage,
                            sparklineValues: sparklineValues,
                          ),
                          SizedBox(height: 14 * scale),
                          _buildProductivityCard(context, scale, summary),
                          SizedBox(height: 20 * scale),
                          _buildTasksSection(context, ref, tasksAsync, activeTasks, completedTaskCount, scale),
                          if (storageWarning != null) ...<Widget>[
                            SizedBox(height: 12 * scale),
                            FocusOraReferencePanel(

                              blurSigma: 18,
                              radius: 14 * scale,
                              fill: const Color(0x443A1528),
                              child: Text(
                                storageWarning,
                                style: const TextStyle(color: Color(0xFFFFA4B3), fontSize: 11),
                              ),
                            ),
                          ],
                          SizedBox(height: 22 * scale),
                          _HomeTagline(scale: scale),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const _FocusOraHomeNavigation(currentIndex: 0),
    );
  }

  Widget _buildHomeHeader(BuildContext context, WidgetRef ref, double scale) {
    return Row(
      children: <Widget>[
        Expanded(
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.noScaling,
            ),
            child: FocusOraBrandLockup(
              key: const ValueKey<String>('focusora-brand-lockup'),
              iconSize: 40 * scale,
              fontSize: 22 * scale,
              taglineFontSize: 12 * scale,
              spacing: 9 * scale,
              showDivider: false,
              tagline: 'Focus. Achieve. Grow.',
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        SizedBox(width: 6 * scale),
        _HomeHeaderAction(
          key: const ValueKey<String>('home-focus-mode-action'),
          label: 'Focus Mode',
          icon: Icons.filter_alt_rounded,
          onTap: () => context.go('/focus-setup'),
        ),
        IconButton(
          key: const ValueKey<String>('home-notification-settings'),
          tooltip: 'Notification settings',
          onPressed: () async {
            try {
              await ref.read(focusSessionNotificationServiceProvider).openNotificationSettings();
            } catch (error, stackTrace) {
              debugPrint('FocusOra could not open notification settings: $error');
              debugPrintStack(stackTrace: stackTrace);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Could not open notification settings.')),
              );
            }
          },
          icon: Icon(Icons.notifications_none_rounded, size: 24 * scale),
          color: Colors.white,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: BoxConstraints.tightFor(width: 36 * scale, height: 42 * scale),
        ),
      ],
    );
  }

  Widget _buildHomeGreeting(double scale) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '$_greeting 👋',
          style: TextStyle(
            color: Colors.white,
            fontFamily: 'Inter',
            fontSize: 30 * scale,
            height: 1.08,
            fontWeight: FontWeight.w700,
            letterSpacing: -.85,
          ),
        ),
        SizedBox(height: 7 * scale),
        Text(
          'Ready to focus?',
          style: TextStyle(
            color: const Color(0xFFA78BFA),
            fontFamily: 'Inter',
            fontSize: 18 * scale,
            height: 1.2,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickStart(
    BuildContext context,
    WidgetRef ref,
    FocusSessionDurations durations,
    double scale,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text('Quick Start', style: TextStyle(
                color: Colors.white, fontFamily: 'Inter', fontSize: 20 * scale,
                fontWeight: FontWeight.w600, letterSpacing: -.35,
              )),
            ),
            TextButton.icon(
              key: const ValueKey<String>('home-see-all-focus-modes'),
              onPressed: () => context.go('/focus-setup'),
              iconAlignment: IconAlignment.end,
              icon: Icon(Icons.arrow_forward_rounded, size: 16 * scale),
              label: Text('See all', style: TextStyle(fontSize: 13 * scale)),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFA78BFA),
                padding: EdgeInsets.zero,
                minimumSize: Size(44 * scale, 32 * scale),
              ),
            ),
          ],
        ),
        SizedBox(height: 9 * scale),
        Row(
          children: <Widget>[
            Expanded(child: _HomeQuickModeCard(
              key: const ValueKey<String>('quick-start-pomodoro'),
              icon: Icons.timer_outlined,
              title: 'Pomodoro',
              subtitle: '${durations.pomodoroMinutes} min',
              accent: const Color(0xFFF43F5E),
              iconFill: const Color(0x4DF43F5E),
              scale: scale,
              onTap: () => context.go('/pomodoro?mode=pomodoro'),
            )),
            SizedBox(width: 7 * scale),
            Expanded(child: _HomeQuickModeCard(
              key: const ValueKey<String>('quick-start-deep-focus'),
              icon: Icons.water_drop_rounded,
              title: 'Deep Focus',
              subtitle: '50 min',
              accent: const Color(0xFF60A5FA),
              iconFill: const Color(0x4D3B82F6),
              scale: scale,
              onTap: () => context.go('/focus?mode=deepFocus'),
            )),
            SizedBox(width: 7 * scale),
            Expanded(child: _HomeQuickModeCard(
              key: const ValueKey<String>('quick-start-custom'),
              icon: Icons.tune_rounded,
              title: 'Custom',
              subtitle: 'Set your own',
              accent: const Color(0xFF4ADE80),
              iconFill: const Color(0x4D22C55E),
              scale: scale,
              onTap: () => context.go('/focus?mode=custom'),
            )),
            SizedBox(width: 7 * scale),
            Expanded(child: _HomeQuickModeCard(
              key: const ValueKey<String>('quick-start-plan'),
              icon: Icons.calendar_month_rounded,
              title: 'Plan',
              subtitle: 'Schedule it',
              accent: const Color(0xFFA78BFA),
              iconFill: const Color(0x4D8B5CF6),
              scale: scale,
              onTap: () => _addTask(context, ref),
            )),
          ],
        ),
      ],
    );
  }

  Widget _buildProgressCard({
    required double scale,
    required int completedMinutes,
    required int goalMinutes,
    required double progress,
    required int percentage,
    required List<int> sparklineValues,
  }) {
    return FocusOraReferencePanel(
   blurSigma: 18,
      key: const ValueKey<String>('daily-focus-goal-progress'),
      radius: 23 * scale,
      padding: EdgeInsets.fromLTRB(15 * scale, 14 * scale, 15 * scale, 13 * scale),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0xF01B1238),
          Color(0xE80F0A22),
        ],
      ),
      borderColor: const Color(0x1FFFFFFF),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.bar_chart_rounded, color: const Color(0xFFC99BFF), size: 20 * scale),
              SizedBox(width: 8 * scale),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Your Progress', style: TextStyle(color: Colors.white, fontFamily: 'Inter', fontSize: 15 * scale, fontWeight: FontWeight.w600)),
                  SizedBox(height: 2 * scale),
                  Text('Small steps, big results!', style: TextStyle(color: Colors.white70, fontFamily: 'Inter', fontSize: 10 * scale)),
                ],
              )),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10 * scale, vertical: 6 * scale),
                decoration: BoxDecoration(
                  color: const Color(0x337C3AED),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0x558B5CF6)),
                ),
                child: Text('$percentage% of Goal', style: TextStyle(color: const Color(0xFFE9D5FF), fontFamily: 'Inter', fontSize: 10 * scale, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          SizedBox(height: 12 * scale),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(flex: 5, child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('${completedMinutes}m', style: TextStyle(color: Colors.white, fontFamily: 'Inter', fontSize: 28 * scale, height: 1, fontWeight: FontWeight.w700)),
                  SizedBox(height: 4 * scale),
                  Text('of ${_formatFocusTime(goalMinutes * 60)} daily goal', style: TextStyle(color: Colors.white70, fontFamily: 'Inter', fontSize: 10 * scale)),
                ],
              )),
              SizedBox(width: 10 * scale),
              Container(width: 1, height: 48 * scale, color: Colors.white.withAlpha(36)),
              SizedBox(width: 12 * scale),
              Expanded(flex: 6, child: FocusOraReferenceSparkline(values: sparklineValues, height: 48 * scale)),
            ],
          ),
          SizedBox(height: 12 * scale),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              key: const ValueKey<String>('home-progress-bar'),
              value: progress,
              minHeight: 4 * scale,
              backgroundColor: Colors.white.withAlpha(24),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF9945F0)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductivityCard(BuildContext context, double scale, FocusAnalyticsSummary? summary) {
    return FocusOraReferencePanel(
   blurSigma: 18,
      key: const ValueKey<String>('home-reference-progress'),
      radius: 20 * scale,
      padding: EdgeInsets.fromLTRB(13 * scale, 12 * scale, 13 * scale, 13 * scale),
      fill: const Color(0x12FFFFFF),
           borderColor: const Color(0x1FFFFFFF),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text('Your Productivity', style: TextStyle(color: Colors.white, fontFamily: 'Inter', fontSize: 14 * scale, fontWeight: FontWeight.w700))),
              TextButton(
                onPressed: () => context.go('/analytics'),
                style: TextButton.styleFrom(foregroundColor: const Color(0xFFC99BFF), padding: EdgeInsets.zero, minimumSize: Size(40 * scale, 28 * scale), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                child: Text('See All →', style: TextStyle(fontSize: 10 * scale, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          SizedBox(height: 7 * scale),
          Row(
            children: <Widget>[
              Expanded(child: FocusOraReferenceMetric(label: 'Day Streak', value: (summary?.currentStreakDays ?? 0).toString(), icon: Icons.local_fire_department_rounded, accent: const Color(0xFFFF8A50))),
              SizedBox(width: 7 * scale),
              Expanded(child: FocusOraReferenceMetric(label: 'XP', value: _compactNumber(summary?.totalXp ?? 0), icon: Icons.workspace_premium_rounded, accent: const Color(0xFFFFC85A))),
              SizedBox(width: 7 * scale),
              Expanded(child: FocusOraReferenceMetric(label: 'Focus Time', value: _formatFocusTime(summary?.todayFocusSeconds ?? 0), icon: Icons.timer_rounded, accent: const Color(0xFFC79AFF))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTasksSection(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<FocusTask>> tasksAsync,
    List<FocusTask> activeTasks,
    int completedTaskCount,
    double scale,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: Text("Today's Tasks", style: TextStyle(color: Colors.white, fontFamily: 'Inter', fontSize: 20 * scale, fontWeight: FontWeight.w600, letterSpacing: -.35))),
            TextButton.icon(
              key: const ValueKey<String>('home-add-task'),
              onPressed: () => _addTask(context, ref),
              icon: Icon(Icons.add_rounded, size: 16 * scale),
              label: Text('Add', style: TextStyle(fontSize: 13 * scale)),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFA78BFA), padding: EdgeInsets.zero, minimumSize: Size(42 * scale, 32 * scale)),
            ),
          ],
        ),
        SizedBox(height: 8 * scale),
        FocusOraReferencePanel(

          blurSigma: 18,
          key: const ValueKey<String>('home-tasks-preview'),
          radius: 22 * scale,
          padding: EdgeInsets.fromLTRB(14 * scale, 12 * scale, 14 * scale, 12 * scale),
          fill: const Color(0x12FFFFFF),
           borderColor: const Color(0x1FFFFFFF),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (tasksAsync.isLoading && activeTasks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFC99BFF)))),
                )
              else if (tasksAsync.hasError)
                Text('Your tasks could not be loaded. Open Tasks to try again.', style: TextStyle(color: Colors.white70, fontFamily: 'Inter', fontSize: 11 * scale))
              else if (activeTasks.isEmpty)
                Column(
                  children: <Widget>[
                    Icon(Icons.checklist_rounded, color: const Color(0xFFC99BFF), size: 25 * scale),
                    SizedBox(height: 7 * scale),
                    Text(completedTaskCount > 0 ? 'All planned tasks are complete.' : 'No tasks planned yet', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontFamily: 'Inter', fontSize: 13 * scale, fontWeight: FontWeight.w600)),
                    SizedBox(height: 3 * scale),
                    Text('Add one small task to get started.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontFamily: 'Inter', fontSize: 10 * scale)),
                    TextButton(onPressed: () => _addTask(context, ref), child: Text('Add your first task', style: TextStyle(fontSize: 12 * scale))),
                  ],
                )
              else
                for (var index = 0; index < activeTasks.length; index++) ...<Widget>[
                  if (index > 0) Divider(height: 1, indent: 37 * scale, color: Colors.white.withAlpha(17)),
                  Row(
                    children: <Widget>[
                      SizedBox(
                        width: 32 * scale,
                        height: 38 * scale,
                        child: Checkbox(
                          key: ValueKey<String>('home-task-checkbox-${activeTasks[index].id}'),
                          value: false,
                          onChanged: (value) {
                            if (value != null) _toggleTask(context, ref, activeTasks[index], value);
                          },
                          activeColor: const Color(0xFF4ADE80),
                          checkColor: const Color(0xFF08150F),
                          side: BorderSide(color: Colors.white.withAlpha(86), width: 1.3),
                          shape: const CircleBorder(),
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      SizedBox(width: 7 * scale),
                      Expanded(
                        child: InkWell(
                          key: ValueKey<String>('home-task-open-${activeTasks[index].id}'),
                          onTap: () => context.go('/tasks'),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 8 * scale),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(activeTasks[index].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontFamily: 'Inter', fontSize: 11 * scale, fontWeight: FontWeight.w600)),
                                SizedBox(height: 3 * scale),
                                Text(activeTasks[index].category, maxLines: 1, style: TextStyle(color: Colors.white70, fontFamily: 'Inter', fontSize: 9 * scale)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 8 * scale),
                      Text('${activeTasks[index].estimatedMinutes}m', style: TextStyle(color: Colors.white70, fontFamily: 'Inter', fontSize: 10 * scale, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ],
              if (completedTaskCount > 0) ...<Widget>[
                SizedBox(height: 5 * scale),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const ValueKey<String>('home-completed-task-summary'),
                    onPressed: () => context.go('/tasks'),
                    style: TextButton.styleFrom(foregroundColor: const Color(0xFFC99BFF), padding: EdgeInsets.zero, minimumSize: Size(40 * scale, 26 * scale), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    child: Text('Completed Tasks · $completedTaskCount', style: TextStyle(fontFamily: 'Inter', fontSize: 9 * scale, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

}

class _HomeHeaderAction extends StatelessWidget {
  const _HomeHeaderAction({super.key, required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FocusOraReferencePanel(
   blurSigma: 18,
      radius: 999,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      fill: const Color(0xA6120D29),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, color: const Color(0xFFA78BFA), size: 16),
              const SizedBox(width: 5),
              Text(
                label,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({
    super.key,
    required this.height,
    required this.scale,
    required this.timerValue,
    required this.modeLabel,
    required this.buttonLabel,
    required this.onPressed,
  });
  final double height;
  final double scale;
  final String timerValue;
  final String modeLabel;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned.fill(child: CustomPaint(painter: const _HomeHorizonArcPainter())),
            Positioned(
              top: height * .245,
              left: 0,
              right: 0,
              child: Center(
                child: FocusOraReferencePanel(
   blurSigma: 18,
                  radius: 999,
                  padding: EdgeInsets.symmetric(horizontal: 15 * scale, vertical: 7 * scale),
                  fill: const Color(0xB3090618),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 7 * scale,
                        height: 7 * scale,
                        decoration: const BoxDecoration(
                          color: Color(0xFF8B5CF6),
                          shape: BoxShape.circle,
                          boxShadow: <BoxShadow>[BoxShadow(color: Color(0xFF8B5CF6), blurRadius: 8)],
                        ),
                      ),
                      SizedBox(width: 8 * scale),
                      Text(modeLabel, maxLines: 1, style: TextStyle(color: Colors.white, fontFamily: 'Inter', fontSize: 12 * scale, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: height * .405,
              left: 8 * scale,
              right: 8 * scale,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: FocusOraDigitalTimer(
                    key: const ValueKey<String>('dashboard-home-timer'),
                    value: timerValue,
                    fontSize: 64 * scale,
                    label: 'Home focus timer',
                  ),
                ),
              ),
            ),
            Positioned(
              top: height * .755,
              left: 0,
              right: 0,
              child: Center(
                child: SizedBox(
                  width: constraints.maxWidth * .55,
                  height: 46 * scale,
                  child: FocusOraReferenceButton(
                    key: const ValueKey<String>('dashboard-primary-focus-action'),
                    label: buttonLabel,
                    onPressed: onPressed,
                    height: 46 * scale,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeHorizonArcPainter extends CustomPainter {
  const _HomeHorizonArcPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = Path()
      ..moveTo(-size.width * .14, size.height * .72)
      ..cubicTo(size.width * .18, size.height * .18, size.width * .82, size.height * .18, size.width * 1.14, size.height * .72);
    canvas.drawPath(path, Paint()
      ..color = const Color(0xFFA78BFA).withAlpha(190)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    canvas.drawPath(path, Paint()
      ..shader = const LinearGradient(colors: <Color>[Color(0xFF620FEA), Color(0xFFE9D5FF), Color(0xFF7C3AED)]).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _HomeHorizonArcPainter oldDelegate) => false;
}

class _HomeQuickModeCard extends StatelessWidget {
  const _HomeQuickModeCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.iconFill,
    required this.scale,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final Color iconFill;
  final double scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FocusOraReferencePanel(
   blurSigma: 18,
      radius: 18 * scale,
      padding: EdgeInsets.zero,
      fill: const Color(0x12FFFFFF),
       borderColor: const Color(0x1FFFFFFF),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18 * scale),
        child: SizedBox(
          height: 116 * scale,
          child: Padding(
            padding: EdgeInsets.fromLTRB(3 * scale, 9 * scale, 3 * scale, 7 * scale),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  width: 40 * scale,
                  height: 40 * scale,
                  decoration: BoxDecoration(color: iconFill, borderRadius: BorderRadius.circular(13 * scale)),
                  alignment: Alignment.center,
                  child: Icon(icon, color: accent, size: 21 * scale),
                ),
                SizedBox(height: 7 * scale),
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      textScaler: TextScaler.noScaling,
                      maxLines: 1,
                      style: TextStyle(
                        color: Colors.white,
                        fontFamily: 'Inter',
                        fontSize: 11 * scale,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 3 * scale),
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      subtitle,
                      textScaler: TextScaler.noScaling,
                      maxLines: 1,
                      style: TextStyle(
                        color: Colors.white70,
                        fontFamily: 'Inter',
                        fontSize: 9 * scale,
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

class _HomeTagline extends StatelessWidget {
  const _HomeTagline({required this.scale});
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Container(height: 1, color: Colors.white.withAlpha(35)),
        ),
        Flexible(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 8 * scale),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: const Color(0xFFC99BFF),
                    size: 13 * scale,
                  ),
                  SizedBox(width: 5 * scale),
                  Text(
                    'Stay focused. Build habits. Achieve more.',
                    textScaler: TextScaler.noScaling,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      color: Colors.white70,
                      fontFamily: 'Inter',
                      fontSize: 8 * scale,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Container(height: 1, color: Colors.white.withAlpha(35)),
        ),
      ],
    );
  }
}


/// Home uses the floating four-destination pill from the approved Home design.
/// Other routes retain the shared five-destination navigation bar.
class _FocusOraHomeNavigation extends StatelessWidget {
  const _FocusOraHomeNavigation({required this.currentIndex});

  final int currentIndex;

  static const _destinations = <({String label, IconData icon, String route})>[
    (label: 'Home', icon: Icons.home_rounded, route: '/home'),
    (label: 'Focus', icon: Icons.timer_rounded, route: '/focus-setup'),
    (label: 'Analytics', icon: Icons.bar_chart_rounded, route: '/analytics'),
    (label: 'Settings', icon: Icons.settings_rounded, route: '/settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 7),
        child: FocusOraReferencePanel(
   blurSigma: 18,
          key: const ValueKey<String>('focusora-bottom-navigation'),
          radius: 28,
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
          fill: const Color(0xED100B24),
          borderColor: const Color(0x35C5A2FF),
          child: Row(
            children: List<Widget>.generate(_destinations.length, (index) {
              final destination = _destinations[index];
              final selected = index == currentIndex;
              return Expanded(
                child: _HomeNavigationItem(
                  label: destination.label,
                  icon: destination.icon,
                  selected: selected,
                  onTap: () => context.go(destination.route),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _HomeNavigationItem extends StatelessWidget {
  const _HomeNavigationItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = const Color(0xFFC7A2FF);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                size: 21,
                color: selected ? accent : Colors.white.withAlpha(165),
                shadows: selected
                    ? const <Shadow>[
                        Shadow(color: Color(0xAA9D5BFF), blurRadius: 12),
                      ]
                    : null,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: selected ? accent : Colors.white.withAlpha(180),
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: selected ? 20 : 0,
                height: 3,
                decoration: BoxDecoration(
                  color: selected ? accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(3),
                  boxShadow: selected
                      ? const <BoxShadow>[
                          BoxShadow(color: Color(0x887C3AED), blurRadius: 8),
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
