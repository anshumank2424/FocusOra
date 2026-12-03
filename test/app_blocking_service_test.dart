import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/blockers/data/installed_apps_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.focusora/app_blocking');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('passes an absolute countdown deadline when starting app blocking',
      () async {
    final deadline = DateTime.utc(2026, 12, 3, 12, 34, 56, 789);

    await AppBlockingService().setFocusSessionActive(
      true,
      countdownEndsAtUtc: deadline,
    );

    expect(calls, hasLength(1));
    expect(calls.single.method, 'setFocusSessionActive');
    expect(calls.single.arguments, <String, Object>{
      'active': true,
      'endsAtEpochMillis': deadline.millisecondsSinceEpoch,
    });
  });

  test('does not attach a deadline to an open-ended stopwatch', () async {
    await AppBlockingService().setFocusSessionActive(true);

    expect(calls.single.method, 'setFocusSessionActive');
    expect(calls.single.arguments, <String, Object>{'active': true});
  });

  test('preserves the countdown deadline when syncing after settings return',
      () async {
    final deadline = DateTime.utc(2026, 12, 3, 13, 0);

    await AppBlockingService().syncFocusSessionActive(
      true,
      countdownEndsAtUtc: deadline,
    );

    expect(calls.single.method, 'syncFocusSessionActive');
    expect(calls.single.arguments, <String, Object>{
      'active': true,
      'endsAtEpochMillis': deadline.millisecondsSinceEpoch,
    });
  });
}
