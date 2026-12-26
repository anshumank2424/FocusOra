import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/focusora_colors.dart';

/// A static, landscape-only design preview. The existing FocusSessionPage
/// remains the production route until the later UI integration step.
class FocusMountainPreviewPage extends StatefulWidget {
  const FocusMountainPreviewPage({super.key});

  @override
  State<FocusMountainPreviewPage> createState() =>
      _FocusMountainPreviewPageState();
}

class _FocusMountainPreviewPageState extends State<FocusMountainPreviewPage> {
  @override
  void initState() {
    super.initState();
    unawaited(
      _setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]),
    );
  }

  @override
  void dispose() {
    // The rest of FocusOra keeps its normal system orientation behaviour.
    unawaited(_setPreferredOrientations(DeviceOrientation.values));
    super.dispose();
  }

  Future<void> _setPreferredOrientations(
    List<DeviceOrientation> orientations,
  ) async {
    try {
      await SystemChrome.setPreferredOrientations(orientations);
    } catch (error, stackTrace) {
      debugPrint('FocusOra preview orientation update failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  void _showPreviewOnlyMessage(String action) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$action is visual-only in this preview.'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey<String>('focus-mountain-preview-screen'),
      backgroundColor: const Color(0xFF061020),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            'assets/images/focus_mountain.png',
            fit: BoxFit.cover,
            alignment: Alignment.center,
            filterQuality: FilterQuality.high,
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    stops: <double>[0, .40, .72, 1],
                    colors: <Color>[
                      Color(0xD9071022),
                      Color(0x78071022),
                      Color(0x27071022),
                      Color(0x12071022),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: <double>[0, .62, 1],
                    colors: <Color>[
                      Color(0x16050B18),
                      Color(0x08050B18),
                      Color(0xA8050B18),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final height = constraints.maxHeight;
                final sideInset = math.max(18.0, width * .05);
                final contentWidth = width - sideInset * 2;
                final leftWidth = contentWidth * .54;
                final timerFontSize = math
                    .min(94.0, math.min(height * .23, leftWidth * .30))
                    .clamp(48.0, 94.0)
                    .toDouble();

                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    sideInset,
                    math.max(7.0, height * .025),
                    sideInset,
                    math.max(7.0, height * .025),
                  ),
                  child: Stack(
                    children: <Widget>[
                      Positioned(
                        left: 0,
                        top: 0,
                        width: leftWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const _FocusOraHorizontalLockup(),
                            const SizedBox(height: 7),
                            const Text(
                              'FOCUS',
                              style: TextStyle(
                                color: Color(0xFFE4C990),
                                fontFamily: 'Inter',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 5.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '42:18',
                                key: const ValueKey<String>(
                                  'focus-preview-static-timer',
                                ),
                                maxLines: 1,
                                style: TextStyle(
                                  color: const Color(0xFFF9F5E9),
                                  fontFamily: 'Inter',
                                  fontSize: timerFontSize,
                                  fontWeight: FontWeight.w400,
                                  height: .98,
                                  letterSpacing: -2.8,
                                  shadows: const <Shadow>[
                                    Shadow(
                                      color: Color(0x99E7D7AE),
                                      blurRadius: 18,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            _FocusProgressSegments(width: leftWidth * .88),
                            const SizedBox(height: 12),
                            const _FocusDetailLine(
                              icon: Icons.access_time_rounded,
                              label: 'TODAY FOCUSED',
                              value: '100 MINUTES',
                            ),
                            const SizedBox(height: 6),
                            const _FocusDetailLine(
                              icon: Icons.place_outlined,
                              label: 'CURRENT',
                              value: 'WHISPERING RIDGE',
                            ),
                            const SizedBox(height: 6),
                            const _FocusDetailLine(
                              icon: Icons.arrow_forward_rounded,
                              label: 'NEXT',
                              value: 'THE SUMMIT',
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        top: height * .115,
                        right: width * .085,
                        child: const _SummitLabel(),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton(
                          key: const ValueKey<String>(
                            'focus-preview-close-button',
                          ),
                          tooltip: 'Close preview',
                          onPressed: () => Navigator.of(context).maybePop(),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0x66071120),
                            foregroundColor: const Color(0xFFF4EAD5),
                            minimumSize: const Size(36, 36),
                            maximumSize: const Size(36, 36),
                            padding: EdgeInsets.zero,
                          ),
                          icon: const Icon(Icons.close_rounded, size: 19),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        bottom: 0,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            OutlinedButton.icon(
                              key: const ValueKey<String>(
                                'focus-preview-pause',
                              ),
                              onPressed: () =>
                                  _showPreviewOnlyMessage('Pause'),
                              icon: const Icon(
                                Icons.pause_rounded,
                                size: 15,
                              ),
                              label: const Text('Pause'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFF7F1E3),
                                backgroundColor: const Color(0x33131D2D),
                                side: const BorderSide(
                                  color: Color(0xD9E7D9BD),
                                ),
                                minimumSize: const Size(0, 39),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                ),
                                textStyle: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                                shape: const StadiumBorder(),
                              ),
                            ),
                            const SizedBox(width: 9),
                            OutlinedButton.icon(
                              key: const ValueKey<String>(
                                'focus-preview-end-session',
                              ),
                              onPressed: () =>
                                  _showPreviewOnlyMessage('End Session'),
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 15,
                              ),
                              label: const Text('End Session'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFE7B9BC),
                                backgroundColor: const Color(0x44311B28),
                                side: const BorderSide(
                                  color: Color(0xB9BD858B),
                                ),
                                minimumSize: const Size(0, 39),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                ),
                                textStyle: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: leftWidth + 12,
                        right: 34,
                        bottom: 5,
                        child: const Text(
                          'Stay with the climb. One moment at a time.',
                          key: ValueKey<String>('focus-preview-quote'),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Color(0xFFE6D5B4),
                            fontFamily: 'serif',
                            fontSize: 10,
                            fontStyle: FontStyle.italic,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Builds the horizontal lockup from the uploaded transparent image itself.
/// The source is never recoloured, rewritten or re-exported: only clipped.
class _FocusOraHorizontalLockup extends StatelessWidget {
  const _FocusOraHorizontalLockup();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 35,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          ClipRect(
            child: Align(
              alignment: Alignment.topCenter,
              widthFactor: .54,
              heightFactor: .60,
              child: Image.asset(
                'assets/branding/focusora-logo.png',
                width: 68,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRect(
                child: Align(
                  alignment: const Alignment(0, .52),
                  widthFactor: .95,
                  heightFactor: .20,
                  child: Image.asset(
                    'assets/branding/focusora-logo.png',
                    width: 142,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
              const SizedBox(height: 1),
              ClipRect(
                child: Align(
                  alignment: const Alignment(0, .90),
                  widthFactor: .92,
                  heightFactor: .075,
                  child: Image.asset(
                    'assets/branding/focusora-logo.png',
                    width: 142,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FocusProgressSegments extends StatelessWidget {
  const _FocusProgressSegments({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Row(
        children: List<Widget>.generate(5, (index) {
          final isComplete = index < 4;
          return Expanded(
            child: Container(
              height: 5,
              margin: EdgeInsets.only(right: index == 4 ? 0 : 4),
              decoration: BoxDecoration(
                color: isComplete
                    ? const Color(0xFFE4C17D)
                    : const Color(0x805D6877),
                borderRadius: BorderRadius.circular(4),
                boxShadow: isComplete
                    ? const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x668D7445),
                          blurRadius: 7,
                        ),
                      ]
                    : null,
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _FocusDetailLine extends StatelessWidget {
  const _FocusDetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    const labelStyle = TextStyle(
      color: Color(0xFFB9C0CA),
      fontFamily: 'Inter',
      fontSize: 9.5,
      fontWeight: FontWeight.w400,
      letterSpacing: .85,
    );
    const valueStyle = TextStyle(
      color: Color(0xFFF3F0E7),
      fontFamily: 'Inter',
      fontSize: 9.5,
      fontWeight: FontWeight.w500,
      letterSpacing: .7,
    );

    return Row(
      children: <Widget>[
        Icon(icon, color: const Color(0xFFC9B17C), size: 13),
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(text: '$label: ', style: labelStyle),
                TextSpan(text: value, style: valueStyle),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _SummitLabel extends StatelessWidget {
  const _SummitLabel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x66192234),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x6697A4B5)),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x55000000), blurRadius: 12),
        ],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'THE SUMMIT',
            style: TextStyle(
              color: Color(0xFFF3EADB),
              fontFamily: 'Inter',
              fontSize: 9,
              fontWeight: FontWeight.w500,
              letterSpacing: 1.1,
            ),
          ),
          SizedBox(height: 2),
          Text(
            '3400 M',
            style: TextStyle(
              color: Color(0xFFD7D4D0),
              fontFamily: 'Inter',
              fontSize: 8,
              letterSpacing: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}
