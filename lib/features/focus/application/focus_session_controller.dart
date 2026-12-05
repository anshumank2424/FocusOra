import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/focus_session_models.dart';
import '../domain/focus_session_repository.dart';

export '../domain/focus_session_models.dart' show FocusMode, FocusModeLabel;

final focusClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class FocusSessionState {
  const FocusSessionState({
    required this.mode,
    required this.durationSeconds,
    required this.remainingSeconds,
    required this.elapsedSeconds,
    required this.isRunning,
    required this.isComplete,
    this.sessionStartedAtUtc,
    this.runStartedAtUtc,
    this.countdownEndsAtUtc,
    this.persistenceError,
    this.taskId,
    this.taskTitle,
    this.taskCategory,
    this.note,
  });

  factory FocusSessionState.forMode(FocusMode mode) {
    final duration = mode.defaultDurationSeconds;
    return FocusSessionState(
      mode: mode,
      durationSeconds: duration,
      remainingSeconds: duration,
      elapsedSeconds: 0,
      isRunning: false,
      isComplete: false,
    );
  }

  factory FocusSessionState.restore(
    FocusSessionSnapshot? snapshot,
    DateTime nowUtc,
  ) {
    if (snapshot == null) {
      return FocusSessionState.forMode(FocusMode.pomodoro);
    }

    final startedAt = snapshot.sessionStartedAtUtc ?? nowUtc;

    if (!snapshot.isRunning) {
      return FocusSessionState(
        mode: snapshot.mode,
        durationSeconds: snapshot.durationSeconds,
        remainingSeconds: snapshot.remainingSeconds,
        elapsedSeconds: snapshot.elapsedSeconds,
        isRunning: false,
        isComplete: false,
        sessionStartedAtUtc: startedAt,
        taskId: snapshot.taskId,
        taskTitle: snapshot.taskTitle,
        taskCategory: snapshot.taskCategory,
        note: snapshot.note,
      );
    }

    if (snapshot.mode.isCountdown) {
      final endAt = snapshot.countdownEndsAtUtc;
      if (endAt == null) {
        return FocusSessionState(
          mode: snapshot.mode,
          durationSeconds: snapshot.durationSeconds,
          remainingSeconds: snapshot.remainingSeconds,
          elapsedSeconds: snapshot.elapsedSeconds,
          isRunning: false,
          isComplete: false,
          sessionStartedAtUtc: startedAt,
          taskId: snapshot.taskId,
          taskTitle: snapshot.taskTitle,
          taskCategory: snapshot.taskCategory,
          note: snapshot.note,
        );
      }

      final remaining = endAt.difference(nowUtc).inSeconds;
      if (remaining <= 0) {
        return FocusSessionState(
          mode: snapshot.mode,
          durationSeconds: snapshot.durationSeconds,
          remainingSeconds: 0,
          elapsedSeconds: snapshot.durationSeconds,
          isRunning: false,
          isComplete: true,
          sessionStartedAtUtc: startedAt,
          taskId: snapshot.taskId,
          taskTitle: snapshot.taskTitle,
          taskCategory: snapshot.taskCategory,
          note: snapshot.note,
        );
      }

      return FocusSessionState(
        mode: snapshot.mode,
        durationSeconds: snapshot.durationSeconds,
        remainingSeconds: remaining,
        elapsedSeconds: snapshot.durationSeconds - remaining,
        isRunning: true,
        isComplete: false,
        sessionStartedAtUtc: startedAt,
        runStartedAtUtc: snapshot.runStartedAtUtc,
        countdownEndsAtUtc: endAt,
        taskId: snapshot.taskId,
        taskTitle: snapshot.taskTitle,
        taskCategory: snapshot.taskCategory,
        note: snapshot.note,
      );
    }

    final runStartedAt = snapshot.runStartedAtUtc;
    if (runStartedAt == null) {
      return FocusSessionState(
        mode: snapshot.mode,
        durationSeconds: snapshot.durationSeconds,
        remainingSeconds: 0,
        elapsedSeconds: snapshot.elapsedSeconds,
        isRunning: false,
        isComplete: false,
        sessionStartedAtUtc: startedAt,
        taskId: snapshot.taskId,
        taskTitle: snapshot.taskTitle,
        taskCategory: snapshot.taskCategory,
        note: snapshot.note,
      );
    }

    final extraSeconds = nowUtc.difference(runStartedAt).inSeconds;
    final elapsed = snapshot.elapsedSeconds + (extraSeconds > 0 ? extraSeconds : 0);
    return FocusSessionState(
      mode: snapshot.mode,
      durationSeconds: 0,
      remainingSeconds: 0,
      elapsedSeconds: elapsed,
      isRunning: true,
      isComplete: false,
      sessionStartedAtUtc: startedAt,
      // Reset the run anchor to now so the next tick only adds new elapsed time.
      runStartedAtUtc: nowUtc,
      taskId: snapshot.taskId,
      taskTitle: snapshot.taskTitle,
      taskCategory: snapshot.taskCategory,
      note: snapshot.note,
    );
  }

  final FocusMode mode;
  final int durationSeconds;
  final int remainingSeconds;
  final int elapsedSeconds;
  final bool isRunning;
  final bool isComplete;
  final DateTime? sessionStartedAtUtc;
  final DateTime? runStartedAtUtc;
  final DateTime? countdownEndsAtUtc;
  final String? persistenceError;
  final int? taskId;
  final String? taskTitle;
  final String? taskCategory;
  final String? note;

  FocusSessionState copyWith({
    FocusMode? mode,
    int? durationSeconds,
    int? remainingSeconds,
    int? elapsedSeconds,
    bool? isRunning,
    bool? isComplete,
    DateTime? sessionStartedAtUtc,
    bool clearSessionStartedAtUtc = false,
    DateTime? runStartedAtUtc,
    bool clearRunStartedAtUtc = false,
    DateTime? countdownEndsAtUtc,
    bool clearCountdownEndsAtUtc = false,
    String? persistenceError,
    bool clearPersistenceError = false,
    int? taskId,
    String? taskTitle,
    String? taskCategory,
    String? note,
    bool clearTask = false,
    bool clearNote = false,
  }) {
    return FocusSessionState(
      mode: mode ?? this.mode,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      isRunning: isRunning ?? this.isRunning,
      isComplete: isComplete ?? this.isComplete,
      sessionStartedAtUtc: clearSessionStartedAtUtc
          ? null
          : sessionStartedAtUtc ?? this.sessionStartedAtUtc,
      runStartedAtUtc:
          clearRunStartedAtUtc ? null : runStartedAtUtc ?? this.runStartedAtUtc,
      countdownEndsAtUtc: clearCountdownEndsAtUtc
          ? null
          : countdownEndsAtUtc ?? this.countdownEndsAtUtc,
      persistenceError:
          clearPersistenceError ? null : persistenceError ?? this.persistenceError,
      taskId: clearTask ? null : taskId ?? this.taskId,
      taskTitle: clearTask ? null : taskTitle ?? this.taskTitle,
      taskCategory: clearTask ? null : taskCategory ?? this.taskCategory,
      note: clearNote ? null : note ?? this.note,
    );
  }
}

