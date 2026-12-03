import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../domain/focus_session_models.dart';
import '../domain/focus_session_repository.dart';

class FocusHistoryPage extends ConsumerWidget {
  const FocusHistoryPage({super.key});

  String _formatDuration(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) {
      return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
    }
    return '${seconds}s';
  }

  String _formatDate(DateTime utcDate) {
    final date = utcDate.toLocal();
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year} · $hour:$minute';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(recentFocusSessionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Session history',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: sessions.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const _HistoryMessage(
                icon: Icons.error_outline_rounded,
                title: 'History could not be loaded',
                message: 'Reopen this screen and try again.',
              ),
              data: (records) {
                if (records.isEmpty) {
                  return const _HistoryMessage(
                    icon: Icons.history_rounded,
                    title: 'Your history starts here',
                    message: 'Completed focus sessions will appear here. Paused or reset sessions are not counted.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                  itemCount: records.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final record = records[index];
                    return _SessionRecordCard(
                      record: record,
                      formattedDuration: _formatDuration(record.durationSeconds),
                      formattedDate: _formatDate(record.completedAtUtc),
                    );
                  },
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

class _SessionRecordCard extends StatelessWidget {
  const _SessionRecordCard({
    required this.record,
    required this.formattedDuration,
    required this.formattedDate,
  });

  final FocusSessionRecord record;
  final String formattedDuration;
  final String formattedDate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(20)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: FocusOraColors.primary.withAlpha(35),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.check_circle_outline_rounded,
              color: FocusOraColors.secondary,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  record.mode.label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  formattedDate,
                  style: const TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formattedDuration,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: FocusOraColors.secondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({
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
