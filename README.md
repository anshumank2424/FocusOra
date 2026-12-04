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

## Brand identity — Step 1.3: Typography system

The approved typography system is **Manrope Balanced v1.0**.

- Official Manrope variable font is bundled locally; no runtime font download.
- License is included at `assets/fonts/OFL-Manrope.txt`.
- Material 3 typography is centralized in `AppTheme.typography`.

## Brand identity — Step 1.4: Android app icon

- Approved transparent FocusOra spiral is reused without redrawing.
- Adaptive, round, and legacy Android launcher resources are included.

## Brand identity — Step 1.5: Native splash screen

- Branded native launch screen uses the approved purple spiral on the FocusOra dark background.
- Android 12+ uses platform splash attributes; older Android versions use the launch-window drawable.
- No artificial loading delay is added.

## Point 2 — UI/UX screen layer

The UI layer now includes:

- First-run onboarding with a locally stored completion flag
- Five-tab navigation: Home, Focus, Analytics, Blockers, Profile
- Home dashboard with four quick-start entry points and an honest empty task state
- Focus workspace with Focus Horizon, timer, stopwatch, subject selection, session note UI, and end-session confirmation
- Pomodoro setup with Focus, Short Break and Long Break views
- Analytics overview showing saved lifetime totals and explicit empty states where session-level data is not available
- App Blocker screen and Focus Mode Active preview
- Profile/settings and the planned YouTube Study Mode screen
- Session completion summary based on values actually saved by the current focus store

### UI that is visible but not connected yet

- Automatic Pomodoro work/break cycles
- Native app interception and app selection
- YouTube restrictions
- Notifications and cloud sync
- Persistent task planning and session-note history
- Daily, weekly, and subject/category charts

These are intentionally not represented as working features before their implementation stages.

## Current implementation

- Flutter / Dart with Material 3
- Deep Space palette and Manrope typography
- Focus Horizon timer and stopwatch
- Local aggregate totals for completed sessions, focus minutes, XP and streaks
- SharedPreferences for the initial local persistence layer

## Run locally

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

## Development branch

`feat/focusora-focus-foundation`

The repository includes a GitHub Actions workflow that runs analysis, tests, and a debug Android build on pushes and pull requests.


## UI/UX completion additions

- Home quick-start cards now send Deep Focus, Stopwatch, and Custom Timer into the matching focus mode instead of merely opening a generic timer.
- Analytics includes a Session History route. Its page displays saved aggregate totals and explicitly explains that individual session entries are not yet stored.
- Session notes are explicitly temporary until the session-record model is introduced.
- CI treats analyzer infos as non-fatal while preserving failure on warnings and errors; tests and Android debug build remain required.
