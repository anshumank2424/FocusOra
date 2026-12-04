# FocusOra

FocusOra is a lightweight focus and study companion for students.

## Brand identity — Step 1.1

- Official purple spiral mark supplied by the project owner, integrated unchanged in shape as a reusable Flutter component
- Transparent master artwork stored at `assets/branding/focusora_spiral.webp`
- Dashboard header now uses the shared brand component

## Brand identity — Step 1.2: Colour system

The palette is centralized in `lib/core/theme/app_theme.dart`.

| Role | Token | Value |
|---|---|---|
| Brand purple | `brandPurple` | `#7024FA` |
| Deep purple | `brandPurpleDeep` | `#4D13C7` |
| Purple glow | `brandPurpleGlow` | `#934BFF` |
| Lavender | `brandLavender` | `#D7C5FF` |
| App background | `background` | `#090611` |
| Surface | `surface` | `#130E20` |
| Elevated surface | `elevatedSurface` | `#1D1530` |
| Primary text | `textPrimary` | `#F8F5FF` |
| Secondary text | `textSecondary` | `#B9B0CA` |
| Success | `success` | `#8FE3C0` |
| Warning | `warning` | `#FFC078` |
| Error | `error` | `#FF718A` |
| Info | `info` | `#83B9FF` |

Brand purple is sampled from the owner-supplied spiral artwork. New UI should use semantic tokens rather than hard-coded hex values.

## Brand identity — Step 1.3: Typography system

The approved typography system is **Manrope Balanced v1.0**.

- Official Manrope variable font bundled locally (weight axis 200–800); no runtime font download.
- Font software and redistribution terms are included at `assets/fonts/OFL-Manrope.txt`.
- Global Material 3 typography is centralized in `AppTheme.typography`.
- Balanced hierarchy: display 32 px, screen headings 20–24 px, body 14–16 px, compact labels 11–12 px.
- Timer uses regular-weight Manrope with tabular numerals to prevent digit shifting.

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


## Brand identity — Step 1.5: Native splash screen

- Branded native launch screen uses the approved purple spiral on the FocusOra dark background.
- Android 12+ uses the platform SplashScreen theme; earlier Android versions use the compatible launch-window drawable.
- The splash artwork is a uniformly scaled derivative of the owner-supplied mark; the master logo remains unchanged.
- No artificial loading delay or additional Flutter startup screen is introduced.


## UI/UX implementation — Step 2.1: Dashboard foundation

- Dashboard hierarchy follows the FocusOra reference: greeting, Focus Horizon, four quick-start modes, progress summary, and encouragement card.
- Quick-start cards launch 25-minute Pomodoro, 50-minute Deep Focus, Stopwatch, or a custom 1–180 minute timer.
- Existing Focus Horizon timer, pause/reset behavior, XP, streak, and local totals are retained.
- Analytics and session-history navigation will be connected with their real screens and data in later UI steps; no placeholder navigation is exposed.


## Point 2 — UI/UX screen layer

The first UI/UX pass now includes the five-tab app shell (Home, Focus, Analytics, Blockers, Profile) and the documented supporting screens:

- First-run onboarding with a locally stored completion flag
- Home dashboard with quick-start entry points and honest empty task state
- Focus workspace with the existing Horizon timer and stopwatch controls
- Pomodoro setup screen with focus, short-break and long-break views
- Analytics overview with saved lifetime totals and explicit empty states for data not stored yet
- App Blocker screen and Focus Mode Active preview
- Profile/settings and the planned YouTube Study Mode screen
- Session completion summary based on values actually saved by the current focus store

**UI-only / not connected yet:** app blocking, YouTube restrictions, notifications, cloud sync, task planning, detailed charts, and automatic Pomodoro work/break cycles. These are clearly marked in the UI and remain implementation work for later points.
