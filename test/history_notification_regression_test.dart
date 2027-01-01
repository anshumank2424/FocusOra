import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/focus/application/focus_journey_controller.dart';
import 'package:focusora/features/focus/application/focus_journey_engine.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:focusora/features/focus/application/session_action_handler.dart';
import 'package:focusora/features/focus/domain/focus_journey_models.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final start = DateTime.utc(2026, 12, 1, 9);

  test('completion actions use the journey phase and its duration', () async {
    final repo = InMemoryFocusSessionRepository();
    var now = start;
    final container = ProviderContainer(overrides: [
      focusSessionRepositoryProvider.overrideWithValue(repo),
      focusJourneyClockProvider.overrideWithValue(() => now),
      focusClockProvider.overrideWithValue(() => now),
    ]);
    addTearDown(container.dispose);
    final journey = container.read(focusJourneyProvider.notifier);
    await journey.start();
    now = start.add(const Duration(minutes: 25));
    await journey.refresh();
    await journey.startNotificationPhase();
    expect(container.read(focusJourneyProvider).phase, FocusJourneyPhase.breakRunning);
    expect(container.read(focusJourneyProvider).timerSecondsAt(now), 300);
    await journey.pause();
  });

  for (final stop in [false, true]) {
    test('notification ${stop ? 'stop' : 'pause'} freezes journey at tap', () async {
      final repo = InMemoryFocusSessionRepository();
      final running = FocusJourneyEngine.start(FocusJourneyState.initial(FocusJourneyConfig.pomodoro()), start);
      await repo.saveActiveJourneySnapshotJson(running.toJsonString());
      await repo.saveActiveSnapshot(FocusSessionSnapshot(
        mode: FocusMode.pomodoro, durationSeconds: 1500, remainingSeconds: 1500,
        elapsedSeconds: 0, isRunning: true, sessionStartedAtUtc: start,
        runStartedAtUtc: start, countdownEndsAtUtc: start.add(const Duration(minutes: 25)),
      ));
      final handler = SessionActionHandler(repository: repo, notifications: NoopSessionActionNotificationService(),
        clock: () => start.add(const Duration(minutes: 5)));
      if (stop) { await handler.stop(); } else { await handler.pause(); }
      final saved = FocusJourneyState.fromJsonString((await repo.getActiveJourneySnapshotJson())!);
      expect(saved.totalFocusedSecondsAt(start.add(const Duration(minutes: 30))), 300);
      expect(saved.isRunning, isFalse);
      if (stop) expect((await repo.getRecentSessions()).single.durationSeconds, 300);
    });
  }

  for (final action in ['break', 'end']) {
    test('failed completion survives $action and can be retried', () async {
      final repo = _FailingRepository();
      var now = start;
      final container = ProviderContainer(overrides: [
        focusSessionRepositoryProvider.overrideWithValue(repo),
        focusClockProvider.overrideWithValue(() => now),
      ]);
      addTearDown(container.dispose);
      final session = container.read(focusSessionProvider.notifier);
      await session.start();
      now = start.add(const Duration(minutes: 5));
      repo.fail = true;
      await session.endSession();
      if (action == 'break') {
        await expectLater(session.configureJourneyPhase(mode: FocusMode.shortBreak, durationSeconds: 300), throwsStateError);
      } else {
        await expectLater(session.reset(), throwsStateError);
      }
      expect(await repo.getActiveSnapshot(), isNotNull);
      repo.fail = false;
      await session.endSession();
      expect((await repo.getRecentSessions()).single.durationSeconds, 300);
    });
  }

  test('pause and resume in last second cannot restart a full block', () async {
    final repo = InMemoryFocusSessionRepository();
    var now = start;
    final container = ProviderContainer(overrides: [
      focusSessionRepositoryProvider.overrideWithValue(repo),
      focusClockProvider.overrideWithValue(() => now),
    ]);
    addTearDown(container.dispose);
    final session = container.read(focusSessionProvider.notifier);
    await session.start();
    now = start.add(const Duration(minutes: 25, milliseconds: -500));
    await session.pause();
    await session.start();
    expect(container.read(focusSessionProvider).remainingSeconds, lessThanOrEqualTo(1));
    now = start.add(const Duration(minutes: 25, seconds: 1));
    await session.pause();
    await Future<void>.delayed(Duration.zero);
    expect(await repo.getRecentSessions(), hasLength(1));
  });
}

class _FailingRepository extends InMemoryFocusSessionRepository {
  bool fail = false;
  @override
  Future<bool> completeActiveSessionIfCurrent(FocusSessionRecord record, FocusSessionSnapshot expectedSnapshot) async {
    if (fail) throw StateError('disk failure');
    return super.completeActiveSessionIfCurrent(record, expectedSnapshot);
  }
}
