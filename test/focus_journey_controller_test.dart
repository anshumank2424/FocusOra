import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/focus/application/focus_journey_controller.dart';
import 'package:focusora/features/focus/application/focus_journey_engine.dart';
import 'package:focusora/features/focus/domain/focus_journey_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';

void main() {
  final startedAt = DateTime.utc(2026, 12, 26, 9);

  test('controller persists journey transitions without starting the next phase', () async {
    var now = startedAt;
    final repository = InMemoryFocusSessionRepository();
    final container = ProviderContainer(
      overrides: [
        focusJourneyClockProvider.overrideWith((ref) => () => now),
        focusSessionRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    final controller = container.read(focusJourneyProvider.notifier);
    await controller.configure(
      FocusJourneyConfig.custom(
        focusMinutes: 1,
        breakMinutes: 1,
        rounds: 2,
      ),
    );
    await controller.start();

    now = now.add(const Duration(minutes: 1));
    await controller.refresh();

    final state = container.read(focusJourneyProvider);
    expect(state.phase, FocusJourneyPhase.breakReady);
    expect(state.isRunning, isFalse);

    final saved = await repository.getActiveJourneySnapshotJson();
    expect(saved, isNotNull);
    final restored = FocusJourneyState.fromJsonString(saved!);
    expect(restored.phase, FocusJourneyPhase.breakReady);
    expect(restored.completedFocusBlocks, 1);
  });

  test('expired phase restored after process death waits for user Start', () async {
    var now = startedAt;
    final repository = InMemoryFocusSessionRepository();
    final firstContainer = ProviderContainer(
      overrides: [
        focusJourneyClockProvider.overrideWith((ref) => () => now),
        focusSessionRepositoryProvider.overrideWithValue(repository),
      ],
    );

    final firstController = firstContainer.read(focusJourneyProvider.notifier);
    await firstController.configure(
      FocusJourneyConfig.custom(
        focusMinutes: 1,
        breakMinutes: 0,
        rounds: 1,
      ),
    );
    await firstController.start();
    final snapshot = await repository.getActiveJourneySnapshotJson();
    expect(snapshot, isNotNull);
    firstContainer.dispose();

    now = now.add(const Duration(minutes: 1));
    final restoredContainer = ProviderContainer(
      overrides: [
        focusJourneyClockProvider.overrideWith((ref) => () => now),
        focusSessionRepositoryProvider.overrideWithValue(repository),
        initialFocusJourneySnapshotJsonProvider.overrideWithValue(snapshot),
      ],
    );
    addTearDown(restoredContainer.dispose);

    final restored = restoredContainer.read(focusJourneyProvider);
    expect(restored.phase, FocusJourneyPhase.summitReady);
    expect(restored.isRunning, isFalse);
    expect(restored.progressAt(now), 1);

    // Repeat only prepares Valley-ready state; it does not run the timer.
    await restoredContainer.read(focusJourneyProvider.notifier).repeat();
    final repeated = restoredContainer.read(focusJourneyProvider);
    expect(repeated.phase, FocusJourneyPhase.focusReady);
    expect(repeated.isRunning, isFalse);
    expect(repeated.progressAt(now), 0);
  });


  test('configuration cannot replace a paused journey with saved progress', () async {
    var now = startedAt;
    final repository = InMemoryFocusSessionRepository();
    final container = ProviderContainer(
      overrides: [
        focusJourneyClockProvider.overrideWith((ref) => () => now),
        focusSessionRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    final controller = container.read(focusJourneyProvider.notifier);
    await controller.configure(
      FocusJourneyConfig.custom(
        focusMinutes: 10,
        breakMinutes: 2,
        rounds: 2,
      ),
    );
    await controller.start();
    now = now.add(const Duration(minutes: 2));
    await controller.pause();
    final paused = container.read(focusJourneyProvider);

    await controller.configure(FocusJourneyConfig.deepFocus());

    final after = container.read(focusJourneyProvider);
    expect(after.phase, FocusJourneyPhase.focusPaused);
    expect(after.config.mode, FocusJourneyMode.custom);
    expect(after.phaseElapsedSeconds, paused.phaseElapsedSeconds);
  });

  test('timer calculations use saved timestamps rather than ticker counts', () {
    final state = FocusJourneyState.initial(
      FocusJourneyConfig.deepFocus(),
    );
    final running = FocusJourneyEngine.start(state, startedAt);

    expect(
      running.timerSecondsAt(startedAt.add(const Duration(minutes: 12))),
      38 * 60,
    );
    expect(
      running.progressAt(startedAt.add(const Duration(minutes: 12))),
      closeTo(.24, 0.0001),
    );
  });
}
