import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/theme/focusora_colors.dart';
import '../application/focus_session_controller.dart';
import '../application/focus_session_notification_content.dart';
import '../application/focus_session_notification_decoration.dart';
import '../application/focus_session_notification_service.dart';
import '../application/session_action_handler.dart';
import '../domain/focus_session_repository.dart';
import 'sqlite_focus_session_repository.dart';

class FlutterLocalFocusSessionNotificationService
    implements FocusSessionNotificationService, SessionActionNotificationService {
  static const int _notificationId = 47031;
  static const String _payload = 'focusora-active-session';
  static const String _ongoingPayloadPrefix = 'focusora-session-start:';
  static const String _permissionPromptKey =
      'focusora_notification_permission_prompted_v1';
  // Existing installs retain the old `focusora_session_complete` channel.
  // It is deliberately not deleted, reused, or modified.
  static const String _endAlertPreferenceKey = 'focusora_end_alert_style_v1';
  static const String _notificationStylePreferenceKey =
      'focusora_notification_style_v1';
  static const String _bigTimerActiveKey = 'focusora_big_timer_active_v1';
  static const String _bigTimerSessionStartKey =
      'focusora_big_timer_session_start_v1';
  static const String _bigTimerProgressStartKey =
      'focusora_big_timer_progress_start_v1';
  static const String _bigTimerEndKey = 'focusora_big_timer_end_v1';
  static const String _bigTimerExpectedTitleKey =
      'focusora_big_timer_expected_title_v1';
  static const String _bigTimerExpectedBodyKey =
      'focusora_big_timer_expected_body_v1';
  static const String _bigTimerLabelKey = 'focusora_big_timer_label_v1';
  static const String _ongoingChannelId = 'focusora_ongoing_session';
  static const MethodChannel _notificationSettingsChannel = MethodChannel(
    'com.anshumank.focusora/notification_settings',
  );
  static const MethodChannel _bigTimerChannel = MethodChannel(
    'com.anshumank.focusora/big_timer_notification',
  );

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  bool _initialized = false;
  FocusSessionEndAlertStyle _endAlertStyle =
      FocusSessionEndAlertStyle.defaultStyle;
  FocusSessionNotificationStyle _notificationStyle =
      FocusSessionNotificationStyle.defaultStyle;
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
        onDidReceiveBackgroundNotificationResponse:
            focusOraNotificationActionBackground,
      );

      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      final launchResponse = launchDetails?.notificationResponse;
      if (launchDetails?.didNotificationLaunchApp == true &&
          _isKnownPayload(launchResponse?.payload)) {
        _pendingNotificationResponse = launchResponse;
      }
      _initialized = true;
      await _restoreEndAlertStyle();
      await _restoreNotificationStyle();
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

  Future<void> _restoreNotificationStyle() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      _notificationStyle = FocusSessionNotificationStyle.fromPreferenceValue(
        preferences.getString(_notificationStylePreferenceKey),
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra notification style preference could not be read: $error');
      debugPrintStack(stackTrace: stackTrace);
      _notificationStyle = FocusSessionNotificationStyle.defaultStyle;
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
  FocusSessionNotificationStyle get notificationStyle => _notificationStyle;

  @override
  Future<void> setNotificationStyle(FocusSessionNotificationStyle style) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _notificationStylePreferenceKey,
      style.preferenceValue,
    );
    if (!saved) {
      throw StateError('The notification style preference could not be saved.');
    }
    _notificationStyle = style;
  }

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
    if (!_isKnownPayload(response.payload)) return;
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

  String _ongoingPayload(FocusSessionState session) {
    final startedAt = session.sessionStartedAtUtc;
    if (startedAt == null) {
      throw StateError('An ongoing notification needs a session start time.');
    }
    return _ongoingPayloadPrefix +
        startedAt.toUtc().millisecondsSinceEpoch.toString();
  }

  bool _isKnownPayload(String? payload) =>
      payload == _payload ||
      (payload?.startsWith(_ongoingPayloadPrefix) ?? false);

  static DateTime? _expectedSessionStartFromPayload(String? payload) {
    if (payload == null || !payload.startsWith(_ongoingPayloadPrefix)) {
      return null;
    }
    final millis = int.tryParse(payload.substring(_ongoingPayloadPrefix.length));
    return millis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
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

  String _bigTimerLabel(FocusSessionState session) {
    final task = session.taskTitle?.trim();
    if (task != null && task.isNotEmpty) return task;
    return switch (session.mode) {
      FocusMode.pomodoro => 'Pomodoro',
      FocusMode.shortBreak => 'Short Break',
      FocusMode.longBreak => 'Long Break',
      FocusMode.deepFocus => 'Deep Focus',
      FocusMode.custom => 'Focus',
      FocusMode.stopwatch => 'Stopwatch',
    };
  }

  Future<Map<String, Object>?> _prepareBigTimerDecoration(
    FocusSessionState session,
    FocusSessionNotificationContent content,
  ) async {
    final sessionStartedAt = session.sessionStartedAtUtc;
    final deadline = session.countdownEndsAtUtc?.toUtc();
    if (sessionStartedAt == null || deadline == null || session.durationSeconds <= 0) {
      return null;
    }

    final sessionStartedAtEpochMs =
        sessionStartedAt.toUtc().millisecondsSinceEpoch;
    final endEpochMs = deadline.millisecondsSinceEpoch;
    final progressStartEpochMs =
        endEpochMs - session.durationSeconds * Duration.millisecondsPerSecond;
    final label = _bigTimerLabel(session);
    final preferences = await SharedPreferences.getInstance();

    // Deactivate any previous session before replacing its timestamp identity.
    await preferences.setBool(_bigTimerActiveKey, false);
    final saved = await Future.wait<bool>([
      preferences.setInt(_bigTimerSessionStartKey, sessionStartedAtEpochMs),
      preferences.setInt(_bigTimerProgressStartKey, progressStartEpochMs),
      preferences.setInt(_bigTimerEndKey, endEpochMs),
      preferences.setString(_bigTimerExpectedTitleKey, content.title),
      preferences.setString(_bigTimerExpectedBodyKey, content.body),
      preferences.setString(_bigTimerLabelKey, label),
    ]);
    if (saved.any((value) => !value)) {
      throw StateError('Big timer progress identity could not be saved.');
    }
    if (!await preferences.setBool(_bigTimerActiveKey, true)) {
      throw StateError('Big timer active state could not be saved.');
    }

    return <String, Object>{
      'notificationId': _notificationId,
      'sessionStartedAtEpochMs': sessionStartedAtEpochMs,
      'progressStartEpochMs': progressStartEpochMs,
      'endEpochMs': endEpochMs,
      'expectedTitle': content.title,
      'expectedBody': content.body,
      'label': label,
    };
  }

  Future<void> _decorateBigTimerCountdown(
    Map<String, Object> request,
  ) async {
    try {
      final decorated = await _bigTimerChannel.invokeMethod<bool>(
        'decorateCountdown',
        request,
      );
      if (decorated != true) {
        throw StateError('Android Big timer decoration was unavailable.');
      }
    } on MissingPluginException {
      // The notification-action engine has no Activity MethodChannel.
      // FocusOraApplication observes the same active-state preference and
      // decorates the plugin's Simple post natively after it becomes active.
      debugPrint('FocusOra Big timer decoration deferred to the native Application observer.');
    }
  }

  Future<void> _deactivateBigTimerProgress() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_bigTimerActiveKey, false);
      // FocusOraApplication observes this exact legacy SharedPreferences key
      // and cancels the AlarmManager PendingIntent, including from the
      // flutter_local_notifications background action engine.
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not deactivate Big timer progress: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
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
    final details = NotificationDetails(
      android: await _ongoingDetails(
        session: session,
        paused: false,
        content: content,
      ),
    );

    Map<String, Object>? decorationRequest;
    if (_notificationStyle == FocusSessionNotificationStyle.bigTimer &&
        session.mode.isCountdown) {
      try {
        decorationRequest = await _prepareBigTimerDecoration(session, content);
      } catch (error, stackTrace) {
        debugPrint('FocusOra could not prepare Big timer decoration: $error');
        debugPrintStack(stackTrace: stackTrace);
        await _deactivateBigTimerProgress();
      }
    } else {
      await _deactivateBigTimerProgress();
    }

    var decorated = false;
    try {
      decorated = await postSimpleThenDecorate(
        postSimple: () => _plugin.show(
          id: _notificationId,
          title: content.title,
          body: content.body,
          notificationDetails: details,
          payload: _ongoingPayload(session),
        ),
        shouldDecorate: decorationRequest != null,
        decorate: () => _decorateBigTimerCountdown(decorationRequest!),
        onDecorationError: (error, stackTrace) {
          debugPrint(
            'FocusOra Big timer decoration failed; Simple notification retained: $error',
          );
          debugPrintStack(stackTrace: stackTrace);
        },
      );
    } catch (_) {
      await _deactivateBigTimerProgress();
      rethrow;
    }

    if (!decorated && decorationRequest != null) {
      await _deactivateBigTimerProgress();
    }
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

    await _deactivateBigTimerProgress();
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
      payload: _ongoingPayload(session),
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

    await _deactivateBigTimerProgress();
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
  Future<void> cancelActionNotifications() => cancelCompletion();

  @override
  Future<void> postRunningSession(FocusSessionState session) =>
      showOngoingSession(session: session);

  @override
  Future<void> postPausedSession(FocusSessionState session) =>
      showPausedSession(session: session);

  @override
  Future<void> postCompletedSession(FocusSessionState session) =>
      showCompletion(session: session, endAlertStyle: endAlertStyle);

  @override
  Future<void> scheduleActionEndAlert(FocusSessionState session) async {
    final deadline = session.countdownEndsAtUtc;
    if (!session.mode.isCountdown || deadline == null) return;
    await scheduleCompletion(
      session: session,
      endsAtUtc: deadline,
      endAlertStyle: endAlertStyle,
    );
  }

  @override
  Future<void> cancelCompletion() async {
    if (!_isAndroid) return;
    await _deactivateBigTimerProgress();
    if (!_initialized) return;
    await _plugin.cancel(id: _notificationId);
  }
}


