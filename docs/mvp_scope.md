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

The installed-app picker and locally saved selection are implemented. Enforcement is not active yet. App blocking is not a Flutter-only screen. It depends on native Android capabilities and must be separately validated on supported Android versions. Do not claim that blocking is active until the complete native flow works on a physical device.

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
