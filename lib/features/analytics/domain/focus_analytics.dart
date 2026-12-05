import '../../focus/domain/focus_session_models.dart';

class FocusAnalyticsDay {
  const FocusAnalyticsDay({required this.date, required this.focusSeconds, required this.completedSessions});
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

class FocusAnalyticsCategory {
  const FocusAnalyticsCategory({
    required this.name,
    required this.focusSeconds,
    required this.completedSessions,
    required this.share,
  });
  final String name;
  final int focusSeconds;
  final int completedSessions;
  final double share;
}

class FocusModeAnalytics {
  const FocusModeAnalytics({required this.mode, required this.focusSeconds, required this.completedSessions});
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
    required this.previousWeekFocusSeconds,
    required this.monthFocusSeconds,
    required this.monthSessions,
    required this.previousMonthPeriodFocusSeconds,
    required this.totalSessions,
    required this.totalFocusSeconds,
    required this.totalXp,
    required this.todayXp,
    required this.currentStreakDays,
    required this.bestStreakDays,
    required this.dailyBreakdown,
    required this.monthlyBreakdown,
    required this.weeklyCategories,
    required this.monthlyCategories,
    required this.modeBreakdown,
    required this.achievements,
  });

  final int todayFocusSeconds;
  final int todaySessions;
  final int weekFocusSeconds;
  final int weekSessions;
  final int previousWeekFocusSeconds;
  final int monthFocusSeconds;
  final int monthSessions;
  final int previousMonthPeriodFocusSeconds;
  final int totalSessions;
  final int totalFocusSeconds;
  final int totalXp;
  final int todayXp;
  final int currentStreakDays;
  final int bestStreakDays;
  final List<FocusAnalyticsDay> dailyBreakdown;
  final List<FocusAnalyticsDay> monthlyBreakdown;
  final List<FocusAnalyticsCategory> weeklyCategories;
  final List<FocusAnalyticsCategory> monthlyCategories;
  final List<FocusModeAnalytics> modeBreakdown;
  final List<FocusAchievement> achievements;
}

abstract final class FocusAnalyticsCalculator {
  static const int streakQualifyingMinutes = 25;
  static const int _secondsPerMinute = 60;
  static const int _streakThresholdSeconds = streakQualifyingMinutes * _secondsPerMinute;

