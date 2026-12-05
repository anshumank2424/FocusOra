import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/focus_session_models.dart';
import '../domain/focus_session_repository.dart';
import 'focus_session_state.dart';
import 'session_action_handler.dart';

export 'focus_session_state.dart';

export '../domain/focus_session_models.dart' show FocusMode, FocusModeLabel;

final focusClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final focusSessionActionNotificationServiceProvider =
    Provider<SessionActionNotificationService>(
  (ref) => NoopSessionActionNotificationService(),
);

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

    if (!state.isComplete && state.sessionStartedAtUtc != null) {
      try {
        final resumed = await _sessionActionHandler().resume(
          expectedSessionStartedAtUtc: state.sessionStartedAtUtc,
        );
        if (resumed != null) {
          _adoptSessionState(resumed);
        } else {
          await reloadFromRepository();
        }
      } catch (error, stackTrace) {
        debugPrint('FocusOra could not resume the persisted session: $error');
        debugPrintStack(stackTrace: stackTrace);
        state = state.copyWith(
          persistenceError: 'The session could not be resumed on this device.',
        );
      }
      return;
    }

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
    final expectedSessionStartedAtUtc = state.sessionStartedAtUtc;
    // A null token means "any active session" to the shared handler. The
    // foreground controller must never issue an unrestricted action when its
    // local state does not represent a persisted session.
    if (expectedSessionStartedAtUtc == null) return;

    try {
      final paused = await _sessionActionHandler().pause(
        expectedSessionStartedAtUtc: expectedSessionStartedAtUtc,
      );
      if (paused != null) {
        _adoptSessionState(paused);
      } else {
        await reloadFromRepository();
      }
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not pause the persisted session: $error');
      debugPrintStack(stackTrace: stackTrace);
      state = state.copyWith(
        persistenceError: 'The session could not be paused on this device.',
      );
    }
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
    final expectedSessionStartedAtUtc = state.sessionStartedAtUtc;
    if (!state.mode.isCountdown ||
        state.isComplete ||
        expectedSessionStartedAtUtc == null) {
      return;
    }

    try {
      final stopped = await _sessionActionHandler().stop(
        expectedSessionStartedAtUtc: expectedSessionStartedAtUtc,
      );
      if (stopped != null) {
        _adoptSessionState(stopped);
        if (stopped.isComplete) ref.invalidate(recentFocusSessionsProvider);
      } else {
        await reloadFromRepository();
      }
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not stop the persisted countdown: $error');
      debugPrintStack(stackTrace: stackTrace);
      state = state.copyWith(
        persistenceError: 'The session could not be stopped on this device.',
      );
    }
  }

  Future<void> finishStopwatch() async {
    final expectedSessionStartedAtUtc = state.sessionStartedAtUtc;
    if (state.mode != FocusMode.stopwatch ||
        state.isComplete ||
        expectedSessionStartedAtUtc == null) {
      return;
    }

    try {
      final stopped = await _sessionActionHandler().stop(
        expectedSessionStartedAtUtc: expectedSessionStartedAtUtc,
      );
      if (stopped != null) {
        _adoptSessionState(stopped);
        if (stopped.isComplete) ref.invalidate(recentFocusSessionsProvider);
      } else {
        await reloadFromRepository();
      }
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not stop the persisted stopwatch: $error');
      debugPrintStack(stackTrace: stackTrace);
      state = state.copyWith(
        persistenceError: 'The stopwatch could not be stopped on this device.',
      );
    }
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
      final restored = await _sessionActionHandler().restoreNotifications();
      if (restored != null) {
        _adoptSessionState(restored);
        if (restored.isComplete) ref.invalidate(recentFocusSessionsProvider);
        return;
      }

      final previousStart = previous.sessionStartedAtUtc;
      if (previousStart == null || previous.isComplete) return;

      final recent = await ref
          .read(focusSessionRepositoryProvider)
          .getRecentSessions(limit: 50);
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

  SessionActionHandler _sessionActionHandler() => SessionActionHandler(
        repository: ref.read(focusSessionRepositoryProvider),
        notifications:
            ref.read(focusSessionActionNotificationServiceProvider),
        clock: _now,
      );

  void _adoptSessionState(FocusSessionState next) {
    _cancelTicker();
    _sessionStartedAtUtc = next.sessionStartedAtUtc;
    _runStartedAtUtc = next.runStartedAtUtc;
    _countdownEndsAtUtc = next.countdownEndsAtUtc;
    _runBaseElapsedSeconds = next.elapsedSeconds;
    state = next.copyWith(clearPersistenceError: true);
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
      final repository = ref.read(focusSessionRepositoryProvider);
      final expectedSnapshot = await repository.getActiveSnapshot();
      final sameRunningSession = expectedSnapshot != null &&
          expectedSnapshot.isRunning &&
          expectedSnapshot.sessionStartedAtUtc?.toUtc().millisecondsSinceEpoch ==
              completed.sessionStartedAtUtc!.toUtc().millisecondsSinceEpoch;
      final sameCountdownDeadline = !completed.mode.isCountdown ||
          expectedSnapshot?.countdownEndsAtUtc?.toUtc().millisecondsSinceEpoch ==
              completionTime.millisecondsSinceEpoch;
      if (sameRunningSession && sameCountdownDeadline) {
        await repository.completeActiveSessionIfCurrent(
          record,
          expectedSnapshot,
        );
      }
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
