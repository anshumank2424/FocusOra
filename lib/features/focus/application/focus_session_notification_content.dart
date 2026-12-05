import 'focus_session_controller.dart';

const String focusSessionPauseActionId = 'focusora_pause_session';
const String focusSessionResumeActionId = 'focusora_resume_session';
const String focusSessionStopActionId = 'focusora_stop_session';
const String focusSessionStartBreakActionId = 'focusora_start_break';
const String focusSessionNewSessionActionId = 'focusora_new_session';
const String focusSessionStartFocusActionId = 'focusora_start_focus';

class FocusSessionNotificationAction {
  const FocusSessionNotificationAction({
    required this.id,
    required this.label,
    this.showsUserInterface = true,
  });

  final String id;
  final String label;
  final bool showsUserInterface;
}

class FocusSessionNotificationContent {
  const FocusSessionNotificationContent({
    required this.title,
    required this.body,
    this.subText,
    this.actions = const <FocusSessionNotificationAction>[],
  });

  final String title;
  final String body;
  final String? subText;
  final List<FocusSessionNotificationAction> actions;
}

abstract final class FocusSessionNotificationCopy {
  static FocusSessionNotificationContent ongoing(
    FocusSessionState session, {
    required bool paused,
  }) {
    final body = _sessionBody(session);
    final deadline = session.countdownEndsAtUtc;
    return FocusSessionNotificationContent(
      title: _ongoingTitle(session),
      body: paused ? 'Paused · $body' : body,
      subText: !paused && session.mode.isCountdown && deadline != null
          ? 'Ends ${_formatTime(deadline.toLocal())}'
          : null,
      actions: <FocusSessionNotificationAction>[
        FocusSessionNotificationAction(
          id: paused
              ? focusSessionResumeActionId
              : focusSessionPauseActionId,
          label: paused ? 'Resume' : 'Pause',
          showsUserInterface: false,
        ),
        const FocusSessionNotificationAction(
          id: focusSessionStopActionId,
          label: 'Stop',
          showsUserInterface: false,
        ),
      ],
    );
  }

  static FocusSessionNotificationContent completion(
    FocusSessionState session,
  ) {
    final secondsFocused = session.mode.isCountdown && !session.isComplete
        ? session.durationSeconds
        : session.elapsedSeconds;
    final focusedMinutes = secondsFocused ~/ 60;
    final isBreak = session.mode.isBreak;

    return FocusSessionNotificationContent(
      title: 'Session complete',
      body: isBreak
          ? '$focusedMinutes min break complete.'
          : '$focusedMinutes min focused · +$focusedMinutes XP',
      actions: isBreak
          ? const <FocusSessionNotificationAction>[
              FocusSessionNotificationAction(
                id: focusSessionStartFocusActionId,
                label: 'Start focus',
              ),
            ]
          : const <FocusSessionNotificationAction>[
              FocusSessionNotificationAction(
                id: focusSessionStartBreakActionId,
                label: 'Start 5-min break',
              ),
              FocusSessionNotificationAction(
                id: focusSessionNewSessionActionId,
                label: 'New session',
              ),
            ],
    );
  }

  static String _ongoingTitle(FocusSessionState session) {
    if (session.mode == FocusMode.stopwatch) return 'Stopwatch';
    final plannedMinutes = session.durationSeconds <= 0
        ? 0
        : (session.durationSeconds + 59) ~/ 60;
    return session.mode.isBreak
        ? 'Break · $plannedMinutes min'
        : 'Focus · $plannedMinutes min';
  }

  static String _sessionBody(FocusSessionState session) {
    final task = session.taskTitle?.trim();
    if (task != null && task.isNotEmpty) return task;

    final note = session.note?.trim();
    if (note != null && note.isNotEmpty) return note;

    return switch (session.mode) {
      FocusMode.pomodoro => 'Pomodoro',
      FocusMode.shortBreak => 'Short Break',
      FocusMode.longBreak => 'Long Break',
      FocusMode.deepFocus => 'Deep Focus',
      FocusMode.custom => 'Focus',
      FocusMode.stopwatch => 'Stopwatch',
    };
  }

  static String _formatTime(DateTime value) {
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    final period = value.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }
}