  static FocusAnalyticsSummary calculate(List<FocusSessionRecord> records, {required DateTime now}) {
    final today = _localDate(now);
    final weekStart = DateTime(today.year, today.month, today.day - today.weekday + 1);
    final weekEnd = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
    final previousWeekStart =
        DateTime(weekStart.year, weekStart.month, weekStart.day - 7);
    final monthStart = DateTime(today.year, today.month);
    final nextMonthStart = DateTime(today.year, today.month + 1);
    final monthDaysElapsed = today.day;
    final previousMonthStart = DateTime(today.year, today.month - 1);
    final previousMonthDays = DateTime(today.year, today.month, 0).day;
    final previousMonthComparisonDays = monthDaysElapsed < previousMonthDays
        ? monthDaysElapsed
        : previousMonthDays;
    final previousMonthEnd = DateTime(
      previousMonthStart.year,
      previousMonthStart.month,
      previousMonthStart.day + previousMonthComparisonDays,
    );

    final dailySeconds = List<int>.filled(7, 0);
    final dailyCounts = List<int>.filled(7, 0);
    final monthlySeconds = List<int>.filled(monthDaysElapsed, 0);
    final monthlyCounts = List<int>.filled(monthDaysElapsed, 0);
    final modeSeconds = <FocusMode, int>{for (final mode in FocusMode.values) mode: 0};
    final modeCounts = <FocusMode, int>{for (final mode in FocusMode.values) mode: 0};
    final weeklyCategorySeconds = <String, int>{};
    final weeklyCategoryCounts = <String, int>{};
    final monthlyCategorySeconds = <String, int>{};
    final monthlyCategoryCounts = <String, int>{};
    final secondsByLocalDay = <DateTime, int>{};

    var todaySeconds = 0;
    var todayCount = 0;
    var weekSeconds = 0;
    var weekCount = 0;
    var previousWeekSeconds = 0;
    var monthSeconds = 0;
    var monthCount = 0;
    var previousMonthSeconds = 0;
    var totalSeconds = 0;
    var totalSessions = 0;

    for (final record in records) {
      if (record.mode.isBreak || record.durationSeconds <= 0) continue;
      final seconds = record.durationSeconds;
      final completedLocal = record.completedAtUtc.toLocal();
      final completedDay = _localDate(completedLocal);

      totalSessions++;
      totalSeconds += seconds;
      secondsByLocalDay[completedDay] = (secondsByLocalDay[completedDay] ?? 0) + seconds;

      if (completedDay == today) {
        todaySeconds += seconds;
        todayCount++;
      }

      if (!completedDay.isBefore(weekStart) && completedDay.isBefore(weekEnd)) {
        final index = completedLocal.weekday - 1;
        dailySeconds[index] += seconds;
        dailyCounts[index]++;
        weekSeconds += seconds;
        weekCount++;
        modeSeconds[record.mode] = (modeSeconds[record.mode] ?? 0) + seconds;
        modeCounts[record.mode] = (modeCounts[record.mode] ?? 0) + 1;
        final category = _categoryFor(record);
        weeklyCategorySeconds[category] = (weeklyCategorySeconds[category] ?? 0) + seconds;
        weeklyCategoryCounts[category] = (weeklyCategoryCounts[category] ?? 0) + 1;
      }

      if (!completedDay.isBefore(previousWeekStart) && completedDay.isBefore(weekStart)) {
        previousWeekSeconds += seconds;
      }

      if (!completedDay.isBefore(monthStart) && completedDay.isBefore(nextMonthStart)) {
        final index = completedDay.day - 1;
        if (index >= 0 && index < monthDaysElapsed) {
          monthlySeconds[index] += seconds;
          monthlyCounts[index]++;
        }
        monthSeconds += seconds;
        monthCount++;
        final category = _categoryFor(record);
        monthlyCategorySeconds[category] = (monthlyCategorySeconds[category] ?? 0) + seconds;
        monthlyCategoryCounts[category] = (monthlyCategoryCounts[category] ?? 0) + 1;
      }

      if (!completedDay.isBefore(previousMonthStart) && completedDay.isBefore(previousMonthEnd)) {
        previousMonthSeconds += seconds;
      }
    }

    final dailyBreakdown = List<FocusAnalyticsDay>.generate(
      7,
      (i) => FocusAnalyticsDay(
        date: DateTime(weekStart.year, weekStart.month, weekStart.day + i),
        focusSeconds: dailySeconds[i],
        completedSessions: dailyCounts[i],
      ),
      growable: false,
    );
    final monthlyBreakdown = List<FocusAnalyticsDay>.generate(
      monthDaysElapsed,
      (i) => FocusAnalyticsDay(
        date: DateTime(today.year, today.month, i + 1),
        focusSeconds: monthlySeconds[i],
        completedSessions: monthlyCounts[i],
      ),
      growable: false,
    );
    final modeBreakdown = FocusMode.values
        .where((mode) => !mode.isBreak)
        .map((mode) => FocusModeAnalytics(
              mode: mode,
              focusSeconds: modeSeconds[mode] ?? 0,
              completedSessions: modeCounts[mode] ?? 0,
            ))
        .toList(growable: false);
    final currentStreak = _calculateCurrentStreak(secondsByLocalDay, today);
    final bestStreak = _calculateBestStreak(secondsByLocalDay);

    return FocusAnalyticsSummary(
      todayFocusSeconds: todaySeconds,
      todaySessions: todayCount,
      weekFocusSeconds: weekSeconds,
      weekSessions: weekCount,
      previousWeekFocusSeconds: previousWeekSeconds,
      monthFocusSeconds: monthSeconds,
      monthSessions: monthCount,
      previousMonthPeriodFocusSeconds: previousMonthSeconds,
      totalSessions: totalSessions,
      totalFocusSeconds: totalSeconds,
      totalXp: totalSeconds ~/ _secondsPerMinute,
      todayXp: todaySeconds ~/ _secondsPerMinute,
      currentStreakDays: currentStreak,
      bestStreakDays: bestStreak,
      dailyBreakdown: dailyBreakdown,
      monthlyBreakdown: monthlyBreakdown,
      weeklyCategories: _buildCategories(weeklyCategorySeconds, weeklyCategoryCounts),
      monthlyCategories: _buildCategories(monthlyCategorySeconds, monthlyCategoryCounts),
      modeBreakdown: modeBreakdown,
      achievements: _buildAchievements(
        totalSessions: totalSessions,
        totalFocusSeconds: totalSeconds,
        bestStreakDays: bestStreak,
      ),
    );
  }

