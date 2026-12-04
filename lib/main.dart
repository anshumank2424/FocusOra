import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/focus/presentation/focus_dashboard_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FocusOraApp());
}

class FocusOraApp extends StatelessWidget {
  const FocusOraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FocusOra',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const FocusDashboardScreen(),
    );
  }
}
