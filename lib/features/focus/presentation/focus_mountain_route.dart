import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

const Size focusMountainImageSize = Size(1678, 933);
const Offset focusMountainSummitImagePoint = Offset(.813, .140);

/// Normalized source-image anchors traced from the approved route reference.
const List<Offset> focusMountainImagePoints = <Offset>[
  Offset(.2236, .5006),
  Offset(.2450, .5309),
  Offset(.2528, .5636),
  Offset(.2418, .5928),
  Offset(.2204, .6243),
  Offset(.1964, .6534),
  Offset(.1704, .6838),
  Offset(.1458, .7141),
  Offset(.1276, .7468),
  Offset(.1367, .7841),
  Offset(.1516, .8215),
  Offset(.1834, .8530),
  Offset(.2249, .8786),
  Offset(.2703, .9032),
  Offset(.3131, .9195),
  Offset(.3521, .9102),
  Offset(.3962, .8833),
  Offset(.4390, .8436),
  Offset(.4773, .7993),
  Offset(.5156, .7480),
  Offset(.5474, .6989),
  Offset(.5798, .6336),
  Offset(.6142, .5753),
  Offset(.6505, .5216),
  Offset(.6907, .4656),
  Offset(.7589, .3886),
  Offset(.7926, .2812),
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

class FocusMountainRoute {
  static const int valleyPointIndex = 0;
  static const int whisperingRidgePointIndex = 22;
  static const int upperRidgePointIndex = 25;
  static const int summitPointIndex = 27;

  static List<double> roundCheckpointProgresses(int rounds) {
    if (rounds < 1 || rounds > 4) {
      throw ArgumentError.value(rounds, 'rounds', 'Must be between 1 and 4.');
    }
    if (rounds == 1) return const <double>[.25, .5, .75];
    return List<double>.generate(
      rounds - 1,
      (index) => (index + 1) / rounds,
      growable: false,
    );
  }

  static List<double> checkpointProgresses(
    int rounds,
    FocusMountainRouteGeometry geometry,
  ) {
    final values = <double>[
      ...roundCheckpointProgresses(rounds),
      geometry.progressAtWaypoint(whisperingRidgePointIndex),
      geometry.progressAtWaypoint(upperRidgePointIndex),
    ]..sort();
    final distinct = <double>[];
    for (final value in values) {
      if (distinct.isEmpty || (value - distinct.last).abs() > .018) {
        distinct.add(value);
      }
    }
    return List<double>.unmodifiable(distinct);
  }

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
    required this.debugPoints,
  });

  final FocusMountainRouteGeometry geometry;
  final double progress;
  final List<double> checkpoints;
  final double? pulseCheckpoint;
  final double pulseValue;
  final bool debugPoints;

  @override
  void paint(Canvas canvas, Size size) {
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
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..color = const Color(0x8CDAE0E8),
    );

    if (travelledDistance > 0) {
      final travelled = metric.extractPath(0, travelledDistance);
      canvas
        ..drawPath(
          travelled,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xB7E7C582)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        )
        ..drawPath(
          travelled,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.7
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xFFF2D69B),
        );
    }

    for (var index = 0; index < checkpoints.length; index++) {
      final position = geometry.pointAtProgress(checkpoints[index]);
      _drawCheckpoint(canvas, position, _checkpointState(index));
    }

    if (pulseCheckpoint != null && pulseValue < 1) {
      final point = geometry.pointAtProgress(pulseCheckpoint!);
      canvas.drawCircle(
        point,
        7.0 + pulseValue * 12,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = Color.lerp(
            const Color(0xFFFFE9B7),
            const Color(0x00FFE9B7),
            pulseValue,
          )!,
      );
    }

    final movingPoint = geometry.pointAtProgress(progress);
    canvas
      ..drawCircle(
        movingPoint,
        10,
        Paint()
          ..color = const Color(0xCCF2C879)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      )
      ..drawCircle(
        movingPoint,
        5.4,
        Paint()..color = const Color(0xFFFFE8B9),
      )
      ..drawCircle(
        movingPoint,
        5.4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = const Color(0xFFFFF9EA),
      );

    if (debugPoints) {
      for (var index = 0; index < geometry.points.length; index++) {
        final point = geometry.points[index];
        canvas.drawCircle(
          point,
          3,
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
  }

  _MountainCheckpointState _checkpointState(int index) {
    final checkpoint = checkpoints[index];
    if ((progress - checkpoint).abs() <= .012) {
      return _MountainCheckpointState.current;
    }
    if (progress > checkpoint) return _MountainCheckpointState.completed;
    final firstUpcoming = checkpoints.indexWhere(
      (value) => value > progress + .012,
    );
    return index == firstUpcoming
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
        canvas
          ..drawCircle(
            center,
            5.6,
            Paint()
              ..color = const Color(0x99E7C783)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
          )
          ..drawCircle(center, 3.4, Paint()..color = const Color(0xFFF6DBA0));
        break;
      case _MountainCheckpointState.current:
        canvas
          ..drawCircle(
            center,
            7.2,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = const Color(0xFFE9CB8E),
          )
          ..drawCircle(center, 3.1, Paint()..color = const Color(0xFFFFE9B6));
        break;
      case _MountainCheckpointState.upcoming:
        canvas
          ..drawCircle(
            center,
            4.8,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..color = const Color(0x998D9BAB),
          )
          ..drawCircle(center, 1.7, Paint()..color = const Color(0x887F8EA0));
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
                  for (var count = 1; count <= 4; count++)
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
                  'SHOW 28 POINTS',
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
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
