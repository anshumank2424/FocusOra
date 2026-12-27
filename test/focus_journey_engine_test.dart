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

    test('Pomodoro preserves configured focus and short-break durations', () {
      final config = FocusJourneyConfig.pomodoro(
        focusMinutes: 40,
        breakMinutes: 7,
      );

      expect(config.mode, FocusJourneyMode.pomodoro);
      expect(config.focusMinutes, 40);
      expect(config.breakMinutes, 7);
      expect(config.rounds, 4);
      expect(config.summitBreakMinutes, 15);
      final restored = FocusJourneyConfig.fromJson(config.toJson());
      expect(restored.focusMinutes, 40);
      expect(restored.breakMinutes, 7);
      expect(restored.mode, FocusJourneyMode.pomodoro);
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

    test('progress remains unchanged while a regular break is running', () {
      final config = FocusJourneyConfig.custom(
        focusMinutes: 10,
        breakMinutes: 5,
        rounds: 2,
      );
      final focus = FocusJourneyEngine.start(
        FocusJourneyState.initial(config),
        start,
      );
      final breakReady = FocusJourneyEngine.refresh(
        focus,
        start.add(const Duration(minutes: 10)),
      );
      final breakStartedAt = start.add(const Duration(minutes: 10));
      final breakRunning = FocusJourneyEngine.start(
        breakReady,
        breakStartedAt,
      );

      expect(breakRunning.progressAt(breakStartedAt), .5);
      expect(
        breakRunning.progressAt(
          breakStartedAt.add(const Duration(minutes: 4)),
        ),
        .5,
      );
      expect(
        breakRunning.totalFocusedSecondsAt(
          breakStartedAt.add(const Duration(minutes: 4)),
        ),
        10 * 60,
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

    test('pausing during a break freezes its countdown', () {
      final config = FocusJourneyConfig.custom(
        focusMinutes: 5,
        breakMinutes: 3,
        rounds: 2,
      );
      final focus = FocusJourneyEngine.start(
        FocusJourneyState.initial(config),
        start,
      );
      final breakStartsAt = start.add(const Duration(minutes: 5));
      final breakReady = FocusJourneyEngine.refresh(focus, breakStartsAt);
      final breakRunning = FocusJourneyEngine.start(
        breakReady,
        breakStartsAt,
      );
      final pausedAt = breakStartsAt.add(const Duration(minutes: 1));
      final paused = FocusJourneyEngine.pause(breakRunning, pausedAt);
      final afterLongPause = pausedAt.add(const Duration(hours: 4));

      expect(paused.phase, FocusJourneyPhase.breakPaused);
      expect(paused.timerSecondsAt(afterLongPause), 2 * 60);
      expect(paused.progressAt(afterLongPause), .5);

      final resumed = FocusJourneyEngine.start(paused, afterLongPause);
      expect(resumed.phase, FocusJourneyPhase.breakRunning);
      expect(
        resumed.phaseDeadlineAtUtc,
        afterLongPause.add(const Duration(minutes: 2)),
      );
      expect(resumed.timerSecondsAt(afterLongPause), 2 * 60);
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

    test('Custom mode can skip a regular break', () {
      final config = FocusJourneyConfig.custom(
        focusMinutes: 2,
        breakMinutes: 3,
        rounds: 2,
      );
      final focus = FocusJourneyEngine.start(
        FocusJourneyState.initial(config),
        start,
      );
      final breakReady = FocusJourneyEngine.refresh(
        focus,
        start.add(const Duration(minutes: 2)),
      );
      final skipped = FocusJourneyEngine.skipBreak(
        breakReady,
        start.add(const Duration(minutes: 2)),
      );

      expect(skipped.phase, FocusJourneyPhase.focusReady);
      expect(skipped.isRunning, isFalse);
      expect(skipped.skippedBreaks, 1);
      expect(skipped.breakStatuses.single, FocusJourneyBarState.skipped);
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

      expect(
        state.breakStatuses,
        <FocusJourneyBarState>[
          FocusJourneyBarState.completed,
          FocusJourneyBarState.completed,
          FocusJourneyBarState.completed,
        ],
      );

      final preparedBreak = FocusJourneyEngine.prepareSummitBreak(state);
      expect(preparedBreak.phase, FocusJourneyPhase.breakReady);
      expect(preparedBreak.isSummitBreak, isTrue);
      expect(preparedBreak.isRunning, isFalse);
      expect(preparedBreak.breakStatuses, hasLength(4));
      expect(preparedBreak.breakStatuses.last, FocusJourneyBarState.upcoming);

      final breakStarted = FocusJourneyEngine.start(preparedBreak, cursor);
      expect(breakStarted.phase, FocusJourneyPhase.breakRunning);
      expect(breakStarted.breakStatuses.last, FocusJourneyBarState.active);
      final breakCompleted = FocusJourneyEngine.refresh(
        breakStarted,
        cursor.add(const Duration(minutes: 15)),
      );
      expect(breakCompleted.phase, FocusJourneyPhase.summitReady);
      expect(breakCompleted.isRunning, isFalse);
      expect(breakCompleted.breakStatuses, hasLength(4));
      expect(breakCompleted.breakStatuses.last, FocusJourneyBarState.completed);

      final declined = FocusJourneyEngine.declineSummitBreak(preparedBreak);
      expect(declined.phase, FocusJourneyPhase.summitReady);
      expect(declined.isSummitBreak, isFalse);
      expect(declined.breakStatuses, hasLength(3));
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

    test('stopwatch reaches its 50 and 75 minute checkpoints', () {
      final running = FocusJourneyEngine.start(
        FocusJourneyState.initial(FocusJourneyConfig.stopwatch()),
        start,
      );
      final at50 = start.add(const Duration(minutes: 50));
      final at75 = start.add(const Duration(minutes: 75));

      expect(running.progressAt(at50), .5);
      expect(
        running.checkpointsAt(at50).map((item) => item.completed).toList(),
        <bool>[true, true, false],
      );
      expect(running.nextCheckpointAt(at50).name, 'Snowline');

      expect(running.progressAt(at75), .75);
      expect(
        running.checkpointsAt(at75).every((item) => item.completed),
        isTrue,
      );
      expect(running.nextCheckpointAt(at75).name, 'THE SUMMIT');
    });

    test('100 minutes automatically starts Climb 2 at Valley and keeps running', () {
      final running = FocusJourneyEngine.start(
        FocusJourneyState.initial(FocusJourneyConfig.stopwatch()),
        start,
      );
      final at100 = start.add(const Duration(minutes: 100));
      final climbTwo = FocusJourneyEngine.refresh(running, at100);

      expect(climbTwo.phase, FocusJourneyPhase.focusRunning);
      expect(climbTwo.isRunning, isTrue);
      expect(climbTwo.climbNumber, 2);
      expect(climbTwo.progressAt(at100), 0);
      expect(climbTwo.altitudeMetersAt(at100), 1180);
      expect(climbTwo.timerSecondsAt(at100), 0);
      expect(climbTwo.totalFocusedSeconds, 100 * 60);
      expect(climbTwo.completedFocusBlocks, 0);

      final at101 = at100.add(const Duration(minutes: 1));
      final stillRunning = FocusJourneyEngine.refresh(climbTwo, at101);
      expect(stillRunning.phase, FocusJourneyPhase.focusRunning);
      expect(stillRunning.climbNumber, 2);
      expect(stillRunning.progressAt(at101), closeTo(.01, 0.0001));
      expect(stillRunning.timerSecondsAt(at101), 60);
      expect(stillRunning.totalFocusedSecondsAt(at101), 101 * 60);
    });

    test('stopwatch catches up multiple climbs after a long background gap', () {
      final running = FocusJourneyEngine.start(
        FocusJourneyState.initial(FocusJourneyConfig.stopwatch()),
        start,
      );
      final at250 = start.add(const Duration(minutes: 250));
      final refreshed = FocusJourneyEngine.refresh(running, at250);

      expect(refreshed.phase, FocusJourneyPhase.focusRunning);
      expect(refreshed.isRunning, isTrue);
      expect(refreshed.climbNumber, 3);
      expect(refreshed.progressAt(at250), .5);
      expect(refreshed.totalFocusedSeconds, 250 * 60);
      expect(refreshed.totalFocusedSecondsAt(at250), 250 * 60);
    });

    test('legacy stopwatch Summit snapshots resume at Climb 2 automatically', () {
      final legacySummit = FocusJourneyState.initial(
        FocusJourneyConfig.stopwatch(),
      ).copyWith(
        phase: FocusJourneyPhase.summitReady,
        totalFocusedSeconds: 100 * 60,
        climbFocusedSeconds: 100 * 60,
        completedFocusBlocks: 4,
        focusRound: 4,
      );
      final resumed = FocusJourneyEngine.refresh(
        legacySummit,
        start.add(const Duration(minutes: 20)),
      );

      expect(resumed.phase, FocusJourneyPhase.focusRunning);
      expect(resumed.isRunning, isTrue);
      expect(resumed.climbNumber, 2);
      expect(resumed.progressAt(start), 0);
      expect(resumed.totalFocusedSeconds, 100 * 60);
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
    test('checkpoint thresholds are exact for 2, 3, and 4 rounds', () {
      expect(
        FocusJourneyState.initial(
          FocusJourneyConfig.deepFocus(rounds: 2),
        ).checkpointThresholds,
        <double>[.5],
      );
      expect(
        FocusJourneyState.initial(
          FocusJourneyConfig.deepFocus(rounds: 3),
        ).checkpointThresholds,
        <double>[1 / 3, 2 / 3],
      );
      expect(
        FocusJourneyState.initial(
          FocusJourneyConfig.deepFocus(rounds: 4),
        ).checkpointThresholds,
        <double>[.25, .5, .75],
      );
    });
  });
}
