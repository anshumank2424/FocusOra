import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/focus_session_models.dart';

class FocusSessionDurations {
  const FocusSessionDurations({
    this.pomodoroMinutes = 25,
    this.shortBreakMinutes = 5,
    this.longBreakMinutes = 15,
  });

  final int pomodoroMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;

  int minutesFor(FocusMode mode) => switch (mode) {
        FocusMode.pomodoro => pomodoroMinutes,
        FocusMode.shortBreak => shortBreakMinutes,
        FocusMode.longBreak => longBreakMinutes,
        _ => mode.defaultDurationSeconds ~/ 60,
      };
}

const defaultFocusSessionDurations = FocusSessionDurations();

const _pomodoroDurationKey = 'focusora_pomodoro_minutes_v1';
const _shortBreakDurationKey = 'focusora_short_break_minutes_v1';
const _longBreakDurationKey = 'focusora_long_break_minutes_v1';

final focusSessionDurationsProvider =
    FutureProvider<FocusSessionDurations>((ref) async {
  try {
    final preferences = await SharedPreferences.getInstance();
    return FocusSessionDurations(
      pomodoroMinutes: _readDuration(
        preferences.getInt(_pomodoroDurationKey),
        fallback: 25,
        minimum: 5,
        maximum: 60,
        step: 5,
      ),
      shortBreakMinutes: _readDuration(
        preferences.getInt(_shortBreakDurationKey),
        fallback: 5,
        minimum: 1,
        maximum: 15,
        step: 1,
      ),
      longBreakMinutes: _readDuration(
        preferences.getInt(_longBreakDurationKey),
        fallback: 15,
        minimum: 5,
        maximum: 30,
        step: 5,
      ),
    );
  } catch (_) {
    return defaultFocusSessionDurations;
  }
});

int _readDuration(
  int? value, {
  required int fallback,
  required int minimum,
  required int maximum,
  required int step,
}) {
  if (value == null ||
      value < minimum ||
      value > maximum ||
      (value - minimum) % step != 0) {
    return fallback;
  }
  return value;
}

Future<void> saveFocusSessionDuration(
  WidgetRef ref, {
  required FocusMode mode,
  required int minutes,
}) async {
  final (key, minimum, maximum, step) = switch (mode) {
    FocusMode.pomodoro => (_pomodoroDurationKey, 5, 60, 5),
    FocusMode.shortBreak => (_shortBreakDurationKey, 1, 15, 1),
    FocusMode.longBreak => (_longBreakDurationKey, 5, 30, 5),
    _ => throw ArgumentError.value(
        mode,
        'mode',
        'Only Pomodoro, Short Break and Long Break durations are configurable.',
      ),
  };

  if (minutes < minimum ||
      minutes > maximum ||
      (minutes - minimum) % step != 0) {
    throw ArgumentError.value(
      minutes,
      'minutes',
      'Duration must be between $minimum and $maximum in $step-minute steps.',
    );
  }

  final preferences = await SharedPreferences.getInstance();
  await preferences.setInt(key, minutes);
  ref.invalidate(focusSessionDurationsProvider);
}
