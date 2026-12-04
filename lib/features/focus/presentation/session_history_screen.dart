import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../focus/data/local/focus_stats_store.dart';
import '../../focus/data/models/focus_session.dart';

class SessionHistoryScreen extends StatefulWidget {
  const SessionHistoryScreen({super.key});

  @override
  State<SessionHistoryScreen> createState() => _SessionHistoryScreenState();
}

class _SessionHistoryScreenState extends State<SessionHistoryScreen> {
  late Future<FocusStats> _statsFuture;
  late Future<List<FocusSession>> _sessionsFuture;

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  void _refreshData() {
    _statsFuture = FocusStatsStore.load();
    _sessionsFuture = FocusStatsStore.loadSessions();
  }

  String _formatMinutes(int minutes) {
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return remainder == 0 ? '$hours hr' : '$hours hr $remainder min';
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final day = date.day.toString().padLeft(2, '0');
    return '$day ${months[date.month - 1]} ${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final suffix = date.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $suffix';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Session history')),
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
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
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
            const Text(
              'RECENT SESSIONS',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3,
              ),
            ),
            const SizedBox(height: 11),
            FutureBuilder<List<FocusSession>>(
              future: _sessionsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 34),
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }

                final sessions = snapshot.data ?? const [];
                if (sessions.isEmpty) return const _EmptyHistory();

                return Column(
                  children: [
                    for (final session in sessions)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _SessionCard(
                          session: session,
                          date: _formatDate(session.completedAt),
                          time: _formatTime(session.completedAt),
                          duration: _formatMinutes(session.durationMinutes),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: const Column(
          children: [
            Icon(Icons.history_rounded, size: 34, color: AppTheme.brandLavender),
            SizedBox(height: 13),
            Text(
              'No completed sessions yet',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            SizedBox(height: 7),
            Text(
              'Your completed focus sessions will appear here with their date, duration, mode, and subject.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ],
        ),
      );
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.session,
    required this.date,
    required this.time,
    required this.duration,
  });

  final FocusSession session;
  final String date;
  final String time;
  final String duration;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppTheme.brandPurple.withOpacity(0.14),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                session.mode == 'stopwatch'
                    ? Icons.av_timer_rounded
                    : session.mode == 'pomodoro'
                        ? Icons.timer_rounded
                        : Icons.bolt_rounded,
                color: AppTheme.brandLavender,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session.subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$date · $time · ${session.mode.toUpperCase()}',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 9,
                    ),
                  ),
                  if (session.note.isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Text(
                      session.note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              duration,
              style: const TextStyle(
                color: AppTheme.brandLavender,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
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
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 10),
          ),
        ],
      );
}
