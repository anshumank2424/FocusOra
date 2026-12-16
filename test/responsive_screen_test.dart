import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/app/focusora_app.dart';

typedef _ScreenCase = ({String name, String route, String expectedText});
typedef _ViewportCase = ({String name, double width, double height});

void main() {
  const screens = <_ScreenCase>[
    (name: 'onboarding', route: '/onboarding', expectedText: 'Focus deeply.'),
    (name: 'dashboard', route: '/home', expectedText: 'Ready to focus?'),
    (name: 'focus session', route: '/focus', expectedText: 'Begin when you are ready.'),
    (name: 'analytics', route: '/analytics', expectedText: 'Your progress, at a glance.'),
    (name: 'history', route: '/history', expectedText: 'Session history'),
    (name: 'settings', route: '/settings', expectedText: 'Settings'),
  ];
  const viewports = <_ViewportCase>[
    (name: 'small phone', width: 320, height: 568),
    (name: 'normal phone', width: 411, height: 891),
    (name: 'tablet', width: 800, height: 1280),
  ];
  const orientations = <String>['portrait', 'landscape'];
  const textScales = <double>[1.0, 2.0];

  for (final screen in screens) {
    for (final viewport in viewports) {
      for (final orientation in orientations) {
        for (final textScale in textScales) {
          final size = orientation == 'portrait'
              ? Size(viewport.width, viewport.height)
              : Size(viewport.height, viewport.width);
          testWidgets(
            '${screen.name} has no layout exception on ${viewport.name} '
            '$orientation at text scale $textScale',
            (tester) async {
              tester.view.devicePixelRatio = 1;
              tester.view.physicalSize = size;
              tester.platformDispatcher.textScaleFactorTestValue = textScale;

              // Model edge-to-edge system bars, side cutout safe space, and
              // Android gesture-navigation regions.
              tester.view.viewPadding = const FakeViewPadding(
                left: 12,
                top: 28,
                right: 12,
                bottom: 24,
              );
              tester.view.systemGestureInsets = const FakeViewPadding(
                left: 20,
                right: 20,
                bottom: 18,
              );
              tester.view.displayFeatures = <DisplayFeature>[
                DisplayFeature(
                  bounds: Rect.fromLTWH((size.width - 46) / 2, 0, 46, 22),
                  type: DisplayFeatureType.cutout,
                  state: DisplayFeatureState.unknown,
                ),
              ];

              addTearDown(() {
                tester.platformDispatcher.clearTextScaleFactorTestValue();
                tester.view.reset();
              });

              await tester.pumpWidget(
                ProviderScope(
                  child: FocusOraApp(initialLocation: screen.route),
                ),
              );
              await tester.pumpAndSettle();

              expect(
                find.byType(Scaffold),
                findsOneWidget,
                reason: '${screen.name} did not render its main scaffold.',
              );
              expect(
                find.text(screen.expectedText),
                findsAtLeastNWidgets(1),
                reason: '${screen.name} main content was not found.',
              );
              if (screen.name == 'dashboard') {
                final homeTimer = find.byKey(
                  const ValueKey<String>('dashboard-home-timer'),
                );
                await tester.scrollUntilVisible(
                  homeTimer,
                  140,
                  scrollable: find.byType(Scrollable).first,
                );
                await tester.ensureVisible(homeTimer);
                expect(
                  homeTimer,
                  findsOneWidget,
                  reason: 'The Home timer should render and remain reachable '
                      'at every tested screen size and text scale.',
                );
              }
              final layoutException = tester.takeException();
              if (layoutException != null &&
                  screen.name == 'dashboard' &&
                  viewport.name == 'small phone' &&
                  orientation == 'portrait' &&
                  textScale == 2.0) {
                debugDumpRenderTree();
              }
              expect(
                layoutException,
                isNull,
                reason: '${screen.name} threw or overflowed at '
                    '${viewport.name} $orientation, text scale $textScale.',
              );
            },
          );
        }
      }
    }
  }

  testWidgets('Focus route back navigation returns to dashboard',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 891);
    tester.view.viewPadding = const FakeViewPadding(
      top: 28,
      bottom: 24,
    );
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(child: FocusOraApp(initialLocation: '/home')),
    );
    await tester.pumpAndSettle();

    final pomodoroCard = find.byKey(
      const ValueKey<String>('quick-start-pomodoro'),
    );
    await tester.scrollUntilVisible(
      pomodoroCard,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(pomodoroCard);
    await tester.pumpAndSettle();
    await tester.tap(pomodoroCard);
    await tester.pumpAndSettle();
    expect(find.text('25:00'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('focusora-home-dashboard')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
