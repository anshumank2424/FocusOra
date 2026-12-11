# Local Storage Strategy

FocusOra is offline-first. Session history and active-session recovery use SQLite; small preferences may use SharedPreferences when settings are introduced.

## Implemented storage

The SQLite database is named focusora.db and currently has schema version 1.

### completed_focus_sessions

Stores completed study sessions with:
- Session mode
- Start and completion timestamps in UTC epoch milliseconds
- Actual duration seconds
- Target duration seconds (zero for stopwatch sessions)

A database index supports newest-first history queries.

### active_focus_session

Stores one active or paused session snapshot:
- Mode and configured duration
- Remaining and elapsed seconds at the last state transition
- Running/paused flag
- Session start timestamp
- Current run start timestamp
- Countdown absolute deadline

The row has a fixed ID because only one active session is supported in this MVP.

## Recovery rules

- Countdown recovery uses the saved absolute deadline, not a count of missed timer ticks.
- Stopwatch recovery adds the wall-clock time since the saved run-start timestamp to the elapsed base.
- Paused sessions stay paused after restart.
- A countdown that expired while FocusOra was closed is marked complete and transferred into history.
- A stopwatch is added to history only after the user explicitly presses Finish session.
- Resetting an unfinished session clears the active snapshot and does not create a completed record.
- Saving a completed record and clearing the active snapshot happen in one SQLite transaction.

## Failure behavior

If SQLite cannot be opened during startup, the app falls back to an in-memory repository and shows a warning. The app remains usable, but history and recovery are not durable in that fallback state. It must not imply otherwise.

## Future migrations

Increase the database schema version and implement onUpgrade migrations whenever a later milestone changes the schema. Do not delete the existing database during normal upgrades.
