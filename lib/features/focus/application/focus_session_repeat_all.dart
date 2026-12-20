import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/focus_session_models.dart';

const _repeatAllEnabledKey = 'focusora_repeat_all_enabled_v1';
const _repeatAllPomodoroCountKey = 'focusora_repeat_all_pomodoro_count_v1';

final focusSessionRepeatAllProvider = FutureProvider<bool>((ref) async {
  try {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_repeatAllEnabledKey) ?? false;
  } catch (_) {
    return false;
  }
});

Future<void> saveFocusSessionRepeatAllEnabled(bool enabled) async {
  final preferences = await SharedPreferences.getInstance();
  final countSaved = await preferences.setInt(_repeatAllPomodoroCountKey, 0);
  if (!countSaved) {
    throw StateError('Could not reset the Repeat All cycle counter.');
  }
  final enabledSaved = await preferences.setBool(_repeatAllEnabledKey, enabled);
  if (!enabledSaved) {
    throw StateError('Could not save the Repeat All preference.');
  }
}

/// Returns the next mode after a naturally completed session.
///
/// A full Pomodoro cycle is Focus -> Short Break, with a Long Break after
/// every fourth completed Pomodoro. Break completion returns to Pomodoro.
/// Early finishes and non-Pomodoro modes never call this transition.
Future<FocusMode?> nextFocusSessionRepeatMode(FocusMode completedMode) async {
  if (completedMode != FocusMode.pomodoro && !completedMode.isBreak) {
    return null;
  }

  final preferences = await SharedPreferences.getInstance();
  if (!(preferences.getBool(_repeatAllEnabledKey) ?? false)) {
    return null;
  }

  if (completedMode.isBreak) return FocusMode.pomodoro;

  final nextCount =
      (preferences.getInt(_repeatAllPomodoroCountKey) ?? 0) + 1;
  if (nextCount >= 4) {
    final saved = await preferences.setInt(_repeatAllPomodoroCountKey, 0);
    if (!saved) {
      throw StateError('Could not save the Repeat All cycle counter.');
    }
    return FocusMode.longBreak;
  }

  final saved = await preferences.setInt(
    _repeatAllPomodoroCountKey,
    nextCount,
  );
  if (!saved) {
    throw StateError('Could not save the Repeat All cycle counter.');
  }
  return FocusMode.shortBreak;
}
