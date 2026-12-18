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
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _visibleMonth = DateTime(now.year, now.month);
  }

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

  String _formatTime(DateTime utcDate) {
    final date = utcDate.toLocal();
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${date.hour < 12 ? 'AM' : 'PM'}';
  }

  String _dayLabel(DateTime date) {
    const months = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _monthLabel(DateTime date) {
    const months = <String>[
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  bool _sameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  bool _sameMonth(DateTime first, DateTime second) =>
      first.year == second.year && first.month == second.month;

  void _changeMonth(int offset) {
    final now = DateTime.now();
    final next = DateTime(_visibleMonth.year, _visibleMonth.month + offset);
    final currentMonth = DateTime(now.year, now.month);
    if (next.isAfter(currentMonth) || next.isBefore(DateTime(2020))) return;
    setState(() {
      _visibleMonth = next;
      if (_selectedDay != null && !_sameMonth(_selectedDay!, next)) {
        _selectedDay = null;
      }
    });
  }

  void _selectDay(DateTime day) {
    setState(() {
      _selectedDay = DateTime(day.year, day.month, day.day);
      _visibleMonth = DateTime(day.year, day.month);
    });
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
    _selectDay(picked);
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

  Widget _buildCalendar(List<FocusSessionRecord> recentRecords) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final currentMonth = DateTime(now.year, now.month);
    final firstWeekday =
        DateTime(_visibleMonth.year, _visibleMonth.month, 1).weekday;
    final daysInMonth =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    final canGoForward = !_sameMonth(_visibleMonth, currentMonth);
    final canGoBack = _visibleMonth.isAfter(DateTime(2020));

    return Container(
      key: const ValueKey<String>('history-month-calendar'),
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 13),
      decoration: BoxDecoration(
        color: const Color(0xD9141027),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(20)),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              IconButton(
                key: const ValueKey<String>('history-prev-month'),
                onPressed: canGoBack ? () => _changeMonth(-1) : null,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_left_rounded),
                color: FocusOraColors.textSecondary,
              ),
              Expanded(
                child: Text(
                  _monthLabel(_visibleMonth),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: FocusOraColors.textPrimary,
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey<String>('history-next-month'),
                onPressed: canGoForward ? () => _changeMonth(1) : null,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_right_rounded),
                color: FocusOraColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: <Widget>[
              for (final label in const <String>[
                'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'
              ])
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontFamily: 'Inter',
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            key: const ValueKey<String>('history-calendar-grid'),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 42,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 4,
              mainAxisSpacing: 5,
              childAspectRatio: 1.1,
            ),
            itemBuilder: (context, index) {
              final dayNumber = index - firstWeekday + 2;
              if (dayNumber < 1 || dayNumber > daysInMonth) {
                return const SizedBox.shrink();
              }

              final day = DateTime(
                _visibleMonth.year,
                _visibleMonth.month,
                dayNumber,
              );
              final isFuture = day.isAfter(today);
              final isSelected =
                  _selectedDay != null && _sameDay(_selectedDay!, day);
              final isToday = _sameDay(today, day);
              final hasActivity = recentRecords.any(
                (record) => _sameDay(record.completedAtUtc.toLocal(), day),
              );

              return Material(
                color: isSelected
                    ? const Color(0xFF7629D8)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  key: ValueKey<String>(
                    'history-calendar-day-${day.year}-${day.month}-${day.day}',
                  ),
                  borderRadius: BorderRadius.circular(10),
                  onTap: isFuture ? null : () => _selectDay(day),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: isToday && !isSelected
                          ? Border.all(
                              color: FocusOraColors.secondary.withAlpha(115),
                            )
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          '$dayNumber',
                          style: TextStyle(
                            color: isFuture
                                ? FocusOraColors.textSecondary.withAlpha(65)
                                : isSelected
                                    ? Colors.white
                                    : FocusOraColors.textPrimary,
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: isSelected || isToday
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: hasActivity && !isFuture
                                ? (isSelected
                                    ? Colors.white
                                    : FocusOraColors.secondary)
                                : Colors.transparent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          if (_selectedDay != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey<String>('history-clear-date'),
                onPressed: () => setState(() => _selectedDay = null),
                icon: const Icon(Icons.close_rounded, size: 14),
                label: const Text('Show all sessions'),
                style: TextButton.styleFrom(
                  foregroundColor: FocusOraColors.secondary,
                  textStyle: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRecords(
    List<FocusSessionRecord> records, {
    required bool isFiltered,
  }) {
    if (records.isEmpty) {
      return _HistoryMessage(
        icon: Icons.history_rounded,
        title: isFiltered ? 'No sessions on this date' : 'Your history starts here',
        message: isFiltered
            ? 'Choose another date or clear the date filter to see recent sessions.'
            : 'Completed focus sessions will appear here. Paused or reset sessions are not counted.',
      );
    }

    final totalSeconds = records.fold<int>(
      0,
      (sum, record) => sum + record.durationSeconds,
    );

    return Column(
      key: const ValueKey<String>('focusora-history-list'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _HistoryHeader(
          sessionCount: records.length,
          selectedDayLabel:
              _selectedDay == null ? null : _dayLabel(_selectedDay!),
          totalDuration: _formatDuration(totalSeconds),
        ),
        const SizedBox(height: 10),
        for (var index = 0; index < records.length; index++) ...<Widget>[
          _SessionTimelineItem(
            key: ValueKey<String>(
              'history-session-${records[index].startedAtUtc.toIso8601String()}',
            ),
            record: records[index],
            formattedDuration: _formatDuration(records[index].durationSeconds),
            timeLabel: _formatTime(records[index].startedAtUtc),
            isLast: index == records.length - 1,
          ),
          if (index < records.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildRecordContent(AsyncValue<List<FocusSessionRecord>> sessions) {
    if (_selectedDay == null) {
      return sessions.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(28),
          child: Center(
            child: CircularProgressIndicator(
              color: FocusOraColors.secondary,
              strokeWidth: 2,
            ),
          ),
        ),
        error: (_, _) => const _HistoryMessage(
          icon: Icons.error_outline_rounded,
          title: 'History could not be loaded',
          message: 'Reopen this screen and try again.',
        ),
        data: (records) => _buildRecords(records, isFiltered: false),
      );
    }

    return FutureBuilder<List<FocusSessionRecord>>(
      key: ValueKey<String>(
        'history-day-${_selectedDay!.toIso8601String()}',
      ),
      future: _sessionsForSelectedDay(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(28),
            child: Center(
              child: CircularProgressIndicator(
                color: FocusOraColors.secondary,
                strokeWidth: 2,
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          return const _HistoryMessage(
            icon: Icons.error_outline_rounded,
            title: 'History could not be loaded',
            message: 'Try selecting the date again.',
          );
        }
        return _buildRecords(
          snapshot.data ?? const <FocusSessionRecord>[],
          isFiltered: true,
        );
      },
    );
  }

  int _currentStreak(List<FocusSessionRecord> records) {
    final completedDays = records
        .map((record) => record.completedAtUtc.toLocal())
        .map((date) => DateTime(date.year, date.month, date.day))
        .toSet();
    final now = DateTime.now();
    var candidate = DateTime(now.year, now.month, now.day);
    if (!completedDays.contains(candidate)) {
      candidate = candidate.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (completedDays.contains(candidate)) {
      streak++;
      candidate = candidate.subtract(const Duration(days: 1));
    }
    return streak;
  }

  Widget _buildWeeklyAchievements(List<FocusSessionRecord> records) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart =
        today.subtract(Duration(days: today.weekday - DateTime.monday));
    final weekRecords = records.where((record) {
      final date = record.completedAtUtc.toLocal();
      final day = DateTime(date.year, date.month, date.day);
      return !day.isBefore(weekStart) && !day.isAfter(today);
    }).toList(growable: false);
    final deepFocusEarned =
        weekRecords.any((record) => record.mode == FocusMode.deepFocus);
    final streak = _currentStreak(records);

    return Container(
      key: const ValueKey<String>('history-weekly-achievements'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xD9141027),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withAlpha(18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Weekly Achievements',
            style: TextStyle(
              color: FocusOraColors.textPrimary,
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _AchievementBadge(
                  icon: Icons.workspace_premium_rounded,
                  title: 'Deep Focus Badge',
                  subtitle: deepFocusEarned ? 'Unlocked' : 'Keep focusing',
                  unlocked: deepFocusEarned,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _AchievementBadge(
                  icon: Icons.local_fire_department_rounded,
                  title: '7-Day Streak',
                  subtitle: '$streak / 7 days',
                  unlocked: streak >= 7,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${weekRecords.length} sessions completed this week',
            style: const TextStyle(
              color: FocusOraColors.textSecondary,
              fontFamily: 'Inter',
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sessions = ref.watch(recentFocusSessionsProvider);
    final recentRecords = sessions.maybeWhen(
      data: (records) => records,
      orElse: () => <FocusSessionRecord>[],
    );

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Focus History',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: <Widget>[
          IconButton(
            key: const ValueKey<String>('history-date-picker'),
            tooltip: 'Choose date',
            onPressed: _chooseDay,
            icon: const Icon(Icons.calendar_month_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.15),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildCalendar(recentRecords),
                    const SizedBox(height: 18),
                    _buildRecordContent(sessions),
                    const SizedBox(height: 15),
                    _buildWeeklyAchievements(recentRecords),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: const FocusOraBottomNavigation(currentIndex: 3),
    );
  }
}

class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader({
    required this.sessionCount,
    required this.totalDuration,
    this.selectedDayLabel,
  });

  final int sessionCount;
  final String totalDuration;
  final String? selectedDayLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                selectedDayLabel == null
                    ? 'Session Timeline'
                    : 'Sessions on $selectedDayLabel',
                style: const TextStyle(
                  color: FocusOraColors.textPrimary,
                  fontFamily: 'Inter',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$sessionCount sessions · $totalDuration total',
                style: const TextStyle(
                  color: FocusOraColors.textSecondary,
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const Icon(
          Icons.history_rounded,
          color: FocusOraColors.secondary,
          size: 19,
        ),
      ],
    );
  }
}

class _SessionTimelineItem extends StatelessWidget {
  const _SessionTimelineItem({
    super.key,
    required this.record,
    required this.formattedDuration,
    required this.timeLabel,
    required this.isLast,
  });

  final FocusSessionRecord record;
  final String formattedDuration;
  final String timeLabel;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 63,
            child: Padding(
              padding: const EdgeInsets.only(top: 11, right: 5),
              child: Text(
                timeLabel,
                textAlign: TextAlign.right,
                maxLines: 1,
                style: const TextStyle(
                  color: FocusOraColors.textSecondary,
                  fontFamily: 'Inter',
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          SizedBox(
            width: 18,
            child: Column(
              children: <Widget>[
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 13),
                  decoration: BoxDecoration(
                    color: FocusOraColors.secondary,
                    shape: BoxShape.circle,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: FocusOraColors.primary.withAlpha(110),
                        blurRadius: 7,
                      ),
                    ],
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1,
                      margin: const EdgeInsets.only(top: 4),
                      color: FocusOraColors.secondary.withAlpha(50),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _SessionRecordCard(
              record: record,
              formattedDuration: formattedDuration,
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionRecordCard extends StatelessWidget {
  const _SessionRecordCard({
    required this.record,
    required this.formattedDuration,
  });

  final FocusSessionRecord record;
  final String formattedDuration;

  @override
  Widget build(BuildContext context) {
    final savedTask = record.taskTitle?.trim();
    final title = savedTask == null || savedTask.isEmpty
        ? record.mode.label
        : savedTask;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xD9141027),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withAlpha(17)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 31,
            height: 31,
            decoration: BoxDecoration(
              color: FocusOraColors.primary.withAlpha(30),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.timer_rounded,
              color: FocusOraColors.secondary,
              size: 16,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: FocusOraColors.textPrimary,
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${record.mode.label} · $formattedDuration',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontFamily: 'Inter',
                    fontSize: 9,
                  ),
                ),
                if (record.taskCategory?.trim().isNotEmpty == true) ...<Widget>[
                  const SizedBox(height: 5),
                  Text(
                    record.taskCategory!,
                    style: const TextStyle(
                      color: FocusOraColors.secondary,
                      fontFamily: 'Inter',
                      fontSize: 8,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (record.note?.trim().isNotEmpty == true) ...<Widget>[
                  const SizedBox(height: 5),
                  Text(
                    record.note!.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontFamily: 'Inter',
                      fontSize: 9,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              formattedDuration,
              maxLines: 1,
              style: const TextStyle(
                color: FocusOraColors.secondary,
                fontFamily: 'Inter',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AchievementBadge extends StatelessWidget {
  const _AchievementBadge({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.unlocked,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
      decoration: BoxDecoration(
        color: unlocked
            ? const Color(0x2B6D3FA0)
            : Colors.white.withAlpha(10),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: unlocked
              ? const Color(0x667C55D8)
              : Colors.white.withAlpha(16),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            icon,
            color: unlocked
                ? const Color(0xFFFFCB72)
                : FocusOraColors.textSecondary,
            size: 19,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: FocusOraColors.textPrimary,
                    fontFamily: 'Inter',
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontFamily: 'Inter',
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xD9141027),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withAlpha(17)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 34, color: FocusOraColors.textSecondary),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: FocusOraColors.textPrimary,
              fontFamily: 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: FocusOraColors.textSecondary,
              fontFamily: 'Inter',
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
