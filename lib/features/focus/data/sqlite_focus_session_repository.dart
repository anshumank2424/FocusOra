import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/focus_session_models.dart';
import '../domain/focus_session_repository.dart';

class SqliteFocusSessionRepository implements FocusSessionRepository {
  SqliteFocusSessionRepository._(this._database);

  final Database _database;

  static Future<SqliteFocusSessionRepository> open() async {
    final databaseDirectory = await getDatabasesPath();
    final databasePath = p.join(databaseDirectory, 'focusora.db');

    final database = await openDatabase(
      databasePath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE completed_focus_sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            mode TEXT NOT NULL,
            started_at_ms INTEGER NOT NULL,
            completed_at_ms INTEGER NOT NULL,
            duration_seconds INTEGER NOT NULL CHECK(duration_seconds >= 0),
            target_duration_seconds INTEGER NOT NULL CHECK(target_duration_seconds >= 0)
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
            countdown_ends_at_ms INTEGER
          )
        ''');
      },
    );

    return SqliteFocusSessionRepository._(database);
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

  Future<void> close() => _database.close();
}
