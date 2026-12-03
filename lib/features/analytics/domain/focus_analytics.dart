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
    required this.dailyBreakdown,
    required this.modeBreakdown,
  });

  final int todayFocusSeconds;
  final int todaySessions;
  final int weekFocusSeconds;
  final int weekSessions;
  final List<FocusAnalyticsDay> dailyBreakdown;
  final List<FocusModeAnalytics> modeBreakdown;
}

abstract final class FocusAnalyticsCalculator {
  static FocusAnalyticsSummary calculate(
    List<FocusSessionRecord> records, {
    required DateTime now,
  }) {
    final today = DateTime(now.year, now.month, now.day);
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

    var todaySeconds = 0;
    var todayCount = 0;
    var weekSeconds = 0;
    var weekCount = 0;

    for (final record in records) {
      final completedLocal = record.completedAtUtc.toLocal();
      final completedDay = DateTime(
        completedLocal.year,
        completedLocal.month,
        completedLocal.day,
      );
      if (completedDay.isBefore(weekStart) ||
          !completedDay.isBefore(weekEnd)) {
        continue;
      }

      final dayIndex = completedLocal.weekday - 1;
      final seconds = record.durationSeconds;
      dailySeconds[dayIndex] += seconds;
      dailyCounts[dayIndex] += 1;
      modeSeconds[record.mode] = modeSeconds[record.mode]! + seconds;
      modeCounts[record.mode] = modeCounts[record.mode]! + 1;
      weekSeconds += seconds;
      weekCount += 1;

      if (completedDay == today) {
        todaySeconds += seconds;
        todayCount += 1;
      }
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

    return FocusAnalyticsSummary(
      todayFocusSeconds: todaySeconds,
      todaySessions: todayCount,
      weekFocusSeconds: weekSeconds,
      weekSessions: weekCount,
      dailyBreakdown: dailyBreakdown,
      modeBreakdown: modeBreakdown,
    );
  }
}
