import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../../focus/domain/focus_session_models.dart';
import '../../focus/domain/focus_session_repository.dart';
import '../application/focus_analytics_provider.dart';
import '../domain/focus_analytics.dart';

enum _AnalyticsPeriod { week, month }

class FocusAnalyticsPage extends ConsumerStatefulWidget {
  const FocusAnalyticsPage({super.key});

  @override
  ConsumerState<FocusAnalyticsPage> createState() => _FocusAnalyticsPageState();
}

class _FocusAnalyticsPageState extends ConsumerState<FocusAnalyticsPage> {
  _AnalyticsPeriod _period = _AnalyticsPeriod.week;

  String _formatDuration(int seconds) {
    final safe = math.max(0, seconds);
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    return '${minutes}m';
  }

  @override
  Widget build(BuildContext context) {
    final analytics = ref.watch(focusAnalyticsProvider);
    final warning = ref.watch(storageWarningProvider);

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      appBar: AppBar(
        title: const Text('Analytics', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: _PeriodSelector(
              period: _period,
              onChanged: (value) => setState(() => _period = value),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: analytics.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const _AnalyticsMessage(
                icon: Icons.error_outline_rounded,
                title: 'Analytics could not be loaded',
                message: 'Your saved session history is unchanged. Reopen this screen and try again.',
              ),
              data: (summary) {
                final monthly = _period == _AnalyticsPeriod.month;
                final focusSeconds = monthly ? summary.monthFocusSeconds : summary.weekFocusSeconds;
                final previousSeconds = monthly
                    ? summary.previousMonthPeriodFocusSeconds
                    : summary.previousWeekFocusSeconds;
                final days = monthly ? summary.monthlyBreakdown : summary.dailyBreakdown;
                final categories = monthly ? summary.monthlyCategories : summary.weeklyCategories;
                final sessions = monthly ? summary.monthSessions : summary.weekSessions;
                final delta = FocusAnalyticsCalculator.percentChange(focusSeconds, previousSeconds);
                final comparison = previousSeconds == 0
                    ? (focusSeconds == 0 ? 'No change from previous period' : 'New focus time this period')
                    : '${delta >= 0 ? '+' : ''}$delta% from previous period';

                return ListView(
                  key: const ValueKey<String>('focusora-analytics-scroll'),
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
                  children: <Widget>[
                    if (warning != null) ...<Widget>[
                      _NoticeCard(message: warning),
                      const SizedBox(height: 13),
                    ],
                    const Text(
                      'Your progress, at a glance.',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Insights from your completed focus sessions.',
                      style: TextStyle(color: FocusOraColors.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 17),
                    _FocusTimeCard(
                      periodLabel: monthly ? 'This Month' : 'This Week',
                      focusDuration: _formatDuration(focusSeconds),
                      comparison: comparison,
                      sessions: sessions,
                      days: days,
                      monthly: monthly,
                    ),
                    const SizedBox(height: 13),
                    _SectionCard(
                      title: 'Focus Trend',
                      subtitle: monthly ? 'Daily focus time · this month so far' : 'Daily focus time · Monday to Sunday',
                      child: _FocusTrendChart(days: days, monthly: monthly, formatDuration: _formatDuration),
                    ),
                    const SizedBox(height: 13),
                    _SectionCard(
                      title: 'Focus by Category',
                      subtitle: monthly ? 'Completed focus time · this month' : 'Completed focus time · this week',
                      child: _CategoryBreakdown(categories: categories, formatDuration: _formatDuration),
                    ),
                    const SizedBox(height: 13),
                    _SectionCard(
                      title: 'Your momentum',
                      subtitle: 'Lifetime progress from completed focus time',
                      child: Row(
                        children: <Widget>[
                          Expanded(child: _MetricTile(label: 'Lifetime XP', value: '${summary.totalXp} XP', detail: '1 XP per completed minute')),
                          const SizedBox(width: 10),
                          Expanded(child: _MetricTile(label: 'Current streak', value: '${summary.currentStreakDays} days', detail: 'Best: ${summary.bestStreakDays} days')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 13),
                    _SectionCard(
                      title: 'Achievements',
                      subtitle: 'Milestones earned from your saved history',
                      child: _AchievementList(achievements: summary.achievements),
                    ),
                    const SizedBox(height: 13),
                    _SectionCard(
                      title: 'Focus by Mode',
                      subtitle: 'Completed focus time by timer type',
                      child: _ModeBreakdown(modes: summary.modeBreakdown, formatDuration: _formatDuration),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Breaks, paused sessions and unfinished sessions are not included in focus totals.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: FocusOraColors.textSecondary, fontSize: 11, height: 1.4),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      bottomNavigationBar: const FocusOraBottomNavigation(currentIndex: 2),
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({required this.period, required this.onChanged});
  final _AnalyticsPeriod period;
  final ValueChanged<_AnalyticsPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_AnalyticsPeriod>(
      key: const ValueKey<String>('analytics-period-selector'),
      initialValue: period,
      onSelected: onChanged,
      color: FocusOraColors.surfaceRaised,
      itemBuilder: (_) => const <PopupMenuEntry<_AnalyticsPeriod>>[
        PopupMenuItem(value: _AnalyticsPeriod.week, child: Text('This Week')),
        PopupMenuItem(value: _AnalyticsPeriod.month, child: Text('This Month')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: FocusOraColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withAlpha(22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              period == _AnalyticsPeriod.week ? 'This Week' : 'This Month',
              style: const TextStyle(color: FocusOraColors.textPrimary, fontSize: 11, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 5),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: FocusOraColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _FocusTimeCard extends StatelessWidget {
  const _FocusTimeCard({
    required this.periodLabel,
    required this.focusDuration,
    required this.comparison,
    required this.sessions,
    required this.days,
    required this.monthly,
  });
  final String periodLabel;
  final String focusDuration;
  final String comparison;
  final int sessions;
  final List<FocusAnalyticsDay> days;
  final bool monthly;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('analytics-focus-time-card'),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white.withAlpha(18)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: FocusOraColors.primary.withAlpha(16), blurRadius: 20, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Focus Time · $periodLabel', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
            focusDuration,
            key: const ValueKey<String>('analytics-focus-time-total'),
            style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.8, fontFeatures: <FontFeature>[FontFeature.tabularFigures()]),
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              const Icon(Icons.trending_up_rounded, size: 13, color: FocusOraColors.success),
              const SizedBox(width: 4),
              Expanded(child: Text(comparison, style: const TextStyle(color: FocusOraColors.success, fontSize: 11, fontWeight: FontWeight.w600))),
              Text('$sessions sessions', style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(height: 78, width: double.infinity, child: CustomPaint(painter: _FocusBarPainter(days: days))),
          const SizedBox(height: 5),
          _ChartDayLabels(days: days, monthly: monthly),
        ],
      ),
    );
  }
}

class _ChartDayLabels extends StatelessWidget {
  const _ChartDayLabels({required this.days, required this.monthly});
  final List<FocusAnalyticsDay> days;
  final bool monthly;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return const SizedBox.shrink();
    if (!monthly) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: days.map((day) => Text(day.shortLabel.substring(0, 1), style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11))).toList(growable: false),
      );
    }
    final labels = <Widget>[];
    for (var i = 0; i < days.length; i++) {
      final day = days[i].date.day;
      final visible = day == 1 || day % 5 == 0 || day == days.length;
      labels.add(Expanded(
        child: Text(
          visible ? day.toString() : '',
          textAlign: TextAlign.center,
          style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11),
        ),
      ));
    }
    return Row(children: labels);
  }
}

class _FocusBarPainter extends CustomPainter {
  const _FocusBarPainter({required this.days});
  final List<FocusAnalyticsDay> days;

  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty || size.isEmpty) return;
    var maxSeconds = 1.0;
    for (final day in days) {
      if (day.focusSeconds > maxSeconds) maxSeconds = day.focusSeconds.toDouble();
    }
    final gap = days.length > 14 ? 2.0 : 7.0;
    final barWidth = ((size.width - gap * (days.length - 1)) / days.length).clamp(2.0, 40.0).toDouble();
    for (var i = 0; i < days.length; i++) {
      final x = i * (barWidth + gap);
      final fraction = days[i].focusSeconds / maxSeconds;
      final height = (fraction * (size.height - 4)).clamp(3.0, size.height).toDouble();
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - height, barWidth, height), const Radius.circular(4)),
        Paint()..color = days[i].focusSeconds == 0 ? FocusOraColors.surfaceHighest : FocusOraColors.primary,
      );
    }
    canvas.drawLine(Offset(0, size.height - 1), Offset(size.width, size.height - 1), Paint()..color = Colors.white.withAlpha(20));
  }

  @override
  bool shouldRepaint(covariant _FocusBarPainter oldDelegate) => oldDelegate.days != days;
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.subtitle, required this.child});
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
    decoration: BoxDecoration(
      color: FocusOraColors.surface,
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: Colors.white.withAlpha(17)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text(subtitle, style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
        const SizedBox(height: 14),
        child,
      ],
    ),
  );
}

