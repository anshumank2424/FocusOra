# FocusOra

FocusOra is a Flutter study-focus app for students preparing for JEE, NEET, UPSC and other demanding study goals. The product is designed around a calm dark Material 3 interface and the Focus Horizon timer visual.

## Initial release scope

The first release is intentionally small and focused on a reliable offline study timer:

- Dark Material 3 theme using the FocusOra palette
- Riverpod state management and app-scoped GoRouter navigation
- Dashboard with Pomodoro, Deep Focus, custom timer and stopwatch entry points
- Dedicated Pomodoro timer with Focus (25m), Short Break (5m) and Long Break (15m) segments
- Focus Horizon progress artwork
- Custom timer input with validation and safe dialog/controller lifecycle
- Foreground countdown and stopwatch controls
- Local completed-session history and active-session recovery
- Daily/weekly analytics, XP, streaks and achievements derived from saved records

## Local session and progress behavior

- Completed countdown sessions are saved to a local SQLite database.
- Stopwatch sessions are saved only when the user explicitly finishes them.
- Paused and running active sessions are stored as timestamp-based snapshots.
- A saved countdown is restored using its absolute deadline after app restart.
- A saved stopwatch is restored from its elapsed base and start timestamp.
- A session history screen displays recent completed sessions.
- Focus sessions can be linked to a task and include a saved session note.
- Ending a countdown early saves the elapsed focus duration and preserves its original target duration.
- Daily/weekly/month-to-date analytics and focus-mode breakdowns are calculated from saved records
- Weekly/month category charts use the task category saved with each completed session; sessions without a task are grouped as Uncategorised.
- Short and Long Break timers are recorded in session history but excluded from study-focus totals, daily goals, XP and streaks.
- XP is earned at 1 point per cumulative completed focus minute.
- A streak day requires at least 25 completed focus minutes in the device's local calendar day.
- Current and best streaks are calculated from qualifying local-calendar days.
- Five achievements are derived from session history: first session, one hour, five sessions, three-day streak and ten hours.
- If SQLite cannot open, the app falls back to in-memory mode and shows a warning; sessions are not durable in that fallback state.

XP and streaks count focus time recorded by the app. They do not independently verify that a person was studying.

## App blocking is deferred

Android app blocking, AccessibilityService, installed-app discovery and blocker permission onboarding are not included in the initial release. Their Flutter screens, platform channel, native Android service/activity, manifest registration, related Android flavor and dedicated tests have been removed from this release branch.

The feature may be reconsidered after the initial app is published and the current Google Play and Android requirements have been reviewed. It must be designed and implemented as a separate future feature; this release does not silently ship a dormant blocker.

## Android build variants

- `sideload` is a preview flavor with the temporary `.preview` application ID suffix, intended for personal device testing.
- The default Android variant has the base application ID currently in Gradle. That ID is still a placeholder and must be replaced with a unique permanent ID before a Play release.
- The current CI artifact is a test APK, not a Play Store upload. Production signing, the final application ID, an Android App Bundle and Play Console checks are still pending.

## Tech stack

- Flutter / Dart
- Material 3
- Riverpod
- GoRouter
- SQLite through sqflite for session records and active-session snapshots

## Validate in Codespaces

Run from the repository root:

- flutter pub get
- dart format lib test
- flutter analyze
- flutter test
- flutter build apk --flavor sideload --release --split-per-abi

The CI artifact is the sideload preview. A passing CI build does not replace testing the installed APK on the target Android device and does not establish Google Play approval.

Commit the regenerated `pubspec.lock` after dependency changes.

## Project documents

- docs/prd.md — product goal and requirements
- docs/mvp_scope.md — agreed initial release boundary and exclusions
- docs/roadmap.md — implementation and release-readiness milestones
- architecture/ — code structure, state and platform decisions
- design/ — screen, component and visual system specifications
