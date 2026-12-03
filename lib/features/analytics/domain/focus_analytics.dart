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

class FocusAchievement {
  const FocusAchievement({
    required this.id,
    required this.title,
    required this.description,
    required this.progress,
    required this.progressLabel,
    required this.isUnlocked,
  });

  final String id;
  final String title;
  final String description;
  final double progress;
  final String progressLabel;
  final bool isUnlocked;
}

class FocusAnalyticsSummary {
  const FocusAnalyticsSummary({
    required this.todayFocusSeconds,
    required this.todaySessions,
    required this.weekFocusSeconds,
    required this.weekSessions,
    required this.totalSessions,
    required this.totalFocusSeconds,
    required this.totalXp,
    required this.todayXp,
    required this.currentStreakDays,
    required this.bestStreakDays,
    required this.dailyBreakdown,
    required this.modeBreakdown,
    required this.achievements,
  });

  final int todayFocusSeconds;
  final int todaySessions;
  final int weekFocusSeconds;
  final int weekSessions;
  final int totalSessions;
  final int totalFocusSeconds;
  final int totalXp;
  final int todayXp;
  final int currentStreakDays;
  final int bestStreakDays;
  final List<FocusAnalyticsDay> dailyBreakdown;
  final List<FocusModeAnalytics> modeBreakdown;
  final List<FocusAchievement> achievements;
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
    var totalSessions = 0;

    for (final record in records) {
      // Break timers are saved in history, but never counted as study focus,
      // daily-goal progress, XP, achievements or streak time.
      if (record.mode.isBreak) continue;
      totalSessions += 1;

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
    final achievements = _buildAchievements(
      totalSessions: totalSessions,
      totalFocusSeconds: totalSeconds,
      bestStreakDays: bestStreak,
    );

    return FocusAnalyticsSummary(
      todayFocusSeconds: todaySeconds,
      todaySessions: todayCount,
      weekFocusSeconds: weekSeconds,
      weekSessions: weekCount,
      totalSessions: totalSessions,
      totalFocusSeconds: totalSeconds,
      totalXp: totalSeconds ~/ _secondsPerMinute,
      todayXp: todaySeconds ~/ _secondsPerMinute,
      currentStreakDays: currentStreak,
      bestStreakDays: bestStreak,
      dailyBreakdown: dailyBreakdown,
      modeBreakdown: modeBreakdown,
      achievements: achievements,
    );
  }

  static List<FocusAchievement> _buildAchievements({
    required int totalSessions,
    required int totalFocusSeconds,
    required int bestStreakDays,
  }) {
    FocusAchievement achievement({
      required String id,
      required String title,
      required String description,
      required int current,
      required int target,
      required String progressLabel,
    }) {
      return FocusAchievement(
        id: id,
        title: title,
        description: description,
        progress: (current / target).clamp(0.0, 1.0).toDouble(),
        progressLabel: progressLabel,
        isUnlocked: current >= target,
      );
    }

    final totalMinutes = totalFocusSeconds ~/ _secondsPerMinute;

    return <FocusAchievement>[
      achievement(
        id: 'first_focus',
        title: 'First Focus',
        description: 'Finish your first focus session.',
        current: totalSessions,
        target: 1,
        progressLabel: '$totalSessions / 1 session',
      ),
      achievement(
        id: 'one_hour',
        title: 'Hour of Focus',
        description: 'Accumulate one hour of completed focus time.',
        current: totalFocusSeconds,
        target: 60 * 60,
        progressLabel: '$totalMinutes / 60 min',
      ),
      achievement(
        id: 'five_sessions',
        title: 'Five Sessions',
        description: 'Complete five focus sessions.',
        current: totalSessions,
        target: 5,
        progressLabel: '$totalSessions / 5 sessions',
      ),
      achievement(
        id: 'three_day_rhythm',
        title: 'Three-Day Rhythm',
        description: 'Qualify three local days in a row.',
        current: bestStreakDays,
        target: 3,
        progressLabel: '$bestStreakDays / 3 days',
      ),
      achievement(
        id: 'ten_hours',
        title: 'Ten-Hour Club',
        description: 'Accumulate ten hours of completed focus time.',
        current: totalFocusSeconds,
        target: 10 * 60 * 60,
        progressLabel: '$totalMinutes / 600 min',
      ),
    ];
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
