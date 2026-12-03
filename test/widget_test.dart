import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/app/focusora_app.dart';

void main() {
  testWidgets('dashboard opens the focus session', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    expect(find.text('FocusOra'), findsOneWidget);
    expect(find.text('25:00'), findsOneWidget);
    expect(find.text('Choose your focus mode'), findsOneWidget);

    await tester.tap(find.text('Open focus session'));
    await tester.pumpAndSettle();

    expect(find.text('Focus session'), findsOneWidget);
    expect(find.text('Start session'), findsOneWidget);
    expect(find.text('CHOOSE YOUR MODE'), findsOneWidget);
  });

  testWidgets('stopwatch starts and can be paused', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Stopwatch').first);
    await tester.pumpAndSettle();
    expect(find.text('COUNT-UP SESSION'), findsOneWidget);

    final startButton = find.text('Start session');
    await tester.ensureVisible(startButton);
    await tester.tap(startButton);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('00:02'), findsOneWidget);
    await tester.tap(find.text('Pause session'));
    await tester.pump();
    expect(find.text('Start session'), findsOneWidget);
  });
}