final initialFocusSessionSnapshotProvider =
    Provider<FocusSessionSnapshot?>((ref) => null);

final focusSessionProvider =
    NotifierProvider<FocusSessionController, FocusSessionState>(
  FocusSessionController.new,
);

class FocusSessionController extends Notifier<FocusSessionState> {
  Timer? _ticker;
  DateTime? _sessionStartedAtUtc;
  DateTime? _runStartedAtUtc;
  DateTime? _countdownEndsAtUtc;
  int _runBaseElapsedSeconds = 0;
  bool _completionWriteInProgress = false;

  @override
  FocusSessionState build() {
    ref.onDispose(_cancelTicker);

    final snapshot = ref.read(initialFocusSessionSnapshotProvider);
    final restored = FocusSessionState.restore(snapshot, _now().toUtc());

    _sessionStartedAtUtc = restored.sessionStartedAtUtc;
    _runStartedAtUtc = restored.runStartedAtUtc;
    _countdownEndsAtUtc = restored.countdownEndsAtUtc;
    _runBaseElapsedSeconds = restored.elapsedSeconds;

    if (restored.isRunning) {
      _startTicker();
    } else if (snapshot?.isRunning == true &&
        restored.isComplete &&
        restored.sessionStartedAtUtc != null) {
      scheduleMicrotask(() => unawaited(
        _persistCompletedSession(
          restored,
          completedAtUtc: snapshot!.countdownEndsAtUtc,
        ),
      ));
    }

    return restored;
  }

  Future<void> selectMode(FocusMode mode) async {
    if (state.isRunning) return;
    _cancelTicker();
    _clearTimeAnchors();
    state = FocusSessionState.forMode(mode);
    await _clearPersistedActiveSnapshot();
  }

