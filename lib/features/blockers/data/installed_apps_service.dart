import 'package:flutter/services.dart';

import '../domain/installed_app.dart';

class AppBlockingService {
  static const MethodChannel _channel =
      MethodChannel('com.focusora/app_blocking');

  Future<List<InstalledApp>> getLaunchableApps() async {
    final rawApps =
        await _channel.invokeListMethod<dynamic>('getLaunchableApps');

    final apps = <InstalledApp>[];
    for (final rawApp in rawApps ?? const <dynamic>[]) {
      if (rawApp is! Map) continue;

      final packageName = rawApp['packageName'];
      final label = rawApp['label'];
      if (packageName is! String ||
          packageName.isEmpty ||
          label is! String ||
          label.trim().isEmpty) {
        continue;
      }

      apps.add(
        InstalledApp(
          packageName: packageName,
          label: label.trim(),
        ),
      );
    }

    apps.sort(
      (a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()),
    );
    return apps;
  }

  Future<bool> isAccessibilityServiceEnabled() async {
    return await _channel.invokeMethod<bool>(
          'isAccessibilityServiceEnabled',
        ) ??
        false;
  }

  Future<void> openAccessibilitySettings() async {
    await _channel.invokeMethod<bool>('openAccessibilitySettings');
  }

  Future<void> saveConsent(bool accepted) async {
    await _channel.invokeMethod<bool>(
      'saveBlockingConsent',
      <String, Object>{'accepted': accepted},
    );
  }

  Future<void> setBlockedPackages(Iterable<String> packageNames) async {
    await _channel.invokeMethod<bool>(
      'setBlockedPackages',
      <String, Object>{
        'packageNames': packageNames.toList(growable: false),
      },
    );
  }

  Future<void> setFocusSessionActive(
    bool active, {
    DateTime? countdownEndsAtUtc,
  }) async {
    final arguments = <String, Object>{'active': active};
    if (active && countdownEndsAtUtc != null) {
      arguments['endsAtEpochMillis'] =
          countdownEndsAtUtc.toUtc().millisecondsSinceEpoch;
    }
    await _channel.invokeMethod<bool>('setFocusSessionActive', arguments);
  }

  Future<void> syncFocusSessionActive(
    bool active, {
    DateTime? countdownEndsAtUtc,
  }) async {
    final arguments = <String, Object>{'active': active};
    if (active && countdownEndsAtUtc != null) {
      arguments['endsAtEpochMillis'] =
          countdownEndsAtUtc.toUtc().millisecondsSinceEpoch;
    }
    await _channel.invokeMethod<bool>('syncFocusSessionActive', arguments);
  }
}
