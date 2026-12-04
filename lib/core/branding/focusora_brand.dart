import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Reusable FocusOra logo lockup.
///
/// The mark is drawn in Flutter so it stays crisp at every density and does
/// not add an SVG-rendering dependency. The matching SVG in
/// assets/branding/focusora_logo.svg is the portable master artwork.
class FocusOraBrand extends StatelessWidget {
  const FocusOraBrand({
    super.key,
    this.markSize = 44,
    this.showTagline = true,
  });

  final double markSize;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'FocusOra',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FocusOraMark(size: markSize),
          SizedBox(width: markSize * 0.23),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                const TextSpan(
                  children: [
                    TextSpan(
                      text: 'Focus',
                      style: TextStyle(color: Color(0xFFF7F4FF)),
                    ),
                    TextSpan(
                      text: 'Ora',
                      style: TextStyle(color: AppTheme.primarySoft),
                    ),
                  ],
                ),
                style: TextStyle(
                  fontSize: markSize * 0.39,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.65,
                ),
              ),
              if (showTagline) ...[
                SizedBox(height: markSize * 0.075),
                Text(
                  'YOUR SPACE TO FOCUS',
                  style: TextStyle(
                    color: AppTheme.muted,
                    fontSize: markSize * 0.195,
                    letterSpacing: markSize * 0.027,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// The FocusOra sunrise/horizon symbol, independent of its wordmark.
class FocusOraMark extends StatelessWidget {
  const FocusOraMark({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF30284D), Color(0xFF171525)],
        ),
        borderRadius: BorderRadius.circular(size * 0.29),
        border: Border.all(
          color: AppTheme.primarySoft.withOpacity(0.22),
          width: size * 0.018,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.13),
            blurRadius: size * 0.34,
            offset: Offset(0, size * 0.10),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _FocusOraMarkPainter(),
        isComplex: false,
        willChange: false,
      ),
    );
  }
}

class _FocusOraMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final horizonY = height * 0.735;

    final arch = Path()
      ..moveTo(width * 0.19, horizonY)
      ..cubicTo(
        width * 0.20,
        height * 0.43,
        width * 0.35,
        height * 0.20,
        width * 0.50,
        height * 0.20,
      )
      ..cubicTo(
        width * 0.65,
        height * 0.20,
        width * 0.80,
        height * 0.43,
        width * 0.81,
        horizonY,
      );

    final archPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 0.055
      ..strokeCap = StrokeCap.round
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppTheme.primarySoft, AppTheme.primary, AppTheme.mint],
      ).createShader(Offset.zero & size);
    canvas.drawPath(arch, archPaint);

    final sunCenter = Offset(width * 0.50, horizonY + height * 0.025);
    final sunRadius = width * 0.145;
    final sunBounds = Rect.fromCircle(
      center: sunCenter,
      radius: sunRadius,
    );
    final glowPaint = Paint()
      ..color = AppTheme.primary.withOpacity(0.22)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.10);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, width, horizonY));
    canvas.drawCircle(sunCenter, sunRadius, glowPaint);
    canvas.drawCircle(
      sunCenter,
      sunRadius,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE0D6FF), AppTheme.primary],
        ).createShader(sunBounds),
    );
    canvas.restore();

    final horizonPaint = Paint()
      ..color = const Color(0xFFE9E3FF).withOpacity(0.88)
      ..strokeWidth = width * 0.035
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(width * 0.17, horizonY),
      Offset(width * 0.83, horizonY),
      horizonPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _FocusOraMarkPainter oldDelegate) => false;
}
