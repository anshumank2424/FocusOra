import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focusora/features/focus/data/local/focus_stats_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('recordSession saves full metadata and updates lifetime totals', () async {
    final startedAt = DateTime(2026, 12, 4, 10);
    final completedAt = startedAt.add(const Duration(minutes: 25));

    final updated = await FocusStatsStore.recordSession(
      minutes: 25,
      startedAt: startedAt,
      completedAt: completedAt,
      elapsedSeconds: 1500,
      mode: 'timer',
      subject: 'Physics',
      note: 'Current electricity PYQs',
    );

    expect(updated.completedSessions, 1);
    expect(updated.totalFocusMinutes, 25);
    expect(updated.xpPoints, 25);
    expect(updated.currentStreak, 1);

    final sessions = await FocusStatsStore.loadSessions();
    expect(sessions, hasLength(1));
    expect(sessions.single.subject, 'Physics');
    expect(sessions.single.note, 'Current electricity PYQs');
    expect(sessions.single.mode, 'timer');
    expect(sessions.single.durationMinutes, 25);
    expect(sessions.single.elapsedSeconds, 1500);
    expect(sessions.single.startedAt, startedAt);
    expect(sessions.single.completedAt, completedAt);
  });

  test('same-day completion does not increase the streak twice', () async {
    final first = DateTime(2026, 12, 4, 9);
    final afterFirst = await FocusStatsStore.recordSession(
      minutes: 25,
      startedAt: first,
      completedAt: first.add(const Duration(minutes: 25)),
    );

    final secondStart = DateTime(2026, 12, 4, 14);
    final afterSecond = await FocusStatsStore.recordSession(
      minutes: 45,
      startedAt: secondStart,
      completedAt: secondStart.add(const Duration(minutes: 45)),
    );

    expect(afterSecond.completedSessions, 2);
    expect(afterSecond.totalFocusMinutes, 70);
    expect(afterSecond.xpPoints, 70);
    expect(afterSecond.currentStreak, 1);
    expect(await FocusStatsStore.loadSessions(), hasLength(2));
  });


  test('serializes simultaneous session writes without losing totals', () async {
    final firstStart = DateTime.now().subtract(const Duration(hours: 2));
    final secondStart = firstStart.add(const Duration(minutes: 40));

    final results = await Future.wait([
      FocusStatsStore.recordSession(
        minutes: 25,
        startedAt: firstStart,
        completedAt: firstStart.add(const Duration(minutes: 25)),
      ),
      FocusStatsStore.recordSession(
        minutes: 25,
        startedAt: secondStart,
        completedAt: secondStart.add(const Duration(minutes: 25)),
      ),
    ]);

    final saved = await FocusStatsStore.load();
    expect(saved.completedSessions, 2);
    expect(saved.totalFocusMinutes, 50);
    expect(saved.xpPoints, 50);
    expect(results.last.completedSessions, 2);
    expect(await FocusStatsStore.loadSessions(), hasLength(2));
  });

  test('rejects sessions shorter than one saved minute', () async {
    await expectLater(
      FocusStatsStore.recordSession(
          minutes: 0,
      ),
      throwsArgumentError,
    );

    expect(await FocusStatsStore.loadSessions(), isEmpty);
  });

  test('keeps loading legacy aggregate totals without session records', () async {
    SharedPreferences.setMockInitialValues({
      'focus_completed_sessions': 7,
      'focus_total_minutes': 180,
      'focus_xp_points': 180,
      'focus_current_streak': 3,
    });

    final stats = await FocusStatsStore.load();
    expect(stats.completedSessions, 7);
    expect(stats.totalFocusMinutes, 180);
    expect(stats.xpPoints, 180);
    expect(await FocusStatsStore.loadSessions(), isEmpty);
  });
}
