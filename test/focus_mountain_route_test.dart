import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:focusora/features/focus/presentation/focus_mountain_route.dart';

void main() {
  test('route matches all 28 approved normalized source-image points exactly',
      () {
    const expectedPoints = <Offset>[
      Offset(.223, .501),
      Offset(.245, .543),
      Offset(.252, .581),
      Offset(.233, .619),
      Offset(.194, .651),
      Offset(.163, .689),
      Offset(.126, .741),
      Offset(.146, .793),
      Offset(.182, .856),
      Offset(.210, .898),
      Offset(.272, .901),
      Offset(.326, .920),
      Offset(.365, .905),
      Offset(.419, .873),
      Offset(.466, .818),
      Offset(.505, .748),
      Offset(.561, .672),
      Offset(.588, .619),
      Offset(.614, .576),
      Offset(.644, .532),
      Offset(.664, .473),
      Offset(.710, .431),
      Offset(.760, .385),
      Offset(.767, .348),
      Offset(.817, .324),
      Offset(.802, .278),
      Offset(.806, .209),
      Offset(.813, .140),
    ];
    expect(focusMountainImagePoints, hasLength(28));
    expect(focusMountainImagePoints, equals(expectedPoints));
    expect(focusMountainSummitImagePoint, expectedPoints.last);
    for (final point in focusMountainImagePoints) {
      expect(point.dx, inInclusiveRange(0, 1));
      expect(point.dy, inInclusiveRange(0, 1));
    }
  });

  for (final viewport in const <Size>[
    Size(640, 360),
    Size(800, 360),
    Size(1280, 720),
    Size(1280, 800),
  ]) {
    test('all source points use the background cover-fit transform at '
        '${viewport.width.toInt()}x${viewport.height.toInt()}', () {
      final geometry = FocusMountainRouteGeometry(viewport);
      final fitted = applyBoxFit(
        BoxFit.cover,
        focusMountainImageSize,
        viewport,
      );
      final sourceRect = Alignment.center.inscribe(
        fitted.source,
        Offset.zero & focusMountainImageSize,
      );
      final destinationRect = Alignment.center.inscribe(
        fitted.destination,
        Offset.zero & viewport,
      );
      final sourceSummit = Offset(
        focusMountainSummitImagePoint.dx * focusMountainImageSize.width,
        focusMountainSummitImagePoint.dy * focusMountainImageSize.height,
      );
      final expectedSummit = Offset(
        destinationRect.left +
            (sourceSummit.dx - sourceRect.left) *
                destinationRect.width /
                sourceRect.width,
        destinationRect.top +
            (sourceSummit.dy - sourceRect.top) *
                destinationRect.height /
                sourceRect.height,
      );

      expect(geometry.points, hasLength(28));
      expect(
        geometry.transform.imagePointToViewport(focusMountainSummitImagePoint)
            .dx,
        closeTo(expectedSummit.dx, .5),
      );
      expect(
        geometry.transform.imagePointToViewport(focusMountainSummitImagePoint)
            .dy,
        closeTo(expectedSummit.dy, .5),
      );
      expect(geometry.length, greaterThan(0));
      expect(geometry.pointAtProgress(0).dx, closeTo(geometry.points.first.dx, .5));
      expect(geometry.pointAtProgress(0).dy, closeTo(geometry.points.first.dy, .5));
      expect(geometry.pointAtProgress(1).dx, closeTo(geometry.points.last.dx, .5));
      expect(geometry.pointAtProgress(1).dy, closeTo(geometry.points.last.dy, .5));

      var previousProgress = 0.0;
      for (var index = 0; index < 28; index++) {
        final progress = geometry.progressAtWaypoint(index);
        expect(progress, greaterThanOrEqualTo(previousProgress));
        expect(progress, inInclusiveRange(0, 1));
        previousProgress = progress;
      }
    });
  }

  test('round checkpoints follow the journey model for one to four rounds', () {
    expect(
      FocusMountainRoute.roundCheckpointProgresses(1),
      const <double>[.25, .5, .75],
    );
    expect(
      FocusMountainRoute.roundCheckpointProgresses(2),
      const <double>[.5],
    );
    final threeRoundCheckpoints =
        FocusMountainRoute.roundCheckpointProgresses(3);
    expect(threeRoundCheckpoints, hasLength(2));
    expect(threeRoundCheckpoints[0], closeTo(1 / 3, 1e-9));
    expect(threeRoundCheckpoints[1], closeTo(2 / 3, 1e-9));
    expect(
      FocusMountainRoute.roundCheckpointProgresses(4),
      const <double>[.25, .5, .75],
    );
    expect(
      () => FocusMountainRoute.roundCheckpointProgresses(0),
      throwsArgumentError,
    );
    expect(
      () => FocusMountainRoute.roundCheckpointProgresses(5),
      throwsArgumentError,
    );
  });

  test('landmark elevations interpolate exactly at the named waypoints', () {
    final geometry = FocusMountainRouteGeometry(focusMountainImageSize);
    final ridgeProgress = geometry.progressAtWaypoint(
      FocusMountainRoute.whisperingRidgePointIndex,
    );
    final upperProgress = geometry.progressAtWaypoint(
      FocusMountainRoute.upperRidgePointIndex,
    );
    expect(
      FocusMountainRoute.altitudeMetersAt(
        progress: 0,
        ridgeProgress: ridgeProgress,
        upperRidgeProgress: upperProgress,
      ),
      closeTo(1180, .1),
    );
    expect(
      FocusMountainRoute.altitudeMetersAt(
        progress: ridgeProgress,
        ridgeProgress: ridgeProgress,
        upperRidgeProgress: upperProgress,
      ),
      closeTo(2658, .1),
    );
    expect(
      FocusMountainRoute.altitudeMetersAt(
        progress: upperProgress,
        ridgeProgress: ridgeProgress,
        upperRidgeProgress: upperProgress,
      ),
      closeTo(3120, .1),
    );
    expect(
      FocusMountainRoute.altitudeMetersAt(
        progress: 1,
        ridgeProgress: ridgeProgress,
        upperRidgeProgress: upperProgress,
      ),
      closeTo(3400, .1),
    );
  });

  test('landmark labels stay within viewport and avoid reserved rectangles', () {
    const viewport = Size(640, 360);
    const blocked = Rect.fromLTWH(24, 24, 300, 204);
    const occupied = Rect.fromLTWH(344, 80, 112, 38);
    final placed = FocusMountainRoute.placeLabel(
      anchor: const Offset(180, 180),
      labelSize: const Size(148, 38),
      viewportSize: viewport,
      blockedRects: const <Rect>[blocked],
      occupiedRects: const <Rect>[occupied],
      offsets: const <Offset>[
        Offset(12, -48),
        Offset(-160, 22),
        Offset(12, 22),
      ],
    );
    final viewportRect = Offset.zero & viewport;
    expect(viewportRect.contains(placed.topLeft), isTrue);
    expect(viewportRect.contains(placed.bottomRight), isTrue);
    expect(placed.overlaps(blocked), isFalse);
    expect(placed.overlaps(occupied), isFalse);
  });
}
