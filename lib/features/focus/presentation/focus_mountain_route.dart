import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

const Size focusMountainImageSize = Size(1678, 933);
const Offset focusMountainSummitImagePoint = Offset(.813, .140);
const double focusMountainRouteStrokeWidth = 2.5;
const double focusMountainCheckpointRadius = 4.0;
const double focusMountainMovingDotRadius = 5.0;
const Duration focusMountainMovingDotHalfCycle = Duration(seconds: 1);

/// Normalized source-image anchors, ordered from the Valley to the Summit.
/// The shared (.561, .672) handoff appears only once to avoid a zero-length
/// segment between adjacent anchors.
const List<Offset> focusMountainImagePoints = <Offset>[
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
  focusMountainSummitImagePoint,
];

class FocusMountainImageTransform {
  const FocusMountainImageTransform._(this.sourceRect, this.destinationRect);

  factory FocusMountainImageTransform.cover(Size viewportSize) {
    final fitted = applyBoxFit(
      BoxFit.cover,
      focusMountainImageSize,
      viewportSize,
    );
    return FocusMountainImageTransform._(
      Alignment.center.inscribe(
        fitted.source,
        Offset.zero & focusMountainImageSize,
      ),
      Alignment.center.inscribe(
        fitted.destination,
        Offset.zero & viewportSize,
      ),
    );
  }

  final Rect sourceRect;
  final Rect destinationRect;

  Offset imagePointToViewport(Offset normalizedPoint) {
    final sourcePoint = Offset(
      normalizedPoint.dx * focusMountainImageSize.width,
      normalizedPoint.dy * focusMountainImageSize.height,
    );
    return Offset(
      destinationRect.left +
          (sourcePoint.dx - sourceRect.left) *
              destinationRect.width /
              sourceRect.width,
      destinationRect.top +
          (sourcePoint.dy - sourceRect.top) *
              destinationRect.height /
              sourceRect.height,
    );
  }
}

class FocusMountainRouteGeometry {
  factory FocusMountainRouteGeometry(Size viewportSize) {
    final transform = FocusMountainImageTransform.cover(viewportSize);
    final points = focusMountainImagePoints
        .map(transform.imagePointToViewport)
        .toList(growable: false);
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    final pointDistances = <double>[0];
    var cumulativeLength = 0.0;

    for (var index = 0; index < points.length - 1; index++) {
      final p0 = points[math.max(0, index - 1).toInt()];
      final p1 = points[index];
      final p2 = points[index + 1];
      final p3 = points[math.min(points.length - 1, index + 2).toInt()];
      final control1 = p1 + (p2 - p0) / 6;
      final control2 = p2 - (p3 - p1) / 6;

      path.cubicTo(
        control1.dx,
        control1.dy,
        control2.dx,
        control2.dy,
        p2.dx,
        p2.dy,
      );

      final segment = Path()
        ..moveTo(p1.dx, p1.dy)
        ..cubicTo(
          control1.dx,
          control1.dy,
          control2.dx,
          control2.dy,
          p2.dx,
          p2.dy,
        );
      cumulativeLength += segment.computeMetrics().first.length;
      pointDistances.add(cumulativeLength);
    }

    return FocusMountainRouteGeometry._(
      transform: transform,
      path: path,
      metric: path.computeMetrics().first,
      points: points,
      pointDistances: pointDistances,
    );
  }

  const FocusMountainRouteGeometry._({
    required this.transform,
    required this.path,
    required this.metric,
    required this.points,
    required this.pointDistances,
  });

  final FocusMountainImageTransform transform;
  final Path path;
  final ui.PathMetric metric;
  final List<Offset> points;
  final List<double> pointDistances;

  double get length => metric.length;

  Offset pointAtProgress(double progress) {
    final distance =
        length * progress.clamp(0.0, 1.0).toDouble();
    return metric.getTangentForOffset(distance)?.position ?? points.last;
  }

  double progressAtWaypoint(int pointIndex) {
    final index = pointIndex.clamp(0, pointDistances.length - 1).toInt();
    return (pointDistances[index] / length).clamp(0.0, 1.0).toDouble();
  }

  Offset pointAtWaypoint(int pointIndex) {
    final index = pointIndex.clamp(0, pointDistances.length - 1).toInt();
    return metric.getTangentForOffset(pointDistances[index])?.position ??
        points[index];
  }
}

class FocusMountainCheckpoint {
  const FocusMountainCheckpoint({
    required this.name,
    required this.progress,
  });

