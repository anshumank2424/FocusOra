import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/focus/application/focus_session_state.dart';
import 'package:focusora/features/focus/application/session_action_handler.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';

void main() {
  group('SessionActionHandler', () {
    final startedAt = DateTime.utc(2026, 12, 5, 9, 55);

    test('pause persists timestamp-calculated remaining time and static alert',
        () async {
      final now = DateTime.utc(2026, 12, 5, 10, 5);
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(_runningSnapshot(startedAt));
      final notifications = _FakeActionNotifications();
      final handler = _handler(repository, notifications, () => now);

      final paused = await handler.pause(
        expectedSessionStartedAtUtc: startedAt,
      );

      final saved = await repository.getActiveSnapshot();
      expect(paused?.isRunning, isFalse);
      expect(saved?.isRunning, isFalse);
      expect(saved?.remainingSeconds, 900);
      expect(saved?.elapsedSeconds, 600);
      expect(saved?.countdownEndsAtUtc, isNull);
      expect(notifications.cancelCount, 1);
      expect(notifications.paused, hasLength(1));
      expect(notifications.paused.single.remainingSeconds, 900);
      expect(notifications.running, isEmpty);
    });

    test('resume uses persisted remaining time and reschedules the end alert',
        () async {
      final now = DateTime.utc(2026, 12, 5, 10, 5);
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(
        _pausedSnapshot(startedAt, remaining: 600, elapsed: 900),
      );
      final notifications = _FakeActionNotifications();
      final handler = _handler(repository, notifications, () => now);

      final resumed = await handler.resume(
        expectedSessionStartedAtUtc: startedAt,
      );

      final saved = await repository.getActiveSnapshot();
      expect(resumed?.isRunning, isTrue);
      expect(saved?.isRunning, isTrue);
      expect(saved?.remainingSeconds, 600);
      expect(saved?.elapsedSeconds, 900);
      expect(saved?.countdownEndsAtUtc, now.add(const Duration(minutes: 10)));
      expect(saved?.runStartedAtUtc, now);
      expect(notifications.cancelCount, 1);
      expect(notifications.scheduled, hasLength(1));
      expect(notifications.running, hasLength(1));
    });

    test('repeated resume is idempotent and does not extend the deadline',
        () async {
      var now = DateTime.utc(2026, 12, 5, 10, 5);
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(
        _pausedSnapshot(startedAt, remaining: 600, elapsed: 900),
      );
      final notifications = _FakeActionNotifications();
      final handler = _handler(repository, notifications, () => now);

      await handler.resume(expectedSessionStartedAtUtc: startedAt);
      final afterFirstResume = await repository.getActiveSnapshot();
      now = now.add(const Duration(seconds: 40));
      await handler.resume(expectedSessionStartedAtUtc: startedAt);
      final afterSecondResume = await repository.getActiveSnapshot();

      expect(
        afterSecondResume?.countdownEndsAtUtc,
        afterFirstResume?.countdownEndsAtUtc,
      );
      expect(
        afterSecondResume?.runStartedAtUtc,
        afterFirstResume?.runStartedAtUtc,
      );
      expect(afterSecondResume?.remainingSeconds, 600);
      expect(notifications.scheduled, hasLength(2));
      expect(notifications.running, hasLength(2));
      expect(notifications.cancelCount, 2);
    });

    test('stop records the elapsed portion once and cancels notifications',
        () async {
      final now = DateTime.utc(2026, 12, 5, 10);
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(_runningSnapshot(startedAt));
      final notifications = _FakeActionNotifications();
      final handler = _handler(repository, notifications, () => now);

      final stopped = await handler.stop(
        expectedSessionStartedAtUtc: startedAt,
      );

      final records = await repository.getRecentSessions();
      expect(stopped?.isComplete, isTrue);
      expect(records, hasLength(1));
      expect(records.single.startedAtUtc, startedAt);
      expect(records.single.completedAtUtc, now);
      expect(records.single.durationSeconds, 300);
      expect(records.single.targetDurationSeconds, 1500);
      expect(await repository.getActiveSnapshot(), isNull);
      expect(notifications.cancelCount, 1);
      expect(notifications.completed, isEmpty);
    });

    test('stop with no active session only cancels notifications', () async {
      final repository = InMemoryFocusSessionRepository();
      final notifications = _FakeActionNotifications();
      final handler = _handler(
        repository,
        notifications,
        () => DateTime.utc(2026, 12, 5, 10),
      );

      final result = await handler.stop();

      expect(result, isNull);
      expect(await repository.getActiveSnapshot(), isNull);
      expect(await repository.getRecentSessions(), isEmpty);
      expect(notifications.cancelCount, 1);
      expect(notifications.running, isEmpty);
      expect(notifications.paused, isEmpty);
      expect(notifications.completed, isEmpty);
      expect(notifications.scheduled, isEmpty);
    });

    test('repeated pause is idempotent and only repairs the notification',
        () async {
      final now = DateTime.utc(2026, 12, 5, 10);
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(
        _pausedSnapshot(startedAt, remaining: 800, elapsed: 700),
      );
      final notifications = _FakeActionNotifications();
      final handler = _handler(repository, notifications, () => now);

      await handler.pause(expectedSessionStartedAtUtc: startedAt);
      final afterFirstPause = await repository.getActiveSnapshot();
      await handler.pause(expectedSessionStartedAtUtc: startedAt);
      final afterSecondPause = await repository.getActiveSnapshot();

      expect(afterSecondPause?.remainingSeconds, afterFirstPause?.remainingSeconds);
      expect(afterSecondPause?.elapsedSeconds, afterFirstPause?.elapsedSeconds);
      expect(notifications.paused, hasLength(2));
      expect(notifications.cancelCount, 2);
    });

    test('repeated stop after completion does not add a duplicate record',
        () async {
      final now = DateTime.utc(2026, 12, 5, 10);
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(_runningSnapshot(startedAt));
      final notifications = _FakeActionNotifications();
      final handler = _handler(repository, notifications, () => now);

      await handler.stop(expectedSessionStartedAtUtc: startedAt);
      await handler.stop(expectedSessionStartedAtUtc: startedAt);

      expect(await repository.getRecentSessions(), hasLength(1));
      expect(notifications.completed, isEmpty);
      expect(notifications.cancelCount, 2);
    });

    test('stale action after session ended restores completion without writing',
        () async {
      final now = DateTime.utc(2026, 12, 5, 10, 30);
      final repository = InMemoryFocusSessionRepository();
      await repository.completeSession(
        FocusSessionRecord(
          mode: FocusMode.pomodoro,
          startedAtUtc: startedAt,
          completedAtUtc: now,
          durationSeconds: 1500,
          targetDurationSeconds: 1500,
        ),
      );
      final notifications = _FakeActionNotifications();
      final handler = _handler(repository, notifications, () => now);

      await handler.stop(expectedSessionStartedAtUtc: startedAt);

      expect(await repository.getRecentSessions(), hasLength(1));
      expect(await repository.getActiveSnapshot(), isNull);
      expect(notifications.completed, isEmpty);
      expect(notifications.cancelCount, 1);
    });

    test('stale action cannot mutate a newer active session', () async {
      final now = DateTime.utc(2026, 12, 5, 10);
      final newerStart = DateTime.utc(2026, 12, 5, 10);
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(
        _runningSnapshot(newerStart, deadline: now.add(const Duration(minutes: 20))),
      );
      final notifications = _FakeActionNotifications();
      final handler = _handler(repository, notifications, () => now);

      await handler.pause(expectedSessionStartedAtUtc: startedAt);

      final stillRunning = await repository.getActiveSnapshot();
      expect(stillRunning?.sessionStartedAtUtc, newerStart);
      expect(stillRunning?.isRunning, isTrue);
      expect(notifications.running, hasLength(1));
      expect(notifications.scheduled, hasLength(1));
    });

    test('resume-time restore re-posts a missing ongoing notification', () async {
      final now = DateTime.utc(2026, 12, 5, 10);
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(_runningSnapshot(startedAt));
      final notifications = _FakeActionNotifications();
      final handler = _handler(repository, notifications, () => now);

      final restored = await handler.restoreNotifications();

      expect(restored?.isRunning, isTrue);
      expect(notifications.running, hasLength(1));
      expect(notifications.scheduled, hasLength(1));
      expect(
        notifications.running.single.countdownEndsAtUtc,
        (await repository.getActiveSnapshot())?.countdownEndsAtUtc,
      );
    });

    test('retries a transient SQLite database-locked write', () async {
      final now = DateTime.utc(2026, 12, 5, 10);
      final repository = _LockOnceRepository();
      await repository.saveActiveSnapshot(_runningSnapshot(startedAt));
      repository.lockNextConditionalWrite = true;
      final notifications = _FakeActionNotifications();
      final failures = <String>[];
      final handler = SessionActionHandler(
        repository: repository,
        notifications: notifications,
        clock: () => now,
        logger: (message, _, _) => failures.add(message),
      );

      await handler.pause(expectedSessionStartedAtUtc: startedAt);

      expect((await repository.getActiveSnapshot())?.isRunning, isFalse);
      expect(repository.conditionalWriteAttempts, 2);
      expect(failures, hasLength(1));
      expect(failures.single, contains('database is locked'));
    });
  });
}

