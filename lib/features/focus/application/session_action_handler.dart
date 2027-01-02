import 'dart:async';
import 'dart:developer' as developer;

import 'focus_session_state.dart';
import 'focus_session_end_policy.dart';
import 'focus_journey_engine.dart';
import '../domain/focus_journey_models.dart';
import '../domain/focus_journey_repository.dart';
import '../domain/focus_session_models.dart';
import '../domain/focus_session_repository.dart';

typedef SessionActionClock = DateTime Function();
typedef SessionActionLogger = void Function(
  String message,
  Object error,
  StackTrace stackTrace,
);

/// Notification operations needed by persisted-session actions.
///
/// This boundary keeps action handling independent of plugin APIs and makes
/// the state transitions testable with an in-memory repository and a fake.
abstract interface class SessionActionNotificationService {
  Future<void> cancelActionNotifications();
  Future<void> postRunningSession(FocusSessionState session);
  Future<void> postPausedSession(FocusSessionState session);
  Future<void> postCompletedSession(FocusSessionState session);
  Future<void> scheduleActionEndAlert(FocusSessionState session);
}

class NoopSessionActionNotificationService
    implements SessionActionNotificationService {
  @override
  Future<void> cancelActionNotifications() async {}

  @override
  Future<void> postRunningSession(FocusSessionState session) async {}

  @override
  Future<void> postPausedSession(FocusSessionState session) async {}

  @override
  Future<void> postCompletedSession(FocusSessionState session) async {}

  @override
  Future<void> scheduleActionEndAlert(FocusSessionState session) async {}
}

/// Applies Pause, Resume and Stop to SQLite's persisted session so the same
/// operations can safely run from the UI isolate or a notification isolate.
class SessionActionHandler {
  SessionActionHandler({
    required this.repository,
    required this.notifications,
    SessionActionClock? clock,
    SessionActionLogger? logger,
  })  : _clock = clock ?? DateTime.now,
        _logger = logger ?? _defaultLogger;

  final FocusSessionRepository repository;
  final SessionActionNotificationService notifications;
  final SessionActionClock _clock;
  final SessionActionLogger _logger;

  Future<FocusSessionState?> pause({
    DateTime? expectedSessionStartedAtUtc,
  }) {
    return _run('pause', () async {
      final snapshot = await _readActiveSnapshot();
      if (!_matchesExpectedSession(snapshot, expectedSessionStartedAtUtc)) {
        return _repairForStaleAction(expectedSessionStartedAtUtc, snapshot);
      }
      if (snapshot == null || snapshot.sessionStartedAtUtc == null) {
        await _cancelNotifications();
        return null;
      }

      final now = _clock().toUtc();
      final current = FocusSessionState.restore(snapshot, now);
      if (current.isComplete) {
        return _finishNaturalCompletion(snapshot, current, now);
      }
      if (!current.isRunning) {
        // Repeated Pause is a no-op for persistence and only repairs the
        // static paused notification / removes a stale scheduled alert.
        await _refreshNotifications(current, scheduleEndAlert: false);
        return current;
      }

      final paused = current.copyWith(
        isRunning: false,
        clearRunStartedAtUtc: true,
        clearCountdownEndsAtUtc: true,
      );
      final saved = await _commitAction(
        expected: snapshot,
        next: _snapshotFor(paused),
        transition: FocusJourneyEngine.pause,
        now: now,
      );
      if (!saved) {
        return _repairForStaleAction(
          snapshot.sessionStartedAtUtc,
          await _readActiveSnapshot(),
        );
      }
      await _refreshNotifications(paused, scheduleEndAlert: false);
      return paused;
    });
  }

  Future<FocusSessionState?> resume({
    DateTime? expectedSessionStartedAtUtc,
  }) {
    return _run('resume', () async {
      final snapshot = await _readActiveSnapshot();
      if (!_matchesExpectedSession(snapshot, expectedSessionStartedAtUtc)) {
        return _repairForStaleAction(expectedSessionStartedAtUtc, snapshot);
      }
      if (snapshot == null || snapshot.sessionStartedAtUtc == null) {
        await _cancelNotifications();
        return null;
      }

      final now = _clock().toUtc();
      final current = FocusSessionState.restore(snapshot, now);
      if (current.isComplete) {
        return _finishNaturalCompletion(snapshot, current, now);
      }

      if (current.isRunning) {
        // Repeated Resume leaves the persisted timestamp anchors unchanged.
        // It only repairs the notification and its end alert.
        await _refreshNotifications(current, scheduleEndAlert: true);
        return current;
      }

      final remaining = current.mode.isCountdown
          ? (current.remainingSeconds > 0
              ? current.remainingSeconds
              : current.durationSeconds)
          : 0;
      final resumed = current.copyWith(
        remainingSeconds: current.mode.isCountdown ? remaining : 0,
        elapsedSeconds: current.mode.isCountdown
            ? current.durationSeconds - remaining
            : current.elapsedSeconds,
        isRunning: true,
        isComplete: false,
        runStartedAtUtc: now,
        clearRunStartedAtUtc: false,
        countdownEndsAtUtc: current.mode.isCountdown
            ? now.add(Duration(seconds: remaining))
            : null,
        clearCountdownEndsAtUtc: !current.mode.isCountdown,
      );
      final saved = await _commitAction(
        expected: snapshot,
        next: _snapshotFor(resumed),
        transition: FocusJourneyEngine.start,
        now: now,
      );
      if (!saved) {
        return _repairForStaleAction(
          snapshot.sessionStartedAtUtc,
          await _readActiveSnapshot(),
        );
      }
      await _refreshNotifications(resumed, scheduleEndAlert: true);
      return resumed;
    });
  }

