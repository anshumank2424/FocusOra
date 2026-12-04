import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/core/widgets/focusora_horizon_visual.dart';

void main() {
  testWidgets('Focus Horizon visual renders at different progress values',
      (tester) async {
    for (final progress in <double>[0, 0.5, 1]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: FocusOraHorizonVisual(
                  progress: progress,
                  height: 96,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(FocusOraHorizonVisual), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
