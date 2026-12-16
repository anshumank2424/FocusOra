import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../domain/focus_session_models.dart';
import '../domain/focus_session_repository.dart';

class FocusHistoryPage extends ConsumerStatefulWidget {
  const FocusHistoryPage({super.key});

  @override
  ConsumerState<FocusHistoryPage> createState() => _FocusHistoryPageState();
}

class _FocusHistoryPageState extends ConsumerState<FocusHistoryPage> {
  DateTime? _selectedDay;

  String _formatDuration(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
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

  String _dayLabel(DateTime date) {
    const months = <String>['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Future<void> _chooseDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: 'Browse completed sessions',
    );
    if (!mounted || picked == null) return;
    setState(() => _selectedDay = DateTime(picked.year, picked.month, picked.day));
  }

  Future<List<FocusSessionRecord>> _sessionsForSelectedDay() {
    final day = _selectedDay!;
    final startLocal = DateTime(day.year, day.month, day.day);
    final endLocal = startLocal.add(const Duration(days: 1));
    return ref.read(focusSessionRepositoryProvider).getSessionsBetween(
      startUtc: startLocal.toUtc(),
      endUtc: endLocal.toUtc(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sessions = ref.watch(recentFocusSessionsProvider);
    return Scaffold(
      backgroundColor: FocusOraColors.background,
      appBar: AppBar(
        centerTitle: false,
        title: const Text('Session history'),
        actions: <Widget>[
          IconButton(
            key: const ValueKey<String>('history-date-picker'),
            tooltip: 'Choose date',
            onPressed: _chooseDay,
            icon: const Icon(Icons.calendar_month_rounded),
          ),
          if (_selectedDay != null)
            IconButton(
              key: const ValueKey<String>('history-clear-date'),
              tooltip: 'Show recent sessions',
              onPressed: () => setState(() => _selectedDay = null),
              icon: const Icon(Icons.close_rounded),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: _selectedDay == null
                ? sessions.when(
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (_, _) => const _HistoryMessage(
                      icon: Icons.error_outline_rounded,
                      title: 'History could not be loaded',
                      message: 'Reopen this screen and try again.',
                    ),
                    data: (records) => _buildRecords(records, isFiltered: false),
                  )
                : FutureBuilder<List<FocusSessionRecord>>(
                    key: ValueKey<String>('history-day-${_selectedDay!.toIso8601String()}'),
                    future: _sessionsForSelectedDay(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return const _HistoryMessage(
                          icon: Icons.error_outline_rounded,
                          title: 'History could not be loaded',
                          message: 'Try selecting the date again.',
                        );
                      }
                      return _buildRecords(snapshot.data ?? const <FocusSessionRecord>[], isFiltered: true);
                    },
                  ),
          ),
        ),
      ),
      bottomNavigationBar: const FocusOraBottomNavigation(currentIndex: 2),
    );
  }

  Widget _buildRecords(List<FocusSessionRecord> records, {required bool isFiltered}) {
    if (records.isEmpty) {
      return _HistoryMessage(
        icon: Icons.history_rounded,
        title: isFiltered ? 'No sessions on this date' : 'Your history starts here',
        message: isFiltered
            ? 'Choose another date or clear the date filter to see recent sessions.'
            : 'Completed focus sessions will appear here. Paused or reset sessions are not counted.',
      );
    }
    final totalSeconds = records.fold<int>(0, (sum, record) => sum + record.durationSeconds);
    return ListView.separated(
      key: const ValueKey<String>('focusora-history-list'),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      itemCount: records.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == 0) {
          return _HistoryHeader(
            sessionCount: records.length,
            selectedDayLabel: _selectedDay == null ? null : _dayLabel(_selectedDay!),
            totalDuration: _formatDuration(totalSeconds),
          );
        }
        final record = records[index - 1];
        return _SessionRecordCard(
          record: record,
          formattedDuration: _formatDuration(record.durationSeconds),
          formattedDate: _formatDate(record.completedAtUtc),
        );
      },
    );
  }
}

class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader({required this.sessionCount, required this.totalDuration, this.selectedDayLabel});
  final int sessionCount;
  final String totalDuration;
  final String? selectedDayLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            selectedDayLabel == null ? 'Your effort, recorded.' : 'Sessions on $selectedDayLabel',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontSize: 22,
              color: FocusOraColors.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '$sessionCount completed ${sessionCount == 1 ? 'session' : 'sessions'} · $totalDuration total',
            style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _SessionRecordCard extends StatelessWidget {
  const _SessionRecordCard({required this.record, required this.formattedDuration, required this.formattedDate});
  final FocusSessionRecord record;
  final String formattedDuration;
  final String formattedDate;

  @override
  Widget build(BuildContext context) {
    final savedTask = record.taskTitle?.trim();
    final title = savedTask == null || savedTask.isEmpty ? record.mode.label : savedTask;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withAlpha(20)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[FocusOraColors.primary.withAlpha(65), FocusOraColors.primary.withAlpha(22)],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.check_rounded, color: FocusOraColors.secondary, size: 22),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.2, fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text('${record.mode.label} · $formattedDate', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
                if (record.taskCategory?.trim().isNotEmpty == true) ...<Widget>[
                  const SizedBox(height: 7),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(color: FocusOraColors.primary.withAlpha(28), borderRadius: BorderRadius.circular(12)),
                      child: Text(record.taskCategory!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: FocusOraColors.secondary, fontSize: 10, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
                if (record.note?.trim().isNotEmpty == true) ...<Widget>[
                  const SizedBox(height: 7),
                  Text(record.note!.trim(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11, height: 1.35)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(formattedDuration, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: FocusOraColors.secondary, fontFeatures: <FontFeature>[FontFeature.tabularFigures()])),
          ),
        ],
      ),
    );
  }
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({required this.icon, required this.title, required this.message});
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(icon, size: 42, color: FocusOraColors.textSecondary),
                  const SizedBox(height: 16),
                  Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(message, textAlign: TextAlign.center, style: const TextStyle(color: FocusOraColors.textSecondary, height: 1.45)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
