import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/blockers/presentation/app_blocklist_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const channel = MethodChannel('com.focusora/app_blocking');

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getLaunchableApps') {
        return <Map<String, String>>[
          <String, String>{
            'packageName': 'com.example.video',
            'label': 'Video App',
          },
          <String, String>{
            'packageName': 'com.example.notes',
            'label': 'Notes',
          },
        ];
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('loads launchable apps and shows setup-only status',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AppBlocklistPage()),
    );
    await tester.pumpAndSettle();

    expect(find.text('App blocker'), findsOneWidget);
    expect(find.text('Video App'), findsOneWidget);
    expect(find.text('Notes'), findsOneWidget);
    expect(
      find.text('SETUP STAGE — APP BLOCKING IS NOT ACTIVE YET'),
      findsOneWidget,
    );
  });

  testWidgets('selection is persisted and restored on reopening',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AppBlocklistPage()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('block-app-com.example.video')));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getStringList('focusora_blocked_packages_v1'),
      <String>['com.example.video'],
    );
    expect(find.text('1 selected'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      const MaterialApp(home: AppBlocklistPage()),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 selected'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
