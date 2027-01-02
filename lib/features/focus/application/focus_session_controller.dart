import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/focus_session_models.dart';
import '../domain/focus_session_repository.dart';
import '../domain/focus_journey_models.dart';
import '../domain/focus_journey_repository.dart';
import 'focus_session_state.dart';
import 'focus_session_end_policy.dart';
import 'focus_session_durations.dart';
import 'focus_session_repeat_all.dart';

export 'focus_session_state.dart';

export '../domain/focus_session_models.dart' show FocusMode, FocusModeLabel;

final focusClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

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
  FocusSessionState? _pendingCompletion;
  DateTime? _pendingCompletionTime;
  bool _pendingEndedEarly = false;
  bool _adoptingRepositoryState = false;

  /// Repository changes already came from the notification action handler.
  /// Listeners must not replay them as new foreground journey commands.
  bool get isAdoptingRepositoryState => _adoptingRepositoryState;

  Future<void> _ensureCompletionSaved() async {
    final pending = _pendingCompletion;
    if (pending == null) return;
    await _persistCompletedSession(pending,
        endedEarly: _pendingEndedEarly, completedAtUtc: _pendingCompletionTime);
    if (_pendingCompletion != null) {
      throw StateError('The completed session could not be saved. Please retry.');
    }
  }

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

    final configuredMinutes = switch (mode) {
      FocusMode.pomodoro ||
      FocusMode.shortBreak ||
      FocusMode.longBreak =>
        (await ref.read(focusSessionDurationsProvider.future)).minutesFor(mode),
      _ => null,
    };
    final base = FocusSessionState.forMode(mode);
    state = configuredMinutes == null
        ? base
        : base.copyWith(
            durationSeconds: configuredMinutes * 60,
            remainingSeconds: configuredMinutes * 60,
          );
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

  /// Updates a Pomodoro preset without changing the selected session mode.
  Future<void> setPomodoroDuration(int minutes) async {
    if (state.isRunning ||
        state.mode != FocusMode.pomodoro ||
        minutes < 1 ||
        minutes > 180) {
      return;
    }

    _cancelTicker();
    _clearTimeAnchors();
    final seconds = minutes * 60;
    state = FocusSessionState.forMode(FocusMode.pomodoro).copyWith(
      durationSeconds: seconds,
      remainingSeconds: seconds,
    );
    await _clearPersistedActiveSnapshot();
  }

  /// Configures the legacy notification/history session for one phase of a
  /// mountain journey. Journey state remains authoritative for transitions.
  Future<void> configureJourneyPhase({
    required FocusMode mode,
    required int durationSeconds,
  }) async {
    await _ensureCompletionSaved();
    if (state.isRunning && state.mode.isCountdown) {
      await completeJourneyCountdownPhase();
    }
    if (state.isRunning) return;

    _cancelTicker();
    _clearTimeAnchors();
    final safeDuration =
        mode.isCountdown ? durationSeconds.clamp(1, 10800).toInt() : 0;
    state = FocusSessionState(
      mode: mode,
      durationSeconds: safeDuration,
      remainingSeconds: safeDuration,
      elapsedSeconds: 0,
      isRunning: false,
      isComplete: false,
      taskId: state.taskId,
      taskTitle: state.taskTitle,
      taskCategory: state.taskCategory,
      note: state.note,
    );
    await _clearPersistedActiveSnapshot();
  }

  /// Completes a mirrored countdown after the journey engine has already
  /// entered its next ready phase. This closes small ticker scheduling gaps.
  Future<void> completeJourneyCountdownPhase({
    bool suppressCompletionNotification = true,
  }) async {
    if (!state.isRunning || !state.mode.isCountdown) return;
    final completedAt = _countdownEndsAtUtc;
    final completed = state.copyWith(
      remainingSeconds: 0,
      elapsedSeconds: state.durationSeconds,
      isRunning: false,
      isComplete: true,
      suppressCompletionNotification: suppressCompletionNotification,
      clearRunStartedAtUtc: true,
      clearCountdownEndsAtUtc: true,
    );
    _cancelTicker();
    _runStartedAtUtc = null;
    _countdownEndsAtUtc = null;
    state = completed;
    await _persistCompletedSession(
      completed,
      completedAtUtc: completedAt,
    );
  }

  /// Discards an unbounded mirrored phase, used for a stopwatch break so its
  /// time does not get counted as focused time in legacy history.
  Future<void> discardJourneyPhase() async {
    await _ensureCompletionSaved();
    _cancelTicker();
    _clearTimeAnchors();
    state = FocusSessionState.forMode(state.mode).copyWith(
      taskId: state.taskId,
      taskTitle: state.taskTitle,
      taskCategory: state.taskCategory,
      note: state.note,
    );
    await _clearPersistedActiveSnapshot();
  }

  Future<void> start() async {
    await _ensureCompletionSaved();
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
    // Never pause a repository session that this controller has not loaded.
    if (!state.isRunning || state.sessionStartedAtUtc == null) return;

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

  /// Adds two minutes to an active or paused break without changing the
  /// timestamp-based countdown model used for background restoration.
  Future<void> extendBreakByTwoMinutes() async {
    if (!state.mode.isBreak ||
        !state.mode.isCountdown ||
        state.isComplete ||
        state.sessionStartedAtUtc == null) {
      return;
    }

    if (state.isRunning) {
      _tick();
      if (!state.isRunning || state.isComplete) return;
    }

    const extension = Duration(minutes: 2);
    final extraSeconds = extension.inSeconds;
    if (state.isRunning) {
      final endAt = _countdownEndsAtUtc;
      if (endAt == null) return;
      _countdownEndsAtUtc = endAt.add(extension);
    }

    state = state.copyWith(
      durationSeconds: state.durationSeconds + extraSeconds,
      remainingSeconds: state.remainingSeconds + extraSeconds,
      countdownEndsAtUtc: _countdownEndsAtUtc,
    );
    await _persistActiveSnapshot();
  }

  Future<void> reset() async {
    await _ensureCompletionSaved();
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
  /// Shared foreground End Session behavior. Notification Stop calls this
  /// same policy through SessionActionHandler in the background isolate.
  Future<void> endSession() async {
    if (state.isComplete) {
      await _ensureCompletionSaved();
      return;
    }
    if (state.sessionStartedAtUtc == null) return;

    if (state.isRunning) {
      _tick();
      if (state.isComplete) return;
    }

    final disposition = focusSessionEndDisposition(
      mode: state.mode,
      elapsedSeconds: state.elapsedSeconds,
    );
    switch (disposition) {
      case FocusSessionEndDisposition.discardEmptyCountdown:
        await reset();
        return;
      case FocusSessionEndDisposition.keepEmptyStopwatch:
        return;
      case FocusSessionEndDisposition.savePartial:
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
        await _persistCompletedSession(
          completed,
          endedEarly: completed.mode.isCountdown,
        );
        return;
    }
  }

  Future<void> finishEarly() async {
    if (!state.mode.isCountdown) return;
    await endSession();
  }

  Future<void> finishStopwatch() async {
    if (state.mode != FocusMode.stopwatch) return;
    await endSession();
  }

  /// Checks whether a notification-isolate action changed the persisted
  /// session while this app isolate was already resumed. It does not refresh
  /// notifications unless the persisted state actually differs.
  Future<void> syncFromRepository() async {
    final current = state;
    try {
      final snapshot = await ref
          .read(focusSessionRepositoryProvider)
          .getActiveSnapshot();
      if (snapshot == null) {
        if (current.sessionStartedAtUtc != null && !current.isComplete) {
          await reloadFromRepository();
        }
        return;
      }

      final persistedStart = snapshot.sessionStartedAtUtc;
      final currentStart = current.sessionStartedAtUtc;
      final sameSession = persistedStart != null &&
          currentStart != null &&
          persistedStart.toUtc().millisecondsSinceEpoch ==
              currentStart.toUtc().millisecondsSinceEpoch;
      final persisted = FocusSessionState.restore(snapshot, _now().toUtc());
      final changed = !sameSession ||
          current.isRunning != persisted.isRunning ||
          current.isComplete != persisted.isComplete ||
          current.mode != persisted.mode ||
          current.durationSeconds != persisted.durationSeconds ||
          (!persisted.isRunning &&
              current.elapsedSeconds != persisted.elapsedSeconds) ||
          current.taskId != persisted.taskId ||
          current.taskTitle != persisted.taskTitle ||
          current.taskCategory != persisted.taskCategory ||
          current.note != persisted.note ||
          current.countdownEndsAtUtc != persisted.countdownEndsAtUtc;
      if (changed) await reloadFromRepository();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not check for background session actions: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> reloadFromRepository() async {
    final previous = state;
    try {
      final repository = ref.read(focusSessionRepositoryProvider);
      final snapshot = await repository.getActiveSnapshot();
      if (snapshot != null) {
        final restored = FocusSessionState.restore(snapshot, _now().toUtc());
        _adoptSessionState(restored);
        if (restored.isComplete) {
          await _persistCompletedSession(
            restored,
            completedAtUtc: snapshot.countdownEndsAtUtc,
          );
          ref.invalidate(recentFocusSessionsProvider);
        }
        return;
      }

      final previousStart = previous.sessionStartedAtUtc;
      if (previousStart == null || previous.isComplete) return;

      final recent = await repository.getRecentSessions(limit: 50);
      for (final record in recent) {
        if (record.startedAtUtc.toUtc().millisecondsSinceEpoch ==
            previousStart.toUtc().millisecondsSinceEpoch) {
          _adoptSessionState(
            FocusSessionState(
              mode: record.mode,
              durationSeconds: record.targetDurationSeconds,
              remainingSeconds: 0,
              elapsedSeconds: record.durationSeconds,
              isRunning: false,
              isComplete: true,
              suppressCompletionNotification: true,
              sessionStartedAtUtc: record.startedAtUtc,
              taskId: record.taskId,
              taskTitle: record.taskTitle,
              taskCategory: record.taskCategory,
              note: record.note,
            ),
          );
          ref.invalidate(recentFocusSessionsProvider);
          return;
        }
      }

      _adoptSessionState(
        FocusSessionState.forMode(previous.mode).copyWith(
          durationSeconds: previous.durationSeconds,
          remainingSeconds: previous.durationSeconds,
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not restore its session from SQLite: $error');
      debugPrintStack(stackTrace: stackTrace);
      state = state.copyWith(
        persistenceError: 'The saved session could not be reloaded.',
      );
    }
  }

  void _adoptSessionState(FocusSessionState next) {
    _cancelTicker();
    _sessionStartedAtUtc = next.sessionStartedAtUtc;
    _runStartedAtUtc = next.runStartedAtUtc;
    _countdownEndsAtUtc = next.countdownEndsAtUtc;
    _runBaseElapsedSeconds = next.elapsedSeconds;
    _adoptingRepositoryState = true;
    try {
      state = next.copyWith(clearPersistenceError: true);
    } finally {
      _adoptingRepositoryState = false;
    }
    if (state.isRunning) _startTicker();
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

    final remaining = (endAt.difference(now).inMicroseconds + 999999) ~/ 1000000;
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
    _pendingCompletion = completed;
    _pendingCompletionTime = completionTime;
    _pendingEndedEarly = endedEarly;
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
      final repository = ref.read(focusSessionRepositoryProvider);
      final expectedSnapshot = await repository.getActiveSnapshot();
      final sameActiveSession = expectedSnapshot != null &&
          expectedSnapshot.sessionStartedAtUtc?.toUtc().millisecondsSinceEpoch ==
              completed.sessionStartedAtUtc!.toUtc().millisecondsSinceEpoch;
      final sameCountdownDeadline = endedEarly ||
          !completed.mode.isCountdown ||
          expectedSnapshot?.countdownEndsAtUtc?.toUtc().millisecondsSinceEpoch ==
              completionTime.millisecondsSinceEpoch;
      var completedSessionSaved = false;
      if (sameActiveSession && sameCountdownDeadline) {
        completedSessionSaved = await repository.completeActiveSessionIfCurrent(
          record,
          expectedSnapshot,
        );
      }
      _pendingCompletion = null;
      ref.invalidate(recentFocusSessionsProvider);
      var journeyActive = false;
      if (repository is FocusJourneyRepository) {
        final journeyJson =
            await (repository as FocusJourneyRepository)
                .getActiveJourneySnapshotJson();
        if (journeyJson != null) {
          try {
            journeyActive =
                FocusJourneyState.fromJsonString(journeyJson).phase !=
                    FocusJourneyPhase.ended;
          } catch (_) {
            journeyActive = true;
          }
        }
      }
      if (completedSessionSaved && !endedEarly && !journeyActive) {
        await _advanceRepeatAllCycle(completed);
      }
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

  Future<void> _advanceRepeatAllCycle(
    FocusSessionState completed,
  ) async {
    try {
      final nextMode = await nextFocusSessionRepeatMode(completed.mode);
      if (nextMode == null ||
          !state.isComplete ||
          state.mode != completed.mode ||
          state.sessionStartedAtUtc != completed.sessionStartedAtUtc) {
        return;
      }

      final durations = await ref.read(focusSessionDurationsProvider.future);
      if (!state.isComplete ||
          state.mode != completed.mode ||
          state.sessionStartedAtUtc != completed.sessionStartedAtUtc) {
        return;
      }

      final nextDurationSeconds = durations.minutesFor(nextMode) * 60;
      _cancelTicker();
      _clearTimeAnchors();
      state = FocusSessionState.forMode(nextMode).copyWith(
        durationSeconds: nextDurationSeconds,
        remainingSeconds: nextDurationSeconds,
      );
      // The prior row was committed and its active snapshot cleared atomically.
      // Start immediately so the next mode gets a fresh timestamped snapshot.
      await start();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not advance the Repeat All cycle: $error');
      debugPrintStack(stackTrace: stackTrace);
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
