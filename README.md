# FocusOra

FocusOra is a Flutter study-focus app for students preparing for JEE, NEET, UPSC and other demanding study goals. The product is designed around a calm dark Material 3 interface and the Focus Horizon timer visual.

## Current build status

The repository is moving from the Flutter starter template into the first working app foundation. The current implementation includes:

- Dark Material 3 theme using the documented FocusOra palette
- Riverpod state management and GoRouter navigation
- Responsive dashboard with Pomodoro, Deep Focus, custom timer and stopwatch entry points
- In-app countdown timer with 25-minute Pomodoro, 50-minute Deep Focus and custom 1–180 minute durations
- In-app stopwatch with start, pause and reset
- Focus Horizon progress artwork
- Widget tests and a Flutter CI workflow

This is an early, foreground-only timer milestone. It does not yet save completed sessions, restore a session after the app process is killed, issue notifications, or block other apps. Those are separate implementation milestones and must be tested on a physical Android device.

## Planned MVP sequence

1. Focus foundation: timer modes, navigation, responsive UI, state management and automated checks.
2. Local productivity data: durable session history, daily/weekly analytics, XP, streaks and achievements.
3. Android app blocking: app selection, clear permission onboarding, native Android integration, user-controlled schedules and reliable pause/stop behavior.
4. Release hardening: background-safe session recovery, notifications, accessibility, performance, privacy review and Play Store preparation.

Cloud accounts and sync, website blocking, YouTube Study Mode, AI coaching and community features are not part of the first MVP cut.

## Tech stack

- Flutter / Dart
- Material 3
- Riverpod
- GoRouter
- SharedPreferences only for small, non-critical preferences; structured session history needs a dedicated local data layer
- Firebase is deferred until the offline-first MVP is stable

## Validate in Codespaces

Run from the repository root, one command at a time:

- flutter pub get
- dart format lib test
- flutter analyze
- flutter test
- flutter build apk --debug

Commit the regenerated pubspec.lock after flutter pub get. A successful GitHub write or a passing static review does not replace these Flutter checks. Install and test the debug APK on the target Android device before considering the build verified.

## Project documents

- docs/prd.md — product goal and requirements
- docs/mvp_scope.md — agreed MVP boundary
- docs/roadmap.md — implementation milestones
- architecture/ — code structure, state and platform decisions
- design/ — screen, component and visual system specifications