class _FocusTrendChart extends StatelessWidget {
  const _FocusTrendChart({required this.days, required this.monthly, required this.formatDuration});
  final List<FocusAnalyticsDay> days;
  final bool monthly;
  final String Function(int) formatDuration;

  @override
  Widget build(BuildContext context) {
    final total = days.fold<int>(0, (sum, day) => sum + day.focusSeconds);
    if (total == 0) return const _EmptyChartMessage(message: 'Complete a focus session to see your trend.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(formatDuration(total), style: const TextStyle(color: FocusOraColors.secondary, fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        SizedBox(height: 142, width: double.infinity, child: CustomPaint(painter: _FocusLinePainter(days: days))),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(monthly ? 'Day 1' : 'Mon', style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
            Text(monthly ? 'Day ${days.length}' : 'Sun', style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
          ],
        ),
      ],
    );
  }
}

class _FocusLinePainter extends CustomPainter {
  const _FocusLinePainter({required this.days});
  final List<FocusAnalyticsDay> days;

  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty || size.isEmpty) return;
    const padding = 8.0;
    var maxValue = 1.0;
    for (final day in days) {
      if (day.focusSeconds > maxValue) maxValue = day.focusSeconds.toDouble();
    }
    final points = <Offset>[];
    for (var i = 0; i < days.length; i++) {
      final x = days.length == 1 ? size.width / 2 : padding + (size.width - padding * 2) * i / (days.length - 1);
      final y = size.height - padding - (days[i].focusSeconds / maxValue) * (size.height - padding * 2);
      points.add(Offset(x, y));
    }
    for (var row = 0; row < 3; row++) {
      final y = padding + (size.height - padding * 2) * row / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), Paint()..color = Colors.white.withAlpha(15)..strokeWidth = 1);
    }
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    final fill = Path.from(line)..lineTo(points.last.dx, size.height)..lineTo(points.first.dx, size.height)..close();
    canvas.drawPath(
      fill,
      Paint()..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[FocusOraColors.primary.withAlpha(60), FocusOraColors.primary.withAlpha(0)],
      ).createShader(Offset.zero & size),
    );
    canvas.drawPath(line, Paint()..color = FocusOraColors.secondary..style = PaintingStyle.stroke..strokeWidth = 2.2..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
    for (final point in points) {
      canvas.drawCircle(point, 3.2, Paint()..color = FocusOraColors.secondary);
      canvas.drawCircle(point, 1.4, Paint()..color = FocusOraColors.textPrimary);
    }
  }

  @override
  bool shouldRepaint(covariant _FocusLinePainter oldDelegate) => oldDelegate.days != days;
}

