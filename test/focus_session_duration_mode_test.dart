import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focusora/features/focus/application/focus_journey_controller.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';
import 'package:focusora/features/focus/presentation/focus_session_page.dart';

Future<ProviderContainer> _pumpFocusSetup(
  WidgetTester tester, {
  required FocusMode initialMode,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1280, 720);
  addTearDown(tester.view.reset);

  final now = DateTime.utc(2026, 12, 31, 9);
  final container = ProviderContainer(
    overrides: [
      focusSessionRepositoryProvider.overrideWithValue(
        InMemoryFocusSessionRepository(),
      ),
      focusJourneyClockProvider.overrideWith((ref) => () => now),
      focusClockProvider.overrideWith((ref) => () => now),
    ],
  );

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: FocusSessionPage(initialMode: initialMode),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump();
  return container;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'choosing a Pomodoro duration preserves Pomodoro mode',
    (tester) async {
      final container = await _pumpFocusSetup(
        tester,
        initialMode: FocusMode.pomodoro,
      );
      addTearDown(container.dispose);

      await tester.tap(
        find.byKey(const ValueKey<String>('active-focus-duration-pill')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Choose duration'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('focus-duration-preset-45')),
      );
      await tester.pumpAndSettle();

      final selected = container.read(focusSessionProvider);
      expect(selected.mode, FocusMode.pomodoro);
      expect(selected.durationSeconds, 45 * 60);
      expect(selected.remainingSeconds, 45 * 60);
    },
  );

  testWidgets(
    'Deep Focus remains a fixed 50-minute mode when its duration is tapped',
    (tester) async {
      final container = await _pumpFocusSetup(
        tester,
        initialMode: FocusMode.deepFocus,
      );
      addTearDown(container.dispose);

      expect(
        container.read(focusSessionProvider).mode,
        FocusMode.deepFocus,
      );
      expect(
        container.read(focusSessionProvider).durationSeconds,
        50 * 60,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('active-focus-duration-pill')),
      );
      await tester.pump();

      // Before the fix, the picker opens and selecting a preset silently
      // switches the session to Custom. A fixed Deep Focus duration must not
      // expose those editable choices.
      final editablePreset = find.byKey(
        const ValueKey<String>('focus-duration-preset-45'),
      );
      if (editablePreset.evaluate().isNotEmpty) {
        await tester.tap(editablePreset);
        await tester.pumpAndSettle();
      }

      final selected = container.read(focusSessionProvider);
      expect(selected.mode, FocusMode.deepFocus);
      expect(selected.durationSeconds, 50 * 60);
      expect(find.text('Choose duration'), findsNothing);
    },
  );
}
