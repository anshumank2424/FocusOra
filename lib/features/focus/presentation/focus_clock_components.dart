import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/focusora_colors.dart';

class CosmicFocusBackdrop extends StatelessWidget {
  const CosmicFocusBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(
      painter: _CosmicFocusPainter(),
      child: SizedBox.expand(),
    );
  }
}

class _CosmicFocusPainter extends CustomPainter {
  const _CosmicFocusPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bounds = Offset.zero & size;
    final w = size.width;
    final h = size.height;

    // Deep night sky with a purple horizon glow.
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF03040F),
            Color(0xFF080B22),
            Color(0xFF171039),
            Color(0xFF11102D),
            Color(0xFF09091B),
          ],
          stops: <double>[0, 0.24, 0.48, 0.70, 1],
        ).createShader(bounds),
    );

    // Nebula clouds: overlapping soft colour fields create depth without
    // external image assets, shaders, particle loops or runtime animation.
    _drawNebula(
      canvas,
      Rect.fromCenter(
        center: Offset(w * 0.18, h * 0.34),
        width: w * 0.78,
        height: h * 0.42,
      ),
      const <Color>[
        Color(0x3F7B35D8),
        Color(0x20614AB6),
        Colors.transparent,
      ],
    );
    _drawNebula(
      canvas,
      Rect.fromCenter(
        center: Offset(w * 0.77, h * 0.29),
        width: w * 0.74,
        height: h * 0.48,
      ),
      const <Color>[
        Color(0x347C45CF),
        Color(0x24455EAC),
        Colors.transparent,
      ],
    );
    _drawNebula(
      canvas,
      Rect.fromCenter(
        center: Offset(w * 0.52, h * 0.43),
        width: w * 0.82,
        height: h * 0.30,
      ),
      const <Color>[
        Color(0x3CB34CF2),
        Color(0x1F7449D6),
        Colors.transparent,
      ],
    );

    // Milky Way band, tilted diagonally across the upper sky.
    canvas.save();
    canvas.translate(w * 0.52, h * 0.31);
    canvas.rotate(-0.48);
    final milkyWayRect = Rect.fromCenter(
      center: Offset.zero,
      width: w * 1.42,
      height: h * 0.15,
    );
    canvas.drawOval(
      milkyWayRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            Colors.transparent,
            Color(0x167D72BC),
            Color(0x397D73B8),
            Color(0x52D7C2FF),
            Color(0x277C71B9),
            Colors.transparent,
          ],
          stops: <double>[0, 0.17, 0.36, 0.53, 0.76, 1],
        ).createShader(milkyWayRect)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
    );
    for (var band = 0; band < 7; band++) {
      final y = (band - 3) * h * 0.012;
      final bandRect = Rect.fromCenter(
        center: Offset(0, y),
        width: w * (1.05 - band * 0.025),
        height: h * 0.009,
      );
      canvas.drawOval(
        bandRect,
        Paint()
          ..color = const Color(0xFFE4D9FF).withAlpha(5 + band % 3 * 3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }
    canvas.restore();

    // Distant blue-violet aurora haze on both sides of the sky.
    _drawNebula(
      canvas,
      Rect.fromCircle(
        center: Offset(w * 0.04, h * 0.49),
        radius: w * 0.35,
      ),
      const <Color>[
        Color(0x2546B6C0),
        Color(0x247D52C8),
        Colors.transparent,
      ],
    );
    _drawNebula(
      canvas,
      Rect.fromCircle(
        center: Offset(w * 0.97, h * 0.46),
        radius: w * 0.34,
      ),
      const <Color>[
        Color(0x284C9CC7),
        Color(0x287D52C8),
        Colors.transparent,
      ],
    );

    // A restrained, deterministic star field. Bright stars receive a soft
    // halo and four-point glint; all positions are stable between frames.
    for (var index = 0; index < 82; index++) {
      final x = ((index * 37 + 19) % 103) / 102 * w;
      final y = 0.035 * h + ((index * 61 + 23) % 509) / 509 * h * 0.54;
      final radius = index % 19 == 0
          ? 1.65
          : index % 7 == 0
              ? 1.1
              : 0.52;
      final star = Offset(x, y);
      if (index % 19 == 0) {
        canvas.drawCircle(
          star,
          radius * 4.2,
          Paint()
            ..color = const Color(0xFFB99BFF).withAlpha(36)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      }
      canvas.drawCircle(
        star,
        radius,
        Paint()
          ..color = const Color(0xFFF3EDFF)
              .withAlpha(index % 4 == 0 ? 190 : 105),
      );
      if (index % 19 == 0) {
        final glint = Paint()
          ..color = const Color(0xFFE6D5FF).withAlpha(125)
          ..strokeWidth = 0.7;
        canvas.drawLine(
          star.translate(-4.5, 0),
          star.translate(4.5, 0),
          glint,
        );
        canvas.drawLine(
          star.translate(0, -4.5),
          star.translate(0, 4.5),
          glint,
        );
      }
    }

    const horizonYFactor = 0.555;
    final horizonY = h * horizonYFactor;

    // Lake base is laid down before the mountains so the silhouettes sit
    // naturally in front of the water instead of being painted over by it.
    final waterRect = Rect.fromLTWH(0, horizonY, w, h - horizonY);
    canvas.drawRect(
      waterRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF1A173B),
            Color(0xFF10142F),
            Color(0xFF0A0E24),
            Color(0xFF080A1B),
          ],
          stops: <double>[0, 0.23, 0.65, 1],
        ).createShader(waterRect),
    );

    // Soft light trail on the water, narrowing toward the horizon.
    final reflectionRect = Rect.fromCenter(
      center: Offset(w * 0.5, horizonY + h * 0.18),
      width: w * 0.54,
      height: h * 0.31,
    );
    canvas.drawOval(
      reflectionRect,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[
            Color(0x43D8A7FF),
            Color(0x229A64E9),
            Colors.transparent,
          ],
          stops: <double>[0, 0.44, 1],
        ).createShader(reflectionRect)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 19),
    );
    for (var index = 0; index < 27; index++) {
      final depth = index / 26;
      final y = horizonY + h * (0.025 + depth * 0.36);
      final halfWidth = w * (0.025 + depth * 0.245);
      final centerShift = math.sin(index * 0.73) * w * (0.004 + depth * 0.012);
      final shimmer = index % 4 == 0 ? 42 : 23;
      final ripple = Path()
        ..moveTo(w * 0.5 - halfWidth + centerShift, y)
        ..quadraticBezierTo(
          w * 0.5 + centerShift,
          y + math.sin(index * 0.9) * 1.7,
          w * 0.5 + halfWidth + centerShift,
          y,
        );
      canvas.drawPath(
        ripple,
        Paint()
          ..color = const Color(0xFFDCCBFF).withAlpha(shimmer)
          ..style = PaintingStyle.stroke
          ..strokeWidth = index % 5 == 0 ? 1.35 : 0.75
          ..strokeCap = StrokeCap.round,
      );
    }

    // Sunrise and its diffuse violet halo.
    final sunCenter = Offset(w * 0.5, horizonY + 1);
    final sunGlowRect = Rect.fromCircle(
      center: sunCenter,
      radius: w * 0.31,
    );
    canvas.drawCircle(
      sunCenter,
      w * 0.31,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[
            Color(0x55F0BDFF),
            Color(0x289B5BEF),
            Colors.transparent,
          ],
          stops: <double>[0, 0.42, 1],
        ).createShader(sunGlowRect)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
    );
    final sunRadius = w * 0.087;
    final sunRect = Rect.fromCircle(center: sunCenter, radius: sunRadius);
    canvas.drawCircle(
      sunCenter,
      sunRadius,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFFFFE8FF),
            Color(0xFFF0BFFF),
            Color(0xFFC779FF),
          ],
        ).createShader(sunRect),
    );

    // Large luminous orbital arch, plus a tilted orbit line and a small
    // travelling highlight fixed on the arc (no animated particle system).
    final orbitalArch = Path()
      ..moveTo(w * 0.16, h * 0.675)
      ..cubicTo(
        w * 0.22,
        h * 0.32,
        w * 0.34,
        h * 0.205,
        w * 0.5,
        h * 0.205,
      )
      ..cubicTo(
        w * 0.66,
        h * 0.205,
        w * 0.78,
        h * 0.32,
        w * 0.84,
        h * 0.675,
      );
    canvas.drawPath(
      orbitalArch,
      Paint()
        ..color = const Color(0xFFB76DFF).withAlpha(112)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 15
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13),
    );
    canvas.drawPath(
      orbitalArch,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            Color(0xFF8D70E8),
            Color(0xFFE9C7FF),
            Color(0xFFFFD8FF),
            Color(0xFF9C66E8),
          ],
        ).createShader(bounds)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.7
        ..strokeCap = StrokeCap.round,
    );

    final orbitalMetrics = orbitalArch.computeMetrics().toList(growable: false);
    if (orbitalMetrics.isNotEmpty) {
      final tangent = orbitalMetrics.first.getTangentForOffset(
        orbitalMetrics.first.length * 0.79,
      );
      if (tangent != null) {
        final bead = tangent.position;
        canvas.drawCircle(
          bead,
          11,
          Paint()
            ..color = const Color(0xFFE8B9FF).withAlpha(130)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
        );
        canvas.drawCircle(
          bead,
          4.8,
          Paint()
            ..shader = const RadialGradient(
              colors: <Color>[
                Color(0xFFFFFFFF),
                Color(0xFFECCAFF),
                Color(0xFFB66CFF),
              ],
            ).createShader(Rect.fromCircle(center: bead, radius: 5)),
        );
      }
    }

    // A second, faint orbital ring adds the layered celestial composition.
    canvas.save();
    canvas.translate(w * 0.5, h * 0.47);
    canvas.rotate(-0.19);
    final ellipse = Rect.fromCenter(
      center: Offset.zero,
      width: w * 0.96,
      height: h * 0.205,
    );
    canvas.drawOval(
      ellipse,
      Paint()
        ..color = const Color(0xFFCC9AFF).withAlpha(76)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8),
    );
    canvas.restore();

    // Distant mountains are split left/right to leave a clear opening around
    // the sun and lake centre, matching the reference's valley composition.
    final farLeft = Path()
      ..moveTo(0, horizonY + h * 0.015)
      ..lineTo(w * 0.075, horizonY - h * 0.095)
      ..lineTo(w * 0.17, horizonY - h * 0.018)
      ..lineTo(w * 0.255, horizonY - h * 0.078)
      ..lineTo(w * 0.355, horizonY + h * 0.035)
      ..lineTo(w * 0.445, horizonY + h * 0.105)
      ..lineTo(w * 0.445, h)
      ..lineTo(0, h)
      ..close();
    final farRight = Path()
      ..moveTo(w, horizonY + h * 0.015)
      ..lineTo(w * 0.925, horizonY - h * 0.095)
      ..lineTo(w * 0.83, horizonY - h * 0.018)
      ..lineTo(w * 0.745, horizonY - h * 0.078)
      ..lineTo(w * 0.645, horizonY + h * 0.035)
      ..lineTo(w * 0.555, horizonY + h * 0.105)
      ..lineTo(w * 0.555, h)
      ..lineTo(w, h)
      ..close();
    final mountainPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0xFF30305B),
          Color(0xFF171A3A),
          Color(0xFF0D1129),
        ],
      ).createShader(bounds);
    canvas.drawPath(farLeft, mountainPaint);
    canvas.drawPath(farRight, mountainPaint);

    // Closer, darker slopes overlap the lake edges and create foreground depth.
    final nearLeft = Path()
      ..moveTo(0, horizonY + h * 0.17)
      ..lineTo(w * 0.075, horizonY + h * 0.105)
      ..lineTo(w * 0.16, horizonY + h * 0.165)
      ..lineTo(w * 0.245, horizonY + h * 0.125)
      ..lineTo(w * 0.335, horizonY + h * 0.225)
      ..lineTo(w * 0.39, horizonY + h * 0.25)
      ..lineTo(w * 0.39, h)
      ..lineTo(0, h)
      ..close();
    final nearRight = Path()
      ..moveTo(w, horizonY + h * 0.17)
      ..lineTo(w * 0.925, horizonY + h * 0.105)
      ..lineTo(w * 0.84, horizonY + h * 0.165)
      ..lineTo(w * 0.755, horizonY + h * 0.125)
      ..lineTo(w * 0.665, horizonY + h * 0.225)
      ..lineTo(w * 0.61, horizonY + h * 0.25)
      ..lineTo(w * 0.61, h)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      nearLeft,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF171936), Color(0xFF080B1C)],
        ).createShader(bounds),
    );
    canvas.drawPath(
      nearRight,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF171936), Color(0xFF080B1C)],
        ).createShader(bounds),
    );

    // A fine horizon highlight separates the still water from the valley.
    canvas.drawLine(
      Offset(0, horizonY),
      Offset(w, horizonY),
      Paint()
        ..color = const Color(0xFFC7A4FF).withAlpha(48)
        ..strokeWidth = 1,
    );
  }

  void _drawNebula(Canvas canvas, Rect rect, List<Color> colors) {
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: colors,
          stops: const <double>[0, 0.58, 1],
        ).createShader(rect)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 25),
    );
  }

  @override
  bool shouldRepaint(covariant _CosmicFocusPainter oldDelegate) => false;
}

