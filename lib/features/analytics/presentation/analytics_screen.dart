import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../focus/data/local/focus_stats_store.dart';
import '../../focus/data/models/focus_session.dart';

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
  late Future<List<FocusSession>> _sessionsFuture;

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  void _refreshData() {
    _statsFuture = FocusStatsStore.load();
    _sessionsFuture = FocusStatsStore.loadSessions(limit: 2000);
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
          setState(_refreshData);
          await Future.wait([_statsFuture, _sessionsFuture]);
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
                      streak: ready ? '${stats.currentStreak} days' : '—',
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
            FutureBuilder<List<FocusSession>>(
              future: _sessionsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 35),
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }
                final sessions = snapshot.data ?? const <FocusSession>[];
                return _SessionAnalytics(
                  sessions: sessions,
                  formatDuration: _duration,
                );
              },
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(15),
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
                      'Weekly activity and subject totals use saved session records. Older lifetime totals remain available even if they were recorded before detailed history was introduced.',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 11,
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

class _SessionAnalytics extends StatelessWidget {
  const _SessionAnalytics({
    required this.sessions,
    required this.formatDuration,
  });

  final List<FocusSession> sessions;
  final String Function(int) formatDuration;

  DateTime _startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  String _weekday(DateTime date) {
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return labels[date.weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    final today = _startOfDay(DateTime.now());
    final firstDay = today.subtract(const Duration(days: 6));
    final dailyMinutes = List<int>.filled(7, 0);
    var weeklySessions = 0;
    var weeklyMinutes = 0;
    final subjectTotals = <String, int>{};

    for (final session in sessions) {
      final completedDay = _startOfDay(session.completedAt);
      final dayIndex = completedDay.difference(firstDay).inDays;
      if (dayIndex >= 0 && dayIndex < 7) {
        dailyMinutes[dayIndex] += session.durationMinutes;
        weeklyMinutes += session.durationMinutes;
        weeklySessions++;
      }
      subjectTotals.update(
        session.subject,
        (value) => value + session.durationMinutes,
        ifAbsent: () => session.durationMinutes,
      );
    }

    final subjects = subjectTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final weekdays = List<DateTime>.generate(
      7,
      (index) => firstDay.add(Duration(days: index)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _WeeklyActivityCard(
          values: dailyMinutes,
          labels: weekdays.map(_weekday).toList(),
          weeklyMinutes: weeklyMinutes,
          sessionCount: weeklySessions,
          formatDuration: formatDuration,
        ),
        const SizedBox(height: 13),
        _SubjectBreakdownCard(
          subjects: subjects,
          formatDuration: formatDuration,
        ),
      ],
    );
  }
}

class _WeeklyActivityCard extends StatelessWidget {
  const _WeeklyActivityCard({
    required this.values,
    required this.labels,
    required this.weeklyMinutes,
    required this.sessionCount,
    required this.formatDuration,
  });

  final List<int> values;
  final List<String> labels;
  final int weeklyMinutes;
  final int sessionCount;
  final String Function(int) formatDuration;

  @override
  Widget build(BuildContext context) {
    final maxMinutes = values.fold<int>(
      0,
      (maximum, value) => value > maximum ? value : maximum,
    );
    return Container(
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
              const Icon(
                Icons.bar_chart_rounded,
                color: AppTheme.brandLavender,
                size: 20,
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: Text(
                  'Weekly activity',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                formatDuration(weeklyMinutes),
                style: const TextStyle(
                  color: AppTheme.brandLavender,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$sessionCount completed sessions · Last 7 days',
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 19),
          if (weeklyMinutes == 0)
            const SizedBox(
              height: 76,
              child: Center(
                child: Text(
                  'No completed sessions this week yet.',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: 96,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List<Widget>.generate(7, (index) {
                  final value = values[index];
                  final double barHeight = maxMinutes == 0
                      ? 3.0
                      : (56.0 * value / maxMinutes).clamp(3.0, 56.0);
                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          value == 0 ? '' : '$value',
                          style: const TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 8,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          width: 17,
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: value == 0
                                ? AppTheme.elevatedSurface
                                : AppTheme.brandPurple,
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          labels[index],
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }
}

class _SubjectBreakdownCard extends StatelessWidget {
  const _SubjectBreakdownCard({
    required this.subjects,
    required this.formatDuration,
  });

  final List<MapEntry<String, int>> subjects;
  final String Function(int) formatDuration;

  @override
  Widget build(BuildContext context) {
    final total = subjects.fold<int>(0, (sum, item) => sum + item.value);
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.menu_book_rounded,
                color: AppTheme.brandLavender,
                size: 19,
              ),
              SizedBox(width: 9),
              Text(
                'Focus by subject',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'Based on saved completed sessions',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 10),
          ),
          const SizedBox(height: 16),
          if (subjects.isEmpty)
            const Text(
              'Subject breakdown will appear after your first completed session.',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
                height: 1.4,
              ),
            )
          else
            for (final item in subjects.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 13),
                child: _SubjectRow(
                  subject: item.key,
                  minutes: item.value,
                  total: total,
                  formatDuration: formatDuration,
                ),
              ),
        ],
      ),
    );
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({
    required this.subject,
    required this.minutes,
    required this.total,
    required this.formatDuration,
  });

  final String subject;
  final int minutes;
  final int total;
  final String Function(int) formatDuration;

  @override
  Widget build(BuildContext context) {
    final share = total == 0 ? 0.0 : minutes / total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                subject,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              formatDuration(minutes),
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 10,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: share,
            minHeight: 6,
            backgroundColor: AppTheme.elevatedSurface,
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppTheme.brandPurple,
            ),
          ),
        ),
      ],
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
