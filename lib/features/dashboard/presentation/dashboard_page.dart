import 'dart:ui' show BlurStyle, FontFeature, ImageFilter, MaskFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../analytics/application/focus_analytics_provider.dart';
import '../../focus/application/focus_session_controller.dart';
import '../../focus/application/focus_session_notification_service.dart';
import '../../focus/domain/focus_session_repository.dart';
import '../../tasks/domain/focus_task.dart';
import '../../tasks/domain/focus_task_repository.dart';
import '../application/daily_focus_goal_provider.dart';

/// Home-screen palette supplied for the FocusOra redesign.
/// Kept local to this screen so this change does not alter other app themes.
class AppColors {
  static const bgTop = Color(0xFF030119);
  static const bgBottom = Color(0xFF0D091F);
  static const cardFill = Color(0xFF120D29);
  static const focusBg = Color(0xFF0E1124);
  static const primary = Color(0xFF620FEA);
  static const primaryHi = Color(0xFF7C3AED);
  static const lavender = Color(0xFFA78BFA);
  static const lavenderHi = Color(0xFFE9D5FF);
  static const textMain = Color(0xFFFFFFFF);
  static const textMuted = Color(0xB3FFFFFF);
  static const glassFill = Color(0x12FFFFFF);
  static const glassLine = Color(0x1FFFFFFF);
  static const pomodoro = Color(0xFFF43F5E);
  static const deepFocus = Color(0xFF3B82F6);
  static const custom = Color(0xFF22C55E);
  static const plan = Color(0xFF8B5CF6);
}

void Function(FlutterErrorDetails)? _installedFlexDiagnosticHandler;

