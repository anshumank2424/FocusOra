import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/focusora_colors.dart';

class FocusHorizonArt extends StatelessWidget {
  const FocusHorizonArt({super.key, this.height = 112, this.progress = 0.45});

  final double height;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _FocusHorizonPainter(
          progress: progress.clamp(0.0, 1.0).toDouble(),
        ),
      ),
    );
  }
}

class _FocusHorizonPainter extends CustomPainter {
  const _FocusHorizonPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final horizonY = size.height * 0.73;
    final sunRadius = math.min(size.width * 0.17, size.height * 0.46);
    final sunBounds = Rect.fromCircle(
      center: Offset(size.width * 0.52, horizonY),
      radius: sunRadius,
    );
    final sunPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Color(0xFFB9B8FF), FocusOraColors.primary],
      ).createShader(sunBounds);

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, horizonY));
    canvas.drawCircle(sunBounds.center, sunRadius, sunPaint);
    canvas.restore();

    final halfGlowWidth = size.width * (0.18 + 0.32 * progress);
    final glowPaint = Paint()
      ..color = const Color(0xFFB9B8FF).withAlpha(90)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas.drawLine(
      Offset(size.width * 0.52 - halfGlowWidth, horizonY),
      Offset(size.width * 0.52 + halfGlowWidth, horizonY),
      glowPaint,
    );

    final linePaint = Paint()
      ..color = Colors.white.withAlpha(155)
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(0, horizonY), Offset(size.width, horizonY), linePaint);

    final reflectionPaint = Paint()
      ..color = Colors.white.withAlpha(28)
      ..strokeWidth = 1;
    for (var index = 1; index <= 3; index++) {
      final inset = size.width * (0.24 + index * 0.09);
      canvas.drawLine(
        Offset(inset, horizonY + index * 9),
        Offset(size.width - inset, horizonY + index * 9),
        reflectionPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FocusHorizonPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