  final String name;
  final double progress;
}

class FocusMountainCheckpointLabelPlacement {
  const FocusMountainCheckpointLabelPlacement({
    required this.checkpointIndex,
    required this.checkpoint,
    required this.rect,
  });

  final int checkpointIndex;
  final FocusMountainCheckpoint checkpoint;
  final Rect rect;
}

class FocusMountainRoute {
  static const int valleyPointIndex = 0;
  static const int whisperingRidgePointIndex = 21;
  static const int upperRidgePointIndex = 24;
  static const int summitPointIndex = 26;

  static const List<String> _checkpointNames = <String>[
    'Pine Trail',
    'Whispering Ridge',
    'Snowline',
    'Eagle Rock',
    'Cloud Pass',
    'River Bend',
    'Last Camp',
  ];

  static List<double> roundCheckpointProgresses(int rounds) {
    if (rounds < 1 || rounds > 8) {
      throw ArgumentError.value(rounds, 'rounds', 'Must be between 1 and 8.');
    }
    if (rounds == 1) return const <double>[.25, .5, .75];
    return List<double>.generate(
      rounds - 1,
      (index) => (index + 1) / rounds,
      growable: false,
    );
  }

  static List<String> checkpointNamesForRounds(int rounds) {
    if (rounds < 1 || rounds > 8) {
      throw ArgumentError.value(rounds, 'rounds', 'Must be between 1 and 8.');
    }
    if (rounds == 1) {
      return const <String>['Pine Trail', 'Whispering Ridge', 'Snowline'];
    }
    if (rounds == 2) return const <String>['Whispering Ridge'];
    return List<String>.unmodifiable(_checkpointNames.take(rounds - 1));
  }

  static List<FocusMountainCheckpoint> checkpointsForRounds(int rounds) {
    final progressValues = roundCheckpointProgresses(rounds);
    final names = checkpointNamesForRounds(rounds);
    return List<FocusMountainCheckpoint>.generate(
      progressValues.length,
      (index) => FocusMountainCheckpoint(
        name: names[index],
        progress: progressValues[index],
      ),
      growable: false,
    );
  }

  static String currentCheckpointName({
    required int rounds,
    required double progress,
  }) {
    final checkpoints = checkpointsForRounds(rounds);
    final completedIndex = checkpoints.lastIndexWhere(
      (checkpoint) => progress >= checkpoint.progress,
    );
    return completedIndex < 0
        ? 'THE VALLEY'
        : checkpoints[completedIndex].name.toUpperCase();
  }

  static String nextCheckpointName({
    required int rounds,
    required double progress,
  }) {
    final checkpoints = checkpointsForRounds(rounds);
    final nextIndex = checkpoints.indexWhere(
      (checkpoint) => progress < checkpoint.progress,
    );
    return nextIndex < 0
        ? 'THE SUMMIT'
        : checkpoints[nextIndex].name.toUpperCase();
  }

  static List<FocusMountainCheckpointLabelPlacement> layoutCheckpointLabels({
    required List<FocusMountainCheckpoint> checkpoints,
    required double progress,
    required FocusMountainRouteGeometry geometry,
    required Size viewportSize,
    required List<Rect> blockedRects,
    required List<Rect> reservedRects,
  }) {
    List<FocusMountainCheckpointLabelPlacement>? attempt(
      List<int> indices,
    ) {
      final placed = <FocusMountainCheckpointLabelPlacement>[];
      final occupied = <Rect>[...reservedRects];
      for (final index in indices) {
        final checkpoint = checkpoints[index];
        final width = (checkpoint.name.length * 5.15 + 12)
            .clamp(48.0, 104.0)
            .toDouble();
        final size = Size(width, 16);
        final anchor = geometry.pointAtProgress(checkpoint.progress);
        final rect = tryPlaceLabel(
          anchor: anchor,
          labelSize: size,
          viewportSize: viewportSize,
          blockedRects: blockedRects,
          occupiedRects: occupied,
          offsets: <Offset>[
            Offset(12, -size.height / 2),
            Offset(-size.width - 12, -size.height / 2),
            Offset(24, -size.height / 2),
            Offset(-size.width - 24, -size.height / 2),
            Offset(40, -size.height / 2),
            Offset(-size.width - 40, -size.height / 2),
            Offset(64, -size.height / 2),
            Offset(-size.width - 64, -size.height / 2),
            Offset(12, -size.height - 12),
            Offset(-size.width - 12, -size.height - 12),
            Offset(12, -size.height - 36),
            Offset(-size.width - 12, -size.height - 36),
            Offset(12, -size.height - 52),
            Offset(-size.width - 12, -size.height - 52),
            Offset(12, 12),
            Offset(-size.width - 12, 12),
            Offset(-size.width / 2, -size.height - 12),
            Offset(-size.width / 2, 12),
          ],
        );
        if (rect == null) return null;
        occupied.add(rect);
        placed.add(
          FocusMountainCheckpointLabelPlacement(
            checkpointIndex: index,
            checkpoint: checkpoint,
            rect: rect,
          ),
        );
      }
      return placed;
    }

    final allIndices = List<int>.generate(
      checkpoints.length,
      (index) => index,
      growable: false,
    );
    final all = attempt(allIndices);
    if (all != null) return List.unmodifiable(all);

    final completedIndex = checkpoints.lastIndexWhere(
      (checkpoint) => progress >= checkpoint.progress,
    );
    final nextIndex = completedIndex + 1;
    final relevantIndices = <int>[
      if (completedIndex >= 0) completedIndex,
      if (nextIndex < checkpoints.length) nextIndex,
    ];
    final fallback = attempt(relevantIndices);
    return List.unmodifiable(fallback ?? const <FocusMountainCheckpointLabelPlacement>[]);
  }

