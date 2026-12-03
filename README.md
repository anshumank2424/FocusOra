# FocusOra

FocusOra is a Flutter study-focus app for students preparing for JEE, NEET, UPSC and other demanding study goals. The product is designed around a calm dark Material 3 interface and the Focus Horizon timer visual.

## Implemented foundation

- Dark Material 3 theme using the FocusOra palette
- Riverpod state management and app-scoped GoRouter navigation
- Dashboard with Pomodoro, Deep Focus, custom timer and stopwatch entry points
- Focus Horizon progress artwork
- Custom timer input with validation and safe dialog/controller lifecycle
- Foreground countdown and stopwatch controls
- Automated widget, controller and model tests

## Local session milestone

- Completed countdown sessions are saved to a local SQLite database
- Stopwatch sessions are saved only when the user explicitly finishes them
- Paused and running active sessions are stored as timestamp-based snapshots
- A saved countdown is restored using its absolute deadline after app restart
- A saved stopwatch is restored from its elapsed base and start timestamp
- A session history screen displays recent completed sessions
- If SQLite cannot open, the app falls back to in-memory mode and shows a warning; in that fallback state sessions are not durable

This milestone does not add daily/weekly analytics, XP, streaks, achievements, app blocking, notifications, or cloud sync.

## Planned MVP sequence

1. Focus foundation and reliable timer
2. Local session history and active-session recovery
3. Daily/weekly analytics derived from saved records
4. XP, streaks and achievements derived from completed sessions
5. Native Android app blocking with explicit permission onboarding and tested stop/failure behavior
6. Release hardening, background notifications, accessibility and store preparation

Firebase sync, website blocking, YouTube Study Mode, AI coaching and community features remain deferred.

## Tech stack

- Flutter / Dart
- Material 3
- Riverpod
- GoRouter
- SQLite through sqflite for session records and active-session snapshots
- SharedPreferences reserved for lightweight preferences if/when settings are implemented

## Validate in Codespaces

Run from the repository root:

- flutter pub get
- dart format lib test
- flutter analyze
- flutter test
- flutter build apk --debug

Commit the regenerated pubspec.lock after dependency changes. A passing CI build does not replace testing the installed APK on the target Android device.

## Project documents

- docs/prd.md — product goal and requirements
- docs/mvp_scope.md — agreed MVP boundary
- docs/roadmap.md — implementation milestones
- architecture/ — code structure, state and platform decisions
- design/ — screen, component and visual system specifications