class FlipClock extends StatelessWidget {
  const FlipClock({
    super.key,
    required this.seconds,
  });

  final int seconds;

  @override
  Widget build(BuildContext context) {
    final safeSeconds = math.max(0, seconds);
    final minutes = (safeSeconds ~/ 60).toString().padLeft(2, '0');
    final remainder = (safeSeconds % 60).toString().padLeft(2, '0');

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 355;
        final digitHeight = isCompact ? 94.0 : 112.0;
        final digitFont = isCompact ? 57.0 : 70.0;

        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              _FlipClockGroup(
                digits: minutes,
                label: 'MIN',
                height: digitHeight,
                fontSize: digitFont,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  ':',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: FocusOraColors.textPrimary,
                    fontSize: isCompact ? 54 : 66,
                    height: 1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _FlipClockGroup(
                digits: remainder,
                label: 'SEC',
                height: digitHeight,
                fontSize: digitFont,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FlipClockGroup extends StatelessWidget {
  const _FlipClockGroup({
    required this.digits,
    required this.label,
    required this.height,
    required this.fontSize,
  });

  final String digits;
  final String label;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: digits.length > 2 ? 188 : 140,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xD02C2850),
            Color(0xD0191734),
            Color(0xE10D0C20),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFD2A8FF).withAlpha(126),
          width: 1.15,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: FocusOraColors.primary.withAlpha(52),
            blurRadius: 19,
            offset: const Offset(0, 6),
          ),
          const BoxShadow(
            color: Color(0x441B1740),
            blurRadius: 1,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: digits.split('').map((digit) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: _FlipClockDigit(
                      value: digit,
                      fontSize: fontSize,
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
          ),
          Container(
            height: 1.2,
            color: const Color(0xFF070715).withAlpha(235),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Icon(
                Icons.schedule_rounded,
                color: FocusOraColors.textSecondary,
                size: 12,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: FocusOraColors.textSecondary,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
        ],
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
      duration: const Duration(milliseconds: 560),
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

  Matrix4 _perspectiveRotation(double angle) {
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
                // The new value is already underneath both moving flaps.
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
                      transform: _perspectiveRotation(
                        -math.pi / 2 * topProgress,
                      ),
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
                      transform: _perspectiveRotation(
                        math.pi / 2 * bottomProgress,
                      ),
                      child: _FlipDigitHalfFace(
                        value: _previousValue,
                        fontSize: widget.fontSize,
                        upper: false,
                      ),
                    ),
                  ),
                // Fixed centre hinge line remains visible as the flaps turn.
                Align(
                  alignment: Alignment.center,
                  child: Container(
                    height: 1.15,
                    color: const Color(0xFF080713).withAlpha(230),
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
        final glyphHeight = halfHeight * 2;
        final textStyle = TextStyle(
          color: const Color(0xFFF9F5FF),
          fontSize: fontSize,
          height: 1,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.2,
          fontFeatures: const <FontFeature>[
            FontFeature.tabularFigures(),
          ],
          shadows: const <Shadow>[
            Shadow(
              color: Color(0x9CB67CFF),
              blurRadius: 13,
            ),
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
                            Color(0x7AFFFFFF),
                            Color(0x20FFFFFF),
                          ]
                        : const <Color>[
                            Color(0x18000000),
                            Color(0x39000000),
                          ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: upper ? 0 : -halfHeight,
                height: glyphHeight,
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
    this.padding = const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xB51C1A36),
      borderRadius: BorderRadius.circular(26),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(26),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white.withAlpha(39)),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x251D1644),
                blurRadius: 14,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: child,
        ),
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
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (primary) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                colors: <Color>[
                  Color(0xFFC796FF),
                  Color(0xFF8B43EF),
                  Color(0xFF5420B8),
                ],
              ),
              border: Border.all(
                color: const Color(0xFFE2C3FF).withAlpha(170),
                width: 1.5,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: FocusOraColors.primary.withAlpha(110),
                  blurRadius: 26,
                  spreadRadius: 2,
                ),
                const BoxShadow(
                  color: Color(0x44110B2C),
                  blurRadius: 9,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: IconButton(
              onPressed: enabled ? onPressed : null,
              icon: Icon(icon, color: Colors.white, size: 43),
              splashRadius: 48,
              tooltip: label,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(
              color: FocusOraColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 66,
          height: 66,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x8E292747),
            border: Border.all(color: Colors.white.withAlpha(66)),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x30110B2C),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: IconButton(
            onPressed: enabled ? onPressed : null,
            icon: Icon(
              icon,
              color: enabled ? FocusOraColors.textPrimary : Colors.white38,
              size: 29,
            ),
            splashRadius: 31,
            tooltip: label,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            color: enabled
                ? FocusOraColors.textSecondary
                : FocusOraColors.textSecondary.withAlpha(95),
            fontSize: 11,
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
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                color: enabled
                    ? FocusOraColors.secondary
                    : FocusOraColors.secondary.withAlpha(80),
                size: 25,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: enabled
                      ? FocusOraColors.textSecondary
                      : FocusOraColors.textSecondary.withAlpha(85),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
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
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 49,
      height: 49,
      decoration: BoxDecoration(
        color: const Color(0x9E302D52),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withAlpha(55)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x29100B2A),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: FocusOraColors.textPrimary, size: 25),
        splashRadius: 23,
      ),
    );
  }
}
