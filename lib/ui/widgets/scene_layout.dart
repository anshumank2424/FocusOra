import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Scales a fixed design canvas (390 x 741 = the Focus design, 1344 x 2552 px) uniformly to fit the screen,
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
    this.designHeight = 741,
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
    double designHeight = 741,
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

/// Home hero: the artwork (art_home.webp, 1278 x 1083 = design crop 852 x 722 @1.5x) is sized by WIDTH and sits at
/// the top of the scrolling content, so it scrolls together with the hero text.
/// On tablets the hero is limited to [maxWidth] and centered.
class HomeHero extends StatelessWidget {
  const HomeHero({
    super.key,
    required this.builder,
    this.maxWidth = 520,
    this.asset = 'assets/images/art_home.webp',
  });

  static const double imageWidth = 1278;
  static const double imageHeight = 1083;

  final String asset;
  final double maxWidth;

  /// Build the hero content. [size] is the hero box size. The hero is the
  /// design's top 852 x 722 px, so 1 design px = size.width / 852. Place
  /// children with:  x = designX * size.width / 852,  y = designY * size.width / 852
  /// (see HOME_SPEC in ChatGPT_Prompt_v3.md).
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


/// Draws the exported design artwork exactly at [canvasRect] (the rectangle the
/// [DesignCanvas] occupies on screen) and fills the rest of the screen with a
/// blurred copy of the same picture, so tall phones and tablets get a seamless
/// background while the artwork itself stays pixel-identical to the design.
class ArtBackdrop extends StatelessWidget {
  const ArtBackdrop({
    super.key,
    required this.asset,
    required this.canvasRect,
  });

  final String asset;
  final Rect canvasRect;

  static Widget _feather(Widget child, Axis axis) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: axis == Axis.vertical
            ? Alignment.topCenter
            : Alignment.centerLeft,
        end: axis == Axis.vertical
            ? Alignment.bottomCenter
            : Alignment.centerRight,
        colors: const [
          Color(0x00FFFFFF),
          Color(0xFFFFFFFF),
          Color(0xFFFFFFFF),
          Color(0x00FFFFFF),
        ],
        stops: const [0.0, 0.05, 0.95, 1.0],
      ).createShader(bounds),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        final fullWidth = (canvasRect.width - size.width).abs() < 1;
        final fullHeight = (canvasRect.height - size.height).abs() < 1;

        Widget art = Image.asset(
          asset,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.high,
          gaplessPlayback: true,
        );
        if (!fullHeight) {
          art = _feather(art, Axis.vertical);
        }
        if (!fullWidth) {
          art = _feather(art, Axis.horizontal);
        }

        return Stack(
          children: [
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(
                  sigmaX: 28,
                  sigmaY: 28,
                  tileMode: TileMode.mirror,
                ),
                child: Image.asset(
                  asset,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
            ),
            Positioned.fromRect(rect: canvasRect, child: art),
          ],
        );
      },
    );
  }
}