  /// Stops the persisted session using the former finishEarly/finishStopwatch
  /// record semantics. The conditional transaction prevents duplicate writes.
  Future<FocusSessionState?> stop({
    DateTime? expectedSessionStartedAtUtc,
  }) {
    return _run('stop', () async {
      final snapshot = await _readActiveSnapshot();
      if (!_matchesExpectedSession(snapshot, expectedSessionStartedAtUtc)) {
        return _repairForStaleAction(
          expectedSessionStartedAtUtc,
          snapshot,
          restoreCompletedNotification: false,
        );
      }
      if (snapshot == null || snapshot.sessionStartedAtUtc == null) {
        await _cancelNotifications();
        return null;
      }

      final now = _clock().toUtc();
      final current = FocusSessionState.restore(snapshot, now);
      if (current.isComplete) {
        return _finishNaturalCompletion(snapshot, current, now);
      }

      final disposition = focusSessionEndDisposition(
        mode: current.mode,
        elapsedSeconds: current.elapsedSeconds,
      );
      if (disposition ==
          FocusSessionEndDisposition.discardEmptyCountdown) {
        final cleared = await _commitAction(
          expected: snapshot,
          transition: FocusJourneyEngine.endSession,
          now: now,
        );
        if (!cleared) {
          return _repairForStaleAction(
            snapshot.sessionStartedAtUtc,
            await _readActiveSnapshot(),
            restoreCompletedNotification: false,
          );
        }
        await _cancelNotifications();
        return FocusSessionState.forMode(current.mode).copyWith(
          durationSeconds: current.durationSeconds,
          remainingSeconds: current.durationSeconds,
        );
      }
      if (disposition ==
          FocusSessionEndDisposition.keepEmptyStopwatch) {
        // A zero-second stopwatch remains active, matching foreground End.
        await _refreshNotifications(current, scheduleEndAlert: false);
        return current;
      }

      final completed = current.copyWith(
        remainingSeconds: 0,
        isRunning: false,
        isComplete: true,
        clearRunStartedAtUtc: true,
        clearCountdownEndsAtUtc: true,
      );
      final record = FocusSessionRecord(
        mode: completed.mode,
        startedAtUtc: completed.sessionStartedAtUtc!,
        completedAtUtc: now,
        durationSeconds: completed.elapsedSeconds,
        targetDurationSeconds:
            completed.mode.isCountdown ? completed.durationSeconds : 0,
        taskId: completed.taskId,
        taskTitle: completed.taskTitle,
        taskCategory: completed.taskCategory,
        note: completed.note,
      );

      final saved = await _commitAction(
        expected: snapshot,
        completed: record,
        transition: FocusJourneyEngine.endSession,
        now: now,
      );
      if (!saved) {
        return _repairForStaleAction(
          snapshot.sessionStartedAtUtc,
          await _readActiveSnapshot(),
          restoreCompletedNotification: false,
        );
      }
      // Stop explicitly dismisses both the ongoing notification and its
      // scheduled end alert; it does not replace them with a completion alert.
      await _cancelNotifications();
      return completed;
    });
  }

  Future<bool> _commitAction({
    required FocusSessionSnapshot expected,
    FocusSessionSnapshot? next,
    FocusSessionRecord? completed,
    required FocusJourneyState Function(FocusJourneyState, DateTime) transition,
    required DateTime now,
  }) async {
    final repo = repository;
    if (repo is NotificationActionTransactionRepository) {
      return _retryDatabaseOperation('commit notification action', () =>
        (repo as NotificationActionTransactionRepository).commitNotificationAction(
          expected: expected,
          next: next,
          completed: completed,
          updateJourney: (json) {
            final current = FocusJourneyState.fromJsonString(json);
            final updated = transition(current, now);
            return identical(current, updated) ? json : updated.toJsonString();
          },
        ));
    }
    final saved = completed != null
        ? await _completeActiveSessionIfCurrent(completed, expected)
        : next != null
            ? await _writeActiveSnapshotIfCurrent(next, expected)
            : await _clearActiveSnapshotIfCurrent(expected);
    if (saved) await _updateJourney(transition, now);
    return saved;
  }

