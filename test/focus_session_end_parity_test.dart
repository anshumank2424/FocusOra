import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:focusora/features/focus/application/focus_session_end_policy.dart';
import 'package:focusora/features/focus/application/session_action_handler.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';

final startedAt = DateTime.utc(2026, 12, 26, 8);

void main() {
  test('one policy classifies empty countdown, empty stopwatch and partial work', () {
    expect(
      focusSessionEndDisposition(
        mode: FocusMode.pomodoro,
        elapsedSeconds: 0,
      ),
      FocusSessionEndDisposition.discardEmptyCountdown,
    );
    expect(
      focusSessionEndDisposition(
        mode: FocusMode.stopwatch,
        elapsedSeconds: 0,
      ),
      FocusSessionEndDisposition.keepEmptyStopwatch,
    );
    expect(
      focusSessionEndDisposition(
        mode: FocusMode.pomodoro,
        elapsedSeconds: 45,
      ),
      FocusSessionEndDisposition.savePartial,
    );
    expect(
      focusSessionEndDisposition(
        mode: FocusMode.stopwatch,
        elapsedSeconds: 45,
      ),
      FocusSessionEndDisposition.savePartial,
    );
  });

  test('notification Stop and foreground End Session save identical partial focus', () async {
    await _expectForegroundAndNotificationStopMatch(
      mode: FocusMode.pomodoro,
      elapsedSeconds: 300,
      now: startedAt.add(const Duration(minutes: 5)),
    );
    await _expectForegroundAndNotificationStopMatch(
      mode: FocusMode.stopwatch,
      elapsedSeconds: 75,
      now: startedAt.add(const Duration(seconds: 75)),
    );
  });

  test('notification Stop and foreground End Session both discard empty countdowns', () async {
    await _expectForegroundAndNotificationStopMatch(
      mode: FocusMode.pomodoro,
      elapsedSeconds: 0,
      now: startedAt,
    );
  });

  test('notification Stop and foreground End Session both retain empty stopwatches', () async {
    await _expectForegroundAndNotificationStopMatch(
      mode: FocusMode.stopwatch,
      elapsedSeconds: 0,
      now: startedAt,
    );
  });
}

Future<void> _expectForegroundAndNotificationStopMatch({
  required FocusMode mode,
  required int elapsedSeconds,
  required DateTime now,
}) async {
  final durationSeconds = mode.defaultDurationSeconds;
  final snapshot = FocusSessionSnapshot(
    mode: mode,
    durationSeconds: durationSeconds,
    remainingSeconds: mode.isCountdown
        ? durationSeconds - elapsedSeconds
        : 0,
    elapsedSeconds: mode.isCountdown ? elapsedSeconds : 0,
    isRunning: true,
    sessionStartedAtUtc: startedAt,
    runStartedAtUtc: startedAt,
    countdownEndsAtUtc: mode.isCountdown
        ? startedAt.add(Duration(seconds: durationSeconds))
        : null,
  );

  final foregroundRepository = InMemoryFocusSessionRepository();
  await foregroundRepository.saveActiveSnapshot(snapshot);
  final foregroundContainer = ProviderContainer(
    overrides: [
      focusClockProvider.overrideWith((ref) => () => now),
      focusSessionRepositoryProvider.overrideWithValue(foregroundRepository),
      initialFocusSessionSnapshotProvider.overrideWithValue(snapshot),
    ],
  );
  addTearDown(foregroundContainer.dispose);

  final foreground = foregroundContainer.read(focusSessionProvider.notifier);
  await foreground.endSession();

  final notificationRepository = InMemoryFocusSessionRepository();
  await notificationRepository.saveActiveSnapshot(snapshot);
  final notificationHandler = SessionActionHandler(
    repository: notificationRepository,
    notifications: NoopSessionActionNotificationService(),
    clock: () => now,
    logger: (_, _, _) {},
  );
  await notificationHandler.stop(
    expectedSessionStartedAtUtc: startedAt,
  );

  final foregroundRecords = await foregroundRepository.getRecentSessions();
  final notificationRecords = await notificationRepository.getRecentSessions();

  expect(notificationRecords.length, foregroundRecords.length);
  if (foregroundRecords.isNotEmpty) {
    final foregroundRecord = foregroundRecords.single;
    final notificationRecord = notificationRecords.single;
    expect(notificationRecord.mode, foregroundRecord.mode);
    expect(notificationRecord.startedAtUtc, foregroundRecord.startedAtUtc);
    expect(notificationRecord.completedAtUtc, foregroundRecord.completedAtUtc);
    expect(notificationRecord.durationSeconds, foregroundRecord.durationSeconds);
    expect(
      notificationRecord.targetDurationSeconds,
      foregroundRecord.targetDurationSeconds,
    );
  }

  final foregroundActive = await foregroundRepository.getActiveSnapshot();
  final notificationActive = await notificationRepository.getActiveSnapshot();
  expect(foregroundActive?.isRunning, notificationActive?.isRunning);
  expect(foregroundActive?.remainingSeconds, notificationActive?.remainingSeconds);
}
