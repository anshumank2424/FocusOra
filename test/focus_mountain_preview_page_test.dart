import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:focusora/features/focus/presentation/focus_mountain_preview_page.dart';

void main() {
  Future<void> pumpPreviewAt(
    WidgetTester tester, {
    required Size logicalSize,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = logicalSize;

    await tester.pumpWidget(
      const MaterialApp(home: FocusMountainPreviewPage()),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('focus-mountain-preview-screen')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('focus-preview-static-timer')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  }

  testWidgets('landscape preview has no overflow at 640x360', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpPreviewAt(tester, logicalSize: const Size(640, 360));
  });

  testWidgets('landscape preview has no overflow at 20:9', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpPreviewAt(tester, logicalSize: const Size(1000, 450));
  });
}
