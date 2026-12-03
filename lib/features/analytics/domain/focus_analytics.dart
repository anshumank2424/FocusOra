import '../../focus/domain/focus_session_models.dart';

class FocusAnalyticsDay {
  const FocusAnalyticsDay({
    required this.date,
    required this.focusSeconds,
    required this.completedSessions,
  });

  final DateTime date;
  final int focusSeconds;
  final int completedSessions;

  String get shortLabel => switch (date.weekday) {
        DateTime.monday => 'Mon',
        DateTime.tuesday => 'Tue',
        DateTime.wednesday => 'Wed',
        DateTime.thursday => 'Thu',
        DateTime.friday => 'Fri',
        DateTime.saturday => 'Sat',
        DateTime.sunday => 'Sun',
        _ => '',
      };
}

class FocusModeAnalytics {
  const FocusModeAnalytics({
    required this.mode,
    required this.focusSeconds,
    required this.completedSessions,
  });

  final FocusMode mode;
  final int focusSeconds;
  final int completedSessions;
}

class FocusAnalyticsSummary {
  const FocusAnalyticsSummary({
    required this.todayFocusSeconds,
    required this.todaySessions,
    required this.weekFocusSeconds,
    required this.weekSessions,
    required this.totalFocusSeconds,
    required this.totalXp,
    required this.todayXp,
    required this.currentStreakDays,
    required this.bestStreakDays,
    required this.dailyBreakdown,
    required this.modeBreakdown,
  });

  final int todayFocusSeconds;
  final int todaySessions;
  final int weekFocusSeconds;
  final int weekSessions;
  final int totalFocusSeconds;
  final int totalXp;
  final int todayXp;
  final int currentStreakDays;
  final int bestStreakDays;
  final List<FocusAnalyticsDay> dailyBreakdown;
  final List<FocusModeAnalytics> modeBreakdown;
}

abstract final class FocusAnalyticsCalculator {
  static const int streakQualifyingMinutes = 25;
  static const int _secondsPerMinute = 60;
  static const int _streakThresholdSeconds =
      streakQualifyingMinutes * _secondsPerMinute;

  static FocusAnalyticsSummary calculate(
    List<FocusSessionRecord> records, {
    required DateTime now,
  }) {
    final today = _localDate(now);
    final weekStart = DateTime(
      today.year,
      today.month,
      today.day - today.weekday + 1,
    );
    final weekEnd = DateTime(
      weekStart.year,
      weekStart.month,
      weekStart.day + 7,
    );

    final dailySeconds = List<int>.filled(7, 0);
    final dailyCounts = List<int>.filled(7, 0);
    final modeSeconds = <FocusMode, int>{
      for (final mode in FocusMode.values) mode: 0,
    };
    final modeCounts = <FocusMode, int>{
      for (final mode in FocusMode.values) mode: 0,
    };
    final focusSecondsByLocalDay = <DateTime, int>{};

    var todaySeconds = 0;
    var todayCount = 0;
    var weekSeconds = 0;
    var weekCount = 0;
    var totalSeconds = 0;

    for (final record in records) {
      final completedLocal = record.completedAtUtc.toLocal();
      final completedDay = _localDate(completedLocal);
      final seconds = record.durationSeconds;

      totalSeconds += seconds;
      focusSecondsByLocalDay[completedDay] =
          (focusSecondsByLocalDay[completedDay] ?? 0) + seconds;

      if (completedDay == today) {
        todaySeconds += seconds;
        todayCount += 1;
      }

      if (completedDay.isBefore(weekStart) ||
          !completedDay.isBefore(weekEnd)) {
        continue;
      }

      final dayIndex = completedLocal.weekday - 1;
      dailySeconds[dayIndex] += seconds;
      dailyCounts[dayIndex] += 1;
      modeSeconds[record.mode] = modeSeconds[record.mode]! + seconds;
      modeCounts[record.mode] = modeCounts[record.mode]! + 1;
      weekSeconds += seconds;
      weekCount += 1;
    }

    final dailyBreakdown = List<FocusAnalyticsDay>.generate(
      7,
      (index) => FocusAnalyticsDay(
        date: DateTime(weekStart.year, weekStart.month, weekStart.day + index),
        focusSeconds: dailySeconds[index],
        completedSessions: dailyCounts[index],
      ),
      growable: false,
    );

    final modeBreakdown = FocusMode.values
        .map(
          (mode) => FocusModeAnalytics(
            mode: mode,
            focusSeconds: modeSeconds[mode]!,
            completedSessions: modeCounts[mode]!,
          ),
        )
        .toList(growable: false);

    final currentStreak = _calculateCurrentStreak(
      focusSecondsByLocalDay,
      today,
    );
    final bestStreak = _calculateBestStreak(focusSecondsByLocalDay);

    return FocusAnalyticsSummary(
      todayFocusSeconds: todaySeconds,
      todaySessions: todayCount,
      weekFocusSeconds: weekSeconds,
      weekSessions: weekCount,
      totalFocusSeconds: totalSeconds,
      totalXp: totalSeconds ~/ _secondsPerMinute,
      todayXp: todaySeconds ~/ _secondsPerMinute,
      currentStreakDays: currentStreak,
      bestStreakDays: bestStreak,
      dailyBreakdown: dailyBreakdown,
      modeBreakdown: modeBreakdown,
    );
  }

  static DateTime _localDate(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static int _calculateCurrentStreak(
    Map<DateTime, int> focusSecondsByLocalDay,
    DateTime today,
  ) {
    DateTime? anchor;

    if ((focusSecondsByLocalDay[today] ?? 0) >= _streakThresholdSeconds) {
      anchor = today;
    } else {
      final yesterday = DateTime(today.year, today.month, today.day - 1);
      if ((focusSecondsByLocalDay[yesterday] ?? 0) >=
          _streakThresholdSeconds) {
        anchor = yesterday;
      }
    }

    if (anchor == null) return 0;

    var streak = 0;
    var cursor = anchor;
    while ((focusSecondsByLocalDay[cursor] ?? 0) >= _streakThresholdSeconds) {
      streak += 1;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  static int _calculateBestStreak(
    Map<DateTime, int> focusSecondsByLocalDay,
  ) {
    final qualifyingDays = focusSecondsByLocalDay.entries
        .where((entry) => entry.value >= _streakThresholdSeconds)
        .map((entry) => entry.key)
        .toList()
      ..sort();

    var best = 0;
    var current = 0;
    DateTime? previous;

    for (final day in qualifyingDays) {
      if (previous == null || !_isNextCalendarDay(previous, day)) {
        current = 1;
      } else {
        current += 1;
      }
      if (current > best) best = current;
      previous = day;
    }

    return best;
  }

  static bool _isNextCalendarDay(DateTime earlier, DateTime later) {
    final earlierUtcDate = DateTime.utc(
      earlier.year,
      earlier.month,
      earlier.day,
    );
    final laterUtcDate = DateTime.utc(later.year, later.month, later.day);
    return laterUtcDate.difference(earlierUtcDate).inDays == 1;
  }
}
