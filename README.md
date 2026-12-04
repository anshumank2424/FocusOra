# FocusOra

FocusOra is a lightweight focus and study companion for students.

## Brand identity — Step 1.1

- Official purple spiral mark supplied by the project owner, integrated unchanged in shape as a reusable Flutter component
- Transparent master artwork stored at `assets/branding/focusora_spiral.webp`
- Dashboard header now uses the shared brand component

## Current implementation

This repository is being developed in small, testable stages. The first app foundation currently includes:

- Dark Material 3 interface with a purple visual theme
- Custom Focus Horizon timer visual (not a circular progress ring)
- Focus timer presets: 15, 25, 45, and 60 minutes
- Start, pause, and reset controls
- Stopwatch mode with manual session saving
- On-device persistence for completed sessions, focus minutes, XP, and daily streak using `shared_preferences`

## Not implemented yet

The following are planned product areas, not working features in the current build:

- Android app and website blocking
- YouTube Study Mode
- Account system, Firebase sync, and cloud backup
- Detailed analytics charts
- Notifications, achievements, and advanced gamification

## Tech stack

- Flutter and Dart
- Material 3
- `shared_preferences` for the first local persistence layer

The code is organized by feature under `lib/features`, with shared app styling under `lib/core`. Additional architecture and dependencies will be introduced when the relevant features need them.

## Run locally

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## Current development branch

`feat/focusora-focus-foundation`

This is an early foundation build. Run the checks above on the target Flutter environment before treating it as release-ready.
