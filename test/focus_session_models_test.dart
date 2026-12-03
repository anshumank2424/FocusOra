import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';

void main() {
  test('Pomodoro cycle uses the reference default durations', () {
    expect(FocusMode.pomodoro.defaultDurationSeconds, 25 * 60);
    expect(FocusMode.shortBreak.defaultDurationSeconds, 5 * 60);
    expect(FocusMode.longBreak.defaultDurationSeconds, 15 * 60);
    expect(FocusMode.pomodoro.isBreak, isFalse);
    expect(FocusMode.shortBreak.isBreak, isTrue);
    expect(FocusMode.longBreak.isBreak, isTrue);
  });

  test('active snapshot round-trips through its database map', () {
    final startedAt = DateTime.utc(2026, 12, 3, 10);
    final runStartedAt = DateTime.utc(2026, 12, 3, 10, 5);
    final endAt = DateTime.utc(2026, 12, 3, 10, 25);
    final snapshot = FocusSessionSnapshot(
      mode: FocusMode.pomodoro,
      durationSeconds: 1500,
      remainingSeconds: 1200,
      elapsedSeconds: 300,
      isRunning: true,
      sessionStartedAtUtc: startedAt,
      runStartedAtUtc: runStartedAt,
      countdownEndsAtUtc: endAt,
    );

    final restored = FocusSessionSnapshot.fromDatabaseMap(
      snapshot.toDatabaseMap(),
    );

    expect(restored.mode, FocusMode.pomodoro);
    expect(restored.durationSeconds, 1500);
    expect(restored.remainingSeconds, 1200);
    expect(restored.elapsedSeconds, 300);
    expect(restored.isRunning, isTrue);
    expect(restored.sessionStartedAtUtc, startedAt);
    expect(restored.runStartedAtUtc, runStartedAt);
    expect(restored.countdownEndsAtUtc, endAt);
  });

  test('completed session record round-trips through its database map', () {
    final startedAt = DateTime.utc(2026, 12, 3, 10);
    final completedAt = DateTime.utc(2026, 12, 3, 10, 25);
    final record = FocusSessionRecord(
      id: 42,
      mode: FocusMode.pomodoro,
      startedAtUtc: startedAt,
      completedAtUtc: completedAt,
      durationSeconds: 1500,
      targetDurationSeconds: 1500,
    );

    final restored = FocusSessionRecord.fromDatabaseMap(
      record.toDatabaseMap(),
    );

    expect(restored.id, 42);
    expect(restored.mode, FocusMode.pomodoro);
    expect(restored.startedAtUtc, startedAt);
    expect(restored.completedAtUtc, completedAt);
    expect(restored.durationSeconds, 1500);
    expect(restored.targetDurationSeconds, 1500);
  });
}
