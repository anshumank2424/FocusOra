# FocusOra MVP Scope

This file is the source of truth for the first release scope. The MVP is split into milestones so unfinished platform work is not mistaken for a working feature.

## MVP milestone 1 — focus foundation

- Pomodoro countdown (25 minutes by default)
- Deep Focus countdown (50 minutes by default)
- Custom countdown (1–180 minutes)
- Stopwatch / count-up mode
- Start, pause and reset controls
- Dashboard, focus-mode selection and Focus Horizon visual
- Responsive dark Material 3 interface

## MVP milestone 2 — personal progress

- Persisted completed-session history
- Daily and weekly focus-time summaries
- XP awarded from completed focus sessions
- Streak calculation based on completed study days
- A small, clearly defined set of achievements
- Offline-first local storage

## MVP milestone 3 — Android app blocking

- Installed-app selection and a user-managed blocklist
- Explicit explanation and user-controlled permission onboarding
- Native Android implementation, isolated behind a platform interface
- Blocking schedules linked to an active focus session
- Clear stop, pause, permission-revocation and failure states

The native implementation now includes app discovery, a searchable local blocklist, a separate prominent disclosure and affirmative consent, an AccessibilityService permission handoff, package-name-only foreground checks, active-focus-session gating, and allow-once / pause-blocking escape controls. The service does not inspect screen contents and fails open if it cannot show the interruption screen.

This implementation is not yet device-validated and is not Play Store approved. Do not describe app blocking as production-ready until the complete flow has passed physical-device checks on Android 10 and supported newer versions, including permission revocation and restart scenarios. Google Play requires the applicable Accessibility API declaration and store-listing disclosure for this non-accessibility-tool use case; approval is not guaranteed.

## Not in the first MVP

- VPN-based blocking
- Website blocking
- YouTube Study Mode
- AI study coach
- Community, friends or leaderboards
- Parental controls
- Cloud account and cross-device sync
- Study pet evolution

## Acceptance principle

A feature is complete only when its user flow, state handling, failure cases, automated tests where practical, and target-device behavior have been verified. A placeholder screen or permission description alone does not count as implementation.
