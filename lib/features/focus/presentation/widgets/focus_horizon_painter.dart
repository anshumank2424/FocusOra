import 'package:flutter/material.dart';\n\nimport '../../../../core/theme/app_theme.dart';

class FocusHorizonPainter extends CustomPainter {
  const FocusHorizonPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    final horizon = Path()
      ..moveTo(12, height * 0.82)
      ..cubicTo(
        width * 0.22,
        height * 0.72,
        width * 0.28,
        height * 0.18,
        width * 0.5,
        height * 0.18,
      )
      ..cubicTo(
        width * 0.72,
        height * 0.18,
        width * 0.78,
        height * 0.72,
        width - 12,
        height * 0.82,
      );

    final basePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = AppTheme.textSecondary.withOpacity(0.24);
    canvas.drawPath(horizon, basePaint);

    final clampedProgress = progress.clamp(0.0, 1.0);
    final metrics = horizon.computeMetrics().toList();
    if (metrics.isNotEmpty && clampedProgress > 0) {
      final activePath = metrics.first.extractPath(
        0,
        metrics.first.length * clampedProgress,
      );
      final glowPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9)
        ..color = AppTheme.brandPurpleGlow.withOpacity(0.62);
      canvas.drawPath(activePath, glowPaint);

      final linePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(
          colors: [
            Color(0xFF8D75F5),
            Color(0xFFE2D9FF),
            Color(0xFF8FE3C0),
          ],
        ).createShader(Offset.zero & size);
      canvas.drawPath(activePath, linePaint);
    }

    final baselinePaint = Paint()
      ..strokeWidth = 1
      ..color = AppTheme.textSecondary.withOpacity(0.15);
    canvas.drawLine(
      Offset(12, height * 0.9),
      Offset(width - 12, height * 0.9),
      baselinePaint,
    );
  }

  @override
  bool shouldRepaint(covariant FocusHorizonPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
