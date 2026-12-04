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

## Approved product scope

FocusOra is a study-focus and productivity app. Its approved UI and feature scope includes:

- First-run onboarding and four-tab navigation: Home, Focus, Analytics, Profile
- Home dashboard with Pomodoro, Deep Focus, Stopwatch, and Custom Timer quick starts
- Focus Horizon timer and stopwatch workspace
- Pomodoro focus / short break / long break cycles
- Session completion, subject notes, and local session records
- Session history, XP, streaks, weekly activity, and subject analytics
- Profile and timer preferences

**Explicit exclusions:** app blocking, website blocking, Accessibility Service, VPN-based blocking, and YouTube restrictions / YouTube Study Mode. Do not add screens, routes, permissions, native services, or dependencies for these features.

Cloud sync, backup/export, notifications, and task planning are not assumed MVP features; each needs a separate product decision.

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
- Analytics and Session History are connected to locally saved session records.
- CI treats analyzer infos as non-fatal while preserving failure on warnings and errors; tests and Android debug build remain required.
