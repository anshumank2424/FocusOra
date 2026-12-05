import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/blockers/presentation/app_blocker_access_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const channel = MethodChannel('com.focusora/app_blocking');

  var consentSaved = false;
  var settingsOpened = false;
  var syncRequested = false;

  setUp(() {
    consentSaved = false;
    settingsOpened = false;
    syncRequested = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'isAccessibilityServiceEnabled':
          return false;
        case 'saveBlockingConsent':
          consentSaved = call.arguments['accepted'] as bool;
          return true;
        case 'openAccessibilitySettings':
          settingsOpened = true;
          return true;
        case 'setFocusSessionActive':
          return false;
        case 'syncFocusSessionActive':
          syncRequested = call.arguments['active'] as bool;
          return false;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('requires affirmative consent before opening Android settings',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: AppBlockerAccessPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Important permission disclosure'), findsOneWidget);
    expect(find.textContaining('does not read screen text'), findsOneWidget);
    expect(syncRequested, isFalse);
    expect(consentSaved, isFalse);
    expect(settingsOpened, isFalse);

    await tester.scrollUntilVisible(
      find.byType(CheckboxListTile),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Agree and open Android settings'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Agree and open Android settings'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );

    await tester.tap(find.text('Agree and open Android settings'));
    await tester.pumpAndSettle();

    expect(consentSaved, isTrue);
    expect(settingsOpened, isTrue);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('focusora_blocking_consent_v1'), isTrue);
  });

  testWidgets('does not claim permission is ready before Android enables it',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: AppBlockerAccessPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Permission not ready'), findsOneWidget);
    expect(find.text('Permission is ready'), findsNothing);
  });
}
