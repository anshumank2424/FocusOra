import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../application/focus_session_controller.dart';
import '../application/focus_session_notification_service.dart';

class FlutterLocalFocusSessionNotificationService
    implements FocusSessionNotificationService {
  static const int _notificationId = 47031;
  static const String _payload = 'focusora-active-session';
  static const String _permissionPromptKey =
      'focusora_notification_permission_prompted_v1';
  static const String _channelId = 'focusora_session_complete';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  bool _initialized = false;
  bool _pendingNotificationTap = false;
  void Function()? _tapHandler;

  @override
  Future<void> initialize() async {
    if (!_isAndroid) return;

    tz_data.initializeTimeZones();
    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    _pendingNotificationTap =
        launchDetails?.didNotificationLaunchApp == true &&
        launchDetails?.notificationResponse?.payload == _payload;
    _initialized = true;
    _dispatchPendingTap();
  }

  @override
  void setNotificationTapHandler(void Function()? handler) {
    _tapHandler = handler;
    _dispatchPendingTap();
  }

  void _onNotificationResponse(NotificationResponse response) {
    if (response.payload != _payload) return;
    _pendingNotificationTap = true;
    _dispatchPendingTap();
  }

  void _dispatchPendingTap() {
    final handler = _tapHandler;
    if (!_pendingNotificationTap || handler == null) return;
    _pendingNotificationTap = false;
    scheduleMicrotask(handler);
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
    try {
      final preferences = await SharedPreferences.getInstance();
      return !(preferences.getBool(_permissionPromptKey) ?? false);
    } catch (error, stackTrace) {
      debugPrint('FocusOra notification permission state is unavailable: $error');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  @override
  Future<bool> requestNotificationPermission() async {
    if (!_isAndroid || !_initialized) return false;
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_permissionPromptKey, true);
      final granted = await _android?.requestNotificationsPermission();
      return granted ?? await areNotificationsEnabled();
    } catch (error, stackTrace) {
      debugPrint('FocusOra notification permission request failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      return false;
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
  Future<void> scheduleCompletion({
    required FocusMode mode,
    required DateTime endsAtUtc,
  }) async {
    if (!_isAndroid || !_initialized) return;
    final android = _android;
    if (android == null) return;
    if (!await areNotificationsEnabled()) return;

    final deadline = endsAtUtc.toUtc();
    if (!deadline.isAfter(DateTime.now().toUtc())) return;

    final exactAllowed =
        await android.canScheduleExactNotifications() ?? false;
    final scheduleMode = exactAllowed
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final notificationDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        'Session alerts',
        channelDescription: 'Alerts when a FocusOra countdown ends.',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    final scheduledDate = tz.TZDateTime.from(deadline, tz.UTC);

    try {
      await _plugin.zonedSchedule(
        id: _notificationId,
        title: 'FocusOra',
        body: _messageFor(mode),
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: scheduleMode,
        payload: _payload,
      );
    } on PlatformException catch (error, stackTrace) {
      if (!exactAllowed) rethrow;
      debugPrint('FocusOra exact notification scheduling failed; using inexact: $error');
      debugPrintStack(stackTrace: stackTrace);
      await _plugin.zonedSchedule(
        id: _notificationId,
        title: 'FocusOra',
        body: _messageFor(mode),
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: _payload,
      );
    }
  }

  String _messageFor(FocusMode mode) {
    if (mode.isBreak) {
      return 'Break complete. Return to focus when ready.';
    }
    if (mode == FocusMode.pomodoro) {
      return 'Focus block complete. Take a short reset.';
    }
    return 'Session complete.';
  }

  @override
  Future<void> cancelCompletion() async {
    if (!_isAndroid || !_initialized) return;
    await _plugin.cancel(id: _notificationId);
  }
}
