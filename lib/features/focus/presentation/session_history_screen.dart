import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../focus/data/local/focus_stats_store.dart';

class SessionHistoryScreen extends StatefulWidget {
  const SessionHistoryScreen({super.key});

  @override
  State<SessionHistoryScreen> createState() => _SessionHistoryScreenState();
}

class _SessionHistoryScreenState extends State<SessionHistoryScreen> {
  late Future<FocusStats> _statsFuture;

  @override
  void initState() {
    super.initState();
    _statsFuture = FocusStatsStore.load();
  }

  String _formatMinutes(int minutes) {
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return remainder == 0 ? '$hours hr' : '$hours hr $remainder min';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Session history')),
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
              'Your focus, over time.',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'A record of the time you have chosen to protect.',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 22),
            FutureBuilder<FocusStats>(
              future: _statsFuture,
              builder: (context, snapshot) {
                final ready = snapshot.connectionState == ConnectionState.done;
                final stats = snapshot.data ?? const FocusStats.empty();
                return Container(
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    gradient: AppTheme.focusCardGradient,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _HistoryMetric(
                          label: 'Completed sessions',
                          value: ready ? stats.completedSessions.toString() : '—',
                        ),
                      ),
                      Expanded(
                        child: _HistoryMetric(
                          label: 'Total focus time',
                          value: ready
                              ? _formatMinutes(stats.totalFocusMinutes)
                              : '—',
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 22),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.history_rounded,
                    size: 34,
                    color: AppTheme.brandLavender,
                  ),
                  SizedBox(height: 13),
                  Text(
                    'Detailed history is not available yet',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  SizedBox(height: 7),
                  Text(
                    'The current storage keeps lifetime totals only. Individual session dates, durations, subjects, and notes will appear here after the session-record data model is added.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                      height: 1.45,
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

class _HistoryMetric extends StatelessWidget {
  const _HistoryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 10,
            ),
          ),
        ],
      );
}
