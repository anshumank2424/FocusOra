import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const int defaultDailyFocusGoalMinutes = 360;
const String _dailyGoalKey = 'focusora_daily_goal_minutes_v1';

final dailyFocusGoalMinutesProvider = FutureProvider.autoDispose<int>((ref) async {
  try {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getInt(_dailyGoalKey) ?? defaultDailyFocusGoalMinutes;
  } catch (_) {
    return defaultDailyFocusGoalMinutes;
  }
});

Future<void> saveDailyFocusGoalMinutes(
  BuildContext context,
  WidgetRef ref,
  int minutes,
) async {
  if (minutes < 60 || minutes > 720 || minutes % 30 != 0) {
    throw ArgumentError.value(
      minutes,
      'minutes',
      'Daily focus goal must be 60–720 minutes in 30-minute increments.',
    );
  }

  final preferences = await SharedPreferences.getInstance();
  await preferences.setInt(_dailyGoalKey, minutes);
  if (context.mounted) {
    ref.invalidate(dailyFocusGoalMinutesProvider);
  }
}
