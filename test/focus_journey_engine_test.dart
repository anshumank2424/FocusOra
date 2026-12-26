import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/focus/application/focus_journey_engine.dart';
import 'package:focusora/features/focus/domain/focus_journey_models.dart';

void main() {
  final start = DateTime.utc(2026, 12, 26, 8);

  group('FocusJourneyConfig', () {
    test('Pomodoro is four 25-minute blocks with 5-minute breaks', () {
      final config = FocusJourneyConfig.pomodoro();

      expect(config.focusMinutes, 25);
      expect(config.breakMinutes, 5);
      expect(config.rounds, 4);
      expect(config.totalFocusSeconds, 100 * 60);
      expect(config.summitBreakMinutes, 15);
      expect(config.canSkipRegularBreak, isFalse);
    });

    test('Deep Focus supports one to four 50-minute rounds', () {
      expect(FocusJourneyConfig.deepFocus().rounds, 1);
      expect(FocusJourneyConfig.deepFocus(rounds: 4).rounds, 4);
      expect(
        () => FocusJourneyConfig.deepFocus(rounds: 5),
        throwsArgumentError,
      );
    });

    test('Custom validates all requested limits', () {
      expect(
        FocusJourneyConfig.custom(
          focusMinutes: 1,
          breakMinutes: 0,
          rounds: 8,
        ).totalFocusSeconds,
        8 * 60,
      );
      expect(
        () => FocusJourneyConfig.custom(
          focusMinutes: 181,
          breakMinutes: 0,
          rounds: 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => FocusJourneyConfig.custom(
          focusMinutes: 20,
          breakMinutes: 61,
          rounds: 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => FocusJourneyConfig.custom(
          focusMinutes: 20,
          breakMinutes: 5,
          rounds: 9,
        ),
        throwsArgumentError,
      );
    });

    test('Custom zero-break configuration has no break bars', () {
      final state = FocusJourneyState.initial(
        FocusJourneyConfig.custom(
          focusMinutes: 30,
          breakMinutes: 0,
          rounds: 4,
        ),
      );
      expect(state.breakStatuses, isEmpty);
    });
  });

  group('FocusJourneyEngine timed modes', () {
    test('nothing starts until Start is explicitly called', () {
      final ready = FocusJourneyState.initial(FocusJourneyConfig.pomodoro());

      final refreshed = FocusJourneyEngine.refresh(
        ready,
        start.add(const Duration(hours: 1)),
      );

      expect(identical(refreshed, ready), isTrue);
      expect(refreshed.phase, FocusJourneyPhase.focusReady);
      expect(refreshed.isRunning, isFalse);

      final running = FocusJourneyEngine.start(ready, start);
      expect(running.phase, FocusJourneyPhase.focusRunning);
      expect(running.isRunning, isTrue);
    });

    test('expired focus block waits in Break Ready and never auto-starts', () {
      final ready = FocusJourneyState.initial(FocusJourneyConfig.pomodoro());
      final running = FocusJourneyEngine.start(ready, start);

      final completed = FocusJourneyEngine.refresh(
        running,
        start.add(const Duration(minutes: 25)),
      );

      expect(completed.phase, FocusJourneyPhase.breakReady);
      expect(completed.isRunning, isFalse);
      expect(completed.completedFocusBlocks, 1);
      expect(completed.climbFocusedSeconds, 25 * 60);
      expect(completed.progressAt(start), .25);

      // A tap at the moment the app discovers expiry only reconciles state.
      final reconciliationTap = FocusJourneyEngine.start(
        running,
        start.add(const Duration(minutes: 25)),
      );
      expect(reconciliationTap.phase, FocusJourneyPhase.breakReady);
      expect(reconciliationTap.isRunning, isFalse);

      // A separate Start tap is required to run the break.
      final breakRunning = FocusJourneyEngine.start(
        completed,
        start.add(const Duration(minutes: 25)),
      );
      expect(breakRunning.phase, FocusJourneyPhase.breakRunning);
      expect(breakRunning.isRunning, isTrue);
    });

    test('expired break waits for the next focus Start', () {
      final focus = FocusJourneyEngine.start(
        FocusJourneyState.initial(FocusJourneyConfig.pomodoro()),
        start,
      );
      final breakReady = FocusJourneyEngine.refresh(
        focus,
        start.add(const Duration(minutes: 25)),
      );
      final breakRunning = FocusJourneyEngine.start(
        breakReady,
        start.add(const Duration(minutes: 25)),
      );

      final nextFocusReady = FocusJourneyEngine.refresh(
        breakRunning,
        start.add(const Duration(minutes: 30)),
      );

      expect(nextFocusReady.phase, FocusJourneyPhase.focusReady);
      expect(nextFocusReady.isRunning, isFalse);
      expect(nextFocusReady.completedBreaks, 1);
      expect(nextFocusReady.breakStatuses, hasLength(3));
      expect(
        nextFocusReady.breakStatuses.first,
        FocusJourneyBarState.completed,
      );
    });

    test('pause freezes elapsed time and resume preserves remaining time', () {
      final running = FocusJourneyEngine.start(
        FocusJourneyState.initial(FocusJourneyConfig.pomodoro()),
        start,
      );
      final paused = FocusJourneyEngine.pause(
        running,
        start.add(const Duration(minutes: 5)),
      );

      expect(paused.phase, FocusJourneyPhase.focusPaused);
      expect(paused.timerSecondsAt(start.add(const Duration(hours: 4))), 20 * 60);
      expect(
        paused.progressAt(start.add(const Duration(hours: 4))),
        .05,
      );

      final resumedAt = start.add(const Duration(hours: 4));
      final resumed = FocusJourneyEngine.start(paused, resumedAt);
      expect(resumed.phase, FocusJourneyPhase.focusRunning);
      expect(
        resumed.phaseDeadlineAtUtc,
        resumedAt.add(const Duration(minutes: 20)),
      );
      expect(
        resumed.progressAt(resumedAt.add(const Duration(minutes: 1))),
        .06,
      );
    });

    test('Pomodoro cannot skip a regular break', () {
      final focus = FocusJourneyEngine.start(
        FocusJourneyState.initial(FocusJourneyConfig.pomodoro()),
        start,
      );
      final breakReady = FocusJourneyEngine.refresh(
        focus,
        start.add(const Duration(minutes: 25)),
      );

      final result = FocusJourneyEngine.skipBreak(
        breakReady,
        start.add(const Duration(minutes: 25)),
      );

      expect(identical(result, breakReady), isTrue);
      expect(result.phase, FocusJourneyPhase.breakReady);
      expect(result.skippedBreaks, 0);
    });

    test('Deep Focus can skip a regular break and its bar becomes skipped', () {
      final config = FocusJourneyConfig.deepFocus(rounds: 2);
      final focus = FocusJourneyEngine.start(
        FocusJourneyState.initial(config),
        start,
      );
      final breakReady = FocusJourneyEngine.refresh(
        focus,
        start.add(const Duration(minutes: 50)),
      );
      final skipped = FocusJourneyEngine.skipBreak(
        breakReady,
        start.add(const Duration(minutes: 50)),
      );

      expect(skipped.phase, FocusJourneyPhase.focusReady);
      expect(skipped.skippedBreaks, 1);
      expect(skipped.breakStatuses.single, FocusJourneyBarState.skipped);
      expect(skipped.isRunning, isFalse);
    });

    test('Custom zero-break rounds wait for Start without creating bars', () {
      final config = FocusJourneyConfig.custom(
        focusMinutes: 1,
        breakMinutes: 0,
        rounds: 2,
      );
      final focus = FocusJourneyEngine.start(
        FocusJourneyState.initial(config),
        start,
      );
      final nextReady = FocusJourneyEngine.refresh(
        focus,
        start.add(const Duration(minutes: 1)),
      );

      expect(nextReady.phase, FocusJourneyPhase.focusReady);
      expect(nextReady.breakStatuses, isEmpty);
      expect(nextReady.isRunning, isFalse);
      expect(nextReady.focusRound, 2);
    });

    test('all four Pomodoro rounds reach Summit; optional break stays manual', () {
      var state = FocusJourneyState.initial(FocusJourneyConfig.pomodoro());
      var cursor = start;

      for (var block = 0; block < 4; block++) {
        state = FocusJourneyEngine.start(state, cursor);
        cursor = cursor.add(const Duration(minutes: 25));
        state = FocusJourneyEngine.refresh(state, cursor);

        if (block < 3) {
          expect(state.phase, FocusJourneyPhase.breakReady);
          state = FocusJourneyEngine.start(state, cursor);
          cursor = cursor.add(const Duration(minutes: 5));
          state = FocusJourneyEngine.refresh(state, cursor);
          expect(state.phase, FocusJourneyPhase.focusReady);
          expect(state.isRunning, isFalse);
        }
      }

      expect(state.phase, FocusJourneyPhase.summitReady);
      expect(state.progressAt(cursor), 1);
      expect(state.altitudeMetersAt(cursor), 3400);
      expect(state.completedFocusBlocks, 4);
      expect(state.checkpointsAt(cursor).every((item) => item.completed), isTrue);

      final preparedBreak = FocusJourneyEngine.prepareSummitBreak(state);
      expect(preparedBreak.phase, FocusJourneyPhase.breakReady);
      expect(preparedBreak.isSummitBreak, isTrue);
      expect(preparedBreak.isRunning, isFalse);

      final breakStarted = FocusJourneyEngine.start(preparedBreak, cursor);
      expect(breakStarted.phase, FocusJourneyPhase.breakRunning);
      final breakCompleted = FocusJourneyEngine.refresh(
        breakStarted,
        cursor.add(const Duration(minutes: 15)),
      );
      expect(breakCompleted.phase, FocusJourneyPhase.summitReady);
      expect(breakCompleted.isRunning, isFalse);
    });

    test('Repeat keeps the same setup ready at Valley and requires Start', () {
      var state = FocusJourneyState.initial(
        FocusJourneyConfig.custom(
          focusMinutes: 1,
          breakMinutes: 0,
          rounds: 1,
        ),
      );
      state = FocusJourneyEngine.start(state, start);
      state = FocusJourneyEngine.refresh(
        state,
        start.add(const Duration(minutes: 1)),
      );
      expect(state.phase, FocusJourneyPhase.summitReady);

      final repeated = FocusJourneyEngine.repeat(state);
      expect(repeated.phase, FocusJourneyPhase.focusReady);
      expect(repeated.isRunning, isFalse);
      expect(repeated.progressAt(start), 0);
      expect(repeated.config.mode, FocusJourneyMode.custom);
      expect(repeated.config.focusMinutes, 1);
      expect(repeated.focusRound, 1);

      final startTap = FocusJourneyEngine.start(
        repeated,
        start.add(const Duration(minutes: 1)),
      );
      expect(startTap.phase, FocusJourneyPhase.focusRunning);
    });

    test('early End Session keeps partial focus but leaves Summit incomplete', () {
      final config = FocusJourneyConfig.custom(
        focusMinutes: 15,
        breakMinutes: 5,
        rounds: 2,
      );
      final running = FocusJourneyEngine.start(
        FocusJourneyState.initial(config),
        start,
      );
      final ended = FocusJourneyEngine.endSession(
        running,
        start.add(const Duration(minutes: 10)),
      );

      expect(ended.phase, FocusJourneyPhase.ended);
      expect(ended.totalFocusedSeconds, 10 * 60);
      expect(ended.progressAt(start), closeTo(1 / 3, 0.0001));
      expect(ended.progressAt(start), lessThan(1));
      expect(ended.completedFocusBlocks, 0);

      final nextSession = FocusJourneyEngine.startNewSession(ended);
      expect(nextSession.phase, FocusJourneyPhase.focusReady);
      expect(nextSession.isRunning, isFalse);
      expect(nextSession.progressAt(start), 0);
      expect(nextSession.totalFocusedSeconds, 10 * 60);
    });
  });

  group('FocusJourneyEngine Stopwatch', () {
    test('checkpoint is reached every 25 minutes and a break is counted', () {
      final state = FocusJourneyState.initial(FocusJourneyConfig.stopwatch());
      final running = FocusJourneyEngine.start(state, start);
      final at25 = start.add(const Duration(minutes: 25));

      expect(running.progressAt(at25), .25);
      expect(running.nextCheckpointAt(at25).name, 'Whispering Ridge');

      final breakRunning = FocusJourneyEngine.startStopwatchBreak(
        running,
        at25,
      );
      expect(breakRunning.phase, FocusJourneyPhase.breakRunning);
      expect(breakRunning.totalFocusedSeconds, 25 * 60);
      expect(breakRunning.progressAt(at25), .25);
      expect(breakRunning.timerSecondsAt(at25), 0);
      expect(breakRunning.breakStatuses.single, FocusJourneyBarState.active);

      final resumed = FocusJourneyEngine.resumeStopwatch(
        breakRunning,
        at25.add(const Duration(minutes: 3)),
      );
      expect(resumed.phase, FocusJourneyPhase.focusRunning);
      expect(resumed.completedBreaks, 1);
      expect(resumed.totalBreakSeconds, 3 * 60);
      expect(
        resumed.timerSecondsAt(at25.add(const Duration(minutes: 3))),
        25 * 60,
      );
      expect(resumed.breakStatuses.single, FocusJourneyBarState.completed);
    });

    test('100 minutes reaches Summit and Repeat starts Climb 2 at Valley', () {
      final running = FocusJourneyEngine.start(
        FocusJourneyState.initial(FocusJourneyConfig.stopwatch()),
        start,
      );
      final summit = FocusJourneyEngine.refresh(
        running,
        start.add(const Duration(minutes: 100)),
      );

      expect(summit.phase, FocusJourneyPhase.summitReady);
      expect(summit.progressAt(start), 1);
      expect(summit.altitudeMetersAt(start), 3400);
      expect(summit.totalFocusedSeconds, 100 * 60);

      final climbTwo = FocusJourneyEngine.repeat(summit);
      expect(climbTwo.climbNumber, 2);
      expect(climbTwo.phase, FocusJourneyPhase.focusReady);
      expect(climbTwo.isRunning, isFalse);
      expect(climbTwo.progressAt(start), 0);
      expect(climbTwo.totalFocusedSeconds, 100 * 60);
    });
  });

  group('FocusJourneyState', () {
    test('snapshot round-trips configuration, timestamps and break states', () {
      final running = FocusJourneyEngine.start(
        FocusJourneyState.initial(
          FocusJourneyConfig.custom(
            focusMinutes: 20,
            breakMinutes: 5,
            rounds: 3,
          ),
        ),
        start,
      );
      final restored =
          FocusJourneyState.fromJsonString(running.toJsonString());

      expect(restored.config.mode, FocusJourneyMode.custom);
      expect(restored.config.focusMinutes, 20);
      expect(restored.config.rounds, 3);
      expect(restored.phase, FocusJourneyPhase.focusRunning);
      expect(restored.phaseStartedAtUtc, start);
      expect(restored.phaseDeadlineAtUtc, start.add(const Duration(minutes: 20)));
      expect(restored.breakStatuses, hasLength(2));
    });

    test('one focus block receives three intermediate checkpoints', () {
      final state = FocusJourneyState.initial(
        FocusJourneyConfig.deepFocus(),
      );
      expect(state.checkpointThresholds, <double>[.25, .5, .75]);
      expect(
        state.checkpointNames,
        <String>['Pine Trail', 'Whispering Ridge', 'Snowline'],
      );
    });

    test('checkpoint names adapt to the number of rounds', () {
      final twoRounds = FocusJourneyState.initial(
        FocusJourneyConfig.deepFocus(rounds: 2),
      );
      final threeRounds = FocusJourneyState.initial(
        FocusJourneyConfig.deepFocus(rounds: 3),
      );
      final fiveCustomRounds = FocusJourneyState.initial(
        FocusJourneyConfig.custom(
          focusMinutes: 10,
          breakMinutes: 2,
          rounds: 5,
        ),
      );

      expect(twoRounds.checkpointNames, <String>['Whispering Ridge']);
      expect(
        threeRounds.checkpointNames,
        <String>['Pine Trail', 'Whispering Ridge'],
      );
      expect(
        fiveCustomRounds.checkpointNames,
        <String>['Camp 1', 'Camp 2', 'Camp 3', 'Camp 4'],
      );
    });
  });
}