class _CategoryBreakdown extends StatelessWidget {
  const _CategoryBreakdown({required this.categories, required this.formatDuration});
  final List<FocusAnalyticsCategory> categories;
  final String Function(int) formatDuration;
  static const _colors = <Color>[
    FocusOraColors.primary,
    FocusOraColors.secondary,
    Color(0xFF5A55C9),
    Color(0xFFB36AF2),
    Color(0xFF6D6492),
  ];

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) {
      return const _EmptyChartMessage(message: 'Assign a category to a task to see your focus breakdown.');
    }
    return Row(
      children: <Widget>[
        SizedBox(
          width: 124,
          height: 124,
          child: CustomPaint(
            painter: _CategoryDonutPainter(categories: categories, colors: _colors),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(categories.length.toString(), style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
                  const Text('categories', style: TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 17),
        Expanded(
          child: Column(
            children: List<Widget>.generate(categories.length, (index) {
              final item = categories[index];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: <Widget>[
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: _colors[index % _colors.length], shape: BoxShape.circle)),
                    const SizedBox(width: 7),
                    Expanded(child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11))),
                    Text('${(item.share * 100).round()}%', style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11, fontWeight: FontWeight.w700)),
                  ],
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _CategoryDonutPainter extends CustomPainter {
  const _CategoryDonutPainter({required this.categories, required this.colors});
  final List<FocusAnalyticsCategory> categories;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final stroke = (math.min(size.width, size.height) * 0.15).toDouble();
    final rect = Rect.fromCenter(center: Offset(size.width / 2, size.height / 2), width: size.width - stroke, height: size.height - stroke);
    canvas.drawArc(rect, 0, math.pi * 2, false, Paint()..color = FocusOraColors.surfaceHighest..style = PaintingStyle.stroke..strokeWidth = stroke);
    var start = -math.pi / 2;
    for (var i = 0; i < categories.length; i++) {
      final sweep = math.pi * 2 * categories[i].share;
      canvas.drawArc(rect, start, sweep, false, Paint()..color = colors[i % colors.length]..style = PaintingStyle.stroke..strokeWidth = stroke);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _CategoryDonutPainter oldDelegate) => oldDelegate.categories != categories;
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value, required this.detail});
  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(color: FocusOraColors.surfaceRaised, borderRadius: BorderRadius.circular(14)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
        const SizedBox(height: 6),
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(detail, style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11, height: 1.3)),
      ],
    ),
  );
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
  Widget build(BuildContext context) => Column(
    children: achievements.map((item) {
      final accent = item.isUnlocked ? FocusOraColors.secondary : FocusOraColors.textSecondary;
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: accent.withAlpha(24), borderRadius: BorderRadius.circular(12)),
              child: Icon(_iconFor(item.id), color: accent, size: 20),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(child: Text(item.title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
                      Icon(item.isUnlocked ? Icons.check_circle_rounded : Icons.lock_outline_rounded, color: accent, size: 15),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(item.description, style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(value: item.progress, minHeight: 5, backgroundColor: FocusOraColors.surfaceHighest, valueColor: AlwaysStoppedAnimation<Color>(accent)),
                  ),
                  const SizedBox(height: 3),
                  Text(item.progressLabel, style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      );
    }).toList(growable: false),
  );
}

