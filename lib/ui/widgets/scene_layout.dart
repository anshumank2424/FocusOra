import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Scales a fixed design canvas (e.g. 390 x 844) uniformly to fit the screen,
/// centered. Everything inside (text, paddings, icons, positions) keeps the
/// exact proportions of the design on ANY phone or tablet ratio.
///
/// Use [builder] to get the scale and the canvas rectangle on screen, which
/// lets the background image be aligned to the same canvas.
class DesignCanvas extends StatelessWidget {
  const DesignCanvas({
    super.key,
    required this.child,
    this.designWidth = 390,
    this.designHeight = 844,
    this.maxTextScale = 1.15,
  });

  final Widget child;
  final double designWidth;
  final double designHeight;

  /// Text scale is clamped inside the canvas so a fixed layout cannot overflow.
  final double maxTextScale;

  /// Screen rectangle occupied by the scaled canvas.
  static Rect canvasRect(
    Size screen, {
    double designWidth = 390,
    double designHeight = 844,
  }) {
    final s = math.min(screen.width / designWidth, screen.height / designHeight);
    final w = designWidth * s;
    final h = designHeight * s;
    return Rect.fromLTWH((screen.width - w) / 2, (screen.height - h) / 2, w, h);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rect = canvasRect(
          constraints.biggest,
          designWidth: designWidth,
          designHeight: designHeight,
        );
        return Stack(
          children: [
            Positioned.fromRect(
              rect: rect,
              child: FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: designWidth,
                  height: designHeight,
                  child: MediaQuery.withClampedTextScaling(
                    minScaleFactor: 1.0,
                    maxScaleFactor: maxTextScale,
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Full-screen scene image (BoxFit.cover behaviour) positioned so that the
/// horizon of the picture lands exactly at [horizonY] (dp from screen top).
///
/// Example: bg_focus.webp is 1080 x 2400 and its lake horizon is at 40 % of its
/// height -> imageWidth: 1080, imageHeight: 2400, horizonInImage: 0.40.
class SceneImage extends StatelessWidget {
  const SceneImage({
    super.key,
    required this.asset,
    required this.imageWidth,
    required this.imageHeight,
    required this.horizonInImage,
    required this.horizonY,
  });

  final String asset;
  final double imageWidth;
  final double imageHeight;
  final double horizonInImage;
  final double horizonY;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final scale = math.max(
          c.maxWidth / imageWidth,
          c.maxHeight / imageHeight,
        );
        final w = imageWidth * scale;
        final h = imageHeight * scale;
        final left = (c.maxWidth - w) / 2;
        // Keep the image covering the whole screen while honouring horizonY.
        final minTop = c.maxHeight - h;
        final wantedTop = horizonY - horizonInImage * h;
        final top = math.min(0.0, math.max(minTop, wantedTop));
        return Stack(
          children: [
            Positioned(
              left: left,
              top: top,
              width: w,
              height: h,
              child: Image.asset(
                asset,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
                gaplessPlayback: true,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Home hero: the image (bg_home_hero.webp, 1080 x 940) is sized by WIDTH and sits at
/// the top of the scrolling content, so it scrolls together with the hero text.
/// On tablets the hero is limited to [maxWidth] and centered.
class HomeHero extends StatelessWidget {
  const HomeHero({
    super.key,
    required this.builder,
    this.maxWidth = 520,
    this.asset = 'assets/images/bg_home_hero.webp',
  });

  static const double imageWidth = 1080;
  static const double imageHeight = 940;

  final String asset;
  final double maxWidth;

  /// Build the hero content. [size] is the hero box size, so children can be
  /// placed with fractions of it:
  /// sun/arc crest y = 0.434, "Focus Horizon" pill y = 0.56, timer y = 0.688,
  /// Start Focus button y = 0.85 (centers, as fractions of the hero height).
  final Widget Function(BuildContext context, Size size) builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = math.min(c.maxWidth, maxWidth);
        final h = w * imageHeight / imageWidth;
        return Center(
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Image.asset(
                    asset,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                    gaplessPlayback: true,
                  ),
                ),
                Positioned.fill(child: builder(context, Size(w, h))),
              ],
            ),
          ),
        );
      },
    );
  }
}
