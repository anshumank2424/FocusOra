import 'dart:math' as math;

import '../domain/focus_journey_models.dart';

/// Pure, timestamp-driven rules for the FocusOra Valley-to-Summit journey.
///
/// Timed focus blocks and breaks require explicit Start actions. Stopwatch
/// climbs are continuous: every 100 focus minutes rolls into the next climb
/// at the Valley without stopping the stopwatch.
class FocusJourneyEngine {
  static const int stopwatchSummitSeconds = 100 * 60;
  static const int stopwatchCheckpointSeconds = 25 * 60;

  static FocusJourneyState start(
    FocusJourneyState state,
    DateTime now,
  ) {
    final refreshed = refresh(state, now);
    if (!identical(refreshed, state)) return refreshed;

    final isFocusStart =
        state.phase == FocusJourneyPhase.focusReady ||
        state.phase == FocusJourneyPhase.focusPaused;
    final isBreakStart =
        state.phase == FocusJourneyPhase.breakReady ||
        state.phase == FocusJourneyPhase.breakPaused;
    if (!isFocusStart && !isBreakStart) return state;

    final isBreak = isBreakStart;
    final baseElapsed = state.isPaused ? state.phaseElapsedSeconds : 0;
    final targetSeconds = isBreak
        ? state.currentBreakDurationSeconds
        : state.config.focusSeconds;
    final isUnboundedStopwatch =
        state.config.isStopwatch && !state.isSummitBreak;
    final remaining = _boundedInt(
      targetSeconds - baseElapsed,
      0,
      targetSeconds,
    );

    var statuses = state.breakStatuses;
    if (isBreak && !state.config.isStopwatch) {
      if (state.isSummitBreak && statuses.isNotEmpty) {
        statuses = _replaceStatus(
          statuses,
          statuses.length - 1,
          FocusJourneyBarState.active,
        );
      } else if (!state.isSummitBreak) {
        final index = state.completedFocusBlocks - 1;
        if (index >= 0 && index < statuses.length) {
          statuses = _replaceStatus(
            statuses,
            index,
            FocusJourneyBarState.active,
          );
        }
      }
    }

    return state.copyWith(
      phase: isBreak
          ? FocusJourneyPhase.breakRunning
          : FocusJourneyPhase.focusRunning,
      phaseElapsedSeconds: baseElapsed,
      phaseStartedAtUtc: now.toUtc(),
      clearPhaseDeadlineAtUtc: isUnboundedStopwatch,
      phaseDeadlineAtUtc: isUnboundedStopwatch
          ? null
          : now.toUtc().add(Duration(seconds: remaining)),
      sessionStartedAtUtc: state.sessionStartedAtUtc ?? now.toUtc(),
      breakStatuses: statuses,
    );
  }

  static FocusJourneyState pause(
    FocusJourneyState state,
    DateTime now,
  ) {
    final refreshed = refresh(state, now);
    if (!identical(refreshed, state)) return refreshed;
    if (!state.isRunning) return state;

    final elapsed = state.phaseElapsedAt(now);
    return state.copyWith(
      phase: state.phase == FocusJourneyPhase.focusRunning
          ? FocusJourneyPhase.focusPaused
          : FocusJourneyPhase.breakPaused,
      phaseElapsedSeconds: elapsed,
      clearPhaseStartedAtUtc: true,
      clearPhaseDeadlineAtUtc: true,
    );
  }

