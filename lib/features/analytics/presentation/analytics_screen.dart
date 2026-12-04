import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../focus/data/local/focus_stats_store.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({
    super.key,
    required this.onOpenHistory,
  });

  final VoidCallback onOpenHistory;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late Future<FocusStats> _statsFuture;

  @override
  void initState() {
    super.initState();
    _statsFuture = FocusStatsStore.load();
  }

  String _duration(int minutes) {
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return remainder == 0 ? '$hours hr' : '$hours hr $remainder min';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress & analytics'),
        automaticallyImplyLeading: false,
      ),
      body: RefreshIndicator(
        color: AppTheme.brandLavender,
        onRefresh: () async {
          setState(() => _statsFuture = FocusStatsStore.load());
          await _statsFuture;
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            const Text(
              'A clear view of your effort.',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Only saved completed focus time is included.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 22),
            FutureBuilder<FocusStats>(
              future: _statsFuture,
              builder: (context, snapshot) {
                final ready = snapshot.connectionState == ConnectionState.done;
                final stats = snapshot.data ?? const FocusStats.empty();
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _SummaryCard(
                            label: 'Total focus',
                            value: ready ? _duration(stats.totalFocusMinutes) : '—',
                            detail: 'Saved focus time',
                            tint: AppTheme.brandLavender,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: _SummaryCard(
                            label: 'Sessions',
                            value: ready ? stats.completedSessions.toString() : '—',
                            detail: 'Completed sessions',
                            tint: AppTheme.success,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    _MomentumCard(
                      xp: ready ? stats.xpPoints.toString() : '—',
                      streak: ready
                          ? stats.currentStreak.toString() + ' days'
                          : '—',
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 17),
            OutlinedButton.icon(
              onPressed: widget.onOpenHistory,
              icon: const Icon(Icons.history_rounded, size: 18),
              label: const Text('View session history'),
            ),
            const SizedBox(height: 20),
            const _ChartPlaceholder(
              title: 'Focus time',
              subtitle: 'Daily focus minutes',
              icon: Icons.bar_chart_rounded,
              message: 'Daily breakdown will appear when session-level history is added.',
            ),
            const SizedBox(height: 13),
            const _ChartPlaceholder(
              title: 'Focus trend',
              subtitle: 'Your consistency over time',
              icon: Icons.show_chart_rounded,
              message: 'Trend lines need dated session records, which are not stored yet.',
            ),
            const SizedBox(height: 13),
            const _ChartPlaceholder(
              title: 'Focus by category',
              subtitle: 'Where your time goes',
              icon: Icons.donut_small_rounded,
              message: 'Subject/category tracking will appear after session tagging is connected.',
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, color: AppTheme.info),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'This page currently shows reliable lifetime totals only. Weekly comparisons and category reports will be enabled after the session history data model is implemented.',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.detail,
    required this.tint,
  });

  final String label;
  final String value;
  final String detail;
  final Color tint;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            )),
            const SizedBox(height: 12),
            Text(value, style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: tint,
            )),
            const SizedBox(height: 4),
            Text(detail, style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 10,
            )),
          ],
        ),
      );
}

class _MomentumCard extends StatelessWidget {
  const _MomentumCard({required this.xp, required this.streak});
  final String xp;
  final String streak;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Your momentum', style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            )),
            const SizedBox(height: 4),
            const Text(
              'XP and streaks come from completed focus time',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 11),
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(child: _MomentumMetric(label: 'Lifetime XP', value: xp)),
                const SizedBox(width: 14),
                Expanded(child: _MomentumMetric(label: 'Current streak', value: streak)),
              ],
            ),
          ],
        ),
      );
}

class _MomentumMetric extends StatelessWidget {
  const _MomentumMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: AppTheme.elevatedSurface,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 10,
            )),
            const SizedBox(height: 7),
            Text(value, style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
            )),
          ],
        ),
      );
}

class _ChartPlaceholder extends StatelessWidget {
  const _ChartPlaceholder({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.message,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppTheme.brandLavender, size: 19),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      )),
                      Text(subtitle, style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 10,
                      )),
                    ],
                  ),
                ),
                const Icon(Icons.lock_outline_rounded,
                    color: AppTheme.textMuted, size: 16),
              ],
            ),
            const SizedBox(height: 17),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 19),
              decoration: BoxDecoration(
                color: AppTheme.elevatedSurface.withOpacity(0.65),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(message, textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      );
}
