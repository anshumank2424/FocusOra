import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:focusora/features/focus/data/sqlite_focus_session_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  test('real v3 to v4 onUpgrade preserves existing history and active session',
      () async {
    final directory = await Directory.systemTemp.createTemp(
      'focusora_v3_v4_migration_',
    );
    addTearDown(() => directory.delete(recursive: true));
    final databasePath = p.join(directory.path, 'focusora.db');

    final legacyDatabase = await databaseFactoryFfi.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: (database, version) async {
          await database.execute('''
            CREATE TABLE completed_focus_sessions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              mode TEXT NOT NULL,
              started_at_ms INTEGER NOT NULL,
              completed_at_ms INTEGER NOT NULL,
              duration_seconds INTEGER NOT NULL CHECK(duration_seconds >= 0),
              target_duration_seconds INTEGER NOT NULL
                CHECK(target_duration_seconds >= 0),
              task_id INTEGER,
              task_title TEXT,
              task_category TEXT,
              note TEXT
            )
          ''');
          await database.execute('''
            CREATE INDEX completed_focus_sessions_completed_at
            ON completed_focus_sessions(completed_at_ms DESC)
          ''');
          await database.execute('''
            CREATE TABLE active_focus_session (
              id INTEGER PRIMARY KEY CHECK(id = 1),
              mode TEXT NOT NULL,
              duration_seconds INTEGER NOT NULL,
              remaining_seconds INTEGER NOT NULL,
              elapsed_seconds INTEGER NOT NULL,
              is_running INTEGER NOT NULL,
              session_started_at_ms INTEGER,
              run_started_at_ms INTEGER,
              countdown_ends_at_ms INTEGER,
              task_id INTEGER,
              task_title TEXT,
              task_category TEXT,
              note TEXT
            )
          ''');
          await database.execute('''
            CREATE TABLE focus_tasks (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              title TEXT NOT NULL,
              category TEXT NOT NULL,
              estimated_minutes INTEGER NOT NULL
                CHECK(estimated_minutes BETWEEN 1 AND 600),
              day_key TEXT NOT NULL,
              is_completed INTEGER NOT NULL DEFAULT 0,
              planned_at_ms INTEGER,
              created_at_ms INTEGER NOT NULL,
              updated_at_ms INTEGER NOT NULL
            )
          ''');
          await database.execute('''
            CREATE INDEX focus_tasks_day_key
            ON focus_tasks(
              day_key, is_completed, planned_at_ms, created_at_ms
            )
          ''');
        },
      ),
    );

    final startedAt = DateTime.utc(2026, 12, 25, 8);
    final completedAt = startedAt.add(const Duration(minutes: 25));
    await legacyDatabase.insert('completed_focus_sessions', <String, Object?>{
      'id': 7,
      'mode': 'pomodoro',
      'started_at_ms': startedAt.millisecondsSinceEpoch,
      'completed_at_ms': completedAt.millisecondsSinceEpoch,
      'duration_seconds': 25 * 60,
      'target_duration_seconds': 25 * 60,
      'task_id': 41,
      'task_title': 'Math practice',
      'task_category': 'Study',
      'note': 'saved before v4',
    });
    await legacyDatabase.insert('active_focus_session', <String, Object?>{
      'id': 1,
      'mode': 'pomodoro',
      'duration_seconds': 25 * 60,
      'remaining_seconds': 15 * 60,
      'elapsed_seconds': 10 * 60,
      'is_running': 0,
      'session_started_at_ms': startedAt.millisecondsSinceEpoch,
      'run_started_at_ms': null,
      'countdown_ends_at_ms': null,
      'task_id': 41,
      'task_title': 'Math practice',
      'task_category': 'Study',
      'note': 'active v3 session',
    });
    await legacyDatabase.close();

    // This opens the v3 file at version 4 and runs the repository's real
    // onUpgrade callback, including migrateFocusJourneyV3ToV4.
    final repository = await SqliteFocusSessionRepository.open(
      databasePathOverride: databasePath,
    );

    final history = await repository.getAllCompletedSessions();
    expect(history, hasLength(1));
    expect(history.single.id, 7);
    expect(history.single.durationSeconds, 25 * 60);
    expect(history.single.targetDurationSeconds, 25 * 60);
    expect(history.single.taskId, 41);
    expect(history.single.taskTitle, 'Math practice');
    expect(history.single.note, 'saved before v4');

    final active = await repository.getActiveSnapshot();
    expect(active, isNotNull);
    expect(active!.remainingSeconds, 15 * 60);
    expect(active.note, 'active v3 session');

    // This query succeeds only if the new v4 table was created by onUpgrade.
    expect(await repository.getActiveJourneySnapshotJson(), isNull);
    await repository.close();

    final upgradedDatabase = await databaseFactoryFfi.openDatabase(databasePath);
    expect(await upgradedDatabase.getVersion(), 4);
    final v4Table = await upgradedDatabase.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      <Object?>['focus_journey_state'],
    );
    expect(v4Table, hasLength(1));
    await upgradedDatabase.close();
  });
}
