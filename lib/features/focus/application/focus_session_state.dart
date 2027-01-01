import '../domain/focus_session_models.dart';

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
    this.suppressCompletionNotification = false,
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

      final remaining = (endAt.difference(nowUtc).inMicroseconds + 999999) ~/ 1000000;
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
  final bool suppressCompletionNotification;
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
    bool? suppressCompletionNotification,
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
      suppressCompletionNotification:
          suppressCompletionNotification ?? this.suppressCompletionNotification,
      taskId: clearTask ? null : taskId ?? this.taskId,
      taskTitle: clearTask ? null : taskTitle ?? this.taskTitle,
      taskCategory: clearTask ? null : taskCategory ?? this.taskCategory,
      note: clearNote ? null : note ?? this.note,
    );
  }
}