  static FocusJourneyState refresh(
    FocusJourneyState state,
    DateTime now,
  ) {
    final utcNow = now.toUtc();

    // A persisted stopwatch snapshot from the earlier Summit-ready behavior
    // must also resume at the Valley without requiring a Repeat tap.
    if (state.config.isStopwatch &&
        state.phase == FocusJourneyPhase.summitReady) {
      return state.copyWith(
        phase: FocusJourneyPhase.focusRunning,
        climbFocusedSeconds: 0,
        completedFocusBlocks: 0,
        focusRound: 1,
        skippedBreaks: 0,
        breakStatuses: const <FocusJourneyBarState>[],
        climbNumber: state.climbNumber + 1,
        phaseElapsedSeconds: 0,
        phaseStartedAtUtc: utcNow,
        clearPhaseDeadlineAtUtc: true,
        isSummitBreak: false,
      );
    }

    if (state.phase == FocusJourneyPhase.focusRunning) {
      if (state.config.isStopwatch) {
        final elapsed = state.phaseElapsedAt(utcNow);
        final totalClimbSeconds = state.climbFocusedSeconds + elapsed;
        if (totalClimbSeconds < stopwatchSummitSeconds) return state;

        final completedClimbs =
            totalClimbSeconds ~/ stopwatchSummitSeconds;
        final secondsIntoNextClimb =
            totalClimbSeconds % stopwatchSummitSeconds;

        return state.copyWith(
          phase: FocusJourneyPhase.focusRunning,
          totalFocusedSeconds: state.totalFocusedSeconds + elapsed,
          climbFocusedSeconds: secondsIntoNextClimb,
          completedFocusBlocks: 0,
          focusRound: 1,
          skippedBreaks: 0,
          breakStatuses: const <FocusJourneyBarState>[],
          climbNumber: state.climbNumber + completedClimbs,
          phaseElapsedSeconds: 0,
          phaseStartedAtUtc: utcNow,
          clearPhaseDeadlineAtUtc: true,
          isSummitBreak: false,
        );
      }

      final deadline = state.phaseDeadlineAtUtc;
      if (deadline == null || deadline.isAfter(utcNow)) return state;

      final completedBlocks = state.completedFocusBlocks + 1;
      final isSummit = completedBlocks >= state.config.rounds;
      final nextPhase = isSummit
          ? FocusJourneyPhase.summitReady
          : state.config.breakSeconds > 0
              ? FocusJourneyPhase.breakReady
              : FocusJourneyPhase.focusReady;

      return state.copyWith(
        phase: nextPhase,
        completedFocusBlocks: completedBlocks,
        focusRound: isSummit ? state.config.rounds : completedBlocks + 1,
        totalFocusedSeconds:
            state.totalFocusedSeconds + state.config.focusSeconds,
        climbFocusedSeconds:
            state.climbFocusedSeconds + state.config.focusSeconds,
        phaseElapsedSeconds: 0,
        clearPhaseStartedAtUtc: true,
        clearPhaseDeadlineAtUtc: true,
        isSummitBreak: false,
      );
    }

    if (state.phase == FocusJourneyPhase.breakRunning &&
        !state.config.isStopwatch) {
      final deadline = state.phaseDeadlineAtUtc;
      if (deadline == null || deadline.isAfter(utcNow)) return state;

      final totalBreakSeconds = state.totalBreakSeconds +
          (state.isSummitBreak
              ? state.config.summitBreakMinutes * 60
              : state.config.breakSeconds);
      if (state.isSummitBreak) {
        final statuses = state.breakStatuses.isEmpty
            ? state.breakStatuses
            : _replaceStatus(
                state.breakStatuses,
                state.breakStatuses.length - 1,
                FocusJourneyBarState.completed,
              );
        return state.copyWith(
          phase: FocusJourneyPhase.summitReady,
          totalBreakSeconds: totalBreakSeconds,
          completedBreaks: state.completedBreaks + 1,
          phaseElapsedSeconds: 0,
          clearPhaseStartedAtUtc: true,
          clearPhaseDeadlineAtUtc: true,
          breakStatuses: statuses,
          isSummitBreak: false,
        );
      }

      final index = state.completedFocusBlocks - 1;
      final statuses = index >= 0 && index < state.breakStatuses.length
          ? _replaceStatus(
              state.breakStatuses,
              index,
              FocusJourneyBarState.completed,
            )
          : state.breakStatuses;
      return state.copyWith(
        phase: FocusJourneyPhase.focusReady,
        totalBreakSeconds: totalBreakSeconds,
        completedBreaks: state.completedBreaks + 1,
        phaseElapsedSeconds: 0,
        clearPhaseStartedAtUtc: true,
        clearPhaseDeadlineAtUtc: true,
        breakStatuses: statuses,
        isSummitBreak: false,
      );
    }

    return state;
  }

