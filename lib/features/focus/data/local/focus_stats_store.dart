import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import 'package:shared_preferences/shared_preferences.dart';

import '../models/focus_session.dart';

class FocusStats {
  const FocusStats({
    required this.completedSessions,
    required this.totalFocusMinutes,
    required this.xpPoints,
    required this.currentStreak,
  });

  const FocusStats.empty()
      : completedSessions = 0,
        totalFocusMinutes = 0,
        xpPoints = 0,
        currentStreak = 0;

  final int completedSessions;
  final int totalFocusMinutes;
  final int xpPoints;
  final int currentStreak;
}

class FocusStatsStore {
  FocusStatsStore._();

  static const _completedSessionsKey = 'focus_completed_sessions';
  static const _totalFocusMinutesKey = 'focus_total_minutes';
  static const _xpPointsKey = 'focus_xp_points';
  static const _currentStreakKey = 'focus_current_streak';
  static const _lastCompletedDayKey = 'focus_last_completed_day';
  static const _sessionRecordsKey = 'focus_session_records_v1';
  static const int maxSavedSessions = 2000;
  static Future<void> _writeQueue = Future<void>.value();

  static Future<FocusStats> load() async {
    final preferences = await SharedPreferences.getInstance();

    final now = DateTime.now();
    final today = _dayKey(now);
    final yesterday = _dayKey(
      DateTime(now.year, now.month, now.day)
          .subtract(const Duration(days: 1)),
    );
    final lastCompletedDay = preferences.getString(_lastCompletedDayKey);
    final savedStreak = preferences.getInt(_currentStreakKey) ?? 0;
    final currentStreak =
        lastCompletedDay == today || lastCompletedDay == yesterday
            ? savedStreak
            : 0;

    return FocusStats(
      completedSessions: preferences.getInt(_completedSessionsKey) ?? 0,
      totalFocusMinutes: preferences.getInt(_totalFocusMinutesKey) ?? 0,
      xpPoints: preferences.getInt(_xpPointsKey) ?? 0,
      currentStreak: currentStreak,
    );
  }

  static Future<List<FocusSession>> loadSessions({
    int limit = 100,
  }) async {
    if (limit < 1) return const [];

    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_sessionRecordsKey);
    if (raw == null || raw.isEmpty) return const [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];

      final sessions = <FocusSession>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        try {
          sessions.add(
            FocusSession.fromJson(Map<String, Object?>.from(item)),
          );
        } on FormatException {
          // Skip a malformed record without losing the rest of the history.
        }
      }

      sessions.sort((a, b) => b.completedAt.compareTo(a.completedAt));
      return List<FocusSession>.unmodifiable(sessions.take(limit));
    } on FormatException {
      return const [];
    }
  }

  static Future<FocusStats> recordSession({
    required int minutes,
    DateTime? startedAt,
    DateTime? completedAt,
    int? elapsedSeconds,
    String mode = 'timer',
    String subject = 'Self Study',
    String note = '',
  }) {
    final completer = Completer<FocusStats>();

    // Serialize local writes so two active focus screens cannot overwrite each
    // other's session, XP, streak, or lifetime totals.
    if (kDebugMode) debugPrint('FocusOra store: write queued.');
    _writeQueue = _writeQueue.then((_) async {
      if (kDebugMode) debugPrint('FocusOra store: write started.');
      try {
        final result = await _writeSession(
          minutes: minutes,
          startedAt: startedAt,
          completedAt: completedAt,
          elapsedSeconds: elapsedSeconds,
          mode: mode,
          subject: subject,
          note: note,
        );
        if (kDebugMode) debugPrint('FocusOra store: write completed.');
        completer.complete(result);
      } catch (error, stackTrace) {
        if (kDebugMode) {
          debugPrint('FocusOra store: write failed (${error.runtimeType}).');
        }
        completer.completeError(error, stackTrace);
      }
    });

    return completer.future;
  }

  static Future<FocusStats> _writeSession({
    required int minutes,
    DateTime? startedAt,
    DateTime? completedAt,
    int? elapsedSeconds,
    required String mode,
    required String subject,
    required String note,
  }) async {
    if (minutes < 1) {
      throw ArgumentError.value(
        minutes,
        'minutes',
        'A saved focus session must be at least one minute.',
      );
    }

    final preferences = await SharedPreferences.getInstance();
    final now = completedAt ?? DateTime.now();
    final start = startedAt ?? now.subtract(Duration(minutes: minutes));
    final safeElapsedSeconds = elapsedSeconds ?? minutes * 60;

    if (safeElapsedSeconds < 1 || now.isBefore(start)) {
      throw ArgumentError('The saved focus session has an invalid time range.');
    }

    final oldRaw = preferences.getString(_sessionRecordsKey);
    final records = <Map<String, Object?>>[];
    if (oldRaw != null && oldRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(oldRaw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              records.add(Map<String, Object?>.from(item));
            }
          }
        }
      } on FormatException {
        // Preserve the ability to save new records if the history blob is bad.
      }
    }

    final session = FocusSession(
      id: '${now.microsecondsSinceEpoch}-${records.length}',
      mode: mode,
      subject: subject,
      note: note,
      durationMinutes: minutes,
      elapsedSeconds: safeElapsedSeconds,
      startedAt: start,
      completedAt: now,
    );
    records.add(session.toJson());
    if (records.length > maxSavedSessions) {
      records.removeRange(0, records.length - maxSavedSessions);
    }

    final recordsSaved = await preferences.setString(
      _sessionRecordsKey,
      jsonEncode(records),
    );
    if (!recordsSaved) {
      throw StateError('Could not save the focus session record.');
    }

    final today = _dayKey(now);
    final yesterday = _dayKey(
      DateTime(now.year, now.month, now.day)
          .subtract(const Duration(days: 1)),
    );
    final lastCompletedDay = preferences.getString(_lastCompletedDayKey);
    final savedStreak = preferences.getInt(_currentStreakKey) ?? 0;

    final nextStreak = lastCompletedDay == today
        ? savedStreak
        : lastCompletedDay == yesterday
            ? savedStreak + 1
            : 1;

    final updated = FocusStats(
      completedSessions:
          (preferences.getInt(_completedSessionsKey) ?? 0) + 1,
      totalFocusMinutes:
          (preferences.getInt(_totalFocusMinutesKey) ?? 0) + minutes,
      xpPoints: (preferences.getInt(_xpPointsKey) ?? 0) + minutes,
      currentStreak: nextStreak,
    );

    await preferences.setInt(_completedSessionsKey, updated.completedSessions);
    await preferences.setInt(_totalFocusMinutesKey, updated.totalFocusMinutes);
    await preferences.setInt(_xpPointsKey, updated.xpPoints);
    await preferences.setInt(_currentStreakKey, updated.currentStreak);
    await preferences.setString(_lastCompletedDayKey, today);

    return updated;
  }

  static String _dayKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}
