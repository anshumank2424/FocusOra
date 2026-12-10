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
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF050615),
            Color(0xFF0D1030),
            Color(0xFF17113D),
            Color(0xFF08091D),
            Color(0xFF080711),
          ],
          stops: <double>[0, 0.25, 0.48, 0.72, 1],
        ).createShader(bounds),
    );

    final galaxyCenter = Offset(size.width * 0.53, size.height * 0.30);
    final galaxyRect = Rect.fromCenter(
      center: galaxyCenter,
      width: size.width * 1.05,
      height: size.height * 0.48,
    );
    canvas.drawOval(
      galaxyRect,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFFB24BFF).withAlpha(55),
            const Color(0xFF6244B8).withAlpha(34),
            const Color(0xFF17204D).withAlpha(12),
            Colors.transparent,
          ],
          stops: const <double>[0, 0.38, 0.72, 1],
        ).createShader(galaxyRect)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
    );

    canvas.save();
    canvas.translate(galaxyCenter.dx, galaxyCenter.dy);
    canvas.rotate(-0.43);
    canvas.translate(-galaxyCenter.dx, -galaxyCenter.dy);
    final milkyWay = Rect.fromCenter(
      center: galaxyCenter,
      width: size.width * 1.25,
      height: size.height * 0.12,
    );
    canvas.drawOval(
      milkyWay,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            Colors.transparent,
            const Color(0xFF8F85D9).withAlpha(13),
            const Color(0xFFB9A5FF).withAlpha(38),
            const Color(0xFF8F70D5).withAlpha(20),
            Colors.transparent,
          ],
          stops: const <double>[0, 0.2, 0.52, 0.78, 1],
        ).createShader(milkyWay)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    for (var band = 0; band < 4; band++) {
      final bandRect = Rect.fromCenter(
        center: Offset(
          galaxyCenter.dx,
          galaxyCenter.dy + band * size.height * 0.017,
        ),
        width: size.width * 0.82,
        height: size.height * 0.008,
      );
      canvas.drawOval(
        bandRect,
        Paint()
          ..color = const Color(0xFFC7BCFF).withAlpha(8 + band * 3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    canvas.restore();

    final auroraLeft = Rect.fromCircle(
      center: Offset(size.width * 0.10, size.height * 0.43),
      radius: size.width * 0.38,
    );
    final auroraRight = Rect.fromCircle(
      center: Offset(size.width * 0.92, size.height * 0.40),
      radius: size.width * 0.34,
    );
    canvas.drawOval(
      auroraLeft,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFF49B8AE).withAlpha(31),
            const Color(0xFF7357D9).withAlpha(21),
            Colors.transparent,
          ],
        ).createShader(auroraLeft)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );
    canvas.drawOval(
      auroraRight,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFF4B9CC7).withAlpha(23),
            const Color(0xFF8855C9).withAlpha(25),
            Colors.transparent,
          ],
        ).createShader(auroraRight)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
    );

    // Deterministic static star field. No timers, particles or image assets.
    for (var index = 0; index < 94; index++) {
      final x = ((index * 37) % 101) / 100 * size.width;
      final y = ((index * 61 + 11) % 433) / 1000 * size.height;
      final radius = index % 17 == 0 ? 1.65 : index % 5 == 0 ? 1.05 : 0.58;
      final alpha = index % 3 == 0 ? 165 : 100;
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = const Color(0xFFE9E2FF).withAlpha(alpha),
      );
      if (index % 17 == 0) {
        final star = Offset(x, y);
        final flare = Paint()
          ..color = const Color(0xFFDCCBFF).withAlpha(85)
          ..strokeWidth = 0.7;
        canvas.drawLine(
          star.translate(-4, 0),
          star.translate(4, 0),
          flare,
        );
        canvas.drawLine(
          star.translate(0, -4),
          star.translate(0, 4),
          flare,
        );
      }
    }

    final horizonY = size.height * 0.525;
    final sunCenter = Offset(size.width * 0.5, horizonY);
    final sunBounds = Rect.fromCircle(
      center: sunCenter,
      radius: size.width * 0.10,
    );
    canvas.drawCircle(
      sunCenter,
      size.width * 0.32,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFFDCA4FF).withAlpha(35),
            const Color(0xFF9D4BFF).withAlpha(28),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: sunCenter, radius: size.width * 0.32),
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawCircle(
      sunCenter,
      size.width * 0.095,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFFFFE4FF),
            Color(0xFFE6B8FF),
            Color(0xFF9C52EE),
          ],
        ).createShader(sunBounds),
    );

    final orbitRect = Rect.fromCenter(
      center: Offset(size.width * 0.5, size.height * 0.455),
      width: size.width * 0.78,
      height: size.height * 0.47,
    );
    final orbitPath = Path()..addArc(orbitRect, math.pi, math.pi);
    canvas.drawPath(
      orbitPath,
      Paint()
        ..color = const Color(0xFFAA63FF).withAlpha(90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
    );
    canvas.drawPath(
      orbitPath,
      Paint()
        ..shader = const LinearGradient(
          colors: <Color>[
            Color(0xFF7D54C9),
            Color(0xFFE6BEFF),
            Color(0xFF8F50DD),
          ],
        ).createShader(orbitRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    canvas.save();
    canvas.translate(size.width * 0.5, size.height * 0.46);
    canvas.rotate(-0.18);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 0.96,
        height: size.height * 0.20,
      ),
      Paint()
        ..color = const Color(0xFFBD82FF).withAlpha(74)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.restore();

    final farMountains = Path()
      ..moveTo(0, horizonY + size.height * 0.05)
      ..lineTo(size.width * 0.10, horizonY - size.height * 0.025)
      ..lineTo(size.width * 0.20, horizonY + size.height * 0.035)
      ..lineTo(size.width * 0.29, horizonY - size.height * 0.005)
      ..lineTo(size.width * 0.40, horizonY + size.height * 0.04)
      ..lineTo(size.width * 0.52, horizonY + size.height * 0.015)
      ..lineTo(size.width * 0.66, horizonY + size.height * 0.055)
      ..lineTo(size.width * 0.79, horizonY - size.height * 0.035)
      ..lineTo(size.width * 0.89, horizonY + size.height * 0.025)
      ..lineTo(size.width, horizonY - size.height * 0.005)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      farMountains,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF25254B), Color(0xFF101329)],
        ).createShader(bounds),
    );

    final nearMountains = Path()
      ..moveTo(0, horizonY + size.height * 0.14)
      ..lineTo(size.width * 0.08, horizonY + size.height * 0.075)
      ..lineTo(size.width * 0.18, horizonY + size.height * 0.14)
      ..lineTo(size.width * 0.30, horizonY + size.height * 0.105)
      ..lineTo(size.width * 0.41, horizonY + size.height * 0.16)
      ..lineTo(size.width * 0.55, horizonY + size.height * 0.12)
      ..lineTo(size.width * 0.68, horizonY + size.height * 0.17)
      ..lineTo(size.width * 0.83, horizonY + size.height * 0.10)
      ..lineTo(size.width, horizonY + size.height * 0.13)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      nearMountains,
      Paint()..color = const Color(0xFF0B0D22).withAlpha(250),
    );

    final waterRect = Rect.fromLTWH(
      0,
      horizonY + size.height * 0.13,
      size.width,
      size.height - horizonY - size.height * 0.13,
    );
    canvas.drawRect(
      waterRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF161638),
            Color(0xFF0C102B),
            Color(0xFF08091C),
          ],
        ).createShader(waterRect),
    );

    final reflectionGlow = Rect.fromCenter(
      center: Offset(size.width * 0.5, horizonY + size.height * 0.20),
      width: size.width * 0.44,
      height: size.height * 0.22,
    );
    canvas.drawOval(
      reflectionGlow,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFFD59CFF).withAlpha(49),
            const Color(0xFF9E60FF).withAlpha(23),
            Colors.transparent,
          ],
        ).createShader(reflectionGlow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );

    final reflection = Paint()
      ..color = const Color(0xFFD8C1FF).withAlpha(28)
      ..strokeWidth = 1.1;
    for (var index = 0; index < 16; index++) {
      final y = horizonY + size.height * (0.15 + index * 0.023);
      final halfWidth = size.width * (0.06 + index * 0.022);
      final centerShift = math.sin(index * 0.7) * size.width * 0.012;
      canvas.drawLine(
        Offset(size.width * 0.5 - halfWidth + centerShift, y),
        Offset(size.width * 0.5 + halfWidth + centerShift, y),
        reflection,
      );
    }

    final foreground = Path()
      ..moveTo(0, size.height * 0.90)
      ..lineTo(size.width * 0.07, size.height * 0.85)
      ..lineTo(size.width * 0.11, size.height * 0.90)
      ..lineTo(size.width * 0.17, size.height * 0.86)
      ..lineTo(size.width * 0.24, size.height * 0.93)
      ..lineTo(size.width * 0.34, size.height * 0.90)
      ..lineTo(size.width * 0.48, size.height * 0.95)
      ..lineTo(size.width * 0.61, size.height * 0.91)
      ..lineTo(size.width * 0.74, size.height * 0.95)
      ..lineTo(size.width * 0.88, size.height * 0.88)
      ..lineTo(size.width, size.height * 0.91)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      foreground,
      Paint()..color = const Color(0xFF080817),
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
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 4),
      decoration: BoxDecoration(
        color: const Color(0xB51B1935),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFB98DFF).withAlpha(112)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: FocusOraColors.primary.withAlpha(38),
            blurRadius: 17,
            offset: const Offset(0, 5),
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
            height: 1,
            color: const Color(0xFF050511).withAlpha(180),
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