  Future<void> _updateJourney(
    FocusJourneyState Function(FocusJourneyState, DateTime) transition,
    DateTime now,
  ) async {
    final repo = repository;
    if (repo is! FocusJourneyRepository) return;
    final json = await (repo as FocusJourneyRepository).getActiveJourneySnapshotJson();
    if (json == null) return;
    final journey = FocusJourneyState.fromJsonString(json);
    final next = transition(journey, now);
    if (!identical(next, journey)) {
      await (repo as FocusJourneyRepository).saveActiveJourneySnapshotJson(next.toJsonString());
    }
  }

  /// Rebuilds the notification from SQLite on process start/app resume.
  /// Countdown scheduling is also rebuilt here, so a swiped-away notification
  /// is restored with the same ID by the notification service.
  Future<FocusSessionState?> restoreNotifications() {
    return _run('restore notifications', () async {
      final snapshot = await _readActiveSnapshot();
      if (snapshot == null) return null;
      if (snapshot.sessionStartedAtUtc == null) {
        await _cancelNotifications();
        return null;
      }

      final now = _clock().toUtc();
      final restored = FocusSessionState.restore(snapshot, now);
      if (restored.isComplete) {
        return _finishNaturalCompletion(snapshot, restored, now);
      }
      await _refreshNotifications(restored, scheduleEndAlert: true);
      return restored;
    });
  }

  Future<FocusSessionState?> _repairForStaleAction(
    DateTime? expected,
    FocusSessionSnapshot? currentSnapshot, {
    bool restoreCompletedNotification = true,
  }) async {
    if (currentSnapshot != null &&
        currentSnapshot.sessionStartedAtUtc != null) {
      final now = _clock().toUtc();
      final current = FocusSessionState.restore(currentSnapshot, now);
      if (current.isComplete) {
        return _finishNaturalCompletion(currentSnapshot, current, now);
      }
      await _refreshNotifications(current, scheduleEndAlert: true);
      return current;
    }

    if (expected != null) {
      final records = await _retryDatabaseOperation(
        'read recent completed sessions',
        () => repository.getRecentSessions(limit: 50),
      );
      for (final record in records) {
        if (_sameInstant(record.startedAtUtc, expected)) {
          final completed = _completedStateForRecord(
            record,
            suppressNotification: !restoreCompletedNotification,
          );
          if (restoreCompletedNotification) {
            await _postCompletedSession(completed);
          } else {
            await _cancelNotifications();
          }
          return completed;
        }
      }
    }

    await _cancelNotifications();
    return null;
  }

  Future<FocusSessionState> _finishNaturalCompletion(
    FocusSessionSnapshot snapshot,
    FocusSessionState restored,
    DateTime now,
  ) async {
    final startedAt = snapshot.sessionStartedAtUtc;
    if (startedAt == null) {
      await _cancelNotifications();
      return restored;
    }

    final endedAt = snapshot.countdownEndsAtUtc?.toUtc() ?? now;
    final record = FocusSessionRecord(
      mode: restored.mode,
      startedAtUtc: startedAt.toUtc(),
      completedAtUtc: endedAt,
      durationSeconds: restored.mode.isCountdown
          ? restored.durationSeconds
          : restored.elapsedSeconds,
      targetDurationSeconds:
          restored.mode.isCountdown ? restored.durationSeconds : 0,
      taskId: restored.taskId,
      taskTitle: restored.taskTitle,
      taskCategory: restored.taskCategory,
      note: restored.note,
    );
    final saved = await _completeActiveSessionIfCurrent(record, snapshot);
    if (saved) {
      await _postCompletedSession(restored);
      return restored;
    }

    return _repairForStaleAction(startedAt, await _readActiveSnapshot())
        .then((value) => value ?? restored);
  }

  Future<void> _refreshNotifications(
    FocusSessionState session, {
    required bool scheduleEndAlert,
  }) async {
    await _cancelNotifications();
    if (session.isComplete) {
      await _postCompletedSession(session);
      return;
    }
    if (!session.isRunning) {
      await _postPausedSession(session);
      return;
    }

    if (scheduleEndAlert &&
        session.mode.isCountdown &&
        session.countdownEndsAtUtc != null &&
        session.countdownEndsAtUtc!.isAfter(_clock().toUtc())) {
      await _scheduleEndAlert(session);
    }
    await _postRunningSession(session);
  }

