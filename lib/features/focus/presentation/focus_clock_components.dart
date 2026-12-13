import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/focusora_colors.dart';

/// The image itself is supplied by FocusSessionPage. This painter is limited
/// to the timer arc, its progress head, two orbit rings and a few sparkles.
class CosmicFocusBackdrop extends StatelessWidget {
  const CosmicFocusBackdrop({
    super.key,
    this.progress = 0,
    this.horizonFactor = 0.40,
  });

  final double progress;
  final double horizonFactor;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _CosmicFocusPainter(
          progress: progress.clamp(0.0, 1.0).toDouble(),
          horizonFactor: horizonFactor,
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
  });

  final double progress;
  final double horizonFactor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final width = size.width;
    final horizonY = size.height * horizonFactor;
    final radius = math.min(width * 0.33, horizonY - 12)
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

    // A faint outer ring surrounds the arc.
    canvas.drawCircle(
      center,
      radius * 1.21,
      Paint()
        ..color = Colors.white.withAlpha(46)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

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
          ..color = const Color(0xFFB98AFF).withAlpha(145)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.drawPath(
        progressPath,
        Paint()
          ..shader = const SweepGradient(
            startAngle: math.pi,
            endAngle: math.pi * 2,
            colors: <Color>[
              Color(0xFF7C3AED),
              Color(0xFFE9D5FF),
            ],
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
          ..color = const Color(0xFFE9D5FF).withAlpha(135)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      canvas.drawCircle(
        head,
        4,
        Paint()
          ..shader = const RadialGradient(
            colors: <Color>[
              Colors.white,
              Color(0xFFE9D5FF),
              Color(0xFFA78BFA),
            ],
          ).createShader(Rect.fromCircle(center: head, radius: 4)),
      );
    }

    // A small, deterministic set of sparkle points; no particle animation.
    final sparkles = <Offset>[
      Offset(width * 0.13, size.height * 0.16),
      Offset(width * 0.82, size.height * 0.19),
      Offset(width * 0.25, horizonY - radius * 0.28),
      Offset(width * 0.75, horizonY - radius * 0.34),
      Offset(width * 0.51, horizonY - radius * 0.56),
    ];
    for (var index = 0; index < sparkles.length; index++) {
      final point = sparkles[index];
      canvas.drawCircle(
        point,
        index == 2 ? 1.5 : 1.0,
        Paint()..color = Colors.white.withAlpha(index == 2 ? 130 : 90),
      );
      if (index == 2 || index == 4) {
        final glintPaint = Paint()
          ..color = const Color(0xFFE9D5FF).withAlpha(115)
          ..strokeWidth = 0.7
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          point.translate(-4, 0),
          point.translate(4, 0),
          glintPaint,
        );
        canvas.drawLine(
          point.translate(0, -4),
          point.translate(0, 4),
          glintPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CosmicFocusPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.horizonFactor != horizonFactor;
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

class FlipClock extends StatelessWidget {
  const FlipClock({
    super.key,
    required this.seconds,
    this.scale = 1,
  });

  final int seconds;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final safeSeconds = math.max(0, seconds);
    final minutes = (safeSeconds ~/ 60).toString().padLeft(2, '0');
    final remainder = (safeSeconds % 60).toString().padLeft(2, '0');

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          _FlipClockGroup(
            digits: minutes,
            label: 'MIN',
            width: 120 * scale,
            height: 100 * scale,
            fontSize: 64 * scale,
            scale: scale,
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 10 * scale),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _ClockColonDot(scale: scale),
                SizedBox(height: 8 * scale),
                _ClockColonDot(scale: scale),
              ],
            ),
          ),
          _FlipClockGroup(
            digits: remainder,
            label: 'SEC',
            width: 120 * scale,
            height: 100 * scale,
            fontSize: 64 * scale,
            scale: scale,
          ),
        ],
      ),
    );
  }
}

class _ClockColonDot extends StatelessWidget {
  const _ClockColonDot({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7 * scale,
      height: 7 * scale,
      decoration: BoxDecoration(
        color: const Color(0xFFE9D5FF),
        shape: BoxShape.circle,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFFB88BFF).withAlpha(150),
            blurRadius: 8 * scale,
          ),
        ],
      ),
    );
  }
}

class _FlipClockGroup extends StatelessWidget {
  const _FlipClockGroup({
    required this.digits,
    required this.label,
    required this.width,
    required this.height,
    required this.fontSize,
    required this.scale,
  });