  Future<void> setCustomDuration(int minutes) async {
    if (state.isRunning || minutes < 1 || minutes > 180) return;

    _cancelTicker();
    _clearTimeAnchors();
    final seconds = minutes * 60;
    state = FocusSessionState(
      mode: FocusMode.custom,
      durationSeconds: seconds,
      remainingSeconds: seconds,
      elapsedSeconds: 0,
      isRunning: false,
      isComplete: false,
    );
    await _clearPersistedActiveSnapshot();
  }

  Future<void> start() async {
    if (state.isRunning) return;

    var current = state;
    if (current.isComplete) {
      current = FocusSessionState.forMode(current.mode).copyWith(
        durationSeconds: current.durationSeconds,
        remainingSeconds: current.durationSeconds,
        taskId: current.taskId,
        taskTitle: current.taskTitle,
        taskCategory: current.taskCategory,
        note: current.note,
      );
      _clearTimeAnchors();
    }

    final now = _now().toUtc();
    final remaining = current.mode.isCountdown
        ? (current.remainingSeconds > 0
            ? current.remainingSeconds
            : current.durationSeconds)
        : 0;

    _sessionStartedAtUtc ??= current.sessionStartedAtUtc ?? now;
    _runStartedAtUtc = now;
    _runBaseElapsedSeconds = current.elapsedSeconds;

    if (current.mode.isCountdown) {
      _countdownEndsAtUtc = now.add(Duration(seconds: remaining));
    } else {
      _countdownEndsAtUtc = null;
    }

    state = current.copyWith(
      remainingSeconds: current.mode.isCountdown ? remaining : 0,
      elapsedSeconds: current.mode.isCountdown
          ? current.durationSeconds - remaining
          : current.elapsedSeconds,
      isRunning: true,
      isComplete: false,
      sessionStartedAtUtc: _sessionStartedAtUtc,
      runStartedAtUtc: _runStartedAtUtc,
      countdownEndsAtUtc: _countdownEndsAtUtc,
      clearPersistenceError: true,
    );

    _startTicker();
    await _persistActiveSnapshot();
  }

  Future<void> pause() async {
    if (!state.isRunning) return;

    _tick();
    if (!state.isRunning) return;

    _cancelTicker();
    _runStartedAtUtc = null;
    _countdownEndsAtUtc = null;
    state = state.copyWith(
      isRunning: false,
      clearRunStartedAtUtc: true,
      clearCountdownEndsAtUtc: true,
    );
    await _persistActiveSnapshot();
  }

  Future<void> reset() async {
    _cancelTicker();
    final mode = state.mode;
    final duration = state.durationSeconds;
    _clearTimeAnchors();
    state = FocusSessionState.forMode(mode).copyWith(
      durationSeconds: duration,
      remainingSeconds: duration,
    );
    await _clearPersistedActiveSnapshot();
  }

  Future<void> assignTask({
    int? taskId,
    String? taskTitle,
    String? taskCategory,
  }) async {
    if (state.isComplete) return;

    if (taskId == null) {
      state = state.copyWith(clearTask: true);
    } else {
      state = state.copyWith(
        taskId: taskId,
        taskTitle: taskTitle,
        taskCategory: taskCategory,
      );
    }

    if (state.sessionStartedAtUtc != null) {
      await _persistActiveSnapshot();
    }
  }

  Future<void> saveSessionNote(String value) async {
    if (state.sessionStartedAtUtc == null || state.isComplete) return;

    final cleaned = value.trim();
    state = cleaned.isEmpty
        ? state.copyWith(clearNote: true)
        : state.copyWith(note: cleaned);

    await _persistActiveSnapshot();
  }

  /// Ends a countdown early and records only the elapsed focus time.
  Future<void> finishEarly() async {
    if (!state.mode.isCountdown || state.isComplete) return;

    if (state.isRunning) {
      _tick();
      if (!state.isRunning || state.isComplete) return;
    }
    if (state.elapsedSeconds <= 0) {
      await reset();
      return;
    }

    _cancelTicker();
    _runStartedAtUtc = null;
    _countdownEndsAtUtc = null;
    final completed = state.copyWith(
      remainingSeconds: 0,
      isRunning: false,
      isComplete: true,
      clearRunStartedAtUtc: true,
      clearCountdownEndsAtUtc: true,
    );
    state = completed;
    await _persistCompletedSession(completed, endedEarly: true);
  }

  Future<void> finishStopwatch() async {
    if (state.mode != FocusMode.stopwatch || state.isComplete) {
      return;
    }

    if (state.isRunning) {
      _tick();
    }
    if (state.elapsedSeconds <= 0) return;

    _cancelTicker();
    _runStartedAtUtc = null;
    state = state.copyWith(
      isRunning: false,
      isComplete: true,
      clearRunStartedAtUtc: true,
      clearCountdownEndsAtUtc: true,
    );
    await _persistCompletedSession(state);
  }

