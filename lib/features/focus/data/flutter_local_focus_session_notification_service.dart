import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/theme/focusora_colors.dart';
import '../application/focus_session_controller.dart';
import '../application/focus_session_notification_content.dart';
import '../application/focus_session_notification_service.dart';

class FlutterLocalFocusSessionNotificationService
    implements FocusSessionNotificationService {
  static const int _notificationId = 47031;
  static const String _payload = 'focusora-active-session';
  static const String _permissionPromptKey =
      'focusora_notification_permission_prompted_v1';
  // Existing installs retain the old `focusora_session_complete` channel.
  // It is deliberately not deleted, reused, or modified.
  static const String _endAlertPreferenceKey = 'focusora_end_alert_style_v1';
  static const String _ongoingChannelId = 'focusora_ongoing_session';
  static const MethodChannel _notificationSettingsChannel = MethodChannel(
    'com.anshumank.focusora/notification_settings',
  );

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  bool _initialized = false;
  FocusSessionEndAlertStyle _endAlertStyle =
      FocusSessionEndAlertStyle.defaultStyle;
  Future<ByteArrayAndroidBitmap>? _brandMarkBitmap;
  Object? _initializationFailure;
  NotificationResponse? _pendingNotificationResponse;

  @override
  String? get initializationError => _initializationFailure?.toString();
  void Function(String? actionId)? _tapHandler;

  @override
  Future<void> initialize() async {
    if (!_isAndroid) return;

    try {
      // Scheduling uses UTC exclusively; no device-local timezone lookup is
      // required. Initialise the timezone database needed by TZDateTime.
      tz_data.initializeTimeZones();
      const initializationSettings = InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_focusora'),
      );
      await _plugin.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse: _onNotificationResponse,
      );

      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      final launchResponse = launchDetails?.notificationResponse;
      if (launchDetails?.didNotificationLaunchApp == true &&
          launchResponse?.payload == _payload) {
        _pendingNotificationResponse = launchResponse;
      }
      _initialized = true;
      await _restoreEndAlertStyle();
      await _createEndAlertChannels();
      _dispatchPendingTap();
    } catch (error, stackTrace) {
      _initializationFailure = error;
      _initialized = false;
      debugPrint('FocusOra notification initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  Future<void> _restoreEndAlertStyle() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      _endAlertStyle = FocusSessionEndAlertStyle.fromPreferenceValue(
        preferences.getString(_endAlertPreferenceKey),
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra end-alert preference could not be read: $error');
      debugPrintStack(stackTrace: stackTrace);
      _endAlertStyle = FocusSessionEndAlertStyle.defaultStyle;
    }
  }

  Future<void> _createEndAlertChannels() async {
    final android = _android;
    if (android == null) return;

    final existingChannels = await android.getNotificationChannels() ??
        const <AndroidNotificationChannel>[];
    final existingIds = existingChannels.map((channel) => channel.id).toSet();

    for (final style in FocusSessionEndAlertStyle.values) {
      if (existingIds.contains(style.channelId)) continue;

      await android.createNotificationChannel(
        AndroidNotificationChannel(
          style.channelId,
          style.channelName,
          description: 'End-of-session alerts for FocusOra.',
          importance: style.isSilent ? Importance.low : Importance.high,
          playSound: style.hasSound,
          enableVibration: style.hasVibration,
        ),
      );
    }
  }

  @override
  FocusSessionEndAlertStyle get endAlertStyle => _endAlertStyle;

  @override
  Future<void> setEndAlertStyle(FocusSessionEndAlertStyle style) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _endAlertPreferenceKey,
      style.preferenceValue,
    );
    if (!saved) {
      throw StateError('The session alert preference could not be saved.');
    }
    _endAlertStyle = style;
  }

  @override
  Future<void> openEndAlertChannelSettings({
    required FocusSessionEndAlertStyle style,
  }) async {
    if (!_isAndroid) return;
    _throwIfInitializationFailed();
    if (!_initialized) {
      throw StateError('Notification service has not been initialized.');
    }
    await _notificationSettingsChannel.invokeMethod<void>(
      'openChannelSettings',
      <String, Object?>{'channelId': style.channelId},
    );
  }

  @override
  void setNotificationTapHandler(void Function(String? actionId)? handler) {
    _tapHandler = handler;
    _dispatchPendingTap();
  }

  void _onNotificationResponse(NotificationResponse response) {
    if (response.payload != _payload) return;
    _pendingNotificationResponse = response;
    _dispatchPendingTap();
  }

  void _dispatchPendingTap() {
    final handler = _tapHandler;
    final response = _pendingNotificationResponse;
    if (response == null || handler == null) return;
    _pendingNotificationResponse = null;
    scheduleMicrotask(() => handler(response.actionId));
  }

  Future<ByteArrayAndroidBitmap> _loadBrandMarkBitmap() async {
    final data = await rootBundle.load('assets/branding/focusora-mark.webp');
    final bytes = Uint8List.sublistView(data);
    return ByteArrayAndroidBitmap(bytes);
  }

  Future<ByteArrayAndroidBitmap> get _largeIcon =>
      _brandMarkBitmap ??= _loadBrandMarkBitmap();

  Future<AndroidNotificationDetails> _ongoingDetails({
    required FocusSessionState session,
    required bool paused,
    required FocusSessionNotificationContent content,
  }) async {
    final isCountdown = session.mode.isCountdown;
    final nowUtc = DateTime.now().toUtc();
    final stopwatchStart = nowUtc.subtract(
      Duration(seconds: session.elapsedSeconds),
    );
    final when = paused
        ? null
        : isCountdown
            ? session.countdownEndsAtUtc?.toUtc().millisecondsSinceEpoch
            : stopwatchStart.millisecondsSinceEpoch;

    return AndroidNotificationDetails(
      _ongoingChannelId,
      'Active session',
      channelDescription: 'Quiet, persistent status for an active FocusOra session.',
      icon: 'ic_stat_focusora',
      largeIcon: await _largeIcon,
      color: FocusOraColors.primary,
      subText: content.subText,
      importance: Importance.low,
      priority: Priority.low,
      playSound: false,
      enableVibration: false,
      silent: true,
      showWhen: !paused,
      usesChronometer: !paused,
      chronometerCountDown: !paused && isCountdown,
      when: when,
      ongoing: true,
      autoCancel: false,
      onlyAlertOnce: true,
      visibility: NotificationVisibility.public,
      actions: content.actions
          .map(
            (action) => AndroidNotificationAction(
              action.id,
              action.label,
              showsUserInterface: action.showsUserInterface,
              cancelNotification: false,
            ),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<void> showOngoingSession({
    required FocusSessionState session,
  }) async {
    if (!_isAndroid) return;
    _throwIfInitializationFailed();
    if (!_initialized) {
      throw StateError('Notification service has not been initialized.');
    }
    if (!await areNotificationsEnabled()) {
      throw StateError('POST_NOTIFICATIONS permission is not granted.');
    }
    if (session.mode.isCountdown && session.countdownEndsAtUtc == null) {
      throw StateError('A running countdown is missing its UTC end time.');
    }

    final content = FocusSessionNotificationCopy.ongoing(
      session,
      paused: false,
    );
    await _plugin.show(
      id: _notificationId,
      title: content.title,
      body: content.body,
      notificationDetails: NotificationDetails(
        android: await _ongoingDetails(
          session: session,
          paused: false,
          content: content,
        ),
      ),
      payload: _payload,
    );
  }

  @override
  Future<void> showPausedSession({
    required FocusSessionState session,
  }) async {
    if (!_isAndroid) return;
    _throwIfInitializationFailed();
    if (!_initialized) {
      throw StateError('Notification service has not been initialized.');
    }
    if (!await areNotificationsEnabled()) {
      throw StateError('POST_NOTIFICATIONS permission is not granted.');
    }

    final content = FocusSessionNotificationCopy.ongoing(
      session,
      paused: true,
    );
    await _plugin.show(
      id: _notificationId,
      title: content.title,
      body: content.body,
      notificationDetails: NotificationDetails(
        android: await _ongoingDetails(
          session: session,
          paused: true,
          content: content,
        ),
      ),
      payload: _payload,
    );
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> areNotificationsEnabled() async {
    if (!_isAndroid) return true;
    if (!_initialized) return false;
    try {
      return await _android?.areNotificationsEnabled() ?? false;
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not read notification permission: $error');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  @override
  Future<bool> shouldRequestNotificationPermission() async {
    if (!_isAndroid || await areNotificationsEnabled()) return false;
    final preferences = await SharedPreferences.getInstance();
    return !(preferences.getBool(_permissionPromptKey) ?? false);
  }

  @override
  Future<bool> requestNotificationPermission() async {
    if (!_isAndroid) return true;
    _throwIfInitializationFailed();
    if (!_initialized) {
      throw StateError('Notification service has not been initialized.');
    }

    try {
      final granted = await _android?.requestNotificationsPermission() ??
          await areNotificationsEnabled();
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_permissionPromptKey, true);
      return granted;
    } catch (error, stackTrace) {
      debugPrint('FocusOra notification permission request failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  @override
  Future<void> markNotificationPermissionHandled() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_permissionPromptKey, true);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save notification permission choice: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  @override
  Future<bool> scheduleCompletion({
    required FocusSessionState session,
    required DateTime endsAtUtc,
    required FocusSessionEndAlertStyle endAlertStyle,
  }) async {
    if (!_isAndroid) return true;
    _throwIfInitializationFailed();
    if (!_initialized) {
      throw StateError('Notification service has not been initialized.');
    }
    final android = _android;
    if (android == null) {
      throw StateError('Android notification implementation is unavailable.');
    }
    if (!await areNotificationsEnabled()) {
      throw StateError('POST_NOTIFICATIONS permission is not granted.');
    }

    final endTime = endsAtUtc.toUtc();
    if (!endTime.isAfter(DateTime.now().toUtc())) return true;

    final exactAllowed =
        await android.canScheduleExactNotifications() ?? false;
    final scheduleMode = exactAllowed
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final content = FocusSessionNotificationCopy.completion(session);
    final notificationDetails = NotificationDetails(
      android: await _completionDetails(content, endAlertStyle),
    );
    final scheduledDate = tz.TZDateTime.from(endTime, tz.UTC);

    try {
      await _plugin.zonedSchedule(
        id: _notificationId,
        title: content.title,
        body: content.body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: scheduleMode,
        payload: _payload,
      );
      return exactAllowed;
    } on PlatformException catch (error, stackTrace) {
      if (!exactAllowed) rethrow;
      debugPrint('FocusOra exact notification scheduling failed; using inexact: $error');
      debugPrintStack(stackTrace: stackTrace);
      await _plugin.zonedSchedule(
        id: _notificationId,
        title: content.title,
        body: content.body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: _payload,
      );
      return false;
    }
  }

  void _throwIfInitializationFailed() {
    final error = _initializationFailure;
    if (error != null) {
      throw StateError('Notification initialization failed: $error');
    }
  }

  @override
  Future<bool> requestExactAlarmsPermission() async {
    if (!_isAndroid) return true;
    _throwIfInitializationFailed();
    if (!_initialized) {
      throw StateError('Notification service has not been initialized.');
    }
    final granted = await _android?.requestExactAlarmsPermission();
    if (granted != null) return granted;
    final exactAllowed = await _android?.canScheduleExactNotifications();
    return exactAllowed ?? false;
  }

  @override
  Future<void> openNotificationSettings() async {
    if (!_isAndroid) return;
    _throwIfInitializationFailed();
    if (!_initialized) {
      throw StateError('Notification service has not been initialized.');
    }
    await _android?.openAppNotificationSettings();
  }

  Future<AndroidNotificationDetails> _completionDetails(
    FocusSessionNotificationContent content,
    FocusSessionEndAlertStyle style,
  ) async {
    return AndroidNotificationDetails(
      style.channelId,
      style.channelName,
      channelDescription: 'Alerts when a FocusOra session ends.',
      icon: 'ic_stat_focusora',
      largeIcon: await _largeIcon,
      color: FocusOraColors.primary,
      importance: style.isSilent ? Importance.low : Importance.high,
      priority: style.isSilent ? Priority.low : Priority.high,
      playSound: style.hasSound,
      enableVibration: style.hasVibration,
      silent: style.isSilent,
      actions: content.actions
          .map(
            (action) => AndroidNotificationAction(
              action.id,
              action.label,
              showsUserInterface: true,
              cancelNotification: false,
            ),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<void> showCompletion({
    required FocusSessionState session,
    required FocusSessionEndAlertStyle endAlertStyle,
  }) async {
    if (!_isAndroid) return;
    _throwIfInitializationFailed();
    if (!_initialized) {
      throw StateError('Notification service has not been initialized.');
    }
    if (!await areNotificationsEnabled()) {
      throw StateError('POST_NOTIFICATIONS permission is not granted.');
    }

    final content = FocusSessionNotificationCopy.completion(session);
    await _plugin.show(
      id: _notificationId,
      title: content.title,
      body: content.body,
      notificationDetails: NotificationDetails(
        android: await _completionDetails(content, endAlertStyle),
      ),
      payload: _payload,
    );
  }

  @override
  Future<void> cancelCompletion() async {
    if (!_isAndroid || !_initialized) return;
    await _plugin.cancel(id: _notificationId);
  }
}