  static String _categoryFor(FocusSessionRecord record) {
    final category = record.taskCategory?.trim();
    return category == null || category.isEmpty ? 'Uncategorised' : category;
  }

  static List<FocusAnalyticsCategory> _buildCategories(
    Map<String, int> seconds,
    Map<String, int> counts,
  ) {
    final total = seconds.values.fold<int>(0, (sum, value) => sum + value);
    if (total == 0) return const <FocusAnalyticsCategory>[];
    final names = seconds.keys.toList()
      ..sort((a, b) {
        final bySeconds = seconds[b]!.compareTo(seconds[a]!);
        return bySeconds == 0 ? a.compareTo(b) : bySeconds;
      });
    return names.map((name) => FocusAnalyticsCategory(
      name: name,
      focusSeconds: seconds[name]!,
      completedSessions: counts[name] ?? 0,
      share: seconds[name]! / total,
    )).toList(growable: false);
  }

  static int percentChange(int current, int previous) {
    if (previous == 0) return current == 0 ? 0 : 100;
    return (((current - previous) / previous) * 100).round();
  }

  static List<FocusAchievement> _buildAchievements({
    required int totalSessions,
    required int totalFocusSeconds,
    required int bestStreakDays,
  }) {
    FocusAchievement make({
      required String id,
      required String title,
      required String description,
      required int current,
      required int target,
      required String progressLabel,
    }) => FocusAchievement(
      id: id,
      title: title,
      description: description,
      progress: (current / target).clamp(0.0, 1.0).toDouble(),
      progressLabel: progressLabel,
      isUnlocked: current >= target,
    );

    final totalMinutes = totalFocusSeconds ~/ _secondsPerMinute;
    return <FocusAchievement>[
      make(id: 'first_focus', title: 'First Focus', description: 'Finish your first focus session.', current: totalSessions, target: 1, progressLabel: '$totalSessions / 1 session'),
      make(id: 'one_hour', title: 'Hour of Focus', description: 'Accumulate one hour of completed focus time.', current: totalFocusSeconds, target: 3600, progressLabel: '$totalMinutes / 60 min'),
      make(id: 'five_sessions', title: 'Five Sessions', description: 'Complete five focus sessions.', current: totalSessions, target: 5, progressLabel: '$totalSessions / 5 sessions'),
      make(id: 'three_day_rhythm', title: 'Three-Day Rhythm', description: 'Qualify three local days in a row.', current: bestStreakDays, target: 3, progressLabel: '$bestStreakDays / 3 days'),
      make(id: 'ten_hours', title: 'Ten-Hour Club', description: 'Accumulate ten hours of completed focus time.', current: totalFocusSeconds, target: 36000, progressLabel: '$totalMinutes / 600 min'),
    ];
  }

  static DateTime _localDate(DateTime value) => DateTime(value.year, value.month, value.day);

  static int _calculateCurrentStreak(Map<DateTime, int> secondsByDay, DateTime today) {
    DateTime? anchor;
    if ((secondsByDay[today] ?? 0) >= _streakThresholdSeconds) {
      anchor = today;
    } else {
      final yesterday = DateTime(today.year, today.month, today.day - 1);
      if ((secondsByDay[yesterday] ?? 0) >= _streakThresholdSeconds) anchor = yesterday;
    }
    if (anchor == null) return 0;
    var streak = 0;
    var cursor = anchor;
    while ((secondsByDay[cursor] ?? 0) >= _streakThresholdSeconds) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  static int _calculateBestStreak(Map<DateTime, int> secondsByDay) {
    final days = secondsByDay.entries
        .where((entry) => entry.value >= _streakThresholdSeconds)
        .map((entry) => entry.key)
        .toList()
      ..sort();
    var best = 0;
    var current = 0;
    DateTime? previous;
    for (final day in days) {
      if (previous == null || !_isNextDay(previous, day)) {
        current = 1;
      } else {
        current++;
      }
      if (current > best) best = current;
      previous = day;
    }
    return best;
  }

  static bool _isNextDay(DateTime earlier, DateTime later) {
    final start = DateTime.utc(earlier.year, earlier.month, earlier.day);
    final end = DateTime.utc(later.year, later.month, later.day);
    return end.difference(start).inDays == 1;
  }
}
