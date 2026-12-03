import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';

void main() {

  test('lifetime session list is not limited to the recent history page size', () async {
    final repository = InMemoryFocusSessionRepository();
    final start = DateTime.utc(2026, 1, 1);
    for (var index = 0; index < 75; index++) {
      final completed = start.add(Duration(minutes: index + 1));
      await repository.completeSession(
        FocusSessionRecord(
          mode: FocusMode.pomodoro,
          startedAtUtc: completed.subtract(const Duration(minutes: 25)),
          completedAtUtc: completed,
          durationSeconds: 25 * 60,
          targetDurationSeconds: 25 * 60,
        ),
      );
    }

    expect(await repository.getRecentSessions(), hasLength(50));
    expect(await repository.getAllCompletedSessions(), hasLength(75));
  });

  test('repository returns recent completed sessions newest first', () async {
    final repository = InMemoryFocusSessionRepository();
    final earlier = DateTime.utc(2026, 12, 3, 9);
    final later = DateTime.utc(2026, 12, 3, 10);

    await repository.completeSession(
      FocusSessionRecord(
        mode: FocusMode.pomodoro,
        startedAtUtc: earlier,
        completedAtUtc: earlier.add(const Duration(minutes: 25)),
        durationSeconds: 1500,
        targetDurationSeconds: 1500,
      ),
    );
    await repository.completeSession(
      FocusSessionRecord(
        mode: FocusMode.stopwatch,
        startedAtUtc: later,
        completedAtUtc: later.add(const Duration(minutes: 12)),
        durationSeconds: 720,
        targetDurationSeconds: 0,
      ),
    );

    final records = await repository.getRecentSessions();
    expect(records, hasLength(2));
    expect(records.first.mode, FocusMode.stopwatch);
    expect(records.last.mode, FocusMode.pomodoro);
  });

  test('date-range query includes its start and excludes its end', () async {
    final repository = InMemoryFocusSessionRepository();
    final start = DateTime.utc(2026, 12, 1);
    final end = DateTime.utc(2026, 12, 8);
    final moments = <DateTime>[
      start.subtract(const Duration(microseconds: 1)),
      start,
      DateTime.utc(2026, 12, 4),
      end,
    ];

    for (final moment in moments) {
      await repository.completeSession(
        FocusSessionRecord(
          mode: FocusMode.pomodoro,
          startedAtUtc: moment.subtract(const Duration(minutes: 25)),
          completedAtUtc: moment,
          durationSeconds: 1500,
          targetDurationSeconds: 1500,
        ),
      );
    }

    final records = await repository.getSessionsBetween(
      startUtc: start,
      endUtc: end,
    );

    expect(records, hasLength(2));
    expect(records.first.completedAtUtc, start);
    expect(records.last.completedAtUtc, DateTime.utc(2026, 12, 4));
  });
}
