import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/focus_journey_models.dart';
import '../domain/focus_journey_repository.dart';
import '../domain/focus_session_repository.dart';
import 'focus_journey_engine.dart';
import 'focus_session_controller.dart';
import '../domain/focus_session_models.dart';

final focusJourneyClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

final initialFocusJourneySnapshotJsonProvider =
    Provider<String?>((ref) => null);

final focusJourneyRepositoryProvider =
    Provider<FocusJourneyRepository>((ref) {
  final repository = ref.watch(focusSessionRepositoryProvider);
  if (repository is FocusJourneyRepository) {
    return repository as FocusJourneyRepository;
  }
  throw StateError(
    'The configured FocusOra repository does not support journey snapshots.',
  );
});

final focusJourneyProvider =
    NotifierProvider<FocusJourneyController, FocusJourneyState>(
  FocusJourneyController.new,
);

class FocusJourneyController extends Notifier<FocusJourneyState> {
  Timer? _ticker;

  /// Explicit completion notification actions start the selected journey phase.
  Future<void> startNotificationPhase({bool? breakRequested}) async {
    await refresh();
    if (state.phase == FocusJourneyPhase.ended) await startNewSession();
    if (state.phase == FocusJourneyPhase.summitReady) {
      if (breakRequested == true) {
        await prepareSummitBreak();
      } else {
        await repeat();
      }
    }
    if (breakRequested == false && state.phase == FocusJourneyPhase.breakReady) {
      await skipBreak();
    }
    if (state.phase != FocusJourneyPhase.focusReady &&
        state.phase != FocusJourneyPhase.breakReady) return;
    final isBreak = state.phase == FocusJourneyPhase.breakReady;
    final mode = isBreak
        ? (state.isSummitBreak ? FocusMode.longBreak : FocusMode.shortBreak)
        : switch (state.config.mode) {
            FocusJourneyMode.pomodoro => FocusMode.pomodoro,
            FocusJourneyMode.deepFocus => FocusMode.deepFocus,
            FocusJourneyMode.custom => FocusMode.custom,
            FocusJourneyMode.stopwatch => FocusMode.stopwatch,
          };
    final seconds = isBreak ? state.currentBreakDurationSeconds : state.config.focusSeconds;
    final legacy = ref.read(focusSessionProvider.notifier);
    await legacy.configureJourneyPhase(mode: mode, durationSeconds: seconds);
    await legacy.start();
    await start();
  }

  Future<void> syncFromRepository() async {
    final json = await ref.read(focusJourneyRepositoryProvider).getActiveJourneySnapshotJson();
    if (json == null) return;
    final saved = FocusJourneyState.fromJsonString(json);
    if (saved.toJsonString() == state.toJsonString()) return;
    _cancelTicker();
    state = FocusJourneyEngine.refresh(saved, _now());
    if (state.isRunning) _startTicker();
  }

  @override
  FocusJourneyState build() {
    ref.onDispose(_cancelTicker);

    final encoded = ref.watch(initialFocusJourneySnapshotJsonProvider);
    FocusJourneyState restored;
    try {
      restored = encoded == null
          ? FocusJourneyState.initial(FocusJourneyConfig.pomodoro())
          : FocusJourneyState.fromJsonString(encoded);
    } catch (error) {
      restored = FocusJourneyState.initial(FocusJourneyConfig.pomodoro())
          .copyWith(
        persistenceError: 'The saved mountain journey could not be read.',
      );
    }

    final current = FocusJourneyEngine.refresh(restored, _now());
    if (!identical(current, restored)) {
      scheduleMicrotask(() => unawaited(_persistValue(current)));
    }
    if (current.isRunning) _startTicker();
    return current;
  }

  Future<void> configure(FocusJourneyConfig config) async {
    if (state.isRunning ||
        (state.sessionStartedAtUtc != null &&
            state.phase != FocusJourneyPhase.ended)) {
      return;
    }
    _cancelTicker();
    state = FocusJourneyState.initial(config);
    await _persist();
  }

  /// Starts only a ready or paused phase. Completed phases are first reconciled
  /// to their next ready state; this call never starts that next phase too.
  Future<void> start() async {
    final next = FocusJourneyEngine.start(state, _now());
    if (identical(next, state)) return;
    state = next.copyWith(clearPersistenceError: true);
    if (state.isRunning) {
      _startTicker();
    } else {
      _cancelTicker();
    }
    await _persist();
  }

