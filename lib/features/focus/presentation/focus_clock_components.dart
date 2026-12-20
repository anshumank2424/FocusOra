import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/focusora_colors.dart';

/// Minimal mountain-and-lake wallpaper shared by the ready and active Focus states.
/// It is resolution-independent and intentionally contains no stars, sun, text,
/// or decorative glow effects.
class FocusSessionWallpaper extends StatelessWidget {
  const FocusSessionWallpaper({super.key});

  @override
  Widget build(BuildContext context) {
    return const RepaintBoundary(
      child: CustomPaint(
        painter: _FocusSessionWallpaperPainter(),
        child: SizedBox.expand(),
      ),
    );
  }
}

class _FocusSessionWallpaperPainter extends CustomPainter {
  const _FocusSessionWallpaperPainter();

  Path _ridge(Size size, double horizonY, List<Offset> points) {
    final path = Path()..moveTo(0, horizonY);
    for (final point in points) {
      path.lineTo(point.dx * size.width, point.dy * size.height);
    }
    return path
      ..lineTo(size.width, horizonY)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final bounds = Offset.zero & size;
    final horizonY = size.height * .475;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: <double>[0, .27, .40, .49, 1],
          colors: <Color>[
            Color(0xFF070916),
            Color(0xFF0F0B25),
            Color(0xFF291746),
            Color(0xFF19132E),
            Color(0xFF080A18),
          ],
        ).createShader(bounds),
    );

    final hazeBounds = Rect.fromCenter(
      center: Offset(size.width * .5, horizonY * .88),
      width: size.width * 1.25,
      height: size.height * .28,
    );
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          radius: .68,
          colors: <Color>[
            const Color(0x292F1E4B),
            const Color(0x00100B24),
          ],
        ).createShader(hazeBounds),
    );

    canvas.drawPath(
      _ridge(size, horizonY, const <Offset>[
        Offset(0, .432),
        Offset(.12, .405),
        Offset(.22, .421),
        Offset(.35, .383),
        Offset(.50, .419),
        Offset(.64, .392),
        Offset(.81, .421),
        Offset(1, .405),
      ]),
      Paint()..color = const Color(0xFF35264D),
    );
    canvas.drawPath(
      _ridge(size, horizonY, const <Offset>[
        Offset(0, .453),
        Offset(.12, .430),
        Offset(.23, .447),
        Offset(.37, .416),
        Offset(.51, .451),
        Offset(.68, .423),
        Offset(.84, .452),
        Offset(1, .434),
      ]),
      Paint()..color = const Color(0xFF211D3E),
    );
    canvas.drawPath(
      _ridge(size, horizonY, const <Offset>[
        Offset(0, .470),
        Offset(.10, .446),
        Offset(.23, .464),
        Offset(.37, .437),
        Offset(.51, .466),
        Offset(.68, .443),
        Offset(.86, .469),
        Offset(1, .450),
      ]),
      Paint()..color = const Color(0xFF11172F),
    );

    final waterBounds = Rect.fromLTWH(
      0,
      horizonY,
      size.width,
      size.height - horizonY,
    );
    canvas.drawRect(
      waterBounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF211832),
            Color(0xFF151126),
            Color(0xFF080A18),
          ],
        ).createShader(waterBounds),
    );

    final reflectionBounds = Rect.fromLTWH(
      size.width * .29,
      horizonY,
      size.width * .42,
      size.height - horizonY,
    );
    canvas.drawRect(
      reflectionBounds,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment.topCenter,
          radius: .92,
          colors: <Color>[
            Color(0x267A5BA4),
            Color(0x007A5BA4),
          ],
        ).createShader(reflectionBounds),
    );

    final ripplePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var index = 0; index < 9; index++) {
      final y = horizonY + size.height * (.022 + index * .022);
      final halfWidth = size.width * (.10 + index * .026);
      ripplePaint.color =
          const Color(0xFFD8C9EA).withAlpha((18 - index).clamp(4, 18).toInt());
      canvas.drawLine(
        Offset(size.width * .5 - halfWidth, y),
        Offset(size.width * .5 + halfWidth, y),
        ripplePaint,
      );
    }

    canvas.drawLine(
      Offset(0, horizonY),
      Offset(size.width, horizonY),
      Paint()
        ..color = const Color(0x338E79B5)
        ..strokeWidth = 1,
    );

    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: <double>[.56, .78, 1],
          colors: <Color>[
            Colors.transparent,
            Color(0x22060914),
            Color(0x66060914),
          ],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(covariant _FocusSessionWallpaperPainter oldDelegate) => false;
}

/// The wallpaper is drawn once at device resolution. The timer overlay is
/// intentionally limited to a single restrained progress arc.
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

    // Faint full track.
    canvas.drawPath(
      arc,
      Paint()
        ..color = Colors.white.withAlpha(38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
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
          ..shader = SweepGradient(
            startAngle: math.pi,
            endAngle: math.pi * 2,
            colors: progressColors,
          ).createShader(arcBounds)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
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
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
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
    this.bottomPadding = 4,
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
            top: 4 * scale,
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
                size: 18 * scale,
              ),
              SizedBox(height: 3 * scale),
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
                        fontSize: 9 * scale,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (showChevron) ...<Widget>[
                    SizedBox(width: 2 * scale),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 12 * scale,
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
