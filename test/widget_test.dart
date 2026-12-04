import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focusora/main.dart';
import 'package:focusora/core/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('FocusOra dashboard starts and pauses a focus timer',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FocusOraApp());
    final BuildContext screenContext = tester.element(find.byType(Scaffold));
    final ThemeData appTheme = Theme.of(screenContext);
    expect(appTheme.colorScheme.primary, AppTheme.brandPurple);
    expect(appTheme.scaffoldBackgroundColor, AppTheme.background);
    expect(appTheme.fontFamily, AppTheme.fontFamily);
    expect(appTheme.textTheme.bodyMedium?.fontFamily, AppTheme.fontFamily);
    expect(appTheme.textTheme.displayLarge?.fontWeight, FontWeight.w700);
    await tester.pumpAndSettle();

    expect(find.text('FocusOra'), findsOneWidget);
    expect(find.text('YOUR SPACE TO FOCUS'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('25:00'), findsOneWidget);

    await tester.tap(find.text('15 min'));
    await tester.pump();
    expect(find.text('15:00'), findsOneWidget);

    await tester.tap(find.text('Start focusing'));
    await tester.pump();
    expect(find.text('Pause session'), findsOneWidget);

    await tester.tap(find.text('Pause session'));
    await tester.pump();
    expect(find.text('Start focusing'), findsOneWidget);
  });
}
