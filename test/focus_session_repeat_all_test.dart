import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focusora/features/focus/application/focus_session_repeat_all.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('Repeat All selects a Long Break after every fourth Pomodoro', () async {
    await saveFocusSessionRepeatAllEnabled(true);

    expect(
      await nextFocusSessionRepeatMode(FocusMode.pomodoro),
      FocusMode.shortBreak,
    );
    expect(
      await nextFocusSessionRepeatMode(FocusMode.pomodoro),
      FocusMode.shortBreak,
    );
    expect(
      await nextFocusSessionRepeatMode(FocusMode.pomodoro),
      FocusMode.shortBreak,
    );
    expect(
      await nextFocusSessionRepeatMode(FocusMode.pomodoro),
      FocusMode.longBreak,
    );
    expect(
      await nextFocusSessionRepeatMode(FocusMode.longBreak),
      FocusMode.pomodoro,
    );
    expect(
      await nextFocusSessionRepeatMode(FocusMode.pomodoro),
      FocusMode.shortBreak,
    );
  });

  test('Repeat All does not advance when disabled or for non-cycle modes',
      () async {
    expect(
      await nextFocusSessionRepeatMode(FocusMode.pomodoro),
      isNull,
    );
    await saveFocusSessionRepeatAllEnabled(true);
    expect(
      await nextFocusSessionRepeatMode(FocusMode.deepFocus),
      isNull,
    );
    await saveFocusSessionRepeatAllEnabled(false);
    expect(
      await nextFocusSessionRepeatMode(FocusMode.shortBreak),
      isNull,
    );
  });
}
