# FocusOra SQLite schema

The active repository opens `focusora.db` with SQLite user version **3**. The schema is owned by `SqliteFocusSessionRepository`; this document records the current implementation and is not a request to change it.

## Tables

### `completed_focus_sessions`

One row per saved completed session.

| Column | Type / constraint | Purpose |
|---|---|---|
| `id` | INTEGER PRIMARY KEY AUTOINCREMENT | Stable record ID |
| `mode` | TEXT NOT NULL | Focus mode name |
| `started_at_ms` | INTEGER NOT NULL | Session start, Unix epoch milliseconds |
| `completed_at_ms` | INTEGER NOT NULL | Completion time, Unix epoch milliseconds |
| `duration_seconds` | INTEGER NOT NULL, CHECK >= 0 | Recorded elapsed focus/break duration |
| `target_duration_seconds` | INTEGER NOT NULL, CHECK >= 0 | Configured countdown duration; zero for stopwatch |
| `task_id` | INTEGER, nullable | Associated task ID |
| `task_title` | TEXT, nullable | Task title snapshot |
| `task_category` | TEXT, nullable | Task category snapshot |
| `note` | TEXT, nullable | Session note |

Index: `completed_focus_sessions_completed_at` on `completed_at_ms DESC`.

### `active_focus_session`

At most one row is active; its primary key is constrained to `id = 1`.

| Column | Type / constraint | Purpose |
|---|---|---|
| `id` | INTEGER PRIMARY KEY, CHECK = 1 | Singleton row |
| `mode` | TEXT NOT NULL | Focus mode name |
| `duration_seconds` | INTEGER NOT NULL | Configured duration |
| `remaining_seconds` | INTEGER NOT NULL | Remaining countdown time at last transition |
| `elapsed_seconds` | INTEGER NOT NULL | Elapsed time at last transition |
| `is_running` | INTEGER NOT NULL | Running flag (0 or 1) |
| `session_started_at_ms` | INTEGER, nullable | Stable session identity/start timestamp |
| `run_started_at_ms` | INTEGER, nullable | Start timestamp for the current run segment |
| `countdown_ends_at_ms` | INTEGER, nullable | Absolute countdown deadline |
| `task_id` | INTEGER, nullable | Associated task ID |
| `task_title` | TEXT, nullable | Task title snapshot |
| `task_category` | TEXT, nullable | Task category snapshot |
| `note` | TEXT, nullable | Session note |

### `focus_tasks`

| Column | Type / constraint | Purpose |
|---|---|---|
| `id` | INTEGER PRIMARY KEY AUTOINCREMENT | Stable task ID |
| `title` | TEXT NOT NULL | Task title |
| `category` | TEXT NOT NULL | Task category |
| `estimated_minutes` | INTEGER NOT NULL, CHECK 1–600 | Planned duration |
| `day_key` | TEXT NOT NULL | Local calendar day in YYYY-MM-DD form |
| `is_completed` | INTEGER NOT NULL DEFAULT 0 | Completion flag |
| `planned_at_ms` | INTEGER, nullable | Optional planned time, Unix epoch milliseconds |
| `created_at_ms` | INTEGER NOT NULL | Creation timestamp |
| `updated_at_ms` | INTEGER NOT NULL | Last update timestamp |

Index: `focus_tasks_day_key` on `(day_key, is_completed, planned_at_ms, created_at_ms)`.

## Version history

- **Version 1:** completed-session and active-session tables, including the completed-session time index.
- **Version 2:** adds `focus_tasks` and its day/order index.
- **Version 3:** adds task ID/title/category and note metadata to active and completed sessions.

The upgrade path is additive. Do not rename, drop, recreate, or otherwise alter these tables or columns without an explicitly designed migration and data-preservation tests.

## Deliberate exclusions

The current database does not contain `users`, `dailyStats`, `blockRules` or `achievements` tables. XP, streaks and achievements are derived from completed session records; tasks are stored in `focus_tasks`.
