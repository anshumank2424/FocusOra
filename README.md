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
- Daily/weekly analytics and focus-mode breakdowns are calculated from saved records
- XP is earned at 1 point per cumulative completed focus minute
- A streak day requires at least 25 completed focus minutes in the device's local calendar day
- Current and best streaks are calculated from qualifying local-calendar days
- Five achievements are derived from session history: first session, one hour, five sessions, three-day streak and ten hours
- Achievement progress is recalculated from history rather than being stored separately
- If SQLite cannot open, the app falls back to in-memory mode and shows a warning; in that fallback state sessions are not durable

XP and streaks are calculated locally from completed records. Paused, reset and running sessions do not earn XP or qualify a streak day. These rules do not verify whether a person was actually studying; they count focus time recorded by the app.

## Android app blocking — Play Store flavor only; policy review pending

- Native app discovery and searchable local blocklist
- Separate in-app AccessibilityService disclosure and affirmative consent
- User-controlled Android Accessibility settings handoff
- Native service listens only for foreground window-state changes and compares package names locally
- Restrictions are gated to an active FocusOra focus session
- Interruption screen includes allow-once and pause-blocking controls
- FocusOra and known critical system packages are excluded; permission revocation disables event delivery

The AccessibilityService exists only in the `playStore` Android product flavor. The directly downloadable `sideload` preview omits the service, its manifest registration, Android permission metadata and compiled native blocker classes. It also hides app-blocking controls. Do not sideload the Play Store flavor or disable Play Protect.

The Play Store flavor is not approved or production-ready. Before distribution it requires the applicable Play Console Accessibility API declaration, policy review, production signing and physical-device testing. Approval is not guaranteed.

## Planned MVP sequence

1. Focus foundation and reliable timer
2. Local session history and active-session recovery
3. Daily/weekly analytics, XP, streaks and achievements derived from completed records
4. Native Android app blocking with explicit permission onboarding and tested stop/failure behavior
5. Release hardening, background notifications, accessibility, privacy and store preparation

Firebase sync, website blocking, YouTube Study Mode, AI coaching and community features remain deferred.

## Tech stack

- Flutter / Dart
- Material 3
- Riverpod
- GoRouter
- SQLite through sqflite for session records and active-session snapshots
- SharedPreferences for the local app blocklist and lightweight preferences

## Validate in Codespaces

Run from the repository root:

- flutter pub get
- dart format lib test
- flutter analyze
- flutter test
- flutter build apk --flavor sideload --dart-define=FOCUSORA_APP_BLOCKING_ENABLED=false --release --split-per-abi

The CI artifact is the safe sideload preview. It deliberately does not include Android app blocking. Build the Play Store flavor only for the separately reviewed Play distribution.

Commit the regenerated pubspec.lock after dependency changes. A passing CI build does not replace testing the installed APK on the target Android device.

## Project documents

- docs/prd.md — product goal and requirements
- docs/mvp_scope.md — agreed MVP boundary and exclusions
- docs/roadmap.md — implementation milestones
- architecture/ — code structure, state and platform decisions
- design/ — screen, component and visual system specifications
