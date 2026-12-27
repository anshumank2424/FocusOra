import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'focus_mountain_route.dart';

const MethodChannel _focusPreviewSystemUiChannel = MethodChannel(
  'com.anshumank.focusora/focus_preview_system_ui',
);

/// A static, landscape-only design preview. The existing FocusSessionPage
/// remains the production route until the later UI integration step.
class FocusMountainPreviewPage extends StatefulWidget {
  const FocusMountainPreviewPage({super.key});

  @override
  State<FocusMountainPreviewPage> createState() =>
      _FocusMountainPreviewPageState();
}

class _FocusMountainPreviewPageState extends State<FocusMountainPreviewPage>
    with TickerProviderStateMixin {
  double _previewProgress = .75;
  int _previewRounds = 4;
  bool _previewControlsVisible = false;
  bool _debugPointsVisible = false;
  bool _previewPaused = false;
  double? _pulseCheckpoint;
  late final AnimationController _checkpointPulseController;
  late final AnimationController _movingDotPulseController;
  Future<void>? _systemConfigurationRestore;
  @override
  void initState() {
    super.initState();
    _checkpointPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    _movingDotPulseController = AnimationController(
      vsync: this,
      duration: focusMountainMovingDotHalfCycle,
    )..repeat(reverse: true);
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

  void _togglePreviewPause() {
    setState(() {
      _previewPaused = !_previewPaused;
      if (_previewPaused) {
        _movingDotPulseController.stop();
        _checkpointPulseController.stop();
      } else {
        _movingDotPulseController.repeat(reverse: true);
        if (_pulseCheckpoint != null && _checkpointPulseController.value < 1) {
          _checkpointPulseController.forward();
        }
      }
    });
  }

  @override
  void dispose() {
    _checkpointPulseController.dispose();
    _movingDotPulseController.dispose();
    unawaited(_restoreSystemConfiguration());
    super.dispose();
  }

  Future<void> _restoreSystemConfiguration() =>
      _systemConfigurationRestore ??= _performSystemConfigurationRestore();

  Future<void> _performSystemConfigurationRestore() async {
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

  Future<void> _closePreview() async {
    await _restoreSystemConfiguration();
    if (mounted) {
      await Navigator.of(context).maybePop();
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

  void _handlePreviewProgressChanged(double value) {
    final previous = _previewProgress;
    final thresholds = FocusMountainRoute.checkpointProgresses(_previewRounds);
    final crossed = thresholds.where(
      (threshold) =>
          (previous < threshold && value >= threshold) ||
          (previous > threshold && value <= threshold),
    );
    if (crossed.isNotEmpty) {
      _pulseCheckpoint = value >= previous ? crossed.last : crossed.first;
      if (!_previewPaused) _checkpointPulseController.forward(from: 0);
    }
    setState(() {
      _previewProgress = value.clamp(0.0, 1.0).toDouble();
    });
  }

  void _handlePreviewRoundsChanged(int value) {
    if (value < 1 || value > 8) return;
    setState(() => _previewRounds = value);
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
          final routeGeometry =
              FocusMountainRouteGeometry(viewportSize);
          final peakInDestination = routeGeometry.transform
              .imagePointToViewport(focusMountainSummitImagePoint);
          final valleyInDestination = routeGeometry.pointAtWaypoint(
            FocusMountainRoute.valleyPointIndex,
          );
          final ridgeProgress = routeGeometry.progressAtWaypoint(
            FocusMountainRoute.whisperingRidgePointIndex,
          );
          final upperRidgeProgress = routeGeometry.progressAtWaypoint(
            FocusMountainRoute.upperRidgePointIndex,
          );
          final checkpoints =
              FocusMountainRoute.checkpointsForRounds(_previewRounds);
          final nextCheckpointIndex = checkpoints.indexWhere(
            (checkpoint) => _previewProgress < checkpoint.progress,
          );
          final altitudeMeters = FocusMountainRoute.altitudeMetersAt(
            progress: _previewProgress,
            ridgeProgress: ridgeProgress,
            upperRidgeProgress: upperRidgeProgress,
          ).round();
          final currentLandmark = FocusMountainRoute.currentCheckpointName(
            rounds: _previewRounds,
            progress: _previewProgress,
          );
          final nextLandmark = FocusMountainRoute.nextCheckpointName(
            rounds: _previewRounds,
            progress: _previewProgress,
          );

          final safePadding = MediaQuery.paddingOf(context);
          final safeWidth =
              (viewportSize.width - safePadding.horizontal).toDouble();
          final safeHeight =
              (viewportSize.height - safePadding.vertical).toDouble();
          final sideInset = math.max(18.0, safeWidth * .05).toDouble();
          final rightInset = safeWidth < 900 ? 8.0 : sideInset;
          final contentWidth = safeWidth - sideInset - rightInset;
          final leftWidth = contentWidth * .54;
          final topInset = math.max(9.0, safeHeight * .022).toDouble();
          final bottomInset = math.max(10.0, safeHeight * .025).toDouble();
          final leftPanelRect = Rect.fromLTWH(
            safePadding.left + sideInset,
            safePadding.top + topInset,
            leftWidth,
            safeHeight * .62 + 10,
          );
          final bottomRowRect = Rect.fromLTWH(
            safePadding.left + sideInset,
            safePadding.top + safeHeight - bottomInset - 56,
            contentWidth,
            56,
          );
          final controlsWidth =
              math.min(260.0, math.max(205.0, safeWidth * .32)).toDouble();
          const controlsHeight = 166.0;
          final controlsPanelRect = Rect.fromLTWH(
            safePadding.left + safeWidth - sideInset - controlsWidth,
            safePadding.top +
                safeHeight -
                bottomInset -
                56 -
                controlsHeight -
                8,
            controlsWidth,
            controlsHeight,
          );
          final topActionSize = safeWidth < 900 ? 40.0 : 46.0;
          const topActionGap = 6.0;
          final topActionLeft =
              safePadding.left + safeWidth - rightInset - topActionSize;
          final closeButtonRect = Rect.fromLTWH(
            topActionLeft,
            safePadding.top + topInset,
            topActionSize,
            topActionSize,
          );
          final tuneButtonRect = Rect.fromLTWH(
            topActionLeft - topActionGap - topActionSize,
            safePadding.top + topInset,
            topActionSize,
            topActionSize,
          );

          const dotSize = 10.0;
          const summitLabelHeight = 48.0;
          const summitLabelGap = 7.0;
          final summitLabelLeft =
              peakInDestination.dx + dotSize / 2 + summitLabelGap;
          final summitLabelWidth = math
              .min(112.0, viewportSize.width - summitLabelLeft - 6)
              .clamp(94.0, 112.0)
              .toDouble();
          final summitLabelTop = (peakInDestination.dy + 30)
              .clamp(
                safePadding.top + 50,
                viewportSize.height - summitLabelHeight - 6,
              )
              .toDouble();
          final summitLabelRect = Rect.fromLTWH(
            summitLabelLeft,
            summitLabelTop,
            summitLabelWidth,
            summitLabelHeight,
          );

          final blockedLabelRects = <Rect>[
            leftPanelRect,
            bottomRowRect,
            closeButtonRect,
            tuneButtonRect,
            summitLabelRect,
            if (_previewControlsVisible) controlsPanelRect,
          ];
          const valleyLabelSize = Size(112, 38);
          final valleyLabelAnchor = routeGeometry.points.firstWhere(
            (point) =>
                point.dy - valleyLabelSize.height / 2 >
                    leftPanelRect.bottom + 1 &&
                point.dy + valleyLabelSize.height / 2 <
                    bottomRowRect.top - 1,
            orElse: () => valleyInDestination,
          );
          final valleyLabelRect = FocusMountainRoute.tryPlaceLabel(
                anchor: valleyLabelAnchor,
                labelSize: valleyLabelSize,
                viewportSize: viewportSize,
                blockedRects: blockedLabelRects,
                occupiedRects: const <Rect>[],
                offsets: <Offset>[
                  Offset(12, -valleyLabelSize.height / 2),
                  Offset(-valleyLabelSize.width - 12, -valleyLabelSize.height / 2),
                  Offset(12, 12),
                  Offset(-valleyLabelSize.width - 12, 12),
                ],
              ) ??
              Rect.fromLTWH(
                (leftPanelRect.right + 8)
                    .clamp(5.0, viewportSize.width - valleyLabelSize.width - 5)
                    .toDouble(),
                (valleyInDestination.dy - valleyLabelSize.height / 2)
                    .clamp(5.0, viewportSize.height - valleyLabelSize.height - 5)
                    .toDouble(),
                valleyLabelSize.width,
                valleyLabelSize.height,
              );
          final checkpointLabelPlacements =
              FocusMountainRoute.layoutCheckpointLabels(
            checkpoints: checkpoints,
            progress: _previewProgress,
            geometry: routeGeometry,
            viewportSize: viewportSize,
            blockedRects: blockedLabelRects,
            reservedRects: <Rect>[valleyLabelRect, summitLabelRect],
          );
          final routeBlockedRects = <Rect>[
            ...blockedLabelRects,
            valleyLabelRect,
            ...checkpointLabelPlacements.map((placement) => placement.rect),
          ];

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
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: Listenable.merge(<Listenable>[
                      _checkpointPulseController,
                      _movingDotPulseController,
                    ]),
                    builder: (context, _) => CustomPaint(
                      key: const ValueKey<String>(
                        'focus-preview-route-painter',
                      ),
                      painter: FocusMountainRoutePainter(
                        geometry: routeGeometry,
                        progress: _previewProgress,
                        checkpoints: checkpoints,
                        pulseCheckpoint: _pulseCheckpoint,
                        pulseValue: _checkpointPulseController.value,
                        movingDotPulse: _movingDotPulseController.value,
                        blockedRects: routeBlockedRects,
                        debugPoints: _debugPointsVisible,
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
                        rightInset,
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
                                key: const ValueKey<String>(
                                  'focus-preview-left-panel',
                                ),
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
                                  value: currentLandmark,
                                  fontSize: detailFontSize,
                                ),
                                SizedBox(height: isTabletLayout ? 9 : 6),
                                _FocusDetailLine(
                                  icon: Icons.terrain_rounded,
                                  label: 'ALTITUDE',
                                  value: '$altitudeMeters M',
                                  fontSize: detailFontSize,
                                ),
                                SizedBox(height: isTabletLayout ? 9 : 6),
                                _FocusDetailLine(
                                  icon: Icons.arrow_forward_rounded,
                                  label: 'NEXT',
                                  value: nextLandmark,
                                  fontSize: detailFontSize,
                                ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 0,
                            right: topActionSize + topActionGap,
                            child: IconButton(
                              key: const ValueKey<String>(
                                'focus-preview-show-controls',
                              ),
                              tooltip: _previewControlsVisible
                                  ? 'Hide preview controls'
                                  : 'Show preview controls',
                              onPressed: () => setState(
                                () => _previewControlsVisible =
                                    !_previewControlsVisible,
                              ),
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0x66071120),
                                foregroundColor: const Color(0xFFF4EAD5),
                                minimumSize: Size(topActionSize, topActionSize),
                                maximumSize: Size(topActionSize, topActionSize),
                                padding: EdgeInsets.zero,
                              ),
                              icon: const Icon(
                                Icons.tune_rounded,
                                size: 21,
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
                                  _closePreview(),
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0x66071120),
                                foregroundColor: const Color(0xFFF4EAD5),
                                minimumSize: Size(topActionSize, topActionSize),
                                maximumSize: Size(topActionSize, topActionSize),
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
                              key: const ValueKey<String>(
                                'focus-preview-bottom-controls',
                              ),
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
                                      _togglePreviewPause(),
                                  icon: Icon(
                                    _previewPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                                    size: isTabletLayout ? 20 : 17,
                                  ),
                                  label: Text(_previewPaused ? 'Resume' : 'Pause'),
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
              if (_previewControlsVisible)
                Positioned.fromRect(
                  rect: controlsPanelRect,
                  child: FocusMountainPreviewControls(
                    progress: _previewProgress,
                    rounds: _previewRounds,
                    debugPoints: _debugPointsVisible,
                    width: controlsPanelRect.width,
                    onProgressChanged: _handlePreviewProgressChanged,
                    onRoundsChanged: _handlePreviewRoundsChanged,
                    onDebugPointsChanged: (value) {
                      setState(() => _debugPointsVisible = value);
                    },
                    onClose: () {
                      setState(() => _previewControlsVisible = false);
                    },
                  ),
                ),
              Positioned.fromRect(
                rect: valleyLabelRect,
                child: FocusMountainRouteLabel(
                  key: const ValueKey<String>(
                    'focus-preview-valley-label',
                  ),
                  title: 'THE VALLEY',
                  altitude: '1180 M',
                  isCurrent: _previewProgress < checkpoints.first.progress,
                ),
              ),
              for (final placement in checkpointLabelPlacements)
                Positioned.fromRect(
                  rect: placement.rect,
                  child: FocusMountainCheckpointNameLabel(
                    key: ValueKey<String>(
                      'focus-preview-checkpoint-label-${placement.checkpointIndex}',
                    ),
                    name: placement.checkpoint.name,
                    isCompleted:
                        _previewProgress >= placement.checkpoint.progress,
                    isNext:
                        placement.checkpointIndex == nextCheckpointIndex,
                  ),
                ),
              Positioned(
                key: const ValueKey<String>(
                  'focus-preview-moving-dot-position',
                ),
                left: routeGeometry.pointAtProgress(_previewProgress).dx - 5,
                top: routeGeometry.pointAtProgress(_previewProgress).dy - 5,
                child: const SizedBox(
                  key: ValueKey<String>('focus-preview-moving-dot'),
                  width: 10,
                  height: 10,
                ),
              ),
              Positioned(
                left: peakInDestination.dx - dotSize / 2,
                top: peakInDestination.dy - dotSize / 2,
                child: const _SummitPeakDot(),
              ),
              Positioned(
                left: peakInDestination.dx + dotSize / 2,
                top: peakInDestination.dy + dotSize / 2,
                width: math.max(
                  0.0,
                  summitLabelLeft -
                      (peakInDestination.dx + dotSize / 2),
                ),
                height: math.max(
                  1.3,
                  summitLabelTop +
                      summitLabelHeight / 2 -
                      (peakInDestination.dy + dotSize / 2),
                ),
                child: CustomPaint(
                  key: const ValueKey<String>(
                    'focus-preview-summit-connector',
                  ),
                  painter: const _SummitConnectorPainter(),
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

class _SummitConnectorPainter extends CustomPainter {
  const _SummitConnectorPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xD5E8D5B0)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .3);
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, size.height);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SummitConnectorPainter oldDelegate) => false;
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
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .25,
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
                  fontSize: 12,
                  letterSpacing: .25,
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
