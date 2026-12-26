import '../domain/focus_session_models.dart';

enum FocusSessionEndDisposition {
  discardEmptyCountdown,
  keepEmptyStopwatch,
  savePartial,
}

/// The single End Session policy used by the foreground controller and the
/// persisted notification-action handler.
FocusSessionEndDisposition focusSessionEndDisposition({
  required FocusMode mode,
  required int elapsedSeconds,
}) {
  if (elapsedSeconds > 0) {
    return FocusSessionEndDisposition.savePartial;
  }
  return mode.isCountdown
      ? FocusSessionEndDisposition.discardEmptyCountdown
      : FocusSessionEndDisposition.keepEmptyStopwatch;
}
