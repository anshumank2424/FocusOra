import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:focusora/features/focus/presentation/focus_mountain_route.dart';

void main() {
  test('route uses the supplied first 16 source-image points exactly', () {
    const expectedPrefix = <Offset>[
      Offset(.235, .560),
      Offset(.255, .590),
      Offset(.236, .625),
      Offset(.196, .652),
      Offset(.163, .688),
      Offset(.135, .728),
      Offset(.150, .770),
      Offset(.185, .805),
      Offset(.235, .825),
      Offset(.300, .822),
      Offset(.355, .832),
      Offset(.405, .815),
      Offset(.445, .785),
      Offset(.470, .765),
      Offset(.505, .735),
      Offset(.561, .672),
    ];

    expect(focusMountainImagePoints, hasLength(27));
    expect(
      focusMountainImagePoints.take(expectedPrefix.length),
      equals(expectedPrefix),
    );
    expect(focusMountainImagePoints.last, focusMountainSummitImagePoint);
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
    test('route anchors use the background cover-fit transform at '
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

      expect(geometry.points, hasLength(27));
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
      for (var index = 0; index < geometry.points.length; index++) {
        final progress = geometry.progressAtWaypoint(index);
        expect(progress, greaterThanOrEqualTo(previousProgress));
        expect(progress, inInclusiveRange(0, 1));
        previousProgress = progress;
      }
    });
  }

  test('round checkpoints and names match the one-to-eight-round rules', () {
    expect(
      FocusMountainRoute.checkpointProgresses(1),
      const <double>[.25, .5, .75],
    );
    expect(
      FocusMountainRoute.checkpointNamesForRounds(1),
      const <String>['Pine Trail', 'Whispering Ridge', 'Snowline'],
    );

    expect(
      FocusMountainRoute.checkpointProgresses(2),
      const <double>[.5],
    );
    expect(
      FocusMountainRoute.checkpointNamesForRounds(2),
      const <String>['Whispering Ridge'],
    );

    final threeRoundCheckpoints = FocusMountainRoute.checkpointProgresses(3);
    expect(threeRoundCheckpoints, hasLength(2));
    expect(threeRoundCheckpoints[0], closeTo(1 / 3, 1e-9));
    expect(threeRoundCheckpoints[1], closeTo(2 / 3, 1e-9));
    expect(
      FocusMountainRoute.checkpointNamesForRounds(3),
      const <String>['Pine Trail', 'Whispering Ridge'],
    );

    expect(
      FocusMountainRoute.checkpointProgresses(4),
      const <double>[.25, .5, .75],
    );
    expect(
      FocusMountainRoute.checkpointNamesForRounds(4),
      const <String>['Pine Trail', 'Whispering Ridge', 'Snowline'],
    );
    expect(
      FocusMountainRoute.checkpointNamesForRounds(8),
      const <String>[
        'Pine Trail',
        'Whispering Ridge',
        'Snowline',
        'Eagle Rock',
        'Cloud Pass',
        'River Bend',
        'Last Camp',
      ],
    );
    expect(
      FocusMountainRoute.checkpointsForRounds(8).length,
      7,
    );
    expect(
      () => FocusMountainRoute.roundCheckpointProgresses(0),
      throwsArgumentError,
    );
    expect(
      () => FocusMountainRoute.roundCheckpointProgresses(9),
      throwsArgumentError,
    );
  });

  test('CURRENT and NEXT follow the last completed checkpoint', () {
    expect(
      FocusMountainRoute.currentCheckpointName(rounds: 4, progress: 0),
      'THE VALLEY',
    );
    expect(
      FocusMountainRoute.nextCheckpointName(rounds: 4, progress: 0),
      'PINE TRAIL',
    );
    expect(
      FocusMountainRoute.currentCheckpointName(rounds: 4, progress: .25),
      'PINE TRAIL',
    );
    expect(
      FocusMountainRoute.nextCheckpointName(rounds: 4, progress: .25),
      'WHISPERING RIDGE',
    );
    expect(
      FocusMountainRoute.currentCheckpointName(rounds: 4, progress: .5),
      'WHISPERING RIDGE',
    );
    expect(
      FocusMountainRoute.nextCheckpointName(rounds: 4, progress: .5),
      'SNOWLINE',
    );
    expect(
      FocusMountainRoute.currentCheckpointName(rounds: 4, progress: .75),
      'SNOWLINE',
    );
    expect(
      FocusMountainRoute.nextCheckpointName(rounds: 4, progress: .75),
      'THE SUMMIT',
    );
    expect(
      FocusMountainRoute.currentCheckpointName(rounds: 2, progress: .49),
      'THE VALLEY',
    );
    expect(
      FocusMountainRoute.currentCheckpointName(rounds: 2, progress: .5),
      'WHISPERING RIDGE',
    );
  });

  test('landmark elevations interpolate at the named route waypoints', () {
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

  for (final viewport in const <Size>[
    Size(640, 360),
    Size(800, 360),
    Size(1280, 720),
    Size(1280, 800),
  ]) {
    test('checkpoint labels avoid reserved UI at '
        '${viewport.width.toInt()}x${viewport.height.toInt()}', () {
      final geometry = FocusMountainRouteGeometry(viewport);
      final inset = viewport.width * .05 > 18 ? viewport.width * .05 : 18.0;
      final safeWidth = viewport.width;
      final safeHeight = viewport.height;
      final contentWidth = safeWidth - inset * 2;
      final leftPanel = Rect.fromLTWH(
        inset,
        safeHeight * .022 > 9 ? safeHeight * .022 : 9,
        contentWidth * .54,
        safeHeight * .62 + 10,
      );
      final bottomRow = Rect.fromLTWH(
        inset,
        safeHeight - (safeHeight * .025 > 10 ? safeHeight * .025 : 10) - 56,
        contentWidth,
        56,
      );
      final closeButton = Rect.fromLTWH(
        safeWidth - inset - 46,
        safeHeight * .022 > 9 ? safeHeight * .022 : 9,
        46,
        46,
      );
      final tuneButton = closeButton.shift(const Offset(-52, 0));
      final peak = geometry.transform.imagePointToViewport(
        focusMountainSummitImagePoint,
      );
      final summitLabel = Rect.fromLTWH(
        peak.dx + 12,
        (peak.dy + 30).clamp(5, viewport.height - 53).toDouble(),
        94,
        48,
      );
      const valleySize = Size(112, 38);
      final valleyLabel = FocusMountainRoute.tryPlaceLabel(
        anchor: geometry.points.first,
        labelSize: valleySize,
        viewportSize: viewport,
        blockedRects: <Rect>[
          leftPanel,
          bottomRow,
          closeButton,
          tuneButton,
          summitLabel,
        ],
        occupiedRects: const <Rect>[],
        offsets: <Offset>[
          Offset(leftPanel.right + 8 - geometry.points.first.dx, -19),
          const Offset(8, -46),
          const Offset(8, 8),
        ],
      );
      expect(valleyLabel, isNotNull);
      final valleyLabelRect = valleyLabel!;
      final blocked = <Rect>[
        leftPanel,
        bottomRow,
        closeButton,
        tuneButton,
        summitLabel,
      ];
      expect(blocked.any(valleyLabelRect.overlaps), isFalse);

      final checkpoints = FocusMountainRoute.checkpointsForRounds(8);
      final placements = FocusMountainRoute.layoutCheckpointLabels(
        checkpoints: checkpoints,
        progress: .4,
        geometry: geometry,
        viewportSize: viewport,
        blockedRects: blocked,
        reservedRects: <Rect>[valleyLabelRect, summitLabel],
      );
      expect(placements, isNotEmpty);
      for (var index = 0; index < placements.length; index++) {
        final rect = placements[index].rect;
        expect(blocked.any(rect.overlaps), isFalse);
        expect(rect.overlaps(valleyLabelRect), isFalse);
        expect(rect.overlaps(summitLabel), isFalse);
        for (var other = index + 1; other < placements.length; other++) {
          expect(rect.overlaps(placements[other].rect), isFalse);
        }
      }
      if (placements.length != checkpoints.length) {
        expect(placements, hasLength(2));
        expect(placements[0].checkpointIndex, 2);
        expect(placements[1].checkpointIndex, 3);
      }
    });
  }

  test('route visual dimensions match the agreed sizes', () {
    expect(focusMountainRouteStrokeWidth, 2.5);
    expect(focusMountainCheckpointRadius, 4.0);
    expect(focusMountainMovingDotRadius, 5.0);
    expect(focusMountainMovingDotHalfCycle.inMilliseconds * 2, 2000);
  });

  test('moving dot stays on the nearest visible route point around UI', () {
    final geometry = FocusMountainRouteGeometry(const Size(640, 360));
    final start = geometry.pointAtProgress(0);
    final panel = Rect.fromCenter(
      center: start,
      width: 80,
      height: 80,
    );
    final painter = FocusMountainRoutePainter(
      geometry: geometry,
      progress: 0,
      checkpoints: FocusMountainRoute.checkpointsForRounds(4),
      pulseCheckpoint: null,
      pulseValue: 1,
      movingDotPulse: .5,
      blockedRects: <Rect>[panel],
      debugPoints: false,
    );
    expect(painter.movingDotRect.width, closeTo(10, .01));
    expect(painter.movingDotRect.height, closeTo(10, .01));
    expect(painter.movingDotIsOccluded, isFalse);
    expect(painter.visibleMovingDotProgress, greaterThan(0));
    expect(painter.movingDotRect.overlaps(panel), isFalse);
    expect(
      painter.movingDotRect.center.dx,
      closeTo(
        geometry.pointAtProgress(painter.visibleMovingDotProgress!).dx,
        .5,
      ),
    );
  });

  test('moving dot is hidden only when the full path is blocked', () {
    final geometry = FocusMountainRouteGeometry(const Size(640, 360));
    final painter = FocusMountainRoutePainter(
      geometry: geometry,
      progress: .5,
      checkpoints: FocusMountainRoute.checkpointsForRounds(4),
      pulseCheckpoint: null,
      pulseValue: 1,
      movingDotPulse: .5,
      blockedRects: const <Rect>[
        Rect.fromLTWH(-1000, -1000, 2000, 2000),
      ],
      debugPoints: false,
    );
    expect(painter.movingDotIsOccluded, isTrue);
    expect(painter.visibleMovingDotPosition, isNull);
  });

  test('generic label placement stays within viewport and avoids obstacles', () {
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
