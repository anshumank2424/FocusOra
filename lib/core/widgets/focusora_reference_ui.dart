import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/focusora_colors.dart';

class FocusOraReferenceBackdrop extends StatelessWidget {
  const FocusOraReferenceBackdrop({
    super.key,
    required this.asset,
    this.alignment = Alignment.topCenter,
    this.bottomShade = true,
  });

  final String asset;
  final Alignment alignment;
  final bool bottomShade;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Image.asset(
          asset,
          fit: BoxFit.cover,
          alignment: alignment,
          filterQuality: FilterQuality.high,
          gaplessPlayback: true,
        ),
        if (bottomShade)
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: <double>[0, .45, 1],
                colors: <Color>[
                  Color(0x12080518),
                  Color(0x38080518),
                  Color(0xF5080711),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class FocusOraReferencePanel extends StatelessWidget {
  const FocusOraReferencePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 18,
    this.fill = const Color(0xD9140D29),
    this.borderColor = const Color(0x28C5A2FF),
    this.blurSigma = 14,
    this.gradient,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color fill;
  final Color borderColor;
  final double blurSigma;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter.grouped(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: gradient == null ? fill : null,
            gradient: gradient,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: borderColor, width: 1),
          ),
          child: child,
        ),
      ),
    );
  }
}

class FocusOraReferenceButton extends StatelessWidget {
  const FocusOraReferenceButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.play_arrow_rounded,
    this.height = 48,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFF9D31F5),
              Color(0xFF6818DE),
              Color(0xFF4C10B8),
            ],
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x885E16D8),
              blurRadius: 20,
              offset: Offset(0, 7),
            ),
          ],
        ),
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            shadowColor: Colors.transparent,
            shape: const StadiumBorder(),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 20),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  maxLines: 1,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FocusOraDigitalTimer extends StatelessWidget {
  const FocusOraDigitalTimer({
    super.key,
    required this.value,
    this.fontSize = 48,
    this.label,
  });

  final String value;
  final double fontSize;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label ?? 'Focus timer',
      value: value,
      child: Text(
        value,
        key: const ValueKey<String>('focusora-reference-digital-timer'),
        textAlign: TextAlign.center,
        maxLines: 1,
        softWrap: false,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: FocusOraColors.textPrimary,
          fontFamily: 'Inter',
          fontSize: fontSize,
          height: 1,
          fontWeight: FontWeight.w700,
          letterSpacing: -1.8,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          shadows: const <Shadow>[
            Shadow(color: Color(0xAA9D5BFF), blurRadius: 22),
          ],
        ),
      ),
    );
  }
}

class FocusOraReferenceMetric extends StatelessWidget {
  const FocusOraReferenceMetric({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.accent = FocusOraColors.secondary,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return FocusOraReferencePanel(
      radius: 15,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      fill: const Color(0xB9100B20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 15, color: accent),
            const SizedBox(height: 3),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: FocusOraColors.textSecondary,
              fontFamily: 'Inter',
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: accent == FocusOraColors.secondary
                    ? FocusOraColors.textPrimary
                    : accent,
                fontFamily: 'Inter',
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FocusOraReferenceSparkline extends StatelessWidget {
  const FocusOraReferenceSparkline({
    super.key,
    required this.values,
    this.height = 42,
  });

  final List<int> values;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _FocusOraReferenceSparklinePainter(values),
      ),
    );
  }
}

class _FocusOraReferenceSparklinePainter extends CustomPainter {
  const _FocusOraReferenceSparklinePainter(this.values);

  final List<int> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final data = values.isEmpty ? const <int>[0, 0, 0, 0, 0, 0, 0] : values;
    final maximum = data.reduce((a, b) => a > b ? a : b);
    final range = maximum <= 0 ? 1 : maximum;
    final points = <Offset>[];
    for (var i = 0; i < data.length; i++) {
      final x = data.length == 1 ? size.width / 2 : i * size.width / (data.length - 1);
      final y = size.height - (data[i] / range * (size.height * .78)) - 3;
      points.add(Offset(x, y));
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final middle = (previous.dx + current.dx) / 2;
      path.cubicTo(middle, previous.dy, middle, current.dy, current.dx, current.dy);
    }
    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0x887C2DDB), Color(0x027C2DDB)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFC78AFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (final point in points) {
      canvas.drawCircle(point, 2, Paint()..color = const Color(0xFFE8C9FF));
    }
  }

  @override
  bool shouldRepaint(covariant _FocusOraReferenceSparklinePainter oldDelegate) =>
      oldDelegate.values != values;
}