  final String digits;
  final String label;
  final double width;
  final double height;
  final double fontSize;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: FocusGlass(
        radius: 20 * scale,
        padding: EdgeInsets.zero,
        child: Column(
          children: <Widget>[
            Expanded(
              child: Row(
                children: digits.split('').map((digit) {
                  return Expanded(
                    child: _FlipClockDigit(
                      value: digit,
                      fontSize: fontSize,
                    ),
                  );
                }).toList(growable: false),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(bottom: 5 * scale),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    Icons.schedule_rounded,
                    color: Colors.white.withAlpha(155),
                    size: 11 * scale,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: Colors.white.withAlpha(180),
                      fontFamily: 'Inter',
                      fontSize: 9 * scale,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FlipClockDigit extends StatefulWidget {
  const _FlipClockDigit({
    required this.value,
    required this.fontSize,
  });

  final String value;
  final double fontSize;

  @override
  State<_FlipClockDigit> createState() => _FlipClockDigitState();
}

class _FlipClockDigitState extends State<_FlipClockDigit>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late String _currentValue;
  late String _previousValue;

  @override
  void initState() {
    super.initState();
    _currentValue = widget.value;
    _previousValue = widget.value;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void didUpdateWidget(covariant _FlipClockDigit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _previousValue = _currentValue;
      _currentValue = widget.value;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Matrix4 _rotation(double angle) {
    return Matrix4.identity()
      ..setEntry(3, 2, 0.0018)
      ..rotateX(angle);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final halfHeight = constraints.maxHeight / 2;
        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final progress = _controller.value;
            final topProgress = Curves.easeInCubic.transform(
              (progress / 0.5).clamp(0.0, 1.0).toDouble(),
            );
            final bottomProgress = Curves.easeOutCubic.transform(
              ((progress - 0.5) / 0.5).clamp(0.0, 1.0).toDouble(),
            );

            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Column(
                  children: <Widget>[
                    Expanded(
                      child: _FlipDigitHalfFace(
                        value: _currentValue,
                        fontSize: widget.fontSize,
                        upper: true,
                      ),
                    ),
                    Expanded(
                      child: _FlipDigitHalfFace(
                        value: _currentValue,
                        fontSize: widget.fontSize,
                        upper: false,
                      ),
                    ),
                  ],
                ),
                if (progress < 1)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: halfHeight,
                    child: Transform(
                      alignment: Alignment.bottomCenter,
                      transform: _rotation(-math.pi / 2 * topProgress),
                      child: _FlipDigitHalfFace(
                        value: _previousValue,
                        fontSize: widget.fontSize,
                        upper: true,
                      ),
                    ),
                  ),
                if (progress < 1)
                  Positioned(
                    top: halfHeight,
                    left: 0,
                    right: 0,
                    height: halfHeight,
                    child: Transform(
                      alignment: Alignment.topCenter,
                      transform: _rotation(math.pi / 2 * bottomProgress),
                      child: _FlipDigitHalfFace(
                        value: _previousValue,
                        fontSize: widget.fontSize,
                        upper: false,
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.center,
                  child: Container(
                    height: 1,
                    color: Colors.white.withAlpha(80),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _FlipDigitHalfFace extends StatelessWidget {
  const _FlipDigitHalfFace({
    required this.value,
    required this.fontSize,
    required this.upper,
  });

  final String value;
  final double fontSize;
  final bool upper;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final halfHeight = constraints.maxHeight;
        final textStyle = TextStyle(
          color: const Color(0xFFE9D5FF),
          fontFamily: 'Inter',
          fontSize: fontSize,
          height: 1,
          fontWeight: FontWeight.w600,
          letterSpacing: -1.2,
          fontFeatures: const <ui.FontFeature>[
            ui.FontFeature.tabularFigures(),
          ],
          shadows: const <Shadow>[
            Shadow(color: Color(0xB8794BFF), blurRadius: 13),
            Shadow(color: Color(0x557C3AED), blurRadius: 5),
          ],
        );
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: upper
                        ? const <Color>[
                            Color(0x24FFFFFF),
                            Color(0x08FFFFFF),
                          ]
                        : const <Color>[
                            Color(0x08000000),
                            Color(0x28000000),
                          ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: upper ? 0 : -halfHeight,
                height: halfHeight * 2,
                child: Center(
                  child: Text(
                    value,
                    textScaler: TextScaler.noScaling,
                    style: textStyle,
                  ),
                ),
              ),
            ],
          ),
        );
      },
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
