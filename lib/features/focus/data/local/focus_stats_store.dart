import 'package:shared_preferences/shared_preferences.dart';

class FocusStats {
  const FocusStats({
    required this.completedSessions,
    required this.totalFocusMinutes,
    required this.xpPoints,
    required this.currentStreak,
  });

  const FocusStats.empty()
      : completedSessions = 0,
        totalFocusMinutes = 0,
        xpPoints = 0,
        currentStreak = 0;

  final int completedSessions;
  final int totalFocusMinutes;
  final int xpPoints;
  final int currentStreak;
}

class FocusStatsStore {
  FocusStatsStore._();

  static const _completedSessionsKey = 'focus_completed_sessions';
  static const _totalFocusMinutesKey = 'focus_total_minutes';
  static const _xpPointsKey = 'focus_xp_points';
  static const _currentStreakKey = 'focus_current_streak';
  static const _lastCompletedDayKey = 'focus_last_completed_day';

  static Future<FocusStats> load() async {
    final preferences = await SharedPreferences.getInstance();

    final now = DateTime.now();
    final today = _dayKey(now);
    final yesterday = _dayKey(
      DateTime(now.year, now.month, now.day)
          .subtract(const Duration(days: 1)),
    );
    final lastCompletedDay = preferences.getString(_lastCompletedDayKey);
    final savedStreak = preferences.getInt(_currentStreakKey) ?? 0;
    final currentStreak =
        lastCompletedDay == today || lastCompletedDay == yesterday
            ? savedStreak
            : 0;

    return FocusStats(
      completedSessions: preferences.getInt(_completedSessionsKey) ?? 0,
      totalFocusMinutes: preferences.getInt(_totalFocusMinutesKey) ?? 0,
      xpPoints: preferences.getInt(_xpPointsKey) ?? 0,
      currentStreak: currentStreak,
    );
  }

  static Future<FocusStats> recordSession({
    required FocusStats current,
    required int minutes,
    DateTime? completedAt,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final now = completedAt ?? DateTime.now();
    final today = _dayKey(now);
    final yesterday = _dayKey(DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 1)));
    final lastCompletedDay = preferences.getString(_lastCompletedDayKey);

    var nextStreak = current.currentStreak;
    if (lastCompletedDay != today) {
      nextStreak = lastCompletedDay == yesterday ? nextStreak + 1 : 1;
    }

    final safeMinutes = minutes < 1 ? 1 : minutes;
    final updated = FocusStats(
      completedSessions: current.completedSessions + 1,
      totalFocusMinutes: current.totalFocusMinutes + safeMinutes,
      xpPoints: current.xpPoints + safeMinutes,
      currentStreak: nextStreak,
    );

    await preferences.setInt(
      _completedSessionsKey,
      updated.completedSessions,
    );
    await preferences.setInt(_totalFocusMinutesKey, updated.totalFocusMinutes);
    await preferences.setInt(_xpPointsKey, updated.xpPoints);
    await preferences.setInt(_currentStreakKey, updated.currentStreak);
    await preferences.setString(_lastCompletedDayKey, today);

    return updated;
  }

  static String _dayKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}