void _installFlexDiagnosticLogger() {
  final previous = FlutterError.onError;
  if (previous == _installedFlexDiagnosticHandler) return;

  void handler(FlutterErrorDetails details) {
    if (details.exceptionAsString().contains('RenderFlex overflowed')) {
      debugPrint('FOCUSORA_FLEX_DIAGNOSTIC_START');
      debugPrint(details.toString());
      debugPrint('FOCUSORA_FLEX_DIAGNOSTIC_END');
    }
    previous?.call(details);
  }
  _installedFlexDiagnosticHandler = handler;
  FlutterError.onError = handler;
}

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
    assert(() {
      _installFlexDiagnosticLogger();
      return true;
    }());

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

    final screenHeight = MediaQuery.sizeOf(context).height;
    final heroHeight = screenHeight * 0.36;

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
                          12,
                          horizontalPadding,
                          28,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _buildHeader(context: context, ref: ref),
                            const SizedBox(height: 24),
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
                            const SizedBox(height: 10),
                            _buildQuickStart(context, ref),
                            const SizedBox(height: 24),
                            _ProgressCard(
                              focusDuration: _formatDuration(todaySeconds),
                              goalLabel: _formatGoal(goalMinutes),
                              percentage: percentage,
                              progress: goalProgress,
                            ),
                            const SizedBox(height: 26),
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
          onHome: () => context.go('/'),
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

    final brand = Row(
      key: const ValueKey<String>('focusora-brand-lockup'),
      children: <Widget>[
        Image.asset(
          'assets/branding/focusora-mark.webp',
          key: const ValueKey<String>('focusora-brand-mark'),
          width: 40,
          height: 40,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (context, error, stackTrace) => const Icon(
            Icons.blur_circular_rounded,
            size: 38,
            color: AppColors.primaryHi,
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: const <Widget>[
              Text(
                'FocusOra',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textMain,
                  fontSize: 22,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.65,
                ),
              ),
              SizedBox(height: 5),
              Text(
                'Focus. Achieve. Grow.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  height: 1,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ],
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
              Text(
                'Focus Mode',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textMain,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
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
          Positioned.fill(
            child: CustomPaint(
              painter: const _HorizonArcPainter(),
            ),
          ),
          Positioned(
            top: height * 0.245,
            left: 0,
            right: 0,
            child: Center(
              child: _GlassSurface(
                radius: 999,
                fill: const Color(0xB3090618),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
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
            top: height * 0.405,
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
            top: height * 0.755,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: screenWidth * 0.55,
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

class _HorizonArcPainter extends CustomPainter {
  const _HorizonArcPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final arc = Path()
      ..moveTo(-size.width * 0.14, size.height * 0.72)
      ..cubicTo(
        size.width * 0.18,
        size.height * 0.18,
        size.width * 0.82,
        size.height * 0.18,
        size.width * 1.14,
        size.height * 0.72,
      );

    canvas.drawPath(
      arc,
      Paint()
        ..color = AppColors.primaryHi.withAlpha(190)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawPath(
      arc,
      Paint()
        ..shader = const LinearGradient(
          colors: <Color>[
            AppColors.primary,
            AppColors.lavenderHi,
            AppColors.primaryHi,
          ],
        ).createShader(Offset.zero & size)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _HorizonArcPainter oldDelegate) => false;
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
    final cardHeight = 118 + ((textScale - 1).clamp(0.0, 3.0) * 32);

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
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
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
  });

  final String focusDuration;
  final String goalLabel;
  final int percentage;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final detailsHeight = 74 + ((textScale - 1).clamp(0.0, 3.0) * 28);

    return _GlassSurface(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0x287C3AED),
          Color(0x17120D29),
          Color(0x1A3B1C66),
        ],
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.bar_chart_rounded,
                color: AppColors.primaryHi,
                size: 30,
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Your Progress',
                      style: TextStyle(
                        color: AppColors.textMain,
                        fontSize: 16,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Small steps, big results!',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        height: 1.1,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x337C3AED),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$percentage% of Goal',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMain,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          SizedBox(
            height: detailsHeight,
            child: Row(
              children: <Widget>[
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        focusDuration,
                        key: const ValueKey<String>('today-focus-duration'),
                        maxLines: 1,
                        style: const TextStyle(
                          color: AppColors.textMain,
                          fontSize: 28,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        'of $goalLabel daily goal',
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 13,
                          height: 1.1,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 65,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: AppColors.glassLine,
                ),
                Expanded(
                  flex: 6,
                  child: CustomPaint(
                    painter: _ProgressSparklinePainter(progress: progress),
                    child: const SizedBox.expand(),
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
  const _ProgressSparklinePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final line = Path()
      ..moveTo(0, size.height * 0.78)
      ..cubicTo(
        size.width * 0.18,
        size.height * 0.76,
        size.width * 0.27,
        size.height * 0.25,
        size.width * 0.51,
        size.height * 0.40,
      )
      ..cubicTo(
        size.width * 0.72,
        size.height * 0.56,
        size.width * 0.83,
        size.height * 0.17,
        size.width,
        size.height * 0.20,
      );
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            AppColors.primaryHi.withAlpha(42),
            AppColors.primary.withAlpha(4),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.lavender.withAlpha(105)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    final safeProgress = progress.clamp(0.0, 1.0).toDouble();
    if (safeProgress > 0) {
      final metrics = line.computeMetrics().toList(growable: false);
      if (metrics.isNotEmpty) {
        canvas.drawPath(
          metrics.first.extractPath(0, metrics.first.length * safeProgress),
          Paint()
            ..color = AppColors.lavenderHi
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressSparklinePainter oldDelegate) =>
      oldDelegate.progress != progress;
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
            height: 66,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _NavigationItem(
                    icon: Icons.home_rounded,
                    label: 'Home',
                    selected: true,
                    onTap: onHome,
                  ),
                ),
                Expanded(
                  child: _NavigationItem(
                    icon: Icons.track_changes_rounded,
                    label: 'Focus',
                    onTap: onFocus,
                  ),
                ),
                Expanded(
                  child: _NavigationItem(
                    icon: Icons.bar_chart_rounded,
                    label: 'Analytics',
                    onTap: onAnalytics,
                  ),
                ),
                Expanded(
                  child: _NavigationItem(
                    icon: Icons.settings_rounded,
                    label: 'Settings',
                    onTap: onSettings,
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
          activeColor: AppColors.primary,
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
                      color: task.isCompleted
                          ? AppColors.textMuted
                          : AppColors.textMain,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      decoration: task.isCompleted
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    task.category,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            _timeLabel(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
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
            color: AppColors.textMuted,
            size: 19,
          ),
          padding: EdgeInsets.zero,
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
    final selected = await showTimePicker(
      context: context,
      initialTime: initial,
    );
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
      setState(
        () => _validationError =
            'Duration must be between 1 and 600 minutes.',
      );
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
        plannedAtUtc: _scheduled
            ? (_plannedAt ?? DateTime.now().add(const Duration(minutes: 30)))
                .toUtc()
            : null,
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
              subtitle: const Text(
                'Save a planned time; reminders are not enabled yet.',
              ),
              value: _scheduled,
              onChanged: (value) {
                setState(() {
                  _scheduled = value;
                  _plannedAt ??= DateTime.now().add(
                    const Duration(minutes: 30),
                  );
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