  static FocusJourneyState skipBreak(
    FocusJourneyState state,
    DateTime now,
  ) {
    final refreshed = refresh(state, now);
    if (!identical(refreshed, state)) return refreshed;
    if (state.phase != FocusJourneyPhase.breakReady ||
        state.isSummitBreak ||
        !state.config.canSkipRegularBreak) {
      return state;
    }

    final index = state.completedFocusBlocks - 1;
    final statuses = index >= 0 && index < state.breakStatuses.length
        ? _replaceStatus(
            state.breakStatuses,
            index,
            FocusJourneyBarState.skipped,
          )
        : state.breakStatuses;
    return state.copyWith(
      phase: FocusJourneyPhase.focusReady,
      skippedBreaks: state.skippedBreaks + 1,
      breakStatuses: statuses,
      phaseElapsedSeconds: 0,
      clearPhaseStartedAtUtc: true,
      clearPhaseDeadlineAtUtc: true,
    );
  }

  /// Prepares the optional post-summit break. The caller must still invoke
  /// [start] after showing the ready state.
  static FocusJourneyState prepareSummitBreak(
    FocusJourneyState state,
  ) {
    if (state.phase != FocusJourneyPhase.summitReady ||
        state.config.summitBreakMinutes <= 0) {
      return state;
    }
    return state.copyWith(
      phase: FocusJourneyPhase.breakReady,
      isSummitBreak: true,
      phaseElapsedSeconds: 0,
      clearPhaseStartedAtUtc: true,
      clearPhaseDeadlineAtUtc: true,
      breakStatuses: <FocusJourneyBarState>[
        ...state.breakStatuses,
        FocusJourneyBarState.upcoming,
      ],
    );
  }

  static FocusJourneyState declineSummitBreak(
    FocusJourneyState state,
  ) {
    if (state.phase != FocusJourneyPhase.breakReady ||
        !state.isSummitBreak) {
      return state;
    }
    final ordinaryBreakCount = state.config.isStopwatch ||
            state.config.breakSeconds == 0
        ? 0
        : math.max(0, state.config.rounds - 1);
    final statuses = List<FocusJourneyBarState>.of(state.breakStatuses);
    if (statuses.length > ordinaryBreakCount) statuses.removeLast();
    return state.copyWith(
      phase: FocusJourneyPhase.summitReady,
      isSummitBreak: false,
      phaseElapsedSeconds: 0,
      clearPhaseStartedAtUtc: true,
      clearPhaseDeadlineAtUtc: true,
      breakStatuses: List<FocusJourneyBarState>.unmodifiable(statuses),
    );
  }

  /// Repeat resets the path to the Valley and preserves the selected setup.
  /// It does not start a timer; the user must explicitly call [start].
  static FocusJourneyState repeat(FocusJourneyState state) {
    if (state.phase != FocusJourneyPhase.summitReady) return state;

    final nextClimbNumber = state.config.isStopwatch
        ? state.climbNumber + 1
        : state.climbNumber;
    return FocusJourneyState.initial(state.config).copyWith(
      totalFocusedSeconds: state.totalFocusedSeconds,
      totalBreakSeconds: state.totalBreakSeconds,
      climbNumber: nextClimbNumber,
      sessionStartedAtUtc: state.sessionStartedAtUtc,
    );
  }

  /// Stopwatch's Break button pauses focus and begins counting break time.
  /// Resume is an explicit user action that ends the break and resumes focus.
  static FocusJourneyState startStopwatchBreak(
    FocusJourneyState state,
    DateTime now,
  ) {
    final refreshed = refresh(state, now);
    if (!identical(refreshed, state)) return refreshed;
    if (!state.config.isStopwatch ||
        (state.phase != FocusJourneyPhase.focusRunning &&
            state.phase != FocusJourneyPhase.focusPaused)) {
      return state;
    }

    final elapsed = state.phaseElapsedAt(now);
    final remaining = stopwatchSummitSeconds - state.climbFocusedSeconds;
    final focusToAdd = _boundedInt(elapsed, 0, remaining);
    if (focusToAdd <= 0) return state;

    final statuses = <FocusJourneyBarState>[
      ...state.breakStatuses,
      FocusJourneyBarState.active,
    ];
    return state.copyWith(
      phase: FocusJourneyPhase.breakRunning,
      totalFocusedSeconds: state.totalFocusedSeconds + focusToAdd,
      climbFocusedSeconds: state.climbFocusedSeconds + focusToAdd,
      phaseElapsedSeconds: 0,
      phaseStartedAtUtc: now.toUtc(),
      clearPhaseDeadlineAtUtc: true,
      breakStatuses: statuses,
      sessionStartedAtUtc: state.sessionStartedAtUtc ?? now.toUtc(),
    );
  }

