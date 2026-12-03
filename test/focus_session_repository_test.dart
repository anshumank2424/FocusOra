import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';

void main() {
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
}
