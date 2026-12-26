import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const MethodChannel _focusPreviewSystemUiChannel = MethodChannel(
  'com.anshumank.focusora/focus_preview_system_ui',
);

const Size _mountainImageSize = Size(1678, 933);
const Offset _summitImagePoint = Offset(.813, .140);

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
    // Apply the display mode after the route's first frame so MaterialApp
    // cannot immediately replace the immersive request during route setup.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_enterLandscapeImmersiveMode());
    });
  }

  Future<void> _enterLandscapeImmersiveMode() async {
    await _setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } catch (error, stackTrace) {
      debugPrint('FocusOra preview immersive mode failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    // Android applies the window insets controller directly as well. This
    // keeps both bars hidden on Android versions where Flutter's UI-mode
    // request can be superseded by an activity/window focus update.
    try {
      await _focusPreviewSystemUiChannel.invokeMethod<void>(
        'enterImmersiveSticky',
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra native immersive mode failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  @override
  void dispose() {
    unawaited(_restoreSystemConfiguration());
    super.dispose();
  }

  Future<void> _restoreSystemConfiguration() async {
    try {
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: const <SystemUiOverlay>[
          SystemUiOverlay.top,
          SystemUiOverlay.bottom,
        ],
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra preview system bars restore failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    try {
      await _focusPreviewSystemUiChannel.invokeMethod<void>(
        'restoreSystemUi',
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra native system bars restore failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    await _setPreferredOrientations(DeviceOrientation.values);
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
      body: LayoutBuilder(
        builder: (context, viewportConstraints) {
          final viewportSize = Size(
            viewportConstraints.maxWidth,
            viewportConstraints.maxHeight,
          );
          final fitted = applyBoxFit(
            BoxFit.cover,
            _mountainImageSize,
            viewportSize,
          );
          final sourceRect = Alignment.center.inscribe(
            fitted.source,
            Offset.zero & _mountainImageSize,
          );
          final destinationRect = Alignment.center.inscribe(
            fitted.destination,
            Offset.zero & viewportSize,
          );
          final peakInDestination = Offset(
            destinationRect.left +
                (_summitImagePoint.dx * _mountainImageSize.width -
                        sourceRect.left) *
                    destinationRect.width /
                    sourceRect.width,
            destinationRect.top +
                (_summitImagePoint.dy * _mountainImageSize.height -
                        sourceRect.top) *
                    destinationRect.height /
                    sourceRect.height,
          );
          const dotSize = 10.0;
          const summitLabelWidth = 96.0;
          const summitLabelHeight = 40.0;
          const summitLabelGap = 7.0;
          final summitLabelLeft = (peakInDestination.dx +
                  dotSize / 2 +
                  summitLabelGap)
              .clamp(6.0, viewportSize.width - summitLabelWidth - 6)
              .toDouble();
          final summitLabelTop = (peakInDestination.dy -
                  summitLabelHeight / 2)
              .clamp(6.0, viewportSize.height - summitLabelHeight - 6)
              .toDouble();

          return Stack(
            key: const ValueKey<String>('focus-preview-viewport'),
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                'assets/images/focus_mountain.png',
                key: const ValueKey<String>('focus-preview-mountain-background'),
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
                          Color(0x78071022),
                          Color(0x35071022),
                          Color(0x12071022),
                          Color(0x05071022),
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
                        stops: <double>[0, .55, 1],
                        colors: <Color>[
                          Color(0x12050B18),
                          Color(0x08050B18),
                          Color(0x18050B18),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, safeConstraints) {
                    final width = safeConstraints.maxWidth;
                    final height = safeConstraints.maxHeight;
                    final sideInset =
                        math.max(18.0, width * .05).toDouble();
                    final contentWidth =
                        (width - sideInset * 2).toDouble();
                    final leftWidth = contentWidth * .54;
                    final isTabletLayout = width >= 900;
                    final detailFontSize = isTabletLayout ? 16.0 : 13.0;
                    final controlFontSize = isTabletLayout ? 16.0 : 14.0;
                    final logoRatio = (.17 -
                            ((viewportSize.width - 640) / 640) * .055)
                        .clamp(.115, .17)
                        .toDouble();
                    final logoWidth = viewportSize.width * logoRatio;
                    final timerWidth = viewportSize.width * .23;
                    final timerFontSize =
                        (timerWidth * .44).clamp(50.0, 118.0).toDouble();

                    return Padding(
                      padding: EdgeInsets.fromLTRB(
                        sideInset,
                        math.max(9.0, height * .022).toDouble(),
                        sideInset,
                        math.max(10.0, height * .025).toDouble(),
                      ),
                      child: Stack(
                        children: <Widget>[
                          Positioned(
                            left: 0,
                            top: 0,
                            width: leftWidth,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.topLeft,
                              child: SizedBox(
                                width: leftWidth,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                _FocusOraHorizontalLockup(
                                  overallWidth: logoWidth,
                                ),
                                SizedBox(height: isTabletLayout ? 9 : 5),
                                Text(
                                  'FOCUS',
                                  key: const ValueKey<String>(
                                    'focus-preview-focus-label',
                                  ),
                                  style: TextStyle(
                                    color: const Color(0xFFE4C990),
                                    fontFamily: 'monospace',
                                    fontSize: isTabletLayout ? 16 : 13,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing:
                                        isTabletLayout ? 4.6 : 3.4,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                SizedBox(
                                  key: const ValueKey<String>(
                                    'focus-preview-timer-layout',
                                  ),
                                  width: timerWidth,
                                  child: FittedBox(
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
                                        letterSpacing: -3.2,
                                        shadows: const <Shadow>[
                                          Shadow(
                                            color: Color(0x99E7D7AE),
                                            blurRadius: 19,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(height: isTabletLayout ? 11 : 7),
                                _FocusProgressSegments(
                                  width: viewportSize.width * .30,
                                ),
                                SizedBox(
                                  height: isTabletLayout ? 17 : 11,
                                ),
                                _FocusDetailLine(
                                  icon: Icons.access_time_rounded,
                                  label: 'TODAY FOCUSED',
                                  value: '100 MINUTES',
                                  fontSize: detailFontSize,
                                ),
                                SizedBox(height: isTabletLayout ? 9 : 6),
                                _FocusDetailLine(
                                  icon: Icons.place_outlined,
                                  label: 'CURRENT',
                                  value: 'WHISPERING RIDGE',
                                  fontSize: detailFontSize,
                                ),
                                SizedBox(height: isTabletLayout ? 9 : 6),
                                _FocusDetailLine(
                                  icon: Icons.arrow_forward_rounded,
                                  label: 'NEXT',
                                  value: 'THE SUMMIT',
                                  fontSize: detailFontSize,
                                ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 0,
                            right: 0,
                            child: IconButton(
                              key: const ValueKey<String>(
                                'focus-preview-close-button',
                              ),
                              tooltip: 'Close preview',
                              onPressed: () =>
                                  Navigator.of(context).maybePop(),
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0x66071120),
                                foregroundColor: const Color(0xFFF4EAD5),
                                minimumSize: const Size(46, 46),
                                maximumSize: const Size(46, 46),
                                padding: EdgeInsets.zero,
                              ),
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 23,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                Container(
                                  decoration: const BoxDecoration(
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(32),
                                    ),
                                    boxShadow: <BoxShadow>[
                                      BoxShadow(
                                        color: Color(0x55DCCBA6),
                                        blurRadius: 14,
                                        spreadRadius: 0,
                                      ),
                                    ],
                                  ),
                                  child: OutlinedButton.icon(
                                  key: const ValueKey<String>(
                                    'focus-preview-pause',
                                  ),
                                  onPressed: () =>
                                      _showPreviewOnlyMessage('Pause'),
                                  icon: Icon(
                                    Icons.pause_rounded,
                                    size: isTabletLayout ? 20 : 17,
                                  ),
                                  label: const Text('Pause'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor:
                                        const Color(0xFFF7F1E3),
                                    backgroundColor:
                                        const Color(0x33131D2D),
                                    side: const BorderSide(
                                      color: Color(0xD9E7D9BD),
                                    ),
                                    minimumSize: Size(
                                      0,
                                      isTabletLayout ? 52 : 46,
                                    ),
                                    padding: EdgeInsets.symmetric(
                                      horizontal:
                                          isTabletLayout ? 21 : 15,
                                    ),
                                    textStyle: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: controlFontSize,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    shape: const StadiumBorder(),
                                  ),
                                  ),
                                ),
                                SizedBox(
                                  width: isTabletLayout ? 13 : 9,
                                ),
                                Container(
                                  decoration: const BoxDecoration(
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(32),
                                    ),
                                    boxShadow: <BoxShadow>[
                                      BoxShadow(
                                        color: Color(0x55B67D8A),
                                        blurRadius: 14,
                                        spreadRadius: 0,
                                      ),
                                    ],
                                  ),
                                  child: OutlinedButton.icon(
                                  key: const ValueKey<String>(
                                    'focus-preview-end-session',
                                  ),
                                  onPressed: () => _showPreviewOnlyMessage(
                                    'End Session',
                                  ),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: isTabletLayout ? 20 : 17,
                                  ),
                                  label: const Text('End Session'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor:
                                        const Color(0xFFE7B9BC),
                                    backgroundColor:
                                        const Color(0x44311B28),
                                    side: const BorderSide(
                                      color: Color(0xB9BD858B),
                                    ),
                                    minimumSize: Size(
                                      0,
                                      isTabletLayout ? 52 : 46,
                                    ),
                                    padding: EdgeInsets.symmetric(
                                      horizontal:
                                          isTabletLayout ? 21 : 15,
                                    ),
                                    textStyle: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: controlFontSize,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    shape: const StadiumBorder(),
                                  ),
                                  ),
                                ),
                                SizedBox(
                                  width: isTabletLayout ? 22 : 14,
                                ),
                                Expanded(
                                  child: Text(
                                    'Neither the future nor the past weighs upon you, but always the present.',
                                    key: const ValueKey<String>(
                                      'focus-preview-quote',
                                    ),
                                    textAlign: TextAlign.left,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: const Color(0xFFF0DFC0),
                                      fontFamily: 'serif',
                                      fontSize: isTabletLayout ? 16 : 12,
                                      fontStyle: FontStyle.italic,
                                      height: 1.3,
                                      shadows: const <Shadow>[
                                        Shadow(
                                          color: Color(0x99000000),
                                          blurRadius: 7,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Positioned(
                left: peakInDestination.dx - dotSize / 2,
                top: peakInDestination.dy - dotSize / 2,
                child: const _SummitPeakDot(),
              ),
              Positioned(
                left: peakInDestination.dx + dotSize / 2,
                top: peakInDestination.dy - .65,
                width: (summitLabelLeft -
                        (peakInDestination.dx + dotSize / 2))
                    .clamp(0.0, summitLabelGap)
                    .toDouble(),
                height: 1.3,
                child: const DecoratedBox(
                  key: ValueKey<String>('focus-preview-summit-connector'),
                  decoration: BoxDecoration(
                    color: Color(0xD5E8D5B0),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Color(0x66E8D5B0),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: summitLabelLeft,
                top: summitLabelTop,
                width: summitLabelWidth,
                height: summitLabelHeight,
                child: const _SummitLabel(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Builds the horizontal lockup from the original transparent PNG.
/// Source pixels remain unchanged; each crop contains the complete visible
/// artwork with transparent margins so no glyph is cut off.
class _FocusOraHorizontalLockup extends StatelessWidget {
  const _FocusOraHorizontalLockup({required this.overallWidth});

  final double overallWidth;

  @override
  Widget build(BuildContext context) {
    final gap = (overallWidth * .035).clamp(7.0, 12.0).toDouble();
    final wordmarkWidth = (overallWidth - gap) / 1.24;
    final symbolWidth = wordmarkWidth * .24;

    return SizedBox(
      key: const ValueKey<String>('focus-preview-logo-lockup'),
      width: overallWidth,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          _LogoImageCrop(
            key: const ValueKey<String>('focus-preview-logo-symbol'),
            width: symbolWidth,
            crop: const Rect.fromLTRB(.20, .02, .80, .60),
          ),
          SizedBox(width: gap),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _LogoImageCrop(
                key: const ValueKey<String>('focus-preview-logo-wordmark'),
                width: wordmarkWidth,
                crop: const Rect.fromLTRB(.02, .64, .98, .88),
              ),
              const SizedBox(height: 2),
              _LogoImageCrop(
                key: const ValueKey<String>('focus-preview-logo-tagline'),
                width: wordmarkWidth * .98,
                crop: const Rect.fromLTRB(.14, .905, .86, .985),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LogoImageCrop extends StatelessWidget {
  const _LogoImageCrop({
    super.key,
    required this.width,
    required this.crop,
  });

  final double width;
  final Rect crop;

  @override
  Widget build(BuildContext context) {
    const sourceWidth = 1026.0;
    const sourceHeight = 864.0;
    final fullImageWidth = width / crop.width;
    final fullImageHeight = fullImageWidth * sourceHeight / sourceWidth;
    final cropHeight = fullImageHeight * crop.height;

    return ClipRect(
      child: SizedBox(
        width: width,
        height: cropHeight,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: <Widget>[
            Positioned(
              left: -fullImageWidth * crop.left,
              top: -fullImageHeight * crop.top,
              width: fullImageWidth,
              height: fullImageHeight,
              child: Image.asset(
                'assets/branding/focusora-logo.png',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
              ),
            ),
          ],
        ),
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
      key: const ValueKey<String>('focus-preview-progress-bar'),
      width: width,
      height: 8,
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            flex: 10,
            child: _FocusSegment(
              key: ValueKey<String>('focus-preview-progress-focus-0'),
              progress: 1,
            ),
          ),
          Expanded(
            flex: 2,
            child: _BreakSegment(
              key: ValueKey<String>('focus-preview-progress-break-0'),
            ),
          ),
          Expanded(
            flex: 10,
            child: _FocusSegment(
              key: ValueKey<String>('focus-preview-progress-focus-1'),
              progress: 1,
            ),
          ),
          Expanded(
            flex: 2,
            child: _BreakSegment(
              key: ValueKey<String>('focus-preview-progress-break-1'),
            ),
          ),
          Expanded(
            flex: 10,
            child: _FocusSegment(
              key: ValueKey<String>('focus-preview-progress-focus-2'),
              progress: .62,
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusSegment extends StatelessWidget {
  const _FocusSegment({super.key, required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 7,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: const Color(0x805D6877),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: progress,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFE4C17D),
              borderRadius: BorderRadius.circular(5),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x668D7445),
                  blurRadius: 7,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BreakSegment extends StatelessWidget {
  const _BreakSegment({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 5,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: const Color(0xA0A7ADBA),
        borderRadius: BorderRadius.circular(5),
      ),
    );
  }
}

class _FocusDetailLine extends StatelessWidget {
  const _FocusDetailLine({
    required this.icon,
    required this.label,
    required this.value,
    required this.fontSize,
  });

  final IconData icon;
  final String label;
  final String value;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final textStyle = TextStyle(
      color: const Color(0xFFE3E4E8),
      fontFamily: 'monospace',
      fontSize: fontSize,
      fontWeight: FontWeight.w500,
      letterSpacing: 1.0,
      height: 1.2,
    );

    return Row(
      key: ValueKey<String>('focus-preview-info-$label'),
      children: <Widget>[
        Icon(
          icon,
          color: const Color(0xFFD7BC83),
          size: fontSize + 2,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: '$label: ',
                  style: textStyle.copyWith(
                    color: const Color(0xFFCCD0D8),
                    fontWeight: FontWeight.w400,
                  ),
                ),
                TextSpan(
                  text: value,
                  style: textStyle.copyWith(
                    color: const Color(0xFFF8F5ED),
                    fontWeight: FontWeight.w600,
                  ),
                ),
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

class _SummitPeakDot extends StatelessWidget {
  const _SummitPeakDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('focus-preview-summit-peak-dot'),
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: const Color(0xFFFFE7B2),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFFFF8E8), width: 1.2),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0xCCF4C879),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
    );
  }
}

class _SummitLabel extends StatelessWidget {
  const _SummitLabel();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(7),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 7, sigmaY: 7),
        child: Container(
          key: const ValueKey<String>('focus-preview-summit-label'),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0x88414B5C),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: const Color(0x8899A8BD)),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x55000000),
                blurRadius: 9,
              ),
            ],
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'THE SUMMIT',
                maxLines: 1,
                style: TextStyle(
                  color: Color(0xFFF3EADB),
                  fontFamily: 'monospace',
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .45,
                  height: 1.05,
                ),
              ),
              SizedBox(height: 2),
              Text(
                '3400 M',
                maxLines: 1,
                style: TextStyle(
                  color: Color(0xFFE0DFDA),
                  fontFamily: 'monospace',
                  fontSize: 8,
                  letterSpacing: .65,
                  height: 1.05,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