class _FlipClockDigit extends StatelessWidget {
  const _FlipClockDigit({
    required this.value,
    required this.fontSize,
  });

  final String value;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 440),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, child) {
            final angle = (1 - animation.value) * math.pi / 2;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0015)
                ..rotateX(angle),
              child: child,
            );
          },
        );
      },
      child: _FlipDigitFace(
        key: ValueKey<String>(value),
        value: value,
        fontSize: fontSize,
      ),
    );
  }
}

class _FlipDigitFace extends StatelessWidget {
  const _FlipDigitFace({
    super.key,
    required this.value,
    required this.fontSize,
  });

  final String value;
  final double fontSize;

  Widget _half(BuildContext context, {required bool upper}) {
    final style = TextStyle(
      color: const Color(0xFFF8F4FF),
      fontSize: fontSize,
      height: 1,
      fontWeight: FontWeight.w800,
      letterSpacing: -1.2,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      shadows: <Shadow>[
        Shadow(
          color: const Color(0xFFB67CFF).withAlpha(125),
          blurRadius: 13,
        ),
      ],
    );
    final textHeight = fontSize * 1.15;

    return Expanded(
      child: ClipRect(
        child: ColoredBox(
          color: upper
              ? const Color(0x1FFFFFFF)
              : const Color(0x14000000),
          child: OverflowBox(
            minHeight: textHeight,
            maxHeight: textHeight,
            alignment: upper
                ? Alignment.bottomCenter
                : Alignment.topCenter,
            child: SizedBox(
              height: textHeight,
              child: Center(child: Text(value, style: style)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Column(
            children: <Widget>[
              _half(context, upper: true),
              _half(context, upper: false),
            ],
          ),
          Align(
            alignment: Alignment.center,
            child: Container(
              height: 1,
              color: const Color(0xFF090817).withAlpha(220),
            ),
          ),
        ],
      ),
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
              key: key,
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
            key: key,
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
        key: key,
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
