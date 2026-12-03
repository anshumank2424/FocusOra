# Local Storage Strategy

FocusOra should remain useful offline. Storage must match the importance and shape of the data.

## Current state

The project retains shared_preferences for small, non-critical settings. The timer foundation does not yet persist active sessions or completed-session history.

## Planned local data

- User preferences: lightweight key/value storage
- Active session snapshot: structured record with mode, start/deadline timestamps and pause state
- Completed sessions: append-only records with start/end time, duration, mode and completion status
- Block rules: user-managed local configuration, introduced with the Android blocking milestone

Use a structured local database for session history and block rules. The architecture previously considered Hive; confirm current package maintenance, migration needs and query requirements before selecting the final store. Do not treat SharedPreferences as a database for growing session history.

## Reliability requirements

- Persist a session transition when starting, pausing, resetting or completing a session.
- On app restart, reconcile countdowns from timestamps; never assume a periodic timer ran while the app was closed.
- Treat interrupted sessions honestly and define whether they count toward progress.
- Keep storage access behind a repository so the implementation can change without rewriting the UI.
