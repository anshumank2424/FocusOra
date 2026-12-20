import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/focusora_colors.dart';

/// The image itself is supplied by FocusSessionPage. This painter is limited
/// to the timer progress arc and two restrained orbit rings.
class CosmicFocusBackdrop extends StatelessWidget {
  const CosmicFocusBackdrop({
    super.key,
    this.progress = 0,
    this.horizonFactor = 0.40,
    this.progressColors = const <Color>[
      Color(0xFF7C3AED),
      Color(0xFFE9D5FF),
    ],
  });

  final double progress;
  final double horizonFactor;
  final List<Color> progressColors;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _CosmicFocusPainter(
          progress: progress.clamp(0.0, 1.0).toDouble(),
          horizonFactor: horizonFactor,
          progressColors: progressColors,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _CosmicFocusPainter extends CustomPainter {
  const _CosmicFocusPainter({
    required this.progress,
    required this.horizonFactor,
    required this.progressColors,
  });

  final double progress;
  final double horizonFactor;
  final List<Color> progressColors;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final width = size.width;
    final horizonY = size.height * horizonFactor;
    final radius = math.min(width * 0.46, horizonY - 12)
        .clamp(24.0, width)
        .toDouble();
    final center = Offset(width / 2, horizonY);
    final arcBounds = Rect.fromCircle(center: center, radius: radius);
    final arc = Path()..addArc(arcBounds, math.pi, math.pi);
    final metrics = arc.computeMetrics().toList(growable: false);
    if (metrics.isEmpty) return;

    // Two restrained elliptical orbits sit behind the primary arc.
    canvas.save();
    canvas.translate(width * 0.5, horizonY - radius * 0.22);
    canvas.rotate(-math.pi / 10);
    final orbitPaint = Paint()
      ..color = Colors.white.withAlpha(38)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: width * 0.88,
        height: radius * 0.70,
      ),
      orbitPaint,
    );
    canvas.rotate(math.pi / 5);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: width * 0.88,
        height: radius * 0.70,
      ),
      orbitPaint,
    );
    canvas.restore();

    // A few tiny, restrained sparkle points around the sky arc.
    final sparklePoints = <Offset>[
      Offset(width * 0.18, horizonY - radius * 0.78),
      Offset(width * 0.79, horizonY - radius * 0.70),
      Offset(width * 0.31, horizonY - radius * 0.28),
      Offset(width * 0.87, horizonY - radius * 0.38),
    ];
    for (var index = 0; index < sparklePoints.length; index++) {
      final point = sparklePoints[index];
      final dotRadius = index.isEven ? 1.6 : 1.1;
      canvas.drawCircle(
        point,
        dotRadius,
        Paint()..color = Colors.white.withAlpha(index.isEven ? 105 : 72),
      );
    }

    // Faint full track.
    canvas.drawPath(
      arc,
      Paint()
        ..color = Colors.white.withAlpha(51)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );

    // Progress segment: blurred glow first, then the crisp gradient stroke.
    final metric = metrics.first;
    final progressPath = metric.extractPath(
      0,
      metric.length * progress,
      startWithMoveTo: true,
    );
    if (progress > 0) {
      canvas.drawPath(
        progressPath,
        Paint()
          ..color = progressColors.last.withAlpha(145)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.drawPath(
        progressPath,
        Paint()
          ..shader = SweepGradient(
            startAngle: math.pi,
            endAngle: math.pi * 2,
            colors: progressColors,
          ).createShader(arcBounds)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      );
    }

    // A glowing head remains visible at the current progress position.
    final headTangent = metric.getTangentForOffset(
      metric.length * progress,
    );
    if (headTangent != null) {
      final head = headTangent.position;
      canvas.drawCircle(
        head,
        9,
        Paint()
          ..color = progressColors.last.withAlpha(135)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      canvas.drawCircle(
        head,
        4,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              Colors.white,
              progressColors.last,
              progressColors.first,
            ],
          ).createShader(Rect.fromCircle(center: head, radius: 4)),
      );
    }


  }

  @override
  bool shouldRepaint(covariant _CosmicFocusPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.horizonFactor != horizonFactor ||
        oldDelegate.progressColors != progressColors;
  }
}