  static Rect? tryPlaceLabel({
    required Offset anchor,
    required Size labelSize,
    required Size viewportSize,
    required List<Rect> blockedRects,
    required List<Rect> occupiedRects,
    required List<Offset> offsets,
  }) {
    if (labelSize.width > viewportSize.width - 10 ||
        labelSize.height > viewportSize.height - 10) {
      return null;
    }
    final viewportRect = Offset.zero & viewportSize;
    Rect clampRect(Rect rect) => Rect.fromLTWH(
          rect.left.clamp(5.0, viewportSize.width - labelSize.width - 5).toDouble(),
          rect.top.clamp(5.0, viewportSize.height - labelSize.height - 5).toDouble(),
          labelSize.width,
          labelSize.height,
        );
    bool isFree(Rect rect) =>
        viewportRect.contains(rect.topLeft) &&
        rect.right <= viewportSize.width - 5 &&
        rect.bottom <= viewportSize.height - 5 &&
        !blockedRects.any(rect.overlaps) &&
        !occupiedRects.any(rect.overlaps);

    for (final offset in offsets) {
      final candidate = clampRect(
        Rect.fromLTWH(
          anchor.dx + offset.dx,
          anchor.dy + offset.dy,
          labelSize.width,
          labelSize.height,
        ),
      );
      if (isFree(candidate)) return candidate;
    }

    return null;
  }

  static List<double> checkpointProgresses(int rounds) =>
      List<double>.unmodifiable(
        roundCheckpointProgresses(rounds),
      );

  static double altitudeMetersAt({
    required double progress,
    required double ridgeProgress,
    required double upperRidgeProgress,
  }) {
    final value = progress.clamp(0.0, 1.0).toDouble();
    if (value <= ridgeProgress) {
      return 1180.0 + (2658.0 - 1180.0) * value / ridgeProgress;
    }
    if (value <= upperRidgeProgress) {
      return 2658.0 +
          (3120.0 - 2658.0) *
              (value - ridgeProgress) /
              (upperRidgeProgress - ridgeProgress);
    }
    return 3120.0 +
        (3400.0 - 3120.0) *
            (value - upperRidgeProgress) /
            (1.0 - upperRidgeProgress);
  }

  static Rect placeLabel({
    required Offset anchor,
    required Size labelSize,
    required Size viewportSize,
    required List<Rect> blockedRects,
    required List<Rect> occupiedRects,
    required List<Offset> offsets,
  }) {
    Rect clampRect(Rect rect) => Rect.fromLTWH(
          rect.left
              .clamp(5.0, viewportSize.width - labelSize.width - 5)
              .toDouble(),
          rect.top
              .clamp(5.0, viewportSize.height - labelSize.height - 5)
              .toDouble(),
          labelSize.width,
          labelSize.height,
        );

    bool isFree(Rect rect) =>
        !blockedRects.any(rect.overlaps) &&
        !occupiedRects.any(rect.overlaps);

    for (final offset in offsets) {
      final candidate = clampRect(
        Rect.fromLTWH(
          anchor.dx + offset.dx,
          anchor.dy + offset.dy,
          labelSize.width,
          labelSize.height,
        ),
      );
      if (isFree(candidate)) return candidate;
    }

    for (var row = 0; row < 8; row++) {
      for (var column = 0; column < 8; column++) {
        final candidate = Rect.fromLTWH(
          (5.0 +
                  column *
                      (viewportSize.width - labelSize.width - 10) /
                      7)
              .toDouble(),
          (5.0 +
                  row *
                      (viewportSize.height - labelSize.height - 10) /
                      7)
              .toDouble(),
          labelSize.width,
          labelSize.height,
        );
        if (isFree(candidate)) return candidate;
      }
    }

    return clampRect(Rect.fromLTWH(
      anchor.dx + 10,
      anchor.dy + 10,
      labelSize.width,
      labelSize.height,
    ));
  }
}

