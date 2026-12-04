import 'package:flutter/material.dart';

import '../theme/focusora_colors.dart';

/// Lightweight horizon progress artwork used across the app.
///
/// It deliberately replaces generic circular progress rings with the
/// FocusOra horizon motif. The painter draws only a small path, so it remains
/// inexpensive on entry-level Android devices.
class FocusOraHorizonVisual extends StatelessWidget {
  const FocusOraHorizonVisual({
    super.key,
    required this.progress,
    this.height = 80,
  });

  final double progress;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _FocusOraHorizonPainter(progress: progress),
      ),
    );
  }
}

class _FocusOraHorizonPainter extends CustomPainter {
  const _FocusOraHorizonPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final bounds = Offset.zero & size;
    final horizon = Path()
      ..moveTo(0, size.height * 0.78)
      ..cubicTo(
        size.width * 0.20,
        size.height * 0.78,
        size.width * 0.29,
        size.height * 0.22,
        size.width * 0.51,
        size.height * 0.43,
      )
      ..cubicTo(
        size.width * 0.72,
        size.height * 0.65,
        size.width * 0.82,
        size.height * 0.18,
        size.width,
        size.height * 0.24,
      );

    final fill = Path.from(horizon)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            FocusOraColors.primary.withAlpha(42),
            FocusOraColors.primary.withAlpha(0),
          ],
        ).createShader(bounds),
    );

    canvas.drawPath(
      horizon,
      Paint()
        ..color = FocusOraColors.surfaceHighest
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    final metrics = horizon.computeMetrics().toList(growable: false);
    if (metrics.isEmpty) return;

    final metric = metrics.first;
    final safeProgress = progress.clamp(0.0, 1.0).toDouble();
    if (safeProgress <= 0) return;

    final activePath = metric.extractPath(0, metric.length * safeProgress);
    canvas.drawPath(
      activePath,
      Paint()
        ..shader = const LinearGradient(
          colors: <Color>[
            FocusOraColors.primary,
            FocusOraColors.secondary,
          ],
        ).createShader(bounds)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round,
    );

    final tangent = metric.getTangentForOffset(metric.length * safeProgress);
    if (tangent != null) {
      canvas.drawCircle(
        tangent.position,
        7,
        Paint()..color = FocusOraColors.secondary.withAlpha(38),
      );
      canvas.drawCircle(
        tangent.position,
        4,
        Paint()..color = FocusOraColors.secondary,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FocusOraHorizonPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
