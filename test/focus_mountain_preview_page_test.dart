import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:focusora/features/focus/presentation/focus_mountain_preview_page.dart';

const _nativePreviewSystemUi = MethodChannel(
  'com.anshumank.focusora/focus_preview_system_ui',
);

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

  void addViewportCleanup(WidgetTester tester) {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> expectNoClippingAndPeakAlignment(
    WidgetTester tester,
    Size size,
  ) async {
    await pumpPreviewAt(tester, logicalSize: size);

    final backgroundRect = tester.getRect(
      find.byKey(
        const ValueKey<String>('focus-preview-mountain-background'),
      ),
    );
    final fitted = applyBoxFit(
      BoxFit.cover,
      const Size(1678, 933),
      backgroundRect.size,
    );
    final sourceRect = Alignment.center.inscribe(
      fitted.source,
      Offset.zero & const Size(1678, 933),
    );
    final destinationRect = Alignment.center.inscribe(
      fitted.destination,
      Offset.zero & backgroundRect.size,
    );
    const sourcePeak = Offset(1678 * .813, 933 * .140);
    final expectedPeak = backgroundRect.topLeft +
        Offset(
          destinationRect.left +
              (sourcePeak.dx - sourceRect.left) *
                  destinationRect.width /
                  sourceRect.width,
          destinationRect.top +
              (sourcePeak.dy - sourceRect.top) *
                  destinationRect.height /
                  sourceRect.height,
        );
    final actualPeak = tester.getCenter(
      find.byKey(
        const ValueKey<String>('focus-preview-summit-peak-dot'),
      ),
    );
    expect(actualPeak.dx, closeTo(expectedPeak.dx, .5));
    expect(actualPeak.dy, closeTo(expectedPeak.dy, .5));

    final viewportRect = Offset.zero & size;
    final dotRect = tester.getRect(
      find.byKey(
        const ValueKey<String>('focus-preview-summit-peak-dot'),
      ),
    );
    final summitLabelRect = tester.getRect(
      find.byKey(
        const ValueKey<String>('focus-preview-summit-label'),
      ),
    );
    expect(viewportRect.contains(dotRect.topLeft), isTrue);
    expect(viewportRect.contains(dotRect.bottomRight), isTrue);
    expect(viewportRect.contains(summitLabelRect.topLeft), isTrue);
    expect(viewportRect.contains(summitLabelRect.bottomRight), isTrue);
    expect(dotRect.overlaps(summitLabelRect), isFalse);
    expect(summitLabelRect.width, closeTo(96, .5));
    expect(summitLabelRect.height, closeTo(40, .5));

    final lockupRect = tester.getRect(
      find.byKey(const ValueKey<String>('focus-preview-logo-lockup')),
    );
    final timerRect = tester.getRect(
      find.byKey(const ValueKey<String>('focus-preview-timer-layout')),
    );
    expect(lockupRect.width, greaterThanOrEqualTo(size.width * .06));
    expect(lockupRect.width, lessThanOrEqualTo(size.width * .17));
    expect(timerRect.width, closeTo(size.width * .23, .5));
    final progressRect = tester.getRect(
      find.byKey(const ValueKey<String>('focus-preview-progress-bar')),
    );
    expect(progressRect.width, closeTo(size.width * .30, .5));
    expect(
      find.text(
        'Neither the future nor the past weighs upon you, but always the present.',
      ),
      findsOneWidget,
    );
    for (final key in const <String>[
      'focus-preview-progress-focus-0',
      'focus-preview-progress-focus-1',
      'focus-preview-progress-focus-2',
      'focus-preview-progress-break-0',
      'focus-preview-progress-break-1',
    ]) {
      expect(find.byKey(ValueKey<String>(key)), findsOneWidget);
    }
    final quote = tester.widget<Text>(
      find.byKey(const ValueKey<String>('focus-preview-quote')),
    );
    expect(quote.style?.fontFamily, 'serif');
    expect(quote.style?.fontStyle, FontStyle.italic);
    final focusLabel = tester.widget<Text>(
      find.byKey(const ValueKey<String>('focus-preview-focus-label')),
    );
    expect(focusLabel.style?.fontFamily, 'monospace');
    final infoRichTexts = tester.widgetList<RichText>(
      find.descendant(
        of: find.byKey(
          const ValueKey<String>('focus-preview-info-TODAY FOCUSED'),
        ),
        matching: find.byType(RichText),
      ),
    );
    expect(infoRichTexts, isNotEmpty);
    final infoText = infoRichTexts.first;
    final infoRoot = infoText.text as TextSpan;
    final infoSpans =
        infoRoot.children?.whereType<TextSpan>().toList() ?? <TextSpan>[];
    expect(infoSpans, isNotEmpty);
    expect(
      infoSpans.every((span) => span.style?.fontFamily == 'monospace'),
      isTrue,
    );
    expect(
      find.byKey(
        const ValueKey<String>('focus-preview-summit-connector'),
      ),
      findsOneWidget,
    );
    final connectorRect = tester.getRect(
      find.byKey(
        const ValueKey<String>('focus-preview-summit-connector'),
      ),
    );
    expect(connectorRect.left, closeTo(dotRect.right, .5));
    expect(connectorRect.right, closeTo(summitLabelRect.left, .5));
    expect(dotRect.right, lessThan(summitLabelRect.left));

    bool isContained(Rect outer, Rect inner) =>
        inner.left >= outer.left - .5 &&
        inner.top >= outer.top - .5 &&
        inner.right <= outer.right + .5 &&
        inner.bottom <= outer.bottom + .5;

    for (final key in const <String>[
      'focus-preview-logo-symbol',
      'focus-preview-logo-wordmark',
      'focus-preview-logo-tagline',
    ]) {
      final partRect = tester.getRect(find.byKey(ValueKey<String>(key)));
      expect(isContained(lockupRect, partRect), isTrue, reason: key);
    }

    final focusRect = tester.getRect(
      find.byKey(const ValueKey<String>('focus-preview-focus-label')),
    );
    final infoRect = tester.getRect(
      find.byKey(
        const ValueKey<String>('focus-preview-info-TODAY FOCUSED'),
      ),
    );
    expect(lockupRect.left, closeTo(focusRect.left, .5));
    expect(lockupRect.left, closeTo(timerRect.left, .5));
    expect(lockupRect.left, closeTo(progressRect.left, .5));
    expect(lockupRect.left, closeTo(infoRect.left, 1.0));

    final endButtonRect = tester.getRect(
      find.byKey(
        const ValueKey<String>('focus-preview-end-session'),
      ),
    );
    final quoteRect = tester.getRect(
      find.byKey(const ValueKey<String>('focus-preview-quote')),
    );
    expect(quoteRect.left, greaterThan(endButtonRect.right));
    expect(quoteRect.center.dy, closeTo(endButtonRect.center.dy, 5));

    expect(tester.takeException(), isNull);
  }

  for (final size in const <Size>[
    Size(640, 360),
    Size(800, 360),
    Size(1280, 720),
    Size(1280, 800),
  ]) {
    testWidgets(
      'landscape preview has no clipping at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        addViewportCleanup(tester);
        await expectNoClippingAndPeakAlignment(tester, size);
      },
    );
  }

  testWidgets('preview hides system bars and restores them on exit',
      (tester) async {
    final platformCalls = <MethodCall>[];
    final nativeCalls = <MethodCall>[];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call);
      return null;
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_nativePreviewSystemUi, (call) async {
      nativeCalls.add(call);
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_nativePreviewSystemUi, null);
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
      platformCalls.any(
        (call) =>
            call.method == 'SystemChrome.setEnabledSystemUIMode' &&
            call.arguments == SystemUiMode.immersiveSticky.toString(),
      ),
      isTrue,
    );
    expect(
      nativeCalls.any(
        (call) => call.method == 'enterImmersiveSticky',
      ),
      isTrue,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('focus-preview-close-button')),
    );
    await tester.pumpAndSettle();

    expect(
      platformCalls.any(
        (call) =>
            call.method == 'SystemChrome.setEnabledSystemUIOverlays' &&
            call.arguments is List &&
            (call.arguments as List).contains(SystemUiOverlay.top.toString()) &&
            (call.arguments as List).contains(SystemUiOverlay.bottom.toString()),
      ),
      isTrue,
    );
    expect(
      nativeCalls.any((call) => call.method == 'restoreSystemUi'),
      isTrue,
    );
    expect(
      platformCalls.where(
        (call) => call.method == 'SystemChrome.setPreferredOrientations',
      ).length,
      greaterThanOrEqualTo(2),
    );
    expect(tester.takeException(), isNull);
  });
}
