import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('FocusSessionState.restore', () {
    test('uses saved Pomodoro and break durations when selecting modes',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'focusora_pomodoro_minutes_v1': 40,
        'focusora_short_break_minutes_v1': 7,
        'focusora_long_break_minutes_v1': 20,
      });
      final repository = InMemoryFocusSessionRepository();
      final container = ProviderContainer(
        overrides: [
          focusSessionRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      await controller.selectMode(FocusMode.pomodoro);
      expect(container.read(focusSessionProvider).durationSeconds, 40 * 60);
      expect(container.read(focusSessionProvider).remainingSeconds, 40 * 60);

      await controller.selectMode(FocusMode.shortBreak);
      expect(container.read(focusSessionProvider).durationSeconds, 7 * 60);

      await controller.selectMode(FocusMode.longBreak);
      expect(container.read(focusSessionProvider).durationSeconds, 20 * 60);
    });


    test('restores a countdown and its task and note metadata', () {
      final now = DateTime.utc(2026, 12, 3, 11);
      final snapshot = FocusSessionSnapshot(
        mode: FocusMode.pomodoro,
        durationSeconds: 1500,
        remainingSeconds: 1200,
        elapsedSeconds: 300,
        isRunning: true,
        sessionStartedAtUtc: now.subtract(const Duration(minutes: 5)),
        runStartedAtUtc: now.subtract(const Duration(minutes: 5)),
        countdownEndsAtUtc: now.add(const Duration(minutes: 20)),
        taskId: 9,
        taskTitle: 'Physics numericals',
        taskCategory: 'Study',
        note: 'Start with question 3.',
      );

      final restored = FocusSessionState.restore(snapshot, now);

      expect(restored.isRunning, isTrue);
      expect(restored.taskId, 9);
      expect(restored.taskTitle, 'Physics numericals');
      expect(restored.taskCategory, 'Study');
      expect(restored.note, 'Start with question 3.');
    });

    test('restores a countdown from its absolute deadline', () {
      final now = DateTime.utc(2026, 12, 3, 11);
      final snapshot = FocusSessionSnapshot(
        mode: FocusMode.pomodoro,
        durationSeconds: 1500,
        remainingSeconds: 1200,
        elapsedSeconds: 300,
        isRunning: true,
        sessionStartedAtUtc: now.subtract(const Duration(minutes: 5)),
        runStartedAtUtc: now.subtract(const Duration(minutes: 5)),
        countdownEndsAtUtc: now.add(const Duration(minutes: 20)),
      );

      final restored = FocusSessionState.restore(snapshot, now);

      expect(restored.isRunning, isTrue);
      expect(restored.remainingSeconds, 1200);
      expect(restored.elapsedSeconds, 300);
      expect(restored.isComplete, isFalse);
    });

    test('marks an expired countdown complete after restart', () {
      final now = DateTime.utc(2026, 12, 3, 11, 30);
      final snapshot = FocusSessionSnapshot(
        mode: FocusMode.pomodoro,
        durationSeconds: 1500,
        remainingSeconds: 1,
        elapsedSeconds: 1499,
        isRunning: true,
        sessionStartedAtUtc: now.subtract(const Duration(minutes: 25)),
        runStartedAtUtc: now.subtract(const Duration(minutes: 25)),
        countdownEndsAtUtc: now.subtract(const Duration(seconds: 1)),
      );

      final restored = FocusSessionState.restore(snapshot, now);

      expect(restored.isRunning, isFalse);
      expect(restored.isComplete, isTrue);
      expect(restored.remainingSeconds, 0);
      expect(restored.elapsedSeconds, 1500);
    });

    test('restores stopwatch elapsed time without double-counting', () {
      final now = DateTime.utc(2026, 12, 3, 11, 30);
      final snapshot = FocusSessionSnapshot(
        mode: FocusMode.stopwatch,
        durationSeconds: 0,
        remainingSeconds: 0,
        elapsedSeconds: 600,
        isRunning: true,
        sessionStartedAtUtc: now.subtract(const Duration(minutes: 12)),
        runStartedAtUtc: now.subtract(const Duration(minutes: 2)),
        countdownEndsAtUtc: null,
      );

      final restored = FocusSessionState.restore(snapshot, now);

      expect(restored.isRunning, isTrue);
      expect(restored.elapsedSeconds, 720);
      expect(restored.runStartedAtUtc, now);
    });

    test('keeps a paused snapshot paused', () {
      final now = DateTime.utc(2026, 12, 3, 11, 30);
      final snapshot = FocusSessionSnapshot(
        mode: FocusMode.custom,
        durationSeconds: 1800,
        remainingSeconds: 900,
        elapsedSeconds: 900,
        isRunning: false,
        sessionStartedAtUtc: now.subtract(const Duration(minutes: 15)),
        runStartedAtUtc: null,
        countdownEndsAtUtc: null,
      );

      final restored = FocusSessionState.restore(snapshot, now);

      expect(restored.isRunning, isFalse);
      expect(restored.isComplete, isFalse);
      expect(restored.remainingSeconds, 900);
      expect(restored.elapsedSeconds, 900);
    });
  });

  group('FocusSessionController persistence', () {
    test('records a recovered countdown at its original deadline', () async {
      final deadline = DateTime.utc(2026, 12, 4, 23, 59, 30);
      final now = DateTime.utc(2026, 12, 5, 8);
      final startedAt = deadline.subtract(const Duration(minutes: 25));
      final snapshot = FocusSessionSnapshot(
        mode: FocusMode.pomodoro,
        durationSeconds: 1500,
        remainingSeconds: 0,
        elapsedSeconds: 1500,
        isRunning: true,
        sessionStartedAtUtc: startedAt,
        runStartedAtUtc: startedAt,
        countdownEndsAtUtc: deadline,
      );
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(snapshot);
      final container = ProviderContainer(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
          focusSessionRepositoryProvider.overrideWithValue(repository),
          initialFocusSessionSnapshotProvider.overrideWithValue(snapshot),
        ],
      );
      addTearDown(container.dispose);

      final restored = container.read(focusSessionProvider);
      expect(restored.isComplete, isTrue);

      await Future<void>.delayed(Duration.zero);
      final records = await repository.getRecentSessions();
      expect(records, hasLength(1));
      expect(records.single.startedAtUtc, startedAt);
      expect(records.single.completedAtUtc, deadline);
    });

    test('extends a running break by two minutes using its deadline',
        () async {
      var now = DateTime.utc(2026, 12, 18, 12);
      final repository = InMemoryFocusSessionRepository();
      final container = ProviderContainer(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
          focusSessionRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      await controller.selectMode(FocusMode.shortBreak);
      await controller.start();

      now = now.add(const Duration(seconds: 30));
      await controller.extendBreakByTwoMinutes();

      final extended = container.read(focusSessionProvider);
      expect(extended.durationSeconds, 420);
      expect(extended.remainingSeconds, 390);
      expect(extended.elapsedSeconds, 30);
      expect(extended.isRunning, isTrue);
      expect(
        extended.countdownEndsAtUtc,
        DateTime.utc(2026, 12, 18, 12).add(const Duration(minutes: 7)),
      );

      final saved = await repository.getActiveSnapshot();
      expect(saved?.durationSeconds, 420);
      expect(saved?.remainingSeconds, 390);
      expect(saved?.countdownEndsAtUtc, extended.countdownEndsAtUtc);
    });

    test('saves selected task and note in active and completed records',
        () async {
      var now = DateTime.utc(2026, 12, 3, 12);
      final repository = InMemoryFocusSessionRepository();
      final container = ProviderContainer(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
          focusSessionRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      await controller.start();
      await controller.assignTask(
        taskId: 17,
        taskTitle: 'Math problem set',
        taskCategory: 'Homework',
      );
      await controller.saveSessionNote('Review the second method.');

      final snapshot = await repository.getActiveSnapshot();
      expect(snapshot?.taskId, 17);
      expect(snapshot?.taskTitle, 'Math problem set');
      expect(snapshot?.note, 'Review the second method.');

      now = now.add(const Duration(seconds: 12));
      await controller.finishEarly();

      final records = await repository.getRecentSessions();
      expect(records, hasLength(1));
      expect(records.single.durationSeconds, 12);
      expect(records.single.targetDurationSeconds, 1500);
      expect(records.single.taskId, 17);
      expect(records.single.taskTitle, 'Math problem set');
      expect(records.single.taskCategory, 'Homework');
      expect(records.single.note, 'Review the second method.');
      expect(await repository.getActiveSnapshot(), isNull);
    });

    test('early finish after pause saves only the elapsed focus time',
        () async {
      var now = DateTime.utc(2026, 12, 3, 12);
      final repository = InMemoryFocusSessionRepository();
      final container = ProviderContainer(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
          focusSessionRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      await controller.setCustomDuration(20);
      await controller.start();

      now = now.add(const Duration(seconds: 5));
      await controller.pause();
      final paused = await repository.getActiveSnapshot();
      expect(paused, isNotNull);
      expect(paused!.isRunning, isFalse);
      expect(paused.elapsedSeconds, 5);
      expect(paused.remainingSeconds, 1195);

      now = now.add(const Duration(minutes: 2));
      await controller.finishEarly();

      final records = await repository.getRecentSessions();
      expect(records, hasLength(1));
      expect(records.single.durationSeconds, 5);
      expect(records.single.targetDurationSeconds, 1200);
      expect(records.single.completedAtUtc, now);
      expect(await repository.getActiveSnapshot(), isNull);

      final completed = container.read(focusSessionProvider);
      expect(completed.isComplete, isTrue);
      expect(completed.elapsedSeconds, 5);
    });

    test('saves a running snapshot on start and a paused snapshot on pause',
        () async {
      var now = DateTime.utc(2026, 12, 3, 12);
      final repository = InMemoryFocusSessionRepository();
      final container = ProviderContainer(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
          focusSessionRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      await controller.setCustomDuration(20);
      await controller.start();

      final started = await repository.getActiveSnapshot();
      expect(started, isNotNull);
      expect(started!.isRunning, isTrue);
      expect(started.durationSeconds, 1200);

      now = now.add(const Duration(seconds: 5));
      await controller.pause();

      final paused = await repository.getActiveSnapshot();
      expect(paused, isNotNull);
      expect(paused!.isRunning, isFalse);
      expect(paused.remainingSeconds, 1195);
      expect(paused.elapsedSeconds, 5);
    });

    test('only an explicitly finished stopwatch enters history', () async {
      var now = DateTime.utc(2026, 12, 3, 12);
      final repository = InMemoryFocusSessionRepository();
      final container = ProviderContainer(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
          focusSessionRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      await controller.selectMode(FocusMode.stopwatch);
      await controller.start();

      now = now.add(const Duration(seconds: 75));
      await controller.finishStopwatch();

      final records = await repository.getRecentSessions();
      expect(records, hasLength(1));
      expect(records.single.mode, FocusMode.stopwatch);
      expect(records.single.durationSeconds, 75);
      expect(records.single.targetDurationSeconds, 0);
      expect(await repository.getActiveSnapshot(), isNull);
    });

    test('foreground actions with no local session cannot stop a persisted session', () async {
      final startedAt = DateTime.utc(2026, 12, 3, 12);
      final now = startedAt.add(const Duration(minutes: 5));
      final snapshot = FocusSessionSnapshot(
        mode: FocusMode.pomodoro,
        durationSeconds: 1500,
        remainingSeconds: 1200,
        elapsedSeconds: 300,
        isRunning: true,
        sessionStartedAtUtc: startedAt,
        runStartedAtUtc: startedAt,
        countdownEndsAtUtc: startedAt.add(const Duration(minutes: 25)),
      );
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(snapshot);
      final container = ProviderContainer(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
          focusSessionRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      await controller.pause();
      await controller.finishEarly();

      final stillRunning = await repository.getActiveSnapshot();
      expect(stillRunning, isNotNull);
      expect(stillRunning!.isRunning, isTrue);
      expect(stillRunning.sessionStartedAtUtc, startedAt);
      expect(await repository.getRecentSessions(), isEmpty);
    });

    test('syncFromRepository adopts a background Pause while foregrounded', () async {
      final startedAt = DateTime.utc(2026, 12, 3, 12);
      final now = startedAt.add(const Duration(minutes: 5));
      final running = FocusSessionSnapshot(
        mode: FocusMode.pomodoro,
        durationSeconds: 1500,
        remainingSeconds: 1200,
        elapsedSeconds: 300,
        isRunning: true,
        sessionStartedAtUtc: startedAt,
        runStartedAtUtc: startedAt,
        countdownEndsAtUtc: startedAt.add(const Duration(minutes: 25)),
      );
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(running);
      final container = ProviderContainer(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
          focusSessionRepositoryProvider.overrideWithValue(repository),
          initialFocusSessionSnapshotProvider.overrideWithValue(running),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      expect(container.read(focusSessionProvider).isRunning, isTrue);

      await repository.saveActiveSnapshot(
        FocusSessionSnapshot(
          mode: FocusMode.pomodoro,
          durationSeconds: 1500,
          remainingSeconds: 1200,
          elapsedSeconds: 300,
          isRunning: false,
          sessionStartedAtUtc: startedAt,
          runStartedAtUtc: null,
          countdownEndsAtUtc: null,
        ),
      );

      await controller.syncFromRepository();

      final adopted = container.read(focusSessionProvider);
      expect(adopted.isRunning, isFalse);
      expect(adopted.remainingSeconds, 1200);
      expect(adopted.elapsedSeconds, 300);
      expect(adopted.sessionStartedAtUtc, startedAt);
    });

    test('syncFromRepository adopts a background Stop while foregrounded', () async {
      final startedAt = DateTime.utc(2026, 12, 3, 12);
      final now = startedAt.add(const Duration(minutes: 5));
      final running = FocusSessionSnapshot(
        mode: FocusMode.pomodoro,
        durationSeconds: 1500,
        remainingSeconds: 1200,
        elapsedSeconds: 300,
        isRunning: true,
        sessionStartedAtUtc: startedAt,
        runStartedAtUtc: startedAt,
        countdownEndsAtUtc: startedAt.add(const Duration(minutes: 25)),
      );
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(running);
      final container = ProviderContainer(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
          focusSessionRepositoryProvider.overrideWithValue(repository),
          initialFocusSessionSnapshotProvider.overrideWithValue(running),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      expect(container.read(focusSessionProvider).isRunning, isTrue);

      await repository.completeSession(
        FocusSessionRecord(
          mode: FocusMode.pomodoro,
          startedAtUtc: startedAt,
          completedAtUtc: now,
          durationSeconds: 300,
          targetDurationSeconds: 1500,
        ),
      );

      await controller.syncFromRepository();

      final adopted = container.read(focusSessionProvider);
      expect(adopted.isRunning, isFalse);
      expect(adopted.isComplete, isTrue);
      expect(adopted.elapsedSeconds, 300);
      expect(adopted.sessionStartedAtUtc, startedAt);
      expect(await repository.getRecentSessions(), hasLength(1));
    });

    test('resuming a paused countdown preserves timestamp-based progress', () async {
      final startedAt = DateTime.utc(2026, 12, 3, 12);
      final now = startedAt.add(const Duration(minutes: 10));
      final paused = FocusSessionSnapshot(
        mode: FocusMode.pomodoro,
        durationSeconds: 1500,
        remainingSeconds: 600,
        elapsedSeconds: 900,
        isRunning: false,
        sessionStartedAtUtc: startedAt,
        runStartedAtUtc: null,
        countdownEndsAtUtc: null,
      );
      final repository = InMemoryFocusSessionRepository();
      await repository.saveActiveSnapshot(paused);
      final container = ProviderContainer(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
          focusSessionRepositoryProvider.overrideWithValue(repository),
          initialFocusSessionSnapshotProvider.overrideWithValue(paused),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      await controller.start();

      final resumed = await repository.getActiveSnapshot();
      expect(resumed, isNotNull);
      expect(resumed!.isRunning, isTrue);
      expect(resumed.sessionStartedAtUtc, startedAt);
      expect(resumed.runStartedAtUtc, now);
      expect(resumed.countdownEndsAtUtc, now.add(const Duration(seconds: 600)));
      expect(resumed.remainingSeconds, 600);
      expect(resumed.elapsedSeconds, 900);

      final liveState = container.read(focusSessionProvider);
      expect(liveState.isRunning, isTrue);
      expect(liveState.sessionStartedAtUtc, startedAt);
      expect(liveState.elapsedSeconds, 900);
    });

    test(
      'Repeat All persists a completed Pomodoro before starting the next modes',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'focusora_repeat_all_enabled_v1': true,
          'focusora_pomodoro_minutes_v1': 5,
          'focusora_short_break_minutes_v1': 1,
          'focusora_long_break_minutes_v1': 15,
        });
        var now = DateTime.utc(2026, 12, 20, 10);
        final repository = InMemoryFocusSessionRepository();
        final container = ProviderContainer(
          overrides: [
            focusClockProvider.overrideWith((ref) => () => now),
            focusSessionRepositoryProvider.overrideWithValue(repository),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(focusSessionProvider.notifier);
        await controller.selectMode(FocusMode.pomodoro);
        await controller.start();

        now = now.add(const Duration(minutes: 5, seconds: 1));
        await Future<void>.delayed(const Duration(milliseconds: 1250));

        final shortBreak = container.read(focusSessionProvider);
        expect(shortBreak.mode, FocusMode.shortBreak);
        expect(shortBreak.isRunning, isTrue);
        expect(shortBreak.remainingSeconds, 60);
        final firstHistory = await repository.getRecentSessions();
        expect(firstHistory, hasLength(1));
        expect(firstHistory.single.mode, FocusMode.pomodoro);
        expect(firstHistory.single.completedAtUtc,
            DateTime.utc(2026, 12, 20, 10).add(const Duration(minutes: 5)));

        now = now.add(const Duration(minutes: 1, seconds: 1));
        await Future<void>.delayed(const Duration(milliseconds: 1250));

        final nextPomodoro = container.read(focusSessionProvider);
        expect(nextPomodoro.mode, FocusMode.pomodoro);
        expect(nextPomodoro.isRunning, isTrue);
        expect(nextPomodoro.remainingSeconds, 5 * 60);
        final secondHistory = await repository.getRecentSessions();
        expect(secondHistory, hasLength(2));
        expect(secondHistory.map((record) => record.mode),
            contains(FocusMode.shortBreak));
      },
    );

    test('journey phase completion can suppress intermediate completion alerts',
        () async {
      final repository = InMemoryFocusSessionRepository();
      final now = DateTime.utc(2026, 12, 27, 9);
      final container = ProviderContainer(
        overrides: [
          focusSessionRepositoryProvider.overrideWithValue(repository),
          focusClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      await controller.configureJourneyPhase(
        mode: FocusMode.pomodoro,
        durationSeconds: 60,
      );
      await controller.start();
      await controller.completeJourneyCountdownPhase();

      final state = container.read(focusSessionProvider);
      expect(state.isComplete, isTrue);
      expect(state.suppressCompletionNotification, isTrue);
      expect(await repository.getRecentSessions(), hasLength(1));
      expect(await repository.getActiveSnapshot(), isNull);
    });

    test('final journey phase can retain its existing completion alert',
        () async {
      final repository = InMemoryFocusSessionRepository();
      final now = DateTime.utc(2026, 12, 27, 9);
      final container = ProviderContainer(
        overrides: [
          focusSessionRepositoryProvider.overrideWithValue(repository),
          focusClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      await controller.configureJourneyPhase(
        mode: FocusMode.pomodoro,
        durationSeconds: 60,
      );
      await controller.start();
      await controller.completeJourneyCountdownPhase(
        suppressCompletionNotification: false,
      );

      final state = container.read(focusSessionProvider);
      expect(state.isComplete, isTrue);
      expect(state.suppressCompletionNotification, isFalse);
      expect(await repository.getRecentSessions(), hasLength(1));
    });

    test('resetting an unfinished session does not create history', () async {
      final repository = InMemoryFocusSessionRepository();
      final container = ProviderContainer(
        overrides: [
          focusSessionRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(focusSessionProvider.notifier);
      await controller.start();
      await controller.reset();

      expect(await repository.getRecentSessions(), isEmpty);
      expect(await repository.getActiveSnapshot(), isNull);
    });
  });
}