enum _MountainCheckpointState { completed, current, upcoming }

class FocusMountainRoutePainter extends CustomPainter {
  const FocusMountainRoutePainter({
    required this.geometry,
    required this.progress,
    required this.checkpoints,
    required this.pulseCheckpoint,
    required this.pulseValue,
    required this.movingDotPulse,
    required this.blockedRects,
    required this.debugPoints,
  });

  final FocusMountainRouteGeometry geometry;
  final double progress;
  final List<FocusMountainCheckpoint> checkpoints;
  final double? pulseCheckpoint;
  final double pulseValue;
  final double movingDotPulse;
  final List<Rect> blockedRects;
  final bool debugPoints;

  bool _isMovingDotPositionVisible(double candidateProgress) {
    final center = geometry.pointAtProgress(candidateProgress);
    final dotRect = Rect.fromCircle(
      center: center,
      radius: focusMountainMovingDotRadius,
    );
    return blockedRects.every(
      (rect) => !rect.inflate(4).overlaps(dotRect),
    );
  }

  /// Returns the closest visible point on the route when the requested point
  /// is covered by a reserved UI rectangle. It searches backwards first so
  /// the marker waits at the last visible point until the path clears.
  double? get visibleMovingDotProgress {
    if (_isMovingDotPositionVisible(progress)) return progress;
    const steps = 240;
    const increment = 1 / steps;
    for (var step = 1; step <= steps; step++) {
      final previous = progress - step * increment;
      if (previous >= 0 && _isMovingDotPositionVisible(previous)) {
        return previous;
      }
      final next = progress + step * increment;
      if (next <= 1 && _isMovingDotPositionVisible(next)) {
        return next;
      }
    }
    return null;
  }

  Offset? get visibleMovingDotPosition {
    final visibleProgress = visibleMovingDotProgress;
    return visibleProgress == null
        ? null
        : geometry.pointAtProgress(visibleProgress);
  }

  Rect get movingDotRect => Rect.fromCircle(
        center: visibleMovingDotPosition ??
            geometry.pointAtProgress(progress),
        radius: focusMountainMovingDotRadius,
      );

  bool get movingDotIsOccluded => visibleMovingDotPosition == null;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    for (final rect in blockedRects) {
      canvas.clipRect(rect.inflate(4), clipOp: ui.ClipOp.difference);
    }

    final metric = geometry.metric;
    final travelledDistance =
        metric.length * progress.clamp(0.0, 1.0).toDouble();

    _drawDashedPath(
      canvas,
      metric,
      travelledDistance,
      metric.length,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..color = const Color(0x7095A2B0),
    );