  static FocusJourneyState resumeStopwatch(
    FocusJourneyState state,
    DateTime now,
  ) {
    if (!state.config.isStopwatch ||
        (state.phase != FocusJourneyPhase.breakRunning &&
            state.phase != FocusJourneyPhase.breakPaused)) {
      return state;
    }

    final breakElapsed = state.phaseElapsedAt(now);
    final statuses = state.breakStatuses.isEmpty
        ? state.breakStatuses
        : _replaceStatus(
            state.breakStatuses,
            state.breakStatuses.length - 1,
            FocusJourneyBarState.completed,
          );
    return state.copyWith(
      phase: FocusJourneyPhase.focusRunning,
      completedBreaks: state.completedBreaks + 1,
      totalBreakSeconds: state.totalBreakSeconds + breakElapsed,
      phaseElapsedSeconds: 0,
      phaseStartedAtUtc: now.toUtc(),
      clearPhaseDeadlineAtUtc: true,
      breakStatuses: statuses,
    );
  }

  static FocusJourneyState endSession(
    FocusJourneyState state,
    DateTime now,
  ) {
    if (state.phase == FocusJourneyPhase.ended) return state;

    final current = refresh(state, now);
    var focusedToAdd = 0;
    var breakToAdd = 0;
    var statuses = current.breakStatuses;
    final wasStopwatchBreak =
        current.config.isStopwatch &&
        (current.phase == FocusJourneyPhase.breakRunning ||
            current.phase == FocusJourneyPhase.breakPaused);

    if (current.phase == FocusJourneyPhase.focusRunning ||
        current.phase == FocusJourneyPhase.focusPaused) {
      focusedToAdd = current.phaseElapsedAt(now);
      if (!current.config.isStopwatch) {
        focusedToAdd =
            _boundedInt(focusedToAdd, 0, current.config.focusSeconds);
      } else {
        focusedToAdd = _boundedInt(
          focusedToAdd,
          0,
          stopwatchSummitSeconds - current.climbFocusedSeconds,
        );
      }
    } else if (current.phase == FocusJourneyPhase.breakRunning ||
        current.phase == FocusJourneyPhase.breakPaused) {
      breakToAdd = current.phaseElapsedAt(now);
      if (!current.config.isStopwatch || current.isSummitBreak) {
        breakToAdd = _boundedInt(
          breakToAdd,
          0,
          current.currentBreakDurationSeconds,
        );
      } else if (statuses.isNotEmpty) {
        statuses = _replaceStatus(
          statuses,
          statuses.length - 1,
          FocusJourneyBarState.completed,
        );
      }
    }

    return current.copyWith(
      phase: FocusJourneyPhase.ended,
      totalFocusedSeconds: current.totalFocusedSeconds + focusedToAdd,
      climbFocusedSeconds: current.climbFocusedSeconds + focusedToAdd,
      totalBreakSeconds: current.totalBreakSeconds + breakToAdd,
      completedBreaks:
          current.completedBreaks + (wasStopwatchBreak ? 1 : 0),
      phaseElapsedSeconds: 0,
      clearPhaseStartedAtUtc: true,
      clearPhaseDeadlineAtUtc: true,
      breakStatuses: statuses,
      isSummitBreak: false,
    );
  }

  static FocusJourneyState startNewSession(FocusJourneyState state) {
    if (state.phase != FocusJourneyPhase.ended) return state;
    return FocusJourneyState.initial(state.config).copyWith(
      totalFocusedSeconds: state.totalFocusedSeconds,
      totalBreakSeconds: state.totalBreakSeconds,
      climbNumber: state.climbNumber,
    );
  }

  static List<FocusJourneyBarState> _replaceStatus(
    List<FocusJourneyBarState> source,
    int index,
    FocusJourneyBarState value,
  ) {
    final copy = List<FocusJourneyBarState>.of(source);
    copy[index] = value;
    return List<FocusJourneyBarState>.unmodifiable(copy);
  }

  static int _boundedInt(int value, int minimum, int maximum) =>
      value.clamp(minimum, maximum).toInt();
}
