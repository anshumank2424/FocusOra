import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  testWidgets('1280x800 tablet preview shows full horizontal logo lockup',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpPreviewAt(tester, logicalSize: const Size(1280, 800));

    final lockup = tester.getSize(
      find.byKey(const ValueKey<String>('focus-preview-logo-lockup')),
    );
    final symbol = tester.getSize(
      find.byKey(const ValueKey<String>('focus-preview-logo-symbol')),
    );
    final wordmark = tester.getSize(
      find.byKey(const ValueKey<String>('focus-preview-logo-wordmark')),
    );
    final tagline = tester.getSize(
      find.byKey(const ValueKey<String>('focus-preview-logo-tagline')),
    );

    expect(lockup.width, greaterThan(340));
    expect(symbol.width, greaterThan(65));
    expect(symbol.height, greaterThan(52));
    expect(wordmark.width, greaterThan(260));
    expect(wordmark.height, greaterThan(55));
    expect(tagline.width, greaterThan(250));
    expect(tagline.height, greaterThan(24));
    expect(
      tester.getSize(find.byKey(
        const ValueKey<String>('focus-preview-progress-focus-0'),
      )).width,
      greaterThan(
        tester.getSize(find.byKey(
          const ValueKey<String>('focus-preview-progress-break-0'),
        )).width * 4,
      ),
    );
    expect(
      find.byKey(const ValueKey<String>('focus-preview-summit-peak-dot')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('focus-preview-summit-label')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('preview hides system bars and restores them on exit',
      (tester) async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const FocusMountainPreviewPage(),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(
      calls.any(
        (call) =>
            call.method == 'SystemChrome.setEnabledSystemUIMode' &&
            call.arguments == SystemUiMode.immersiveSticky.toString(),
      ),
      isTrue,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('focus-preview-close-button')),
    );
    await tester.pumpAndSettle();

    expect(
      calls.any(
        (call) =>
            call.method == 'SystemChrome.setEnabledSystemUIOverlays' &&
            call.arguments is List &&
            (call.arguments as List).contains(SystemUiOverlay.top.toString()) &&
            (call.arguments as List).contains(SystemUiOverlay.bottom.toString()),
      ),
      isTrue,
    );
    expect(
      calls.where(
        (call) => call.method == 'SystemChrome.setPreferredOrientations',
      ).length,
      greaterThanOrEqualTo(2),
    );
    expect(tester.takeException(), isNull);
  });
}