@pragma('vm:entry-point')
void focusOraNotificationActionBackground(
  NotificationResponse response,
) {
  DartPluginRegistrant.ensureInitialized();
  unawaited(handleFocusOraNotificationActionInBackground(
    actionId: response.actionId,
    payload: response.payload,
  ));
}

@visibleForTesting
Future<void> handleFocusOraNotificationActionInBackground({
  required String? actionId,
  required String? payload,
  Future<FocusSessionRepository> Function()? openRepository,
  FlutterLocalFocusSessionNotificationService Function()? createNotifications,
  SessionActionClock? clock,
}) async {
  if (actionId != focusSessionPauseActionId &&
      actionId != focusSessionResumeActionId &&
      actionId != focusSessionStopActionId) {
    return;
  }

  try {
    // sqflite shares its native handle by path across Flutter engines. This
    // callback borrows the process-wide handle and must never close it.
    final repository = openRepository == null
        ? await SqliteFocusSessionRepository.open()
        : await openRepository();
    final notificationService =
        (createNotifications ?? FlutterLocalFocusSessionNotificationService.new)();
    await notificationService.initialize();
    final handler = SessionActionHandler(
      repository: repository,
      notifications: notificationService,
      clock: clock,
    );
    final expectedStart =
        FlutterLocalFocusSessionNotificationService
            ._expectedSessionStartFromPayload(payload);

    if (expectedStart == null) {
      // An old notification without a session token cannot safely mutate
      // persisted state. Rebuild the current notification instead.
      await handler.restoreNotifications();
      return;
    }

    switch (actionId) {
      case focusSessionPauseActionId:
        await handler.pause(expectedSessionStartedAtUtc: expectedStart);
        break;
      case focusSessionResumeActionId:
        await handler.resume(expectedSessionStartedAtUtc: expectedStart);
        break;
      case focusSessionStopActionId:
        await handler.stop(expectedSessionStartedAtUtc: expectedStart);
        break;
    }
  } catch (error, stackTrace) {
    debugPrint('FocusOra background notification action failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}
