import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/navigation/focusora_shell.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/presentation/onboarding_screen.dart';

const onboardingCompletedKey = 'focusora_onboarding_completed';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var showOnboarding = true;
  try {
    final preferences = await SharedPreferences.getInstance();
    showOnboarding = !(preferences.getBool(onboardingCompletedKey) ?? false);
  } catch (_) {
    // Keep onboarding available if local preferences cannot be read.
  }
  runApp(FocusOraApp(showOnboarding: showOnboarding));
}

class FocusOraApp extends StatelessWidget {
  const FocusOraApp({super.key, this.showOnboarding = false});
  final bool showOnboarding;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'FocusOra',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: showOnboarding
            ? const OnboardingScreen()
            : const FocusOraShell(),
      );
}
