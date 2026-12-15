# Local Storage Strategy

FocusOra is offline-first. Completed sessions, the active-session snapshot and daily tasks use SQLite. Small app preferences use Android Shared Preferences. There is no account service or developer backend in this release.

## SQLite implementation

The database is `focusora.db`, opened by `SqliteFocusSessionRepository` with schema version **3**. The exact tables and columns are documented in [database_schema.md](database_schema.md).

- `completed_focus_sessions` stores completed focus and break sessions, timestamps, durations, and optional task/note snapshots.
- `active_focus_session` stores the single active or paused session snapshot.
- `focus_tasks` stores task title, category, estimate, local day key, completion state and optional planned time.

The completed-session time index supports newest-first history and time-range queries. The task index supports day filtering and the displayed completion/planned-time order.

## Timestamp-based recovery

- Countdown recovery uses the saved absolute UTC deadline, not the number of timer ticks that may have been missed.
- Stopwatch recovery adds the wall-clock time since the saved run-start timestamp to the elapsed base.
- Paused sessions remain paused after restart.
- A countdown that expired while FocusOra was closed is recorded using its original saved deadline.
- A stopwatch is added to history only after the user explicitly finishes it.
- Resetting an unfinished session clears the active snapshot and does not create a completed record.
- Completing a session and clearing its active snapshot happen in one SQLite transaction.
- Notification actions use conditional snapshot checks so a stale action cannot overwrite a newer session.

## Shared Preferences

Preferences currently include onboarding completion, daily focus-goal minutes, notification permission prompt state, notification style and end-alert style. They are not a replacement for session or task records.

## Failure behaviour

If SQLite cannot be opened during startup, the app falls back to an in-memory repository and shows a warning. The app remains usable, but session history, active-session recovery and task plans are not durable in that fallback state. The UI must not imply otherwise.

## Migration rules

Schema version 3 is the current release baseline. Version 2 added the task table; version 3 added session task/note metadata. Future changes must increment the database version and implement an additive `onUpgrade` migration that preserves existing user data. Never delete the database during a normal upgrade.