    if (travelledDistance > 0) {
      final travelled = metric.extractPath(0, travelledDistance);
      canvas
        ..drawPath(
          travelled,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.8
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0x3DE8D2A8)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        )
        ..drawPath(
          travelled,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = focusMountainRouteStrokeWidth
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xC7EAD6A6),
        );
    }

    for (var index = 0; index < checkpoints.length; index++) {
      final position = geometry.pointAtProgress(checkpoints[index].progress);
      _drawCheckpoint(canvas, position, _checkpointState(index));
    }

    if (pulseCheckpoint != null && pulseValue < 1) {
      final point = geometry.pointAtProgress(pulseCheckpoint!);
      canvas.drawCircle(
        point,
        4.0 + pulseValue * 8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = Color.lerp(
            const Color(0x99FFE9B7),
            const Color(0x00FFE9B7),
            pulseValue,
          )!,
      );
    }

    final movingPoint = visibleMovingDotPosition;
    if (movingPoint != null) {
      final breathe = movingDotPulse.clamp(0.0, 1.0).toDouble();
      final dotColor = Color.lerp(
        const Color(0xFFE8D0A0),
        const Color(0xFFFFF7E4),
        breathe,
      )!;
      canvas
        ..drawCircle(
          movingPoint,
          7.0 + breathe,
          Paint()
            ..color = Color.lerp(
              const Color(0x44E8D0A0),
              const Color(0x88FFF7E4),
              breathe,
            )!
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        )
        ..drawCircle(
          movingPoint,
          focusMountainMovingDotRadius,
          Paint()..color = dotColor,
        )
        ..drawCircle(
          movingPoint,
          focusMountainMovingDotRadius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8
            ..color = const Color(0xFFFFFDF5),
        );
    }

    if (debugPoints) {
      for (var index = 0; index < geometry.points.length; index++) {
        final point = geometry.points[index];
        canvas.drawCircle(
          point,
          2.5,
          Paint()..color = const Color(0xFF80E6FF),
        );
        final label = TextPainter(
          text: TextSpan(
            text: '${index + 1}',
            style: const TextStyle(
              color: Color(0xFFF7FBFF),
              fontFamily: 'monospace',
              fontSize: 8,
              fontWeight: FontWeight.w700,
              shadows: <Shadow>[
                Shadow(color: Color(0xFF08101B), blurRadius: 3),
              ],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(canvas, point + const Offset(4, -10));
      }
    }
    canvas.restore();
  }

  _MountainCheckpointState _checkpointState(int index) {
    final checkpoint = checkpoints[index];
    if (progress >= checkpoint.progress) {
      return _MountainCheckpointState.completed;
    }
    final nextIndex = checkpoints.indexWhere(
      (value) => value.progress > progress,
    );
    return index == nextIndex
        ? _MountainCheckpointState.current
        : _MountainCheckpointState.upcoming;
  }

  void _drawCheckpoint(
    Canvas canvas,
    Offset center,
    _MountainCheckpointState state,
  ) {
    switch (state) {
      case _MountainCheckpointState.completed:
        canvas.drawCircle(
          center,
          focusMountainCheckpointRadius,
          Paint()..color = const Color(0xC8E5C58F),
        );
        break;
      case _MountainCheckpointState.current:
        canvas
          ..drawCircle(
            center,
            focusMountainCheckpointRadius,
            Paint()..color = const Color(0xFFF6E2B8),
          )
          ..drawCircle(
            center,
            focusMountainCheckpointRadius,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = const Color(0xFFEED7A5),
          );
        break;
      case _MountainCheckpointState.upcoming:
        canvas.drawCircle(
          center,
          focusMountainCheckpointRadius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = const Color(0x998D9BAB),
        );
        break;
    }
  }

  void _drawDashedPath(
    Canvas canvas,
    ui.PathMetric metric,
    double start,
    double end,
    Paint paint,
  ) {
    const dashLength = 4.0;
    const gapLength = 6.5;
    var distance = start;
    while (distance < end) {
      final dashEnd = math.min(distance + dashLength, end).toDouble();
      canvas.drawPath(metric.extractPath(distance, dashEnd), paint);
      distance += dashLength + gapLength;
    }
  }

  @override
  bool shouldRepaint(covariant FocusMountainRoutePainter oldDelegate) =>
      oldDelegate.geometry != geometry ||
      oldDelegate.progress != progress ||
      oldDelegate.checkpoints != checkpoints ||
      oldDelegate.pulseCheckpoint != pulseCheckpoint ||
      oldDelegate.pulseValue != pulseValue ||
      oldDelegate.movingDotPulse != movingDotPulse ||
      oldDelegate.blockedRects != blockedRects ||
      oldDelegate.debugPoints != debugPoints;
}

class FocusMountainRouteLabel extends StatelessWidget {
  const FocusMountainRouteLabel({
    super.key,
    required this.title,
    required this.altitude,
    this.isCurrent = false,
  });

  final String title;
  final String altitude;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final borderColor =
        isCurrent ? const Color(0xBDE8CA8E) : const Color(0x8798A7BA);
    return ClipRRect(
      borderRadius: BorderRadius.circular(7),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: isCurrent
                ? const Color(0xB53B3B3A)
                : const Color(0x88414B5C),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: borderColor),
            boxShadow: const <BoxShadow>[
              BoxShadow(color: Color(0x66000000), blurRadius: 9),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                maxLines: 1,
                style: TextStyle(
                  color: const Color(0xFFF3EADB),
                  fontFamily: 'monospace',
                  fontSize: 9,
                  fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
                  letterSpacing: .25,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                altitude,
                maxLines: 1,
                style: const TextStyle(
                  color: Color(0xFFE0DFDA),
                  fontFamily: 'monospace',
                  fontSize: 9,
                  letterSpacing: .5,
                  height: 1.05,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FocusMountainCheckpointNameLabel extends StatelessWidget {
  const FocusMountainCheckpointNameLabel({
    super.key,
    required this.name,
    required this.isCompleted,
    required this.isNext,
  });

  final String name;
  final bool isCompleted;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isNext
            ? const Color(0xA81B2737)
            : const Color(0x70131D2B),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isNext
              ? const Color(0x99E8CE9A)
              : const Color(0x508B99A9),
          width: .6,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(
          name.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isCompleted
                ? const Color(0xFFEAD3A1)
                : const Color(0xFFE5E8EB),
            fontFamily: 'monospace',
            fontSize: 8,
            fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
            letterSpacing: .15,
            height: 1,
          ),
        ),
      ),
    );
  }
}

class FocusMountainPreviewControls extends StatelessWidget {
  const FocusMountainPreviewControls({
    super.key,
    required this.progress,
    required this.rounds,
    required this.debugPoints,
    required this.width,
    required this.onProgressChanged,
    required this.onRoundsChanged,
    required this.onDebugPointsChanged,
    required this.onClose,
  });

  final double progress;
  final int rounds;
  final bool debugPoints;
  final double width;
  final ValueChanged<double> onProgressChanged;
  final ValueChanged<int> onRoundsChanged;
  final ValueChanged<bool> onDebugPointsChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('focus-preview-debug-controls'),
      width: width,
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xE9162234),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x8899A8BD)),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x88000000), blurRadius: 16),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'PREVIEW CONTROLS',
                  style: TextStyle(
                    color: Color(0xFFE8D7B5),
                    fontFamily: 'monospace',
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .8,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey<String>('focus-preview-hide-controls'),
                onPressed: onClose,
                tooltip: 'Hide preview controls',
                constraints: const BoxConstraints.tightFor(width: 28, height: 28),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close_rounded,
                  color: Color(0xFFE5E9EF),
                  size: 17,
                ),
              ),
            ],
          ),
          Row(
            children: <Widget>[
              const Text(
                'PROGRESS',
                style: TextStyle(
                  color: Color(0xFFD5DBE4),
                  fontFamily: 'monospace',
                  fontSize: 9,
                  letterSpacing: .5,
                ),
              ),
              const Spacer(),
              Text(
                '${(progress * 100).round()}%',
                key: const ValueKey<String>('focus-preview-progress-value'),
                style: const TextStyle(
                  color: Color(0xFFF4E8CC),
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          SizedBox(
            height: 26,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 5,
                ),
              ),
              child: Slider(
                key: const ValueKey<String>('focus-preview-progress-slider'),
                value: progress.clamp(0.0, 1.0).toDouble(),
                min: 0,
                max: 1,
                divisions: 100,
                onChanged: onProgressChanged,
              ),
            ),
          ),
          Row(
            children: <Widget>[
              const Text(
                'ROUNDS',
                style: TextStyle(
                  color: Color(0xFFD5DBE4),
                  fontFamily: 'monospace',
                  fontSize: 9,
                  letterSpacing: .5,
                ),
              ),
              const Spacer(),
              DropdownButton<int>(
                key: const ValueKey<String>('focus-preview-rounds-selector'),
                value: rounds,
                isDense: true,
                underline: const SizedBox.shrink(),
                dropdownColor: const Color(0xFF233248),
                style: const TextStyle(
                  color: Color(0xFFF4E8CC),
                  fontFamily: 'monospace',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
                items: <DropdownMenuItem<int>>[
                  for (var count = 1; count <= 8; count++)
                    DropdownMenuItem<int>(
                      value: count,
                      child: Text('$count'),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) onRoundsChanged(value);
                },
              ),
            ],
          ),
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'SHOW 27 POINTS',
                  style: TextStyle(
                    color: Color(0xFFD5DBE4),
                    fontFamily: 'monospace',
                    fontSize: 9,
                    letterSpacing: .5,
                  ),
                ),
              ),
              Switch(
                key: const ValueKey<String>('focus-preview-debug-toggle'),
                value: debugPoints,
                onChanged: onDebugPointsChanged,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
