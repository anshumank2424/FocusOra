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

  test('active snapshot round-trips task and note metadata', () {
    final snapshot = FocusSessionSnapshot(
      mode: FocusMode.deepFocus,
      durationSeconds: 3000,
      remainingSeconds: 1800,
      elapsedSeconds: 1200,
      isRunning: false,
      sessionStartedAtUtc: DateTime.utc(2026, 12, 3, 12),
      runStartedAtUtc: null,
      countdownEndsAtUtc: null,
      taskId: 12,
      taskTitle: 'Math problem set',
      taskCategory: 'Homework',
      note: 'Revise quadratic inequalities.',
    );

    final restored = FocusSessionSnapshot.fromDatabaseMap(
      snapshot.toDatabaseMap(),
    );

    expect(restored.taskId, 12);
    expect(restored.taskTitle, 'Math problem set');
    expect(restored.taskCategory, 'Homework');
    expect(restored.note, 'Revise quadratic inequalities.');
    expect(restored.elapsedSeconds, 1200);
    expect(restored.remainingSeconds, 1800);
  });

  test('completed session record round-trips task and note metadata', () {
    final record = FocusSessionRecord(
      id: 5,
      mode: FocusMode.pomodoro,
      startedAtUtc: DateTime.utc(2026, 12, 3, 10),
      completedAtUtc: DateTime.utc(2026, 12, 3, 10, 25),
      durationSeconds: 1500,
      targetDurationSeconds: 1500,
      taskId: 3,
      taskTitle: 'Read Chapter 4',
      taskCategory: 'Reading',
      note: 'Summarize the main argument.',
    );

    final restored = FocusSessionRecord.fromDatabaseMap(
      record.toDatabaseMap(),
    );

    expect(restored.id, 5);
    expect(restored.taskId, 3);
    expect(restored.taskTitle, 'Read Chapter 4');
    expect(restored.taskCategory, 'Reading');
    expect(restored.note, 'Summarize the main argument.');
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
