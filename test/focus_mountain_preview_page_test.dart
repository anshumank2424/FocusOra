import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:focusora/features/focus/presentation/focus_mountain_preview_page.dart';
import 'package:focusora/features/focus/presentation/focus_mountain_route.dart';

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
    expect(summitLabelRect.width, inInclusiveRange(94, 112));
    expect(summitLabelRect.height, closeTo(48, .5));
    final summitTexts = tester.widgetList<Text>(
      find.descendant(
        of: find.byKey(
          const ValueKey<String>('focus-preview-summit-label'),
        ),
        matching: find.byType(Text),
      ),
    );
    expect(summitTexts, hasLength(2));
    expect(
      summitTexts.every((text) => (text.style?.fontSize ?? 0) >= 12),
      isTrue,
    );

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
    final infoText = infoRichTexts.firstWhere(
      (richText) =>
          richText.text.toPlainText().contains('TODAY FOCUSED'),
    );
    final infoSpans = <TextSpan>[];
    void collectInfoSpans(InlineSpan span) {
      if (span is TextSpan) {
        if (span.text?.isNotEmpty ?? false) {
          infoSpans.add(span);
        }
        for (final child in span.children ?? const <InlineSpan>[]) {
          collectInfoSpans(child);
        }
      }
    }

    collectInfoSpans(infoText.text);
    expect(infoSpans, isNotEmpty);
    expect(
      infoSpans.every((span) => span.style?.fontFamily == 'monospace'),
      isTrue,
    );
    expect(
      infoText.text.toPlainText(),
      contains('100 MINUTES'),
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
    final valleyLabelRect = tester.getRect(
      find.byKey(
        const ValueKey<String>('focus-preview-valley-label'),
      ),
    );
    final ridgeLabelRect = tester.getRect(
      find.byKey(
        const ValueKey<String>('focus-preview-ridge-label'),
      ),
    );
    final leftPanelRect = tester.getRect(
      find.byKey(
        const ValueKey<String>('focus-preview-left-panel'),
      ),
    );
    final pauseButtonRect = tester.getRect(
      find.byKey(const ValueKey<String>('focus-preview-pause')),
    );
    final closeButtonRect = tester.getRect(
      find.byKey(const ValueKey<String>('focus-preview-close-button')),
    );
    final tuneButtonRect = tester.getRect(
      find.byKey(const ValueKey<String>('focus-preview-show-controls')),
    );
    for (final labelRect in <Rect>[
      valleyLabelRect,
      ridgeLabelRect,
    ]) {
      expect(viewportRect.contains(labelRect.topLeft), isTrue);
      expect(viewportRect.contains(labelRect.bottomRight), isTrue);
      expect(labelRect.overlaps(leftPanelRect), isFalse);
      expect(labelRect.overlaps(summitLabelRect), isFalse);
      expect(labelRect.overlaps(pauseButtonRect), isFalse);
      expect(labelRect.overlaps(endButtonRect), isFalse);
      expect(labelRect.overlaps(closeButtonRect), isFalse);
      expect(labelRect.overlaps(tuneButtonRect), isFalse);
      expect(labelRect.overlaps(quoteRect), isFalse);
    }
    expect(valleyLabelRect.overlaps(ridgeLabelRect), isFalse);

    final routeGeometry = FocusMountainRouteGeometry(size);
    final expectedMovingPoint = routeGeometry.pointAtProgress(.75);
    final movingDotRect = tester.getRect(
      find.byKey(const ValueKey<String>('focus-preview-moving-dot')),
    );
    expect(movingDotRect.center.dx, closeTo(expectedMovingPoint.dx, .5));
    expect(movingDotRect.center.dy, closeTo(expectedMovingPoint.dy, .5));
    final routePaint = tester.widget<CustomPaint>(
      find.byKey(const ValueKey<String>('focus-preview-route-painter')),
    );
    expect(
      (routePaint.painter! as FocusMountainRoutePainter).geometry.points,
      hasLength(28),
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

  testWidgets('preview route controls update progress and can be hidden',
      (tester) async {
    addViewportCleanup(tester);
    await pumpPreviewAt(tester, logicalSize: const Size(640, 360));

    expect(
      find.byKey(const ValueKey<String>('focus-preview-debug-controls')),
      findsNothing,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('focus-preview-show-controls')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('focus-preview-debug-controls')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('focus-preview-progress-slider')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('focus-preview-rounds-selector')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('focus-preview-debug-toggle')),
      findsOneWidget,
    );

    String detailValue(String key, String label) {
      final richTexts = tester.widgetList<RichText>(
        find.descendant(
          of: find.byKey(ValueKey<String>(key)),
          matching: find.byType(RichText),
        ),
      );
      return richTexts
          .map((value) => value.text.toPlainText())
          .firstWhere((value) => value.contains(label));
    }

    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey<String>('focus-preview-progress-slider')),
    );
    slider.onChanged!(0);
    await tester.pumpAndSettle();

    expect(
      tester.widget<Slider>(
        find.byKey(const ValueKey<String>('focus-preview-progress-slider')),
      ).value,
      0,
    );
    expect(
      detailValue('focus-preview-info-CURRENT', 'CURRENT'),
      contains('THE VALLEY'),
    );
    expect(
      detailValue('focus-preview-info-ALTITUDE', 'ALTITUDE'),
      contains('1180 M'),
    );
    expect(
      detailValue('focus-preview-info-NEXT', 'NEXT'),
      contains('WHISPERING RIDGE'),
    );

    const roundCheckpoint = .5;
    tester.widget<Slider>(
      find.byKey(const ValueKey<String>('focus-preview-progress-slider')),
    ).onChanged!(roundCheckpoint);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final pulsePainter = tester.widget<CustomPaint>(
      find.byKey(const ValueKey<String>('focus-preview-route-painter')),
    ).painter! as FocusMountainRoutePainter;
    expect(pulsePainter.pulseCheckpoint, closeTo(roundCheckpoint, 1e-6));
    expect(pulsePainter.checkpoints, contains(pulsePainter.pulseCheckpoint));
    expect(pulsePainter.pulseValue, greaterThan(0));
    expect(pulsePainter.pulseValue, lessThan(1));
    await tester.pumpAndSettle();

    final geometry = FocusMountainRouteGeometry(const Size(640, 360));
    final ridgeProgress = geometry.progressAtWaypoint(
      FocusMountainRoute.whisperingRidgePointIndex,
    );
    tester.widget<Slider>(
      find.byKey(const ValueKey<String>('focus-preview-progress-slider')),
    ).onChanged!(ridgeProgress);
    await tester.pumpAndSettle();

    expect(
      detailValue('focus-preview-info-CURRENT', 'CURRENT'),
      contains('WHISPERING RIDGE'),
    );
    expect(
      detailValue('focus-preview-info-ALTITUDE', 'ALTITUDE'),
      contains('2658 M'),
    );
    expect(
      detailValue('focus-preview-info-NEXT', 'NEXT'),
      contains('THE SUMMIT'),
    );

    final checkpointsBeforeRoundChange =
        (tester.widget<CustomPaint>(
          find.byKey(const ValueKey<String>('focus-preview-route-painter')),
        ).painter! as FocusMountainRoutePainter)
            .checkpoints;
    final roundsSelector = tester.widget<DropdownButton<int>>(
      find.byKey(const ValueKey<String>('focus-preview-rounds-selector')),
    );
    roundsSelector.onChanged!(2);
    await tester.pumpAndSettle();
    expect(
      tester.widget<DropdownButton<int>>(
        find.byKey(const ValueKey<String>('focus-preview-rounds-selector')),
      ).value,
      2,
    );
    final checkpointsAfterRoundChange =
        (tester.widget<CustomPaint>(
          find.byKey(const ValueKey<String>('focus-preview-route-painter')),
        ).painter! as FocusMountainRoutePainter)
            .checkpoints;
    expect(checkpointsAfterRoundChange, isNot(equals(checkpointsBeforeRoundChange)));

    final debugToggle = tester.widget<Switch>(
      find.byKey(const ValueKey<String>('focus-preview-debug-toggle')),
    );
    debugToggle.onChanged!(true);
    await tester.pumpAndSettle();
    final painter = tester.widget<CustomPaint>(
      find.byKey(const ValueKey<String>('focus-preview-route-painter')),
    ).painter! as FocusMountainRoutePainter;
    expect(painter.debugPoints, isTrue);

    await tester.tap(
      find.byKey(const ValueKey<String>('focus-preview-hide-controls')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('focus-preview-debug-controls')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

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
