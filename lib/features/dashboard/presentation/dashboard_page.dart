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

    // Keep the existing daily-goal provider as the source of truth.
    final goalMinutes = dailyGoal.maybeWhen(
      data: (minutes) => minutes,
      orElse: () => defaultDailyFocusGoalMinutes,
    );
    final todaySeconds = analytics.maybeWhen(
      data: (summary) => summary.todayFocusSeconds,
      orElse: () => 0,
    );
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
    final heroButtonLabel = hasUnfinishedSession
        ? session.isRunning
            ? 'Return to session'
            : 'Resume session'
        : 'Start Focus';

    final screenWidth = MediaQuery.sizeOf(context).width;
    final trendSeconds = analytics.maybeWhen(
      data: (summary) => summary.dailyBreakdown
          .map((day) => day.focusSeconds)
          .toList(growable: false),
      orElse: () => const <int>[],
    );
    // Match the approved 390 x 844 composition without letting the hero
    // dominate short phones or become oversized on tablets.
    final heroHeight = (screenWidth * 0.48)
        .clamp(168.0, 198.0)
        .toDouble();

    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: Theme.of(context).textTheme.apply(
              fontFamily: 'Inter',
              bodyColor: AppColors.textMain,
              displayColor: AppColors.textMain,
            ),
        primaryTextTheme: Theme.of(context).primaryTextTheme.apply(
              fontFamily: 'Inter',
              bodyColor: AppColors.textMain,
              displayColor: AppColors.textMain,
            ),
        scaffoldBackgroundColor: AppColors.bgBottom,
        colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: AppColors.primary,
              secondary: AppColors.lavender,
              surface: AppColors.cardFill,
            ),
      ),
      child: Scaffold(
        extendBody: true,
        backgroundColor: AppColors.bgBottom,
        body: Stack(
          children: <Widget>[
            // The provided artwork is the full-screen scene. No sky, sun or
            // mountain geometry is drawn by this screen.
            Positioned.fill(
              child: Image.asset(
                'assets/images/bg_home.webp',
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.high,
                errorBuilder: (context, error, stackTrace) =>
                    const ColoredBox(color: AppColors.bgBottom),
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final horizontalPadding =
                          constraints.maxWidth < 360 ? 14.0 : 18.0;

                      return SingleChildScrollView(
                        key: const ValueKey<String>('focusora-home-dashboard'),
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          8,
                          horizontalPadding,
                          30,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _buildHeader(context: context, ref: ref),
                            const SizedBox(height: 14),
                            _buildGreeting(),
                            SizedBox(
                              height: heroHeight,
                              child: _FocusHero(
                                height: heroHeight,
                                timerValue: _formatTimer(timerSeconds),
                                modeLabel: hasUnfinishedSession
                                    ? session.mode.label
                                    : 'Focus Horizon',
                                isActive: hasUnfinishedSession,
                                isRunning: session.isRunning,
                                buttonLabel: heroButtonLabel,
                                onPressed: () =>
                                    _handlePrimaryFocusAction(context, ref),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildQuickStart(context, ref),
                            const SizedBox(height: 18),
                            _ProgressCard(
                              focusDuration: _formatDuration(todaySeconds),
                              goalLabel: _formatGoal(goalMinutes),
                              percentage: percentage,
                              progress: goalProgress,
                              trendSeconds: trendSeconds,
                            ),
                            const SizedBox(height: 22),
                            Row(
                              children: <Widget>[
                                const Expanded(
                                  child: Text(
                                    'Today’s Tasks',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.35,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  key: const ValueKey<String>('add-focus-task'),
                                  onPressed: () => _openTaskEditor(context, ref),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text('Add'),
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
                            if (storageWarning != null) ...<Widget>[
                              _WarningCard(message: storageWarning),
                              const SizedBox(height: 10),
                            ],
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
                            const _TaglineRow(),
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
        bottomNavigationBar: _FloatingBottomNavigation(
          onHome: () => context.go('/home'),
          onFocus: () => context.go('/focus'),
          onAnalytics: () => context.go('/analytics'),
          onSettings: () => context.go('/settings'),
        ),
      ),
    );
  }

  Widget _buildGreeting() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '$_greeting 👋',
          style: const TextStyle(
            color: AppColors.textMain,
            fontSize: 30,
            height: 1.08,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.85,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Ready to focus?',
          style: TextStyle(
            color: AppColors.lavender,
            fontSize: 18,
            height: 1.2,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildHeader({
    required BuildContext context,
    required WidgetRef ref,
  }) {
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.25;

    const brand = FocusOraBrandLockup(
      key: ValueKey<String>('focusora-brand-lockup'),
      iconSize: 40,
      fontSize: 22,
      taglineFontSize: 12,
      spacing: 9,
      showDivider: false,
      fontWeight: FontWeight.w700,
      wordmarkColor: AppColors.textMain,
      taglineColor: AppColors.textMuted,
      dividerColor: AppColors.glassLine,
    );

    final focusModeControl = _GlassSurface(
      radius: 999,
      fill: const Color(0xA6120D29),
      child: InkWell(
        key: const ValueKey<String>('home-focus-mode-action'),
        onTap: () => context.push('/focus'),
        borderRadius: BorderRadius.circular(999),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.filter_alt_rounded,
                color: AppColors.primaryHi,
                size: 17,
              ),
              SizedBox(width: 7),
              Flexible(
                child: Text(
                  'Focus Mode',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                  style: TextStyle(
                    color: AppColors.textMain,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final notificationControl = IconButton(
      key: const ValueKey<String>('home-notification-settings'),
      tooltip: 'Notification settings',
      onPressed: () => _openNotificationSettings(context, ref),
      icon: const Icon(Icons.notifications_none_rounded),
      color: AppColors.textMain,
      iconSize: 25,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 34, height: 42),
    );
    final controls = largeText
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              focusModeControl,
              const SizedBox(height: 5),
              notificationControl,
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              focusModeControl,
              const SizedBox(width: 5),
              notificationControl,
            ],
          );

    if (largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          brand,
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerRight, child: controls),
        ],
      );
    }

    return Row(
      children: <Widget>[
        Expanded(child: brand),
        const SizedBox(width: 8),
        controls,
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
        router.push('/focus');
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
            content: Text(
              'Could not start your focus session. Please try again.',
            ),
          ),
        );
      }
    }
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
                Expanded(child: _NavigationItem(icon: Icons.track_changes_rounded, label: 'Focus', onTap: onFocus)),
                Expanded(child: _NavigationItem(icon: Icons.bar_chart_rounded, label: 'Analytics', onTap: onAnalytics)),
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
