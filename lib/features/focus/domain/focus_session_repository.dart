import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'focus_session_models.dart';

abstract interface class FocusSessionRepository {
  Future<FocusSessionSnapshot?> getActiveSnapshot();

  Future<void> saveActiveSnapshot(FocusSessionSnapshot snapshot);

  Future<void> clearActiveSnapshot();

  /// Saves the completed record and removes the active snapshot atomically.
  Future<void> completeSession(FocusSessionRecord record);

  Future<List<FocusSessionRecord>> getRecentSessions({int limit = 50});
}

class InMemoryFocusSessionRepository implements FocusSessionRepository {
  FocusSessionSnapshot? _activeSnapshot;
  final List<FocusSessionRecord> _records = <FocusSessionRecord>[];
  int _nextId = 1;

  @override
  Future<FocusSessionSnapshot?> getActiveSnapshot() async => _activeSnapshot;

  @override
  Future<void> saveActiveSnapshot(FocusSessionSnapshot snapshot) async {
    _activeSnapshot = snapshot;
  }

  @override
  Future<void> clearActiveSnapshot() async {
    _activeSnapshot = null;
  }

  @override
  Future<void> completeSession(FocusSessionRecord record) async {
    _records.add(
      FocusSessionRecord(
        id: _nextId++,
        mode: record.mode,
        startedAtUtc: record.startedAtUtc,
        completedAtUtc: record.completedAtUtc,
        durationSeconds: record.durationSeconds,
        targetDurationSeconds: record.targetDurationSeconds,
      ),
    );
    _activeSnapshot = null;
  }

  @override
  Future<List<FocusSessionRecord>> getRecentSessions({int limit = 50}) async {
    final sorted = List<FocusSessionRecord>.of(_records)
      ..sort((a, b) => b.completedAtUtc.compareTo(a.completedAtUtc));
    return sorted.take(limit.clamp(1, 500).toInt()).toList(growable: false);
  }
}

final focusSessionRepositoryProvider = Provider<FocusSessionRepository>(
  (ref) => InMemoryFocusSessionRepository(),
);

final storageWarningProvider = Provider<String?>((ref) => null);

final recentFocusSessionsProvider =
    FutureProvider.autoDispose<List<FocusSessionRecord>>((ref) {
  return ref.watch(focusSessionRepositoryProvider).getRecentSessions();
});
