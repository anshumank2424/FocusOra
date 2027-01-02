import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../tasks/domain/focus_task.dart';
import '../../tasks/domain/focus_task_repository.dart';
import '../domain/focus_session_models.dart';
import '../domain/focus_session_repository.dart';
import '../domain/focus_journey_repository.dart';
import 'focus_journey_schema.dart';

class SqliteFocusSessionRepository
    implements FocusSessionRepository, FocusTaskRepository, FocusJourneyRepository,
        NotificationActionTransactionRepository {
  SqliteFocusSessionRepository._(this._database);

  final Database _database;

  static Future<SqliteFocusSessionRepository> open({
    String? databasePathOverride,
  }) async {
    final databasePath = databasePathOverride ??
        p.join(await getDatabasesPath(), 'focusora.db');

    final database = await openDatabase(
      databasePath,
      version: 4,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE completed_focus_sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            mode TEXT NOT NULL,
            started_at_ms INTEGER NOT NULL,
            completed_at_ms INTEGER NOT NULL,
            duration_seconds INTEGER NOT NULL CHECK(duration_seconds >= 0),
            target_duration_seconds INTEGER NOT NULL CHECK(target_duration_seconds >= 0),
            task_id INTEGER,
            task_title TEXT,
            task_category TEXT,
            note TEXT
          )
        ''');

        await db.execute('''
          CREATE INDEX completed_focus_sessions_completed_at
          ON completed_focus_sessions(completed_at_ms DESC)
        ''');

        await db.execute('''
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

        await _createTasksTable(db);
        await db.execute(focusJourneyV4CreateTableSql);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createTasksTable(db);
        }
        if (oldVersion < 3) {
          await _addSessionMetadataColumns(db);
        }
        if (oldVersion < 4) {
          await migrateFocusJourneyV3ToV4(db);
        }
      },
    );

    return SqliteFocusSessionRepository._(database);
  }

  static Future<void> _addSessionMetadataColumns(DatabaseExecutor db) async {
    await db.execute(
      'ALTER TABLE active_focus_session ADD COLUMN task_id INTEGER',
    );
    await db.execute(
      'ALTER TABLE active_focus_session ADD COLUMN task_title TEXT',
    );
    await db.execute(
      'ALTER TABLE active_focus_session ADD COLUMN task_category TEXT',
    );
    await db.execute(
      'ALTER TABLE active_focus_session ADD COLUMN note TEXT',
    );
    await db.execute(
      'ALTER TABLE completed_focus_sessions ADD COLUMN task_id INTEGER',
    );
    await db.execute(
      'ALTER TABLE completed_focus_sessions ADD COLUMN task_title TEXT',
    );
    await db.execute(
      'ALTER TABLE completed_focus_sessions ADD COLUMN task_category TEXT',
    );
    await db.execute(
      'ALTER TABLE completed_focus_sessions ADD COLUMN note TEXT',
    );
  }

  static Future<void> _createTasksTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE focus_tasks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        estimated_minutes INTEGER NOT NULL CHECK(estimated_minutes BETWEEN 1 AND 600),
        day_key TEXT NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0,
        planned_at_ms INTEGER,
        created_at_ms INTEGER NOT NULL,
        updated_at_ms INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX focus_tasks_day_key
      ON focus_tasks(day_key, is_completed, planned_at_ms, created_at_ms)
    ''');
  }

  @override
  Future<String?> getActiveJourneySnapshotJson() async {
    final rows = await _database.query(
      'focus_journey_state',
      columns: <String>['snapshot_json'],
      where: 'id = ?',
      whereArgs: <Object>[1],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.single['snapshot_json'] as String;
  }

  @override
  Future<void> saveActiveJourneySnapshotJson(String snapshotJson) async {
    await _database.insert(
      'focus_journey_state',
      <String, Object?>{
        'id': 1,
        'snapshot_json': snapshotJson,
        'updated_at_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> clearActiveJourneySnapshot() async {
    await _database.delete(
      'focus_journey_state',
      where: 'id = ?',
      whereArgs: <Object>[1],
    );
  }

  @override
  Future<bool> commitNotificationAction({
    required FocusSessionSnapshot expected,
    FocusSessionSnapshot? next,
    FocusSessionRecord? completed,
    required String Function(String) updateJourney,
  }) {
    return _database.transaction<bool>((transaction) async {
      final rows = await transaction.query('active_focus_session',
          where: 'id = ?', whereArgs: <Object>[1], limit: 1);
      if (rows.isEmpty ||
          !_sameFocusSessionSnapshot(
              FocusSessionSnapshot.fromDatabaseMap(rows.single), expected)) {
        return false;
      }
      if (completed != null) {
        await transaction.insert('completed_focus_sessions', completed.toDatabaseMap());
      }
      if (next == null) {
        await transaction.delete('active_focus_session', where: 'id = ?', whereArgs: <Object>[1]);
      } else {
        await transaction.insert('active_focus_session',
            <String, Object?>{'id': 1, ...next.toDatabaseMap()},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      final journeys = await transaction.query('focus_journey_state',
          columns: <String>['snapshot_json'], where: 'id = ?', whereArgs: <Object>[1]);
      if (journeys.isNotEmpty) {
        final json = journeys.single['snapshot_json'] as String;
        final updated = updateJourney(json);
        if (updated != json) {
          await transaction.update('focus_journey_state', <String, Object?>{
            'snapshot_json': updated,
            'updated_at_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
          }, where: 'id = ?', whereArgs: <Object>[1]);
        }
      }
      return true;
    });
  }

  @override
  Future<FocusSessionSnapshot?> getActiveSnapshot() async {
    final rows = await _database.query(
      'active_focus_session',
      where: 'id = ?',
      whereArgs: <Object?>[1],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return FocusSessionSnapshot.fromDatabaseMap(rows.single);
  }

  @override
  Future<void> saveActiveSnapshot(FocusSessionSnapshot snapshot) async {
    await _database.insert(
      'active_focus_session',
      <String, Object?>{'id': 1, ...snapshot.toDatabaseMap()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> clearActiveSnapshot() async {
    await _database.delete('active_focus_session');
  }

  @override
  Future<void> completeSession(FocusSessionRecord record) async {
    await _database.transaction((transaction) async {
      await transaction.insert(
        'completed_focus_sessions',
        record.toDatabaseMap(),
      );
      await transaction.delete('active_focus_session');
    });
  }

  @override
  Future<bool> saveActiveSnapshotIfCurrent(
    FocusSessionSnapshot snapshot,
    FocusSessionSnapshot expectedSnapshot,
  ) async {
    return _database.transaction<bool>((transaction) async {
      final rows = await transaction.query(
        'active_focus_session',
        where: 'id = ?',
        whereArgs: <Object?>[1],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final stored = FocusSessionSnapshot.fromDatabaseMap(rows.single);
      if (!_sameFocusSessionSnapshot(stored, expectedSnapshot)) return false;
      await transaction.insert(
        'active_focus_session',
        <String, Object?>{'id': 1, ...snapshot.toDatabaseMap()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return true;
    });
  }

  @override
  Future<bool> clearActiveSnapshotIfCurrent(
    FocusSessionSnapshot expectedSnapshot,
  ) async {
    return _database.transaction<bool>((transaction) async {
      final rows = await transaction.query(
        'active_focus_session',
        where: 'id = ?',
        whereArgs: <Object?>[1],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final stored = FocusSessionSnapshot.fromDatabaseMap(rows.single);
      if (!_sameFocusSessionSnapshot(stored, expectedSnapshot)) return false;
      await transaction.delete(
        'active_focus_session',
        where: 'id = ?',
        whereArgs: <Object?>[1],
      );
      return true;
    });
  }

  @override
  Future<bool> completeActiveSessionIfCurrent(
    FocusSessionRecord record,
    FocusSessionSnapshot expectedSnapshot,
  ) async {
    return _database.transaction<bool>((transaction) async {
      final rows = await transaction.query(
        'active_focus_session',
        where: 'id = ?',
        whereArgs: <Object?>[1],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final stored = FocusSessionSnapshot.fromDatabaseMap(rows.single);
      if (!_sameFocusSessionSnapshot(stored, expectedSnapshot)) return false;
      await transaction.insert(
        'completed_focus_sessions',
        record.toDatabaseMap(),
      );
      await transaction.delete(
        'active_focus_session',
        where: 'id = ?',
        whereArgs: <Object?>[1],
      );
      return true;
    });
  }


  @override
  Future<List<FocusSessionRecord>> getRecentSessions({int limit = 50}) async {
    final safeLimit = limit.clamp(1, 500).toInt();
    final rows = await _database.query(
      'completed_focus_sessions',
      orderBy: 'completed_at_ms DESC, id DESC',
      limit: safeLimit,
    );
    return rows
        .map(FocusSessionRecord.fromDatabaseMap)
        .toList(growable: false);
  }

  @override
  Future<List<FocusSessionRecord>> getAllCompletedSessions() async {
    final rows = await _database.query(
      'completed_focus_sessions',
      orderBy: 'completed_at_ms DESC, id DESC',
    );
    return rows
        .map(FocusSessionRecord.fromDatabaseMap)
        .toList(growable: false);
  }

  @override
  Future<List<FocusSessionRecord>> getSessionsBetween({
    required DateTime startUtc,
    required DateTime endUtc,
  }) async {
    final rows = await _database.query(
      'completed_focus_sessions',
      where: 'completed_at_ms >= ? AND completed_at_ms < ?',
      whereArgs: <Object?>[
        startUtc.toUtc().millisecondsSinceEpoch,
        endUtc.toUtc().millisecondsSinceEpoch,
      ],
      orderBy: 'completed_at_ms ASC, id ASC',
    );
    return rows
        .map(FocusSessionRecord.fromDatabaseMap)
        .toList(growable: false);
  }

  @override
  Future<List<FocusTask>> getTasksForDay(DateTime localDay) async {
    final rows = await _database.query(
      'focus_tasks',
      where: 'day_key = ?',
      whereArgs: <Object?>[FocusTask.dayKeyFor(localDay)],
      orderBy: 'is_completed ASC, planned_at_ms IS NULL ASC, planned_at_ms ASC, created_at_ms ASC',
    );
    return rows.map(FocusTask.fromDatabaseMap).toList(growable: false);
  }

  @override
  Future<int> createTask(FocusTask task) async {
    final now = DateTime.now().toUtc();
    return _database.insert(
      'focus_tasks',
      <String, Object?>{
        ...task.toDatabaseMap(),
        'created_at_ms': now.millisecondsSinceEpoch,
        'updated_at_ms': now.millisecondsSinceEpoch,
      }..remove('id'),
    );
  }

  @override
  Future<void> updateTask(FocusTask task) async {
    final id = task.id;
    if (id == null) return;
    final updated = task.copyWith(updatedAtUtc: DateTime.now().toUtc());
    await _database.update(
      'focus_tasks',
      updated.toDatabaseMap()..remove('id'),
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  @override
  Future<void> deleteTask(int id) async {
    await _database.delete(
      'focus_tasks',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<void> close() => _database.close();
}

bool _sameFocusSessionSnapshot(
  FocusSessionSnapshot actual,
  FocusSessionSnapshot expected,
) {
  final actualValues = actual.toDatabaseMap();
  final expectedValues = expected.toDatabaseMap();
  return expectedValues.entries.every(
    (entry) => actualValues[entry.key] == entry.value,
  );
}
