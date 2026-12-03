import 'package:flutter/services.dart';

import '../domain/installed_app.dart';

class InstalledAppsService {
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
}
