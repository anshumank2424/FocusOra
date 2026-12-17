import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_brand_lockup.dart';
import '../../../core/widgets/focusora_reference_ui.dart';
import '../../analytics/application/focus_analytics_provider.dart';
import '../../focus/application/focus_session_controller.dart';
import '../../focus/application/focus_session_notification_service.dart';
import '../../focus/domain/focus_session_repository.dart';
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
    final session = ref.watch(focusSessionProvider);
    final storageWarning = ref.watch(storageWarningProvider);
    final summary = analytics.maybeWhen(
      data: (value) => value,
      orElse: () => null,
    );
    final goalMinutes = dailyGoal.maybeWhen(
      data: (minutes) => minutes,
      orElse: () => defaultDailyFocusGoalMinutes,
    ).clamp(1, 1440).toInt();
    final completedMinutes = (summary?.todayFocusSeconds ?? 0) ~/ 60;
    final progress = (completedMinutes / goalMinutes).clamp(0.0, 1.0).toDouble();
    final percentage = (progress * 100).round();
    final remainingMinutes =
        (goalMinutes - completedMinutes).clamp(0, goalMinutes).toInt();
    final hasActiveSession =
        session.sessionStartedAtUtc != null && !session.isComplete;
    final timerSeconds = hasActiveSession
        ? session.mode.isCountdown
            ? session.remainingSeconds
            : session.elapsedSeconds
        : FocusMode.pomodoro.defaultDurationSeconds;
    final timerValue = _formatTimer(timerSeconds);
    final timerStatus = !hasActiveSession
        ? 'Pomodoro · 25 min'
        : session.isRunning
            ? 'Focus in progress'
            : 'Session paused';
    final progressCaption = remainingMinutes == 0
        ? 'Daily goal completed'
        : 'Focus for $remainingMinutes more min';

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const FocusOraReferenceBackdrop(
            asset: 'assets/images/art_home.webp',
            bottomShade: true,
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
                          child: Row(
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
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: FocusOraColors.textSecondary,
                                size: 18,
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
                            : 'Start Focus',
                        onPressed: () => _openFocus(context, ref),
                        height: 50,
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
                              value: (summary?.currentStreakDays ?? 0).toString(),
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
                      const SizedBox(height: 17),
                      FocusOraReferencePanel(
                        key: const ValueKey<String>('home-reference-progress'),
                        radius: 19,
                        padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
                        fill: const Color(0xD4100B23),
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
                                    minimumSize: const Size(40, 30),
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
                                  child: Text(
                                    progressCaption,
                                    style: const TextStyle(
                                      color: FocusOraColors.textSecondary,
                                      fontFamily: 'Inter',
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$percentage%',
                                  style: const TextStyle(
                                    color: Color(0xFFD8B5FF),
                                    fontFamily: 'Inter',
                                    fontSize: 11,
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
                                minHeight: 7,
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
      bottomNavigationBar: _HomeBottomNavigation(
        onHome: () => context.go('/home'),
        onTasks: () => context.go('/tasks'),
        onAnalytics: () => context.go('/analytics'),
        onSettings: () => context.go('/settings'),
      ),
    );
  }
}

class _HomeBottomNavigation extends StatelessWidget {
  const _HomeBottomNavigation({
    required this.onHome,
    required this.onTasks,
    required this.onAnalytics,
    required this.onSettings,
  });

  final VoidCallback onHome;
  final VoidCallback onTasks;
  final VoidCallback onAnalytics;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 4, 13, 8),
        child: FocusOraReferencePanel(
          key: const ValueKey<String>('focusora-bottom-navigation'),
          radius: 26,
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          fill: const Color(0xE8100B22),
          child: SizedBox(
            height: 58,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _HomeNavigationItem(
                    icon: Icons.home_rounded,
                    label: 'Home',
                    selected: true,
                    onTap: onHome,
                  ),
                ),
                Expanded(
                  child: _HomeNavigationItem(
                    icon: Icons.check_circle_outline_rounded,
                    label: 'Tasks',
                    onTap: onTasks,
                  ),
                ),
                Expanded(
                  child: _HomeNavigationItem(
                    icon: Icons.bar_chart_rounded,
                    label: 'Analytics',
                    onTap: onAnalytics,
                  ),
                ),
                Expanded(
                  child: _HomeNavigationItem(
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

class _HomeNavigationItem extends StatelessWidget {
  const _HomeNavigationItem({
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
    final color = selected
        ? const Color(0xFFD9B8FF)
        : FocusOraColors.textSecondary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, color: color, size: 19),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontFamily: 'Inter',
                fontSize: 9,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