  Future<void> pause() async {
    final next = FocusJourneyEngine.pause(state, _now());
    if (identical(next, state)) return;
    state = next.copyWith(clearPersistenceError: true);
    _cancelTicker();
    await _persist();
  }

  Future<void> refresh() async {
    final next = FocusJourneyEngine.refresh(state, _now());
    if (identical(next, state)) {
      if (state.isRunning) {
        state = state.copyWith(tickVersion: state.tickVersion + 1);
      }
      return;
    }
    state = next.copyWith(clearPersistenceError: true);
    if (state.isRunning) {
      _startTicker();
    } else {
      _cancelTicker();
    }
    await _persist();
  }

  Future<void> skipBreak() async {
    final next = FocusJourneyEngine.skipBreak(state, _now());
    if (identical(next, state)) return;
    state = next.copyWith(clearPersistenceError: true);
    _cancelTicker();
    await _persist();
  }

  Future<void> prepareSummitBreak() async {
    final next = FocusJourneyEngine.prepareSummitBreak(state);
    if (identical(next, state)) return;
    state = next.copyWith(clearPersistenceError: true);
    await _persist();
  }

  Future<void> declineSummitBreak() async {
    final next = FocusJourneyEngine.declineSummitBreak(state);
    if (identical(next, state)) return;
    state = next.copyWith(clearPersistenceError: true);
    await _persist();
  }

  /// Returns to the Valley with the same setup. Start remains a separate action.
  Future<void> repeat() async {
    final next = FocusJourneyEngine.repeat(state);
    if (identical(next, state)) return;
    _cancelTicker();
    state = next.copyWith(clearPersistenceError: true);
    await _persist();
  }

  Future<void> startStopwatchBreak() async {
    final next = FocusJourneyEngine.startStopwatchBreak(state, _now());
    if (identical(next, state)) return;
    state = next.copyWith(clearPersistenceError: true);
    if (state.isRunning) {
      _startTicker();
    } else {
      _cancelTicker();
    }
    await _persist();
  }

  /// The Resume tap ends a stopwatch break and explicitly resumes focus.
  Future<void> resumeStopwatch() async {
    final next = FocusJourneyEngine.resumeStopwatch(state, _now());
    if (identical(next, state)) return;
    state = next.copyWith(clearPersistenceError: true);
    if (state.isRunning) {
      _startTicker();
    } else {
      _cancelTicker();
    }
    await _persist();
  }

  Future<void> endSession() async {
    final next = FocusJourneyEngine.endSession(state, _now());
    if (identical(next, state)) return;
    _cancelTicker();
    state = next.copyWith(clearPersistenceError: true);
    await _persist();
  }

  /// Starts another journey at the Valley after an early end. The accumulated
  /// focus total is retained; path progress and checkpoints reset to zero.
  Future<void> startNewSession() async {
    final next = FocusJourneyEngine.startNewSession(state);
    if (identical(next, state)) return;
    _cancelTicker();
    state = next.copyWith(clearPersistenceError: true);
    await _persist();
  }

  /// Clears the completed/ended journey so the existing setup screen returns.
  Future<void> dismiss() async {
    _cancelTicker();
    state = FocusJourneyState.initial(state.config);
    try {
      await ref.read(focusJourneyRepositoryProvider).clearActiveJourneySnapshot();
    } catch (_) {
      state = state.copyWith(
        persistenceError: 'The saved journey could not be cleared.',
      );
    }
  }


  DateTime _now() => ref.read(focusJourneyClockProvider)().toUtc();

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => unawaited(_tick()),
    );
  }

  Future<void> _tick() async {
    if (!state.isRunning) return;
    final next = FocusJourneyEngine.refresh(state, _now());
    if (identical(next, state)) {
      state = state.copyWith(tickVersion: state.tickVersion + 1);
      return;
    }

    state = next.copyWith(clearPersistenceError: true);
    if (state.isRunning) {
      _startTicker();
    } else {
      _cancelTicker();
    }
    await _persist();
  }

  Future<void> _persist() => _persistValue(state);

  Future<void> _persistValue(FocusJourneyState value) async {
    try {
      await ref
          .read(focusJourneyRepositoryProvider)
          .saveActiveJourneySnapshotJson(value.toJsonString());
      if (state.persistenceError != null) {
        state = state.copyWith(clearPersistenceError: true);
      }
    } catch (error) {
      state = state.copyWith(
        persistenceError: 'The mountain journey could not be saved.',
      );
    }
  }

  void _cancelTicker() {
    _ticker?.cancel();
    _ticker = null;
  }
}
