import 'package:sqflite/sqflite.dart';

/// Additive v4 table. Existing v3 history and active-session tables are not
/// altered, renamed, copied, or dropped by this migration.
const String focusJourneyV4CreateTableSql = '''
CREATE TABLE focus_journey_state (
  id INTEGER PRIMARY KEY CHECK(id = 1),
  snapshot_json TEXT NOT NULL,
  updated_at_ms INTEGER NOT NULL
)
''';

Future<void> migrateFocusJourneyV3ToV4(DatabaseExecutor database) async {
  await database.execute(focusJourneyV4CreateTableSql);
}
