import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Split-flap card text ("58", "00", ...). Matches the reference clock
/// (aflipclock.com): the WHOLE number flips as one unit, fast and sharp.
///
/// When [digit] (the text, 1 or more characters) changes:
///  1. the TOP half of the old text folds down (0 -> 90 degrees, ease-in),
///  2. the BOTTOM half of the new text lands (90 -> 0 degrees, ease-out).
/// Timing measured from the reference video: fold ~60 ms, landing ~50 ms,
/// short settle -> ~260 ms total. No cross-fade, no ghosting.
class FlipDigit extends StatefulWidget {
  const FlipDigit({
    super.key,
    required this.digit,
    this.fontSize = 64,
    this.duration = const Duration(milliseconds: 260),
    this.color = const Color(0xFFE9D5FF),
  });

  final String digit;
  final double fontSize;
  final Duration duration;
  final Color color;

  @override
  State<FlipDigit> createState() => _FlipDigitState();
}

class _FlipDigitState extends State<FlipDigit>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late String _old = widget.digit;
  late String _new = widget.digit;

  @override
  void didUpdateWidget(covariant FlipDigit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.digit != widget.digit) {
      // What is on screen right now becomes the "old" face.
      _old = _new;
      _new = widget.digit;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static double _unit(double v) => math.max(0.0, math.min(1.0, v));

  double get _width => widget.fontSize * 0.62 * widget.digit.length;
  double get _height => widget.fontSize * 0.95;

  Widget _face(String d) {
    return SizedBox(
      width: _width,
      height: _height,
      child: Center(
        child: Text(
          d,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontSize: widget.fontSize,
            fontWeight: FontWeight.w600,
            height: 1.0,
            color: widget.color,
            shadows: const [
              Shadow(color: Color(0x99A78BFA), blurRadius: 18),
            ],
          ),
        ),
      ),
    );
  }

  /// Top or bottom half of a digit face.
  Widget _half(String d, {required bool top}) {
    return ClipRect(
      child: Align(
        alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
        heightFactor: 0.5,
        widthFactor: 1.0,
        child: _face(d),
      ),
    );
  }

  Widget _flap({
    required Widget child,
    required Alignment pivot,
    required double angle,
    required double shade,
  }) {
    return Transform(
      alignment: pivot,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.003)
        ..rotateX(angle),
      child: Stack(
        children: [
          child,
          Positioned.fill(
            child: ColoredBox(color: Color.fromRGBO(0, 0, 0, shade)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          // Idle: both halves show the current digit.
          if (!_controller.isAnimating) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _half(_new, top: true),
                _half(_new, top: false),
              ],
            );
          }

          final t = _controller.value; // 0..1
          final firstHalf = t < 0.55;
          final p1 = Curves.easeInCubic.transform(_unit(t / 0.55));
          final p2 = Curves.easeOutQuad.transform(_unit((t - 0.55) / 0.45));

          final top = Stack(
            children: [
              // New digit is revealed underneath the falling flap.
              _half(_new, top: true),
              if (firstHalf)
                _flap(
                  child: _half(_old, top: true),
                  pivot: Alignment.bottomCenter,
                  angle: -p1 * math.pi / 2,
                  shade: 0.45 * p1,
                ),
            ],
          );

          final bottom = Stack(
            children: [
              // Old bottom stays until the new bottom flap lands on it.
              _half(_old, top: false),
              if (!firstHalf)
                _flap(
                  child: _half(_new, top: false),
                  pivot: Alignment.topCenter,
                  angle: (1 - p2) * math.pi / 2,
                  shade: 0.45 * (1 - p2),
                ),
            ],
          );

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [top, bottom],
          );
        },
      ),
    );
  }
}

/// A glass card with two flip digits ("45") and a MIN / SEC label,
/// like the Focus screen design.
class FlipClockCard extends StatelessWidget {
  const FlipClockCard({
    super.key,
    required this.value,
    required this.label,
    this.fontSize = 64,
  });

  /// Two characters, e.g. "45".
  final String value;

  /// "MIN" or "SEC".
  final String label;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final v = value.padLeft(2, '0');
    final digitsHeight = fontSize * 0.95;
    final s = fontSize / 64;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20 * s),
      child: Container(
        padding: EdgeInsets.fromLTRB(17 * s, 7 * s, 17 * s, 6 * s),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20 * s),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x2EFFFFFF), Color(0x14FFFFFF)],
          ),
          border: Border.all(color: const Color(0x2EFFFFFF), width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FlipDigit(digit: v, fontSize: fontSize),
                  ],
                ),
                // Hinge line across the middle of the card.
                Positioned(
                  left: 0,
                  right: 0,
                  top: digitsHeight / 2 - 0.5,
                  child: const SizedBox(
                    height: 1,
                    child: ColoredBox(color: Color(0x40000000)),
                  ),
                ),
              ],
            ),
            SizedBox(height: 3 * s),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.access_time,
                    size: 12 * s, color: const Color(0xB3FFFFFF)),
                SizedBox(width: 4 * s),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11 * s,
                    letterSpacing: 1.2,
                    color: const Color(0xB3FFFFFF),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// MM : SS clock built from two [FlipClockCard]s with the two-dot colon.
class FlipClock extends StatelessWidget {
  const FlipClock({
    super.key,
    required this.minutes,
    required this.seconds,
    this.fontSize = 64,
  });

  final int minutes;
  final int seconds;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final s = fontSize / 64;
    final mm = math.max(0, math.min(99, minutes)).toString().padLeft(2, '0');
    final ss = math.max(0, math.min(59, seconds)).toString().padLeft(2, '0');
    Widget dot() => Container(
          width: 10 * s,
          height: 10 * s,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFFE9D5FF),
          ),
        );

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        FlipClockCard(value: mm, label: 'MIN', fontSize: fontSize),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 5.75 * s),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [dot(), SizedBox(height: 19 * s), dot()],
          ),
        ),
        FlipClockCard(value: ss, label: 'SEC', fontSize: fontSize),
      ],
    );
  }
}
