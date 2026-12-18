import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../../focus/application/focus_session_notification_service.dart';
import '../../focus/domain/focus_session_models.dart';
import '../../focus/domain/focus_session_repository.dart';
import '../application/focus_analytics_provider.dart';
import '../domain/focus_analytics.dart';

enum _AnalyticsPeriod {
  day(1, 'Day', 'today'),
  week(7, 'Week', 'last 7 days'),
  month(30, 'Month', 'last 30 days'),
  year(365, 'Year', 'last year');

  const _AnalyticsPeriod(this.days, this.label, this.description);

  final int days;
  final String label;
  final String description;
}

class FocusAnalyticsPage extends ConsumerStatefulWidget {
  const FocusAnalyticsPage({super.key});

  @override
  ConsumerState<FocusAnalyticsPage> createState() => _FocusAnalyticsPageState();
}

class _FocusAnalyticsPageState extends ConsumerState<FocusAnalyticsPage> {
  _AnalyticsPeriod _period = _AnalyticsPeriod.sevenDays;
  bool _showAllAchievements = false;

  String _formatDuration(int seconds) {
    final safe = math.max(0, seconds);
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    }
    return '${minutes}m';
  }

  Future<void> _openNotificationSettings() async {
    try {
      await ref
          .read(focusSessionNotificationServiceProvider)
          .openNotificationSettings();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not open notification settings: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open notification settings.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final analytics = ref.watch(focusAnalyticsProvider);
    final warning = ref.watch(storageWarningProvider);

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: analytics.when(
              loading: () => const Center(
                child: CircularProgressIndicator(
                  color: FocusOraColors.primary,
                ),
              ),
              error: (_, _) => const _AnalyticsMessage(
                icon: Icons.error_outline_rounded,
                title: 'Analytics could not be loaded',
                message:
                    'Your saved session history is unchanged. Reopen this screen and try again.',
              ),
              data: (summary) {
                final selected = summary.periodSummaries[_period.days];
                if (selected == null) {
                  return const _AnalyticsMessage(
                    icon: Icons.insights_rounded,
                    title: 'Analytics are unavailable',
                    message:
                        'There is not enough saved history to build this view yet.',
                  );
                }

                final previous = selected.previousFocusSeconds;
                final averageSessionSeconds = selected.completedSessions == 0
                    ? 0
                    : selected.focusSeconds ~/ selected.completedSessions;
                final delta = FocusAnalyticsCalculator.percentChange(
                  selected.focusSeconds,
                  previous,
                );
                final comparison = previous == 0
                    ? selected.focusSeconds == 0
                        ? 'No focus time in this period yet'
                        : 'New focus time in this period'
                    : delta == 0
                        ? 'No change vs previous period'
                        : '${delta > 0 ? '+' : ''}$delta% vs previous period';
                final comparisonColor = previous == 0 || delta >= 0
                    ? FocusOraColors.success
                    : FocusOraColors.accent;

                return ListView(
                  key: const ValueKey<String>('focusora-analytics-scroll'),
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
                  children: <Widget>[
                    _AnalyticsHeader(onNotificationsTap: _openNotificationSettings),
                    const SizedBox(height: 17),
                    const Text(
                      'Your progress, at a glance.',
                      style: TextStyle(
                        color: FocusOraColors.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.45,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Insights from your completed focus sessions.',
                      style: TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _PeriodSelector(
                      selected: _period,
                      onChanged: (value) => setState(() => _period = value),
                    ),
                    if (warning != null) ...<Widget>[
                      const SizedBox(height: 13),
                      _NoticeCard(message: warning),
                    ],
                    const SizedBox(height: 15),
                    _FocusTimeHero(
                      duration: _formatDuration(selected.focusSeconds),
                      periodLabel: 'Total Focus Time',
                      comparison: comparison,
                      comparisonColor: comparisonColor,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _KeyStatCard(
                            key: const ValueKey<String>(
                              'analytics-stat-completed',
                            ),
                            icon: Icons.check_circle_rounded,
                            iconColor: FocusOraColors.success,
                            title: 'Completed',
                            value: selected.completedSessions.toString(),
                            detail: 'sessions',
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: _KeyStatCard(
                            key: const ValueKey<String>('analytics-stat-streak'),
                            icon: Icons.local_fire_department_rounded,
                            iconColor: const Color(0xFFFF8A50),
                            title: 'Day Streak',
                            value: summary.currentStreakDays.toString(),
                            detail: 'days',
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: _KeyStatCard(
                            key: const ValueKey<String>(
                              'analytics-stat-average-session',
                            ),
                            icon: Icons.timer_rounded,
                            iconColor: const Color(0xFFC79AFF),
                            title: 'Avg. Session',
                            value: _formatDuration(averageSessionSeconds),
                            detail: 'per session',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),
                    _AnalyticsSection(
                      title: 'Focus Trend',
                      trailing: _PeriodLabel(label: _period.label),
                      child: _FocusTrendChart(
                        buckets: selected.trendBuckets,
                        formatDuration: _formatDuration,
                      ),
                    ),
                    const SizedBox(height: 13),
                    _AnalyticsSection(
                      title: 'Focus by Category',
                      child: _CategoryBreakdown(
                        categories: selected.categories,
                        formatDuration: _formatDuration,
                      ),
                    ),
                    const SizedBox(height: 13),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _MomentumCard(
                            icon: Icons.bolt_rounded,
                            iconColor: const Color(0xFFFFC64B),
                            label: 'Lifetime XP',
                            value: summary.totalXp.toString(),
                            detail: '1 XP per completed minute',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _MomentumCard(
                            icon: Icons.local_fire_department_rounded,
                            iconColor: const Color(0xFFFF704C),
                            label: 'Current Streak',
                            value: '${summary.currentStreakDays} days',
                            detail: 'Best: ${summary.bestStreakDays} days',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),
                    _AnalyticsSection(
                      title: 'Achievements',
                      trailing: TextButton(
                        key: const ValueKey<String>('analytics-achievements-toggle'),
                        onPressed: () => setState(
                          () => _showAllAchievements = !_showAllAchievements,
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: FocusOraColors.secondary,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                        ),
                        child: Text(_showAllAchievements ? 'Show less' : 'See all'),
                      ),
                      child: _AchievementList(
                        achievements: _showAllAchievements
                            ? summary.achievements
                            : summary.achievements.take(1).toList(),
                      ),
                    ),
                    // Keep the existing mode breakdown available below the
                    // reference layout rather than removing an existing insight.
                    const SizedBox(height: 13),
                    _AnalyticsSection(
                      title: 'Focus by Mode',
                      child: _ModeBreakdown(
                        modes: summary.modeBreakdown,
                        formatDuration: _formatDuration,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Breaks, paused sessions and unfinished sessions are not included in focus totals.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontSize: 10,
                        height: 1.45,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      bottomNavigationBar: const FocusOraBottomNavigation(currentIndex: 1),
    );
  }
}

class _AnalyticsHeader extends StatelessWidget {
  const _AnalyticsHeader({required this.onNotificationsTap});

  final VoidCallback onNotificationsTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Image.asset(
          'assets/branding/focusora-mark.webp',
          width: 42,
          height: 42,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'FocusOra',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: FocusOraColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.55,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Focus. Achieve. Grow.',
                style: TextStyle(
                  color: FocusOraColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          key: const ValueKey<String>('analytics-notification-settings'),
          tooltip: 'Notification settings',
          onPressed: onNotificationsTap,
          icon: const Icon(Icons.notifications_none_rounded),
          color: FocusOraColors.textPrimary,
          iconSize: 25,
        ),
      ],
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({
    required this.selected,
    required this.onChanged,
  });

  final _AnalyticsPeriod selected;
  final ValueChanged<_AnalyticsPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('analytics-period-selector'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withAlpha(17)),
      ),
      child: Row(
        children: _AnalyticsPeriod.values.map((period) {
          final isSelected = selected == period;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Material(
                color: isSelected
                    ? FocusOraColors.primary
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  key: ValueKey<String>('analytics-period-${period.days}'),
                  onTap: () => onChanged(period),
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Center(
                      child: Text(
                        period.label,
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : FocusOraColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(growable: false),
      ),
    );
  }
}

class _FocusTimeHero extends StatelessWidget {
  const _FocusTimeHero({
    required this.duration,
    required this.periodLabel,
    required this.comparison,
    required this.comparisonColor,
  });

  final String duration;
  final String periodLabel;
  final String comparison;
  final Color comparisonColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('analytics-focus-time-card'),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF28124B),
            Color(0xFF1A1032),
            Color(0xFF12101F),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: FocusOraColors.primary.withAlpha(75)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: FocusOraColors.primary.withAlpha(23),
            blurRadius: 24,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final ringSize = constraints.maxWidth < 330 ? 82.0 : 100.0;
          return Row(
            children: <Widget>[
              Container(
                width: ringSize,
                height: ringSize,
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                    colors: <Color>[
                      Color(0xFF6E27E8),
                      Color(0xFFCB82FF),
                      Color(0xFF8B5CF6),
                      Color(0xFF6E27E8),
                    ],
                  ),
                ),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF1B1133),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.bar_chart_rounded,
                    color: FocusOraColors.primary,
                    size: 38,
                  ),
                ),
              ),
              const SizedBox(width: 17),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      periodLabel,
                      style: const TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        duration,
                        key: const ValueKey<String>('analytics-focus-time-total'),
                        maxLines: 1,
                        style: const TextStyle(
                          color: FocusOraColors.textPrimary,
                          fontSize: 32,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.1,
                          fontFeatures: <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: <Widget>[
                        Icon(
                          comparisonColor == FocusOraColors.success
                              ? Icons.trending_up_rounded
                              : Icons.trending_down_rounded,
                          size: 16,
                          color: comparisonColor,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            comparison,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: comparisonColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KeyStatCard extends StatelessWidget {
  const _KeyStatCard({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.detail,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 101),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withAlpha(17)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 27,
            height: 27,
            decoration: BoxDecoration(
              color: iconColor.withAlpha(22),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: iconColor, size: 15),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: FocusOraColors.textSecondary,
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(
                color: FocusOraColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                fontFeatures: <FontFeature>[
                  FontFeature.tabularFigures(),
                ],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: FocusOraColors.textSecondary,
              fontSize: 8,
            ),
          ),
        ],
      ),
    );
  }}

class _PeriodLabel extends StatelessWidget {
  const _PeriodLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: FocusOraColors.primary.withAlpha(32),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: FocusOraColors.secondary,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AnalyticsSection extends StatelessWidget {
  const _AnalyticsSection({
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 15),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withAlpha(17)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: FocusOraColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 13),
          child,
        ],
      ),
    );
  }
}

class _FocusTrendChart extends StatelessWidget {
  const _FocusTrendChart({
    required this.buckets,
    required this.formatDuration,
  });

  final List<FocusAnalyticsTrendBucket> buckets;
  final String Function(int) formatDuration;

  @override
  Widget build(BuildContext context) {
    final total = buckets.fold<int>(
      0,
      (sum, bucket) => sum + bucket.focusSeconds,
    );
    if (total == 0) {
      return const _EmptyChartMessage(
        message: 'Complete a focus session to see your trend.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          formatDuration(total),
          style: const TextStyle(
            color: FocusOraColors.secondary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          key: const ValueKey<String>('analytics-focus-trend-chart'),
          height: 104,
          width: double.infinity,
          child: Semantics(
            container: true,
            label: 'Focus-time bar chart across ${buckets.length} periods. '
                'Total completed focus time: ${formatDuration(total)}.',
            child: CustomPaint(
              painter: _FocusTrendBarPainter(buckets: buckets),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: buckets.map((bucket) {
            return Expanded(
              child: Text(
                bucket.label,
                maxLines: 1,
                overflow: TextOverflow.clip,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: FocusOraColors.textSecondary,
                  fontSize: 8,
                  fontWeight: FontWeight.w500,
                ),
              ),
            );
          }).toList(growable: false),
        ),
      ],
    );
  }
}

class _FocusTrendBarPainter extends CustomPainter {
  const _FocusTrendBarPainter({required this.buckets});

  final List<FocusAnalyticsTrendBucket> buckets;

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty || size.isEmpty) return;

    var maxSeconds = 1.0;
    for (final bucket in buckets) {
      if (bucket.focusSeconds > maxSeconds) {
        maxSeconds = bucket.focusSeconds.toDouble();
      }
    }

    final guidePaint = Paint()
      ..color = Colors.white.withAlpha(16)
      ..strokeWidth = 0.7;
    for (final fraction in const <double>[0.25, 0.5, 0.75]) {
      final y = size.height * (1 - fraction);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), guidePaint);
    }

    // Each bar occupies a consistent share of its time bucket. This keeps
    // the chart balanced on tablet widths instead of leaving unused space.
    final count = buckets.length;
    final slotWidth = size.width / count;
    final barWidth = (slotWidth * 0.62).clamp(2.0, 60.0).toDouble();

    for (var index = 0; index < count; index++) {
      final bucket = buckets[index];
      final x = index * slotWidth + (slotWidth - barWidth) / 2;
      final fraction = bucket.focusSeconds / maxSeconds;
      final barHeight =
          (fraction * (size.height - 6)).clamp(3.0, size.height).toDouble();
      final rect = Rect.fromLTWH(
        x,
        size.height - barHeight,
        barWidth,
        barHeight,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFFCB82FF),
              Color(0xFF8B35F5),
            ],
          ).createShader(rect),
      );
    }

    canvas.drawLine(
      Offset(0, size.height - 1),
      Offset(size.width, size.height - 1),
      Paint()
        ..color = Colors.white.withAlpha(23)
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _FocusTrendBarPainter oldDelegate) =>
      oldDelegate.buckets != buckets;
}

class _CategoryBreakdown extends StatelessWidget {
  const _CategoryBreakdown({
    required this.categories,
    required this.formatDuration,
  });

  final List<FocusAnalyticsCategory> categories;
  final String Function(int) formatDuration;

  static const _colors = <Color>[
    Color(0xFF9D45F5),
    Color(0xFF41A9FF),
    Color(0xFF38D6A8),
    Color(0xFFFF6E9F),
    Color(0xFF7B78E8),
    Color(0xFFFFC15A),
  ];

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) {
      return const _EmptyChartMessage(
        message: 'Complete a categorized focus session to see this breakdown.',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final donutSize = constraints.maxWidth < 330 ? 104.0 : 122.0;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            SizedBox(
              width: donutSize,
              height: donutSize,
              child: CustomPaint(
                painter: _CategoryDonutPainter(
                  categories: categories,
                  colors: _colors,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        categories.length.toString(),
                        style: const TextStyle(
                          color: FocusOraColors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Text(
                        'categories',
                        style: TextStyle(
                          color: FocusOraColors.textSecondary,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                children: List<Widget>.generate(categories.length, (index) {
                  final category = categories[index];
                  final color = _colors[index % _colors.length];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            category.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: FocusOraColors.textPrimary,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${(category.share * 100).round()}%',
                          style: const TextStyle(
                            color: FocusOraColors.textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CategoryDonutPainter extends CustomPainter {
  const _CategoryDonutPainter({
    required this.categories,
    required this.colors,
  });

  final List<FocusAnalyticsCategory> categories;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (categories.isEmpty || size.isEmpty) return;
    final stroke = math.min(size.width, size.height) * 0.18;
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: size.width - stroke,
      height: size.height - stroke,
    );

    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = FocusOraColors.surfaceHighest
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    var start = -math.pi / 2;
    for (var index = 0; index < categories.length; index++) {
      final sweep = math.pi * 2 * categories[index].share;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = colors[index % colors.length]
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _CategoryDonutPainter oldDelegate) =>
      oldDelegate.categories != categories;
}

class _MomentumCard extends StatelessWidget {
  const _MomentumCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.detail,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withAlpha(17)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconColor.withAlpha(20),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 23),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 9,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: const TextStyle(
                      color: FocusOraColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      fontFeatures: <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 8,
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
    if (achievements.isEmpty) {
      return const _EmptyChartMessage(
        message: 'Your earned milestones will appear here.',
      );
    }

    return Column(
      children: achievements.map((item) {
        final accent = item.isUnlocked
            ? FocusOraColors.secondary
            : FocusOraColors.textSecondary;
        return Padding(
          padding: const EdgeInsets.only(bottom: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 39,
                height: 39,
                decoration: BoxDecoration(
                  color: accent.withAlpha(22),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_iconFor(item.id), color: accent, size: 21),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            item.title,
                            style: const TextStyle(
                              color: FocusOraColors.textPrimary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Icon(
                          item.isUnlocked
                              ? Icons.check_circle_rounded
                              : Icons.lock_outline_rounded,
                          color: accent,
                          size: 15,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.description,
                      style: const TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontSize: 9,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: item.progress,
                              minHeight: 5,
                              backgroundColor: FocusOraColors.surfaceHighest,
                              valueColor: AlwaysStoppedAnimation<Color>(accent),
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Text(
                          item.progressLabel,
                          style: const TextStyle(
                            color: FocusOraColors.textSecondary,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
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

class _ModeBreakdown extends StatelessWidget {
  const _ModeBreakdown({
    required this.modes,
    required this.formatDuration,
  });

  final List<FocusModeAnalytics> modes;
  final String Function(int) formatDuration;

  @override
  Widget build(BuildContext context) {
    final nonEmpty = modes.where((mode) => mode.focusSeconds > 0).toList();
    if (nonEmpty.isEmpty) {
      return const _EmptyChartMessage(
        message: 'Complete a focus session to see your focus modes.',
      );
    }

    var maximum = 1;
    for (final mode in nonEmpty) {
      if (mode.focusSeconds > maximum) maximum = mode.focusSeconds;
    }

    return Column(
      children: nonEmpty.map((mode) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      mode.mode.label,
                      style: const TextStyle(
                        color: FocusOraColors.textPrimary,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    formatDuration(mode.focusSeconds),
                    style: const TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: LinearProgressIndicator(
                  value: mode.focusSeconds / maximum,
                  minHeight: 5,
                  backgroundColor: FocusOraColors.surfaceHighest,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    FocusOraColors.secondary,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${mode.completedSessions} completed',
                style: const TextStyle(
                  color: FocusOraColors.textSecondary,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        );
      }).toList(growable: false),
    );
  }
}

class _EmptyChartMessage extends StatelessWidget {
  const _EmptyChartMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 5),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: FocusOraColors.textSecondary,
            fontSize: 10,
            height: 1.45,
          ),
        ),
      ),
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
        border: Border.all(color: FocusOraColors.accent.withAlpha(45)),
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
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, color: FocusOraColors.secondary, size: 34),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                color: FocusOraColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: FocusOraColors.textSecondary,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