class _ModeBreakdown extends StatelessWidget {
  const _ModeBreakdown({required this.modes, required this.formatDuration});
  final List<FocusModeAnalytics> modes;
  final String Function(int) formatDuration;

  @override
  Widget build(BuildContext context) {
    final nonEmpty = modes.where((mode) => mode.focusSeconds > 0).toList();
    if (nonEmpty.isEmpty) return const _EmptyChartMessage(message: 'Complete a session to see your focus modes.');
    var maximum = 1;
    for (final mode in nonEmpty) {
      if (mode.focusSeconds > maximum) maximum = mode.focusSeconds;
    }
    return Column(
      children: nonEmpty.map((mode) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: Text(mode.mode.label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
                Text(formatDuration(mode.focusSeconds), style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: LinearProgressIndicator(value: mode.focusSeconds / maximum, minHeight: 6, backgroundColor: FocusOraColors.surfaceHighest, valueColor: const AlwaysStoppedAnimation<Color>(FocusOraColors.secondary)),
            ),
            const SizedBox(height: 4),
            Text('${mode.completedSessions} completed', style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
          ],
        ),
      )).toList(growable: false),
    );
  }
}

class _EmptyChartMessage extends StatelessWidget {
  const _EmptyChartMessage({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 17),
    child: Center(
      child: Text(message, textAlign: TextAlign.center, style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11, height: 1.4)),
    ),
  );
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: FocusOraColors.accent.withAlpha(18),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: FocusOraColors.accent.withAlpha(45)),
    ),
    child: Text(message, style: const TextStyle(color: FocusOraColors.accent, fontSize: 11, height: 1.4)),
  );
}

class _AnalyticsMessage extends StatelessWidget {
  const _AnalyticsMessage({required this.icon, required this.title, required this.message});
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, color: FocusOraColors.secondary, size: 34),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11, height: 1.4)),
        ],
      ),
    ),
  );
}
