import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/analytics/domain/focus_analytics.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';

void main() {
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

    test('returns zero totals for an empty week', () {
      final summary = FocusAnalyticsCalculator.calculate(
        const <FocusSessionRecord>[],
        now: DateTime(2026, 12, 3, 17),
      );

      expect(summary.todayFocusSeconds, 0);
      expect(summary.todaySessions, 0);
      expect(summary.weekFocusSeconds, 0);
      expect(summary.weekSessions, 0);
      expect(summary.dailyBreakdown, hasLength(7));
      expect(summary.dailyBreakdown.every((day) => day.focusSeconds == 0), isTrue);
    });
  });
}

FocusSessionRecord _record({
  required FocusMode mode,
  required DateTime completedAt,
  required int seconds,
}) {
  final completedUtc = completedAt.toUtc();
  return FocusSessionRecord(
    mode: mode,
    startedAtUtc: completedUtc.subtract(Duration(seconds: seconds)),
    completedAtUtc: completedUtc,
    durationSeconds: seconds,
    targetDurationSeconds:
        mode.isCountdown ? mode.defaultDurationSeconds : 0,
  );
}