  DateTime _now() => ref.read(focusClockProvider)();

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!state.isRunning) return;

    final now = _now().toUtc();
    if (!state.mode.isCountdown) {
      final runStartedAt = _runStartedAtUtc;
      if (runStartedAt == null) return;
      final difference = now.difference(runStartedAt).inSeconds;
      final elapsed =
          _runBaseElapsedSeconds + (difference > 0 ? difference : 0);
      state = state.copyWith(elapsedSeconds: elapsed);
      return;
    }

    final endAt = _countdownEndsAtUtc;
    if (endAt == null) return;

    final remaining = endAt.difference(now).inSeconds;
    if (remaining <= 0) {
      _cancelTicker();
      _runStartedAtUtc = null;
      _countdownEndsAtUtc = null;
      final completed = state.copyWith(
        remainingSeconds: 0,
        elapsedSeconds: state.durationSeconds,
        isRunning: false,
        isComplete: true,
        clearRunStartedAtUtc: true,
        clearCountdownEndsAtUtc: true,
      );
      state = completed;
      unawaited(
        _persistCompletedSession(completed, completedAtUtc: endAt),
      );
      return;
    }

    state = state.copyWith(
      remainingSeconds: remaining,
      elapsedSeconds: state.durationSeconds - remaining,
    );
  }

  Future<void> _persistActiveSnapshot() async {
    final current = state;
    if (current.sessionStartedAtUtc == null) return;

    final snapshot = FocusSessionSnapshot(
      mode: current.mode,
      durationSeconds: current.durationSeconds,
      remainingSeconds: current.remainingSeconds,
      elapsedSeconds: current.elapsedSeconds,
      isRunning: current.isRunning,
      sessionStartedAtUtc: current.sessionStartedAtUtc,
      runStartedAtUtc: current.runStartedAtUtc,
      countdownEndsAtUtc: current.countdownEndsAtUtc,
      taskId: current.taskId,
      taskTitle: current.taskTitle,
      taskCategory: current.taskCategory,
      note: current.note,
    );

    try {
      await ref.read(focusSessionRepositoryProvider).saveActiveSnapshot(snapshot);
      state = state.copyWith(clearPersistenceError: true);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the active session: $error');
      debugPrintStack(stackTrace: stackTrace);
      state = state.copyWith(
        persistenceError: 'This session could not be saved on this device.',
      );
    }
  }

  Future<void> _clearPersistedActiveSnapshot() async {
    try {
      await ref.read(focusSessionRepositoryProvider).clearActiveSnapshot();
      state = state.copyWith(clearPersistenceError: true);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not clear the active session: $error');
      debugPrintStack(stackTrace: stackTrace);
      state = state.copyWith(
        persistenceError: 'The saved session could not be cleared.',
      );
    }
  }

  Future<void> _persistCompletedSession(
    FocusSessionState completed, {
    bool endedEarly = false,
    DateTime? completedAtUtc,
  }) async {
    if (_completionWriteInProgress ||
        completed.sessionStartedAtUtc == null ||
        !completed.isComplete) {
      return;
    }

    _completionWriteInProgress = true;
    final completionTime = completedAtUtc?.toUtc() ?? _now().toUtc();
    final record = FocusSessionRecord(
      mode: completed.mode,
      startedAtUtc: completed.sessionStartedAtUtc!,
      completedAtUtc: completionTime,
      durationSeconds: completed.mode.isCountdown
          ? (endedEarly ? completed.elapsedSeconds : completed.durationSeconds)
          : completed.elapsedSeconds,
      targetDurationSeconds:
          completed.mode.isCountdown ? completed.durationSeconds : 0,
      taskId: completed.taskId,
      taskTitle: completed.taskTitle,
      taskCategory: completed.taskCategory,
      note: completed.note,
    );

    try {
      await ref.read(focusSessionRepositoryProvider).completeSession(record);
      ref.invalidate(recentFocusSessionsProvider);
      if (state.isComplete) {
        state = state.copyWith(clearPersistenceError: true);
      }
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the completed session: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (state.isComplete) {
        state = state.copyWith(
          persistenceError: 'The completed session could not be saved.',
        );
      }
    } finally {
      _completionWriteInProgress = false;
    }
  }

  void _clearTimeAnchors() {
    _sessionStartedAtUtc = null;
    _runStartedAtUtc = null;
    _countdownEndsAtUtc = null;
    _runBaseElapsedSeconds = 0;
  }

  void _cancelTicker() {
    _ticker?.cancel();
    _ticker = null;
  }
}