/// Frosted glass used by the pills, quote, controls and bottom action bar.
class FocusGlass extends StatelessWidget {
  const FocusGlass({
    super.key,
    required this.child,
    this.radius = 24,
    this.padding = EdgeInsets.zero,
    this.fill = const Color(0x12FFFFFF),
    this.borderColor = const Color(0x1FFFFFFF),
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color fill;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: borderColor, width: 1),
          ),
          child: child,
        ),
      ),
    );
  }
}

class FocusGlassPill extends StatelessWidget {
  const FocusGlassPill({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
    this.radius = 24,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final glass = FocusGlass(
      radius: radius,
      padding: padding,
      child: child,
    );
    if (onTap == null) return glass;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: glass,
      ),
    );
  }
}

class FocusControlButton extends StatelessWidget {
  const FocusControlButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.enabled = true,
    this.scale = 1,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool enabled;
  final double scale;

  @override
  Widget build(BuildContext context) {
    if (primary) {
      final orbSize = 84 * scale;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: orbSize,
            height: orbSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                center: Alignment(-0.25, -0.32),
                radius: 0.95,
                colors: <Color>[
                  Color(0xFFB47CFF),
                  Color(0xFF853CF0),
                  Color(0xFF5B19C8),
                ],
                stops: <double>[0, 0.55, 1],
              ),
              border: Border.all(
                color: const Color(0xFFE9D5FF).withAlpha(190),
                width: 1.4 * scale,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: const Color(0xFF7C3AED).withAlpha(145),
                  blurRadius: 24 * scale,
                  spreadRadius: 2 * scale,
                ),
                BoxShadow(
                  color: Colors.white.withAlpha(30),
                  blurRadius: 7 * scale,
                  offset: Offset(0, 2 * scale),
                ),
              ],
            ),
            child: IconButton(
              onPressed: enabled ? onPressed : null,
              icon: Icon(icon, color: Colors.white, size: 34 * scale),
              splashRadius: 42 * scale,
              tooltip: label,
            ),
          ),
          SizedBox(height: 4 * scale),
          Text(
            label,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: Colors.white.withAlpha(220),
              fontFamily: 'Inter',
              fontSize: 10 * scale,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    }

    final sideSize = 54 * scale;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        FocusGlass(
          radius: sideSize / 2,
          padding: EdgeInsets.zero,
          child: SizedBox(
            width: sideSize,
            height: sideSize,
            child: IconButton(
              onPressed: enabled ? onPressed : null,
              icon: Icon(
                icon,
                color: enabled
                    ? Colors.white.withAlpha(220)
                    : Colors.white.withAlpha(80),
                size: 23 * scale,
              ),
              splashRadius: 28 * scale,
              tooltip: label,
            ),
          ),
        ),
        SizedBox(height: 4 * scale),
        Text(
          label,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: enabled
                ? Colors.white.withAlpha(190)
                : Colors.white.withAlpha(75),
            fontFamily: 'Inter',
            fontSize: 10 * scale,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class FocusBottomAction extends StatelessWidget {
  const FocusBottomAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.scale = 1,
    this.showChevron = false,
    this.bottomPadding = 8.5,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool enabled;
  final double scale;
  final bool showChevron;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16 * scale),
        child: Padding(
          padding: EdgeInsets.only(
            top: 8.5 * scale,
            bottom: bottomPadding * scale,
            left: 3 * scale,
            right: 3 * scale,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                color: enabled
                    ? const Color(0xFFE9D5FF)
                    : Colors.white.withAlpha(72),
                size: 21 * scale,
              ),
              SizedBox(height: 5 * scale),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        color: enabled
                            ? Colors.white.withAlpha(205)
                            : Colors.white.withAlpha(75),
                        fontFamily: 'Inter',
                        fontSize: 9.5 * scale,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (showChevron) ...<Widget>[
                    SizedBox(width: 2 * scale),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 13 * scale,
                      color: Colors.white.withAlpha(190),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FocusHeaderIconButton extends StatelessWidget {
  const FocusHeaderIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 48,
    this.radius = 16,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return FocusGlass(
      radius: radius,
      padding: EdgeInsets.zero,
      child: SizedBox(
        width: size,
        height: size,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon, color: FocusOraColors.textPrimary, size: 23),
          splashRadius: size / 2,
        ),
      ),
    );
  }
}