SessionActionHandler _handler(
  FocusSessionRepository repository,
  _FakeActionNotifications notifications,
  DateTime Function() clock,
) =>
    SessionActionHandler(
      repository: repository,
      notifications: notifications,
      clock: clock,
      logger: (_, _, _) {},
    );

FocusSessionSnapshot _runningSnapshot(
  DateTime startedAt, {
  DateTime? deadline,
}) =>
    FocusSessionSnapshot(
      mode: FocusMode.pomodoro,
      durationSeconds: 1500,
      remainingSeconds: 1200,
      elapsedSeconds: 300,
      isRunning: true,
      sessionStartedAtUtc: startedAt,
      runStartedAtUtc: startedAt,
      countdownEndsAtUtc: deadline ?? DateTime.utc(2026, 12, 5, 10, 20),
    );

FocusSessionSnapshot _pausedSnapshot(
  DateTime startedAt, {
  required int remaining,
  required int elapsed,
}) =>
    FocusSessionSnapshot(
      mode: FocusMode.pomodoro,
      durationSeconds: 1500,
      remainingSeconds: remaining,
      elapsedSeconds: elapsed,
      isRunning: false,
      sessionStartedAtUtc: startedAt,
      runStartedAtUtc: null,
      countdownEndsAtUtc: null,
    );

