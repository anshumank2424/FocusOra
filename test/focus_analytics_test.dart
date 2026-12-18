import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/analytics/domain/focus_analytics.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';

void main() {

  test('builds month-to-date bars and category shares from saved sessions', () {
    final now = DateTime.utc(2026, 12, 3, 18);
    final records = <FocusSessionRecord>[
      FocusSessionRecord(
        mode: FocusMode.pomodoro,
        startedAtUtc: DateTime.utc(2026, 11, 2, 9),
        completedAtUtc: DateTime.utc(2026, 11, 2, 9, 30),
        durationSeconds: 10 * 60,
        targetDurationSeconds: 25 * 60,
        taskCategory: 'Reading',
      ),
      FocusSessionRecord(
        mode: FocusMode.deepFocus,
        startedAtUtc: DateTime.utc(2026, 12, 2, 10),
        completedAtUtc: DateTime.utc(2026, 12, 2, 10, 40),
        durationSeconds: 40 * 60,
        targetDurationSeconds: 50 * 60,
        taskCategory: 'Study',
      ),
      FocusSessionRecord(
        mode: FocusMode.pomodoro,
        startedAtUtc: DateTime.utc(2026, 12, 3, 13),
        completedAtUtc: DateTime.utc(2026, 12, 3, 13, 20),
        durationSeconds: 20 * 60,
        targetDurationSeconds: 25 * 60,
        taskCategory: 'Homework',
      ),
      FocusSessionRecord(
        mode: FocusMode.shortBreak,
        startedAtUtc: DateTime.utc(2026, 12, 3, 14),
        completedAtUtc: DateTime.utc(2026, 12, 3, 14, 5),
        durationSeconds: 5 * 60,
        targetDurationSeconds: 5 * 60,
        taskCategory: 'Break',
      ),
    ];

    final summary = FocusAnalyticsCalculator.calculate(records, now: now);

    expect(summary.monthFocusSeconds, 60 * 60);
    expect(summary.monthSessions, 2);
    expect(summary.previousMonthPeriodFocusSeconds, 10 * 60);
    expect(summary.monthlyBreakdown, hasLength(3));
    expect(summary.monthlyBreakdown[1].focusSeconds, 40 * 60);
    expect(summary.monthlyBreakdown[2].focusSeconds, 20 * 60);
    expect(summary.weeklyCategories.map((item) => item.name).toSet(),
        <String>{'Study', 'Homework'});
    expect(summary.monthlyCategories, hasLength(2));
    expect(summary.monthlyCategories.first.name, 'Study');
    expect(summary.monthlyCategories.first.share, closeTo(2 / 3, 0.001));
    expect(summary.monthlyCategories.last.name, 'Homework');
    expect(summary.monthlyCategories.last.share, closeTo(1 / 3, 0.001));
    expect(summary.totalSessions, 3);
    expect(summary.totalFocusSeconds, 70 * 60);
  });


  test('builds accurate Day, Week, Month and Year analytics from completed sessions', () {
    final now = DateTime(2026, 12, 10, 18);
    final records = <FocusSessionRecord>[
      _record(
        mode: FocusMode.pomodoro,
        completedAt: DateTime(2026, 12, 10, 12),
        seconds: 10 * 60,
        taskCategory: 'Pomodoro',
      ),
      _record(
        mode: FocusMode.deepFocus,
        completedAt: DateTime(2026, 12, 5, 12),
        seconds: 20 * 60,
        taskCategory: 'Deep Focus',
      ),
      _record(
        mode: FocusMode.custom,
        completedAt: DateTime(2026, 12, 3, 12),
        seconds: 30 * 60,
      ),
      _record(
        mode: FocusMode.pomodoro,
        completedAt: DateTime(2026, 10, 20, 12),
        seconds: 15 * 60,
      ),
      _record(
        mode: FocusMode.stopwatch,
        completedAt: DateTime(2026, 8, 10, 12),
        seconds: 25 * 60,
      ),
      _record(
        mode: FocusMode.pomodoro,
        completedAt: DateTime(2025, 6, 15, 12),
        seconds: 40 * 60,
      ),
      _record(
        mode: FocusMode.shortBreak,
        completedAt: DateTime(2026, 12, 10, 13),
        seconds: 5 * 60,
      ),
    ];

    final summary = FocusAnalyticsCalculator.calculate(records, now: now);
    final oneDay = summary.periodSummaries[1]!;
    expect(oneDay.days, 1);
    expect(oneDay.completedSessions, 1);
    expect(oneDay.focusSeconds, 10 * 60);

    final sevenDays = summary.periodSummaries[7]!;
    final thirtyDays = summary.periodSummaries[30]!;
    final ninetyDays = summary.periodSummaries[90]!;
    final oneYear = summary.periodSummaries[365]!;

    expect(sevenDays.focusSeconds, 30 * 60);
    expect(sevenDays.previousFocusSeconds, 30 * 60);
    expect(sevenDays.completedSessions, 2);
    expect(sevenDays.xpEarned, 30);
    expect(sevenDays.trendBuckets, hasLength(7));

    expect(thirtyDays.focusSeconds, 60 * 60);
    expect(thirtyDays.previousFocusSeconds, 15 * 60);
    expect(thirtyDays.completedSessions, 3);
    expect(thirtyDays.trendBuckets, hasLength(30));

    expect(ninetyDays.focusSeconds, 75 * 60);
    expect(ninetyDays.previousFocusSeconds, 25 * 60);
    expect(ninetyDays.completedSessions, 4);
    expect(ninetyDays.trendBuckets, hasLength(13));

    expect(oneYear.focusSeconds, 100 * 60);
    expect(oneYear.previousFocusSeconds, 40 * 60);
    expect(oneYear.completedSessions, 5);
    expect(oneYear.trendBuckets, hasLength(13));

    expect(
      sevenDays.categories.map((item) => item.name).toSet(),
      <String>{'Pomodoro', 'Deep Focus'},
    );
  });

  test('clamps previous-month comparison to the previous month length', () {
    final now = DateTime(2027, 3, 31, 18);
    final records = <FocusSessionRecord>[
      _record(
        mode: FocusMode.pomodoro,
        completedAt: DateTime(2027, 2, 28, 12),
        seconds: 1500,
      ),
      _record(
        mode: FocusMode.pomodoro,
        completedAt: DateTime(2027, 3, 1, 12),
        seconds: 3000,
      ),
    ];

    final summary = FocusAnalyticsCalculator.calculate(records, now: now);

    expect(summary.previousMonthPeriodFocusSeconds, 1500);
    expect(summary.monthFocusSeconds, 3000);
  });

  test('excludes short and long breaks from focus totals and XP', () {
    final now = DateTime.utc(2026, 12, 3, 18);
    final records = <FocusSessionRecord>[
      FocusSessionRecord(
        mode: FocusMode.pomodoro,
        startedAtUtc: now.subtract(const Duration(minutes: 25)),
        completedAtUtc: now.subtract(const Duration(minutes: 25)),
        durationSeconds: 25 * 60,
        targetDurationSeconds: 25 * 60,
      ),
      FocusSessionRecord(
        mode: FocusMode.shortBreak,
        startedAtUtc: now.subtract(const Duration(minutes: 6)),
        completedAtUtc: now.subtract(const Duration(minutes: 6)),
        durationSeconds: 5 * 60,
        targetDurationSeconds: 5 * 60,
      ),
      FocusSessionRecord(
        mode: FocusMode.longBreak,
        startedAtUtc: now.subtract(const Duration(minutes: 16)),
        completedAtUtc: now.subtract(const Duration(minutes: 16)),
        durationSeconds: 15 * 60,
        targetDurationSeconds: 15 * 60,
      ),
    ];

    final summary = FocusAnalyticsCalculator.calculate(records, now: now);

    expect(summary.todayFocusSeconds, 25 * 60);
    expect(summary.todaySessions, 1);
    expect(summary.totalFocusSeconds, 25 * 60);
    expect(summary.totalSessions, 1);
    expect(summary.totalXp, 25);
    expect(
      summary.modeBreakdown
          .where((mode) => mode.mode.isBreak)
          .every((mode) => mode.focusSeconds == 0 && mode.completedSessions == 0),
      isTrue,
    );
  });

  group('FocusAnalyticsCalculator', () {
    test('calculates today, week, day and mode totals from completed sessions', () {
      final now = DateTime(2026, 12, 3, 17);
      final records = <FocusSessionRecord>[
        _record(
          mode: FocusMode.pomodoro,
          completedAt: DateTime(2026, 12, 3, 10),
          seconds: 1500,
        ),
        _record(
          mode: FocusMode.stopwatch,
          completedAt: DateTime(2026, 12, 3, 13),
          seconds: 600,
        ),
        _record(
          mode: FocusMode.deepFocus,
          completedAt: DateTime(2026, 11, 30, 20),
          seconds: 1800,
        ),
        _record(
          mode: FocusMode.custom,
          completedAt: DateTime(2026, 11, 29, 20),
          seconds: 3600,
        ),
      ];

      final summary = FocusAnalyticsCalculator.calculate(records, now: now);

      expect(summary.todayFocusSeconds, 2100);
      expect(summary.todaySessions, 2);
      expect(summary.weekFocusSeconds, 3900);
      expect(summary.weekSessions, 3);
      expect(summary.totalFocusSeconds, 7500);
      expect(summary.totalXp, 125);
      expect(summary.todayXp, 35);
      expect(summary.currentStreakDays, 1);
      expect(summary.bestStreakDays, 2);
      expect(summary.totalSessions, 4);
      expect(summary.dailyBreakdown, hasLength(7));
      expect(summary.dailyBreakdown[0].shortLabel, 'Mon');
      expect(summary.dailyBreakdown[0].focusSeconds, 1800);
      expect(summary.dailyBreakdown[3].shortLabel, 'Thu');
      expect(summary.dailyBreakdown[3].focusSeconds, 2100);

      final pomodoro = summary.modeBreakdown
          .singleWhere((item) => item.mode == FocusMode.pomodoro);
      expect(pomodoro.focusSeconds, 1500);
      expect(pomodoro.completedSessions, 1);
    });

    test('returns zero progress and locked achievements for empty history', () {
      final summary = FocusAnalyticsCalculator.calculate(
        const <FocusSessionRecord>[],
        now: DateTime(2026, 12, 3, 17),
      );

      expect(summary.todayFocusSeconds, 0);
      expect(summary.todaySessions, 0);
      expect(summary.weekFocusSeconds, 0);
      expect(summary.weekSessions, 0);
      expect(summary.totalFocusSeconds, 0);
      expect(summary.totalXp, 0);
      expect(summary.todayXp, 0);
      expect(summary.currentStreakDays, 0);
      expect(summary.bestStreakDays, 0);
      expect(summary.totalSessions, 0);
      expect(summary.achievements, hasLength(5));
      expect(summary.achievements.every((item) => !item.isUnlocked), isTrue);
      expect(summary.achievements.every((item) => item.progress == 0), isTrue);
      expect(summary.dailyBreakdown, hasLength(7));
      expect(summary.dailyBreakdown.every((day) => day.focusSeconds == 0), isTrue);
    });

    test('awards XP cumulatively and counts consecutive qualifying local days', () {
      final now = DateTime(2026, 12, 3, 18);
      final records = <FocusSessionRecord>[
        _record(
          mode: FocusMode.pomodoro,
          completedAt: DateTime(2026, 12, 1, 12),
          seconds: 1500,
        ),
        _record(
          mode: FocusMode.deepFocus,
          completedAt: DateTime(2026, 12, 2, 12),
          seconds: 1500,
        ),
        _record(
          mode: FocusMode.custom,
          completedAt: DateTime(2026, 12, 3, 10),
          seconds: 600,
        ),
        _record(
          mode: FocusMode.stopwatch,
          completedAt: DateTime(2026, 12, 3, 11),
          seconds: 900,
        ),
      ];

      final summary = FocusAnalyticsCalculator.calculate(records, now: now);

      expect(summary.totalXp, 75);
      expect(summary.todayXp, 25);
      expect(summary.todayFocusSeconds, 1500);
      expect(summary.currentStreakDays, 3);
      expect(summary.bestStreakDays, 3);
      expect(
        summary.achievements.singleWhere((item) => item.id == 'first_focus').isUnlocked,
        isTrue,
      );
      expect(
        summary.achievements.singleWhere((item) => item.id == 'one_hour').isUnlocked,
        isTrue,
      );
      expect(
        summary.achievements.singleWhere((item) => item.id == 'five_sessions').isUnlocked,
        isFalse,
      );
      expect(
        summary.achievements.singleWhere((item) => item.id == 'three_day_rhythm').isUnlocked,
        isTrue,
      );
    });

    test('unlocks the ten-hour milestone from cumulative completed time', () {
      final summary = FocusAnalyticsCalculator.calculate(
        <FocusSessionRecord>[
          _record(
            mode: FocusMode.stopwatch,
            completedAt: DateTime(2026, 12, 3, 17),
            seconds: 10 * 60 * 60,
          ),
        ],
        now: DateTime(2026, 12, 3, 18),
      );

      expect(summary.totalXp, 600);
      expect(
        summary.achievements.singleWhere((item) => item.id == 'ten_hours').isUnlocked,
        isTrue,
      );
    });

    test('keeps yesterday streak active until today ends', () {
      final now = DateTime(2026, 12, 3, 8);
      final records = <FocusSessionRecord>[
        _record(
          mode: FocusMode.pomodoro,
          completedAt: DateTime(2026, 12, 1, 20),
          seconds: 1500,
        ),
        _record(
          mode: FocusMode.deepFocus,
          completedAt: DateTime(2026, 12, 2, 20),
          seconds: 1500,
        ),
      ];

      final summary = FocusAnalyticsCalculator.calculate(records, now: now);

      expect(summary.currentStreakDays, 2);
      expect(summary.bestStreakDays, 2);
      expect(summary.todayXp, 0);
    });

    test('does not qualify a streak day below 25 completed minutes', () {
      final summary = FocusAnalyticsCalculator.calculate(
        <FocusSessionRecord>[
          _record(
            mode: FocusMode.custom,
            completedAt: DateTime(2026, 12, 3, 17),
            seconds: 1499,
          ),
        ],
        now: DateTime(2026, 12, 3, 18),
      );

      expect(summary.currentStreakDays, 0);
      expect(summary.bestStreakDays, 0);
      expect(summary.totalXp, 24);
    });
  });
}

FocusSessionRecord _record({
  required FocusMode mode,
  required DateTime completedAt,
  required int seconds,
  String? taskCategory,
}) {
  final completedUtc = completedAt.toUtc();
  return FocusSessionRecord(
    mode: mode,
    startedAtUtc: completedUtc.subtract(Duration(seconds: seconds)),
    completedAtUtc: completedUtc,
    durationSeconds: seconds,
    targetDurationSeconds:
        mode.isCountdown ? mode.defaultDurationSeconds : 0,
    taskCategory: taskCategory,
  );
}