  Future<void> _cancelNotifications() =>
      _notificationOperation(
        'cancel notifications',
        notifications.cancelActionNotifications,
      );

  Future<void> _postRunningSession(FocusSessionState session) =>
      _notificationOperation(
        'post running notification',
        () => notifications.postRunningSession(session),
      );

  Future<void> _postPausedSession(FocusSessionState session) =>
      _notificationOperation(
        'post paused notification',
        () => notifications.postPausedSession(session),
      );

  Future<void> _postCompletedSession(FocusSessionState session) =>
      _notificationOperation(
        'post completion notification',
        () => notifications.postCompletedSession(session),
      );

  Future<void> _scheduleEndAlert(FocusSessionState session) =>
      _notificationOperation(
        'schedule session end alert',
        () => notifications.scheduleActionEndAlert(session),
      );

  Future<void> _notificationOperation(
    String operation,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error, stackTrace) {
      _logger('Session action could not $operation: $error', error, stackTrace);
      rethrow;
    }
  }

  Future<T> _run<T>(String name, Future<T> Function() action) async {
    try {
      return await action();
    } catch (error, stackTrace) {
      _logger('Session action "$name" failed: $error', error, stackTrace);
      rethrow;
    }
  }

  Future<FocusSessionSnapshot?> _readActiveSnapshot() =>
      _retryDatabaseOperation(
        'read active session',
        repository.getActiveSnapshot,
      );

  Future<bool> _writeActiveSnapshotIfCurrent(
    FocusSessionSnapshot snapshot,
    FocusSessionSnapshot expectedSnapshot,
  ) =>
      _retryDatabaseOperation(
        'save active session if current',
        () => repository.saveActiveSnapshotIfCurrent(
          snapshot,
          expectedSnapshot,
        ),
      );

  Future<bool> _clearActiveSnapshotIfCurrent(FocusSessionSnapshot expectedSnapshot) =>
      _retryDatabaseOperation(
        'clear active session if current',
        () => repository.clearActiveSnapshotIfCurrent(expectedSnapshot),
      );

  Future<bool> _completeActiveSessionIfCurrent(
    FocusSessionRecord record,
    FocusSessionSnapshot expectedSnapshot,
  ) =>
      _retryDatabaseOperation(
        'complete active session if current',
        () => repository.completeActiveSessionIfCurrent(
          record,
          expectedSnapshot,
        ),
      );

  Future<T> _retryDatabaseOperation<T>(
    String name,
    Future<T> Function() operation,
  ) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await operation();
      } catch (error, stackTrace) {
        _logger(
          'Database operation "$name" failed (attempt ${attempt + 1}): $error',
          error,
          stackTrace,
        );
        if (!_isDatabaseLocked(error) || attempt >= 2) rethrow;
        await Future<void>.delayed(
          Duration(milliseconds: 40 * (attempt + 1)),
        );
      }
    }
  }

  bool _isDatabaseLocked(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('database is locked') ||
        message.contains('database table is locked') ||
        message.contains('sqlite_busy') ||
        message.contains('database busy');
  }

  bool _matchesExpectedSession(
    FocusSessionSnapshot? snapshot,
    DateTime? expected,
  ) {
    if (expected == null) return true;
    final actual = snapshot?.sessionStartedAtUtc;
    return actual != null && _sameInstant(actual, expected);
  }

  bool _sameInstant(DateTime left, DateTime right) =>
      left.toUtc().millisecondsSinceEpoch ==
      right.toUtc().millisecondsSinceEpoch;

  FocusSessionSnapshot _snapshotFor(FocusSessionState session) =>
      FocusSessionSnapshot(
        mode: session.mode,
        durationSeconds: session.durationSeconds,
        remainingSeconds: session.remainingSeconds,
        elapsedSeconds: session.elapsedSeconds,
        isRunning: session.isRunning,
        sessionStartedAtUtc: session.sessionStartedAtUtc,
        runStartedAtUtc: session.runStartedAtUtc,
        countdownEndsAtUtc: session.countdownEndsAtUtc,
        taskId: session.taskId,
        taskTitle: session.taskTitle,
        taskCategory: session.taskCategory,
        note: session.note,
      );

  FocusSessionState _completedStateForRecord(
    FocusSessionRecord record, {
    bool suppressNotification = false,
  }) =>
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
      );

  static void _defaultLogger(
    String message,
    Object error,
    StackTrace stackTrace,
  ) {
    developer.log(
      message,
      name: 'FocusOra.SessionActionHandler',
      error: error,
      stackTrace: stackTrace,
    );
  }
}