class _FakeActionNotifications implements SessionActionNotificationService {
  int cancelCount = 0;
  final List<FocusSessionState> running = <FocusSessionState>[];
  final List<FocusSessionState> paused = <FocusSessionState>[];
  final List<FocusSessionState> completed = <FocusSessionState>[];
  final List<FocusSessionState> scheduled = <FocusSessionState>[];

  @override
  Future<void> cancelActionNotifications() async {
    cancelCount++;
  }

  @override
  Future<void> postRunningSession(FocusSessionState session) async {
    running.add(session);
  }

  @override
  Future<void> postPausedSession(FocusSessionState session) async {
    paused.add(session);
  }

  @override
  Future<void> postCompletedSession(FocusSessionState session) async {
    completed.add(session);
  }

  @override
  Future<void> scheduleActionEndAlert(FocusSessionState session) async {
    scheduled.add(session);
  }
}

class _LockOnceRepository extends InMemoryFocusSessionRepository {
  bool lockNextConditionalWrite = false;
  int conditionalWriteAttempts = 0;

  @override
  Future<bool> saveActiveSnapshotIfCurrent(
    FocusSessionSnapshot snapshot,
    FocusSessionSnapshot expectedSnapshot,
  ) async {
    conditionalWriteAttempts++;
    if (lockNextConditionalWrite) {
      lockNextConditionalWrite = false;
      throw StateError('database is locked');
    }
    return super.saveActiveSnapshotIfCurrent(snapshot, expectedSnapshot);
  }
}
