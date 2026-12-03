import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../../focus/application/focus_session_controller.dart';
import '../../focus/domain/focus_session_repository.dart';
import '../application/focus_analytics_provider.dart';
import '../domain/focus_analytics.dart';

class FocusAnalyticsPage extends ConsumerWidget {
  const FocusAnalyticsPage({super.key});

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) return '$hours h $minutes m';
    return '$minutes min';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analytics = ref.watch(focusAnalyticsProvider);
    final storageWarning = ref.watch(storageWarningProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Progress & analytics',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: analytics.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const _AnalyticsMessage(
                icon: Icons.error_outline_rounded,
                title: 'Progress could not be loaded',
                message: 'Reopen this screen and try again.',
              ),
              data: (summary) => ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
                children: <Widget>[
                  const Text(
                    'A clear view of your effort.',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Only completed focus sessions are included.',
                    style: TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  if (storageWarning != null) ...<Widget>[
                    const SizedBox(height: 14),
                    _NoticeCard(message: storageWarning),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _MetricCard(
                          label: 'Today',
                          value: _formatDuration(summary.todayFocusSeconds),
                          detail:
                              '${summary.todayXp} XP · ${summary.todaySessions} sessions',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _MetricCard(
                          label: 'This week',
                          value: _formatDuration(summary.weekFocusSeconds),
                          detail: '${summary.weekSessions} completed sessions',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SectionCard(
                    title: 'Your momentum',
                    subtitle: 'XP and streaks come from completed focus time',
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: _MetricCard(
                            label: 'Lifetime XP',
                            value: '${summary.totalXp} XP',
                            detail: '1 XP per completed minute',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _MetricCard(
                            label: 'Current streak',
                            value: '${summary.currentStreakDays} days',
                            detail:
                                'Best: ${summary.bestStreakDays} days · 25 min/day',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SectionCard(
                    title: 'Achievements',
                    subtitle: 'Milestones earned from your completed focus history',
                    child: _AchievementList(achievements: summary.achievements),
                  ),
                  const SizedBox(height: 14),
                  _SectionCard(
                    title: 'Weekly activity',
                    subtitle: 'Monday to Sunday · your local calendar',
                    child: _WeeklyActivity(
                      days: summary.dailyBreakdown,
                      formatDuration: _formatDuration,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SectionCard(
                    title: 'Focus by mode',
                    subtitle: 'Based on completed time',
                    child: _ModeBreakdown(
                      modes: summary.modeBreakdown,
                      formatDuration: _formatDuration,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Paused, reset, and currently running sessions are not counted.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: const FocusOraBottomNavigation(currentIndex: 2),
    );
  }
}

class _AchievementList extends StatelessWidget {
  const _AchievementList({required this.achievements});

  final List<FocusAchievement> achievements;

  IconData _iconFor(String id) => switch (id) {
        'first_focus' => Icons.flag_outlined,
        'one_hour' => Icons.hourglass_bottom_rounded,
        'five_sessions' => Icons.checklist_rounded,
        'three_day_rhythm' => Icons.local_fire_department_outlined,
        'ten_hours' => Icons.workspace_premium_outlined,
        _ => Icons.stars_outlined,
      };

  @override
  Widget build(BuildContext context) {
    return Column(
      children: achievements.map((achievement) {
        final unlocked = achievement.isUnlocked;
        final accent = unlocked
            ? FocusOraColors.secondary
            : FocusOraColors.textSecondary;

        return Padding(
          padding: const EdgeInsets.only(bottom: 15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withAlpha(24),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(_iconFor(achievement.id), color: accent, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            achievement.title,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Icon(
                          unlocked
                              ? Icons.check_circle_rounded
                              : Icons.lock_outline_rounded,
                          color: accent,
                          size: 15,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      achievement.description,
                      style: const TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: achievement.progress,
                        minHeight: 5,
                        backgroundColor: FocusOraColors.surfaceHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      achievement.isUnlocked
                          ? 'Unlocked'
                          : achievement.progressLabel,
                      style: TextStyle(
                        color: accent,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(growable: false),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.detail,
  });

  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              color: FocusOraColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 9),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            detail,
            style: const TextStyle(
              color: FocusOraColors.textSecondary,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withAlpha(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              color: FocusOraColors.textSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 17),
          child,
        ],
      ),
    );
  }
}

class _WeeklyActivity extends StatelessWidget {
  const _WeeklyActivity({
    required this.days,
    required this.formatDuration,
  });

  final List<FocusAnalyticsDay> days;
  final String Function(int) formatDuration;

  @override
  Widget build(BuildContext context) {
    final maximum = days.fold<int>(
      1,
      (current, day) =>
          day.focusSeconds > current ? day.focusSeconds : current,
    );

    return Column(
      children: days.map((day) {
        final isToday = DateUtils.isSameDay(day.date, DateTime.now());
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 34,
                child: Text(
                  day.shortLabel,
                  style: TextStyle(
                    color: isToday
                        ? FocusOraColors.secondary
                        : FocusOraColors.textSecondary,
                    fontSize: 11,
                    fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: day.focusSeconds / maximum,
                    minHeight: 8,
                    backgroundColor: FocusOraColors.surfaceHighest,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      FocusOraColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 56,
                child: Text(
                  day.focusSeconds == 0
                      ? '—'
                      : formatDuration(day.focusSeconds),
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 10,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(growable: false),
    );
  }
}

class _ModeBreakdown extends StatelessWidget {
  const _ModeBreakdown({
    required this.modes,
    required this.formatDuration,
  });

  final List<FocusModeAnalytics> modes;
  final String Function(int) formatDuration;

  @override
  Widget build(BuildContext context) {
    final nonEmptyModes = modes.where((item) => item.focusSeconds > 0).toList();
    if (nonEmptyModes.isEmpty) {
      return const Text(
        'Complete a session to see which focus modes you use most.',
        style: TextStyle(
          color: FocusOraColors.textSecondary,
          fontSize: 12,
          height: 1.4,
        ),
      );
    }

    final maximum = nonEmptyModes.fold<int>(
      1,
      (current, item) =>
          item.focusSeconds > current ? item.focusSeconds : current,
    );

    return Column(
      children: nonEmptyModes.map((item) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.mode.label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    formatDuration(item.focusSeconds),
                    style: const TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: item.focusSeconds / maximum,
                  minHeight: 7,
                  backgroundColor: FocusOraColors.surfaceHighest,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    FocusOraColors.secondary,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${item.completedSessions} completed',
                style: const TextStyle(
                  color: FocusOraColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        );
      }).toList(growable: false),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: FocusOraColors.accent.withAlpha(18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FocusOraColors.accent.withAlpha(55)),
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

class _AnalyticsMessage extends StatelessWidget {
  const _AnalyticsMessage({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 42, color: FocusOraColors.textSecondary),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: FocusOraColors.textSecondary,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
