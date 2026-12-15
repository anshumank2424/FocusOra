# FocusOra Flutter Architecture

## Core stack

- Flutter and Dart
- Riverpod for app and feature state
- GoRouter for app navigation
- Material 3 for the visual system
- SQLite through sqflite for sessions and tasks
- Shared Preferences for small local preferences
- flutter_local_notifications plus a narrow Android bridge for notification behavior

Firebase, account sign-in and cloud sync are deliberately deferred.

## Bootstrap and app shell

- `lib/main.dart` initializes Flutter, reads the onboarding preference, opens SQLite, loads the active session snapshot and initializes the notification service before creating the app.
- If SQLite cannot open, startup uses the in-memory repository and exposes a storage warning rather than claiming data is durable.
- `lib/app/focusora_app.dart` owns the app-scoped GoRouter and notification-tap routing.
- `lib/core/theme/` contains the shared Material 3 theme and brand colors.

## Feature ownership

- `lib/features/dashboard/`: home dashboard and daily-goal state.
- `lib/features/focus/`: timer state/controller, domain models, repository contract, SQLite implementation, session history, Focus screen and Pomodoro screen.
- `lib/features/tasks/`: task model and repository contract.
- `lib/features/analytics/`: analytics provider, calculations and progress UI.
- `lib/features/onboarding/`: first-run welcome flow.
- `lib/features/settings/`: app settings and notification preferences UI.

## Shared UI

- `lib/core/widgets/` contains reusable Focus Horizon artwork, navigation and brand widgets.
- `lib/ui/widgets/flip_clock.dart` contains the existing split-flap Flip Clock. Preserve its visual identity; do not replace it as part of unrelated UI work.
- `lib/ui/widgets/scene_layout.dart` contains shared scene layout utilities.
- `assets/` contains the supplied background artwork, branding and Inter font files.

## Native Android boundary

Native Android code under `android/app/src/main/kotlin/com/anshumank/focusora/` supports notification integration and the Big timer notification decoration. Keep the Flutter/native interface narrow and preserve the timestamp-based Flutter session model.

## Release exclusions

Android app blocking, AccessibilityService, installed-app discovery, account sign-in and cloud synchronization are not implemented in this release branch. Do not infer that they exist from older architecture notes. App blocking requires a separate product, privacy, platform and Play policy review before a future implementation.
