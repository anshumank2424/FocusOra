from __future__ import annotations

import pathlib
import re
import sqlite3
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[1]
SCHEMA_FILE = (
    ROOT
    / "lib"
    / "features"
    / "focus"
    / "data"
    / "focus_journey_schema.dart"
)


class FocusJourneyV4MigrationTest(unittest.TestCase):
    def test_v3_history_and_active_rows_survive_additive_v4_migration(self) -> None:
        source = SCHEMA_FILE.read_text(encoding="utf-8")
        match = re.search(
            r"const String focusJourneyV4CreateTableSql\s*=\s*'''(.*?)'''",
            source,
            flags=re.DOTALL,
        )
        self.assertIsNotNone(
            match,
            "Could not locate the exact SQL constant used by the Dart migration.",
        )
        migration_sql = match.group(1).strip()

        database = sqlite3.connect(":memory:")
        self.addCleanup(database.close)

        database.executescript(
            """
            PRAGMA user_version = 3;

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
            );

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
            );

            CREATE TABLE focus_tasks (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              title TEXT NOT NULL,
              category TEXT NOT NULL,
              estimated_minutes INTEGER NOT NULL,
              day_key TEXT NOT NULL,
              is_completed INTEGER NOT NULL DEFAULT 0,
              planned_at_ms INTEGER,
              created_at_ms INTEGER NOT NULL,
              updated_at_ms INTEGER NOT NULL
            );
            """
        )
        old_history = [
            (
                1,
                "pomodoro",
                1798272000000,
                1798273500000,
                1500,
                1500,
                41,
                "Math practice",
                "Study",
                "v3 record one",
            ),
            (
                2,
                "stopwatch",
                1798275000000,
                1798275600000,
                600,
                0,
                None,
                None,
                None,
                "v3 record two",
            ),
        ]
        database.executemany(
            """
            INSERT INTO completed_focus_sessions (
              id, mode, started_at_ms, completed_at_ms,
              duration_seconds, target_duration_seconds,
              task_id, task_title, task_category, note
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            old_history,
        )
        old_active = (
            1,
            "pomodoro",
            1500,
            900,
            600,
            0,
            1798276000000,
            None,
            None,
            41,
            "Math practice",
            "Study",
            "paused before update",
        )
        database.execute(
            """
            INSERT INTO active_focus_session (
              id, mode, duration_seconds, remaining_seconds, elapsed_seconds,
              is_running, session_started_at_ms, run_started_at_ms,
              countdown_ends_at_ms, task_id, task_title, task_category, note
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            old_active,
        )

        before_tables = {
            row[0]
            for row in database.execute(
                "SELECT name FROM sqlite_master WHERE type='table'"
            )
        }
        database.executescript(migration_sql)
        database.execute("PRAGMA user_version = 4")

        history_after = database.execute(
            """
            SELECT id, mode, started_at_ms, completed_at_ms,
                   duration_seconds, target_duration_seconds,
                   task_id, task_title, task_category, note
            FROM completed_focus_sessions ORDER BY id
            """
        ).fetchall()
        active_after = database.execute(
            """
            SELECT id, mode, duration_seconds, remaining_seconds,
                   elapsed_seconds, is_running, session_started_at_ms,
                   run_started_at_ms, countdown_ends_at_ms,
                   task_id, task_title, task_category, note
            FROM active_focus_session WHERE id = 1
            """
        ).fetchone()
        after_tables = {
            row[0]
            for row in database.execute(
                "SELECT name FROM sqlite_master WHERE type='table'"
            )
        }

        self.assertEqual(history_after, old_history)
        self.assertEqual(active_after, old_active)
        self.assertTrue(before_tables.issubset(after_tables))
        self.assertIn("focus_journey_state", after_tables)
        self.assertEqual(
            database.execute("PRAGMA user_version").fetchone()[0],
            4,
        )
        self.assertTrue(migration_sql.upper().startswith("CREATE TABLE"))
        self.assertNotIn("DROP TABLE", migration_sql.upper())
        self.assertNotIn("ALTER TABLE", migration_sql.upper())


if __name__ == "__main__":
    unittest.main(verbosity=2)
