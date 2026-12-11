import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';

/// Glass panel: blur + 7% white fill + 1px border
class GlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double blur;
  final double fillOpacity;

  const GlassCard({
    super.key,
    required this.child,
    this.radius = 24,
    this.padding = const EdgeInsets.all(16),
    this.blur = 18,
    this.fillOpacity = 0.07,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: Color.fromRGBO(255, 255, 255, fillOpacity),
            border: Border.all(color: const Color(0x1FFFFFFF), width: 1),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Purple gradient pill button with glow
class GlowButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final double height;

  const GlowButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.height = 46,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF7C3AED), Color(0xFF620FEA)],
          ),
          border: Border.all(color: const Color(0x33FFFFFF), width: 1),
          boxShadow: const [
            BoxShadow(
              color: Color(0x80620FEA),
              blurRadius: 28,
              offset: Offset(0, 8),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wide semicircle progress arc. Paint into a box where the baseline
/// (both arc ends) is the BOTTOM edge of the box. progress: 0..1
class HorizonArcPainter extends CustomPainter {
  final double progress;
  HorizonArcPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height);
    final radius = size.width * 0.46;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const start = math.pi;
    const sweep = math.pi;
    final p = progress.clamp(0.0, 1.0);

    // faint full track
    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x33FFFFFF),
    );

    if (p <= 0) return;

    final shader = const SweepGradient(
      startAngle: math.pi,
      endAngle: 2 * math.pi,
      colors: [Color(0xFF8B5CF6), Color(0xFFE9D5FF)],
    ).createShader(rect);

    // glow copy
    canvas.drawArc(
      rect,
      start,
      sweep * p,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..shader = shader
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // main stroke
    canvas.drawArc(
      rect,
      start,
      sweep * p,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..shader = shader,
    );

    // glowing head
    final a = start + sweep * p;
    final head = center + Offset(math.cos(a), math.sin(a)) * radius;
    canvas.drawCircle(
      head,
      12,
      Paint()
        ..color = const Color(0xCCFFFFFF)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(head, 5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant HorizonArcPainter old) =>
      old.progress != progress;
}

/// One flip-clock card (MIN or SEC)
class FlipDigitCard extends StatelessWidget {
  final String value; // "45"
  final String label; // "MIN"
  final double scale;

  const FlipDigitCard({
    super.key,
    required this.value,
    required this.label,
    this.scale = 1,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 20 * scale,
      padding: EdgeInsets.symmetric(
        horizontal: 12 * scale,
        vertical: 8 * scale,
      ),
      child: SizedBox(
        width: 110 * scale,
        height: 92 * scale,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 64 * scale,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFE9D5FF),
                shadows: const [
                  Shadow(color: Color(0x99A78BFA), blurRadius: 18),
                ],
              ),
            ),
            Container(height: 1, color: const Color(0x33000000)),
            Positioned(
              bottom: 0,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.access_time,
                      size: 12 * scale, color: const Color(0xB3FFFFFF)),
                  SizedBox(width: 4 * scale),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11 * scale,
                      letterSpacing: 1.2,
                      color: const Color(0xB3FFFFFF),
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
