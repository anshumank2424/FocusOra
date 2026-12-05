# FocusOra Initial Release Scope

This file is the source of truth for the first public release. The first version is deliberately limited to a dependable focus timer and locally stored personal progress. Features that require sensitive permissions or significant platform review are deferred.

## Milestone 1 — focus foundation

- Pomodoro countdown (25 minutes by default)
- Deep Focus countdown (50 minutes by default)
- Custom countdown (1–180 minutes)
- Stopwatch / count-up mode
- Start, pause and reset controls
- Dashboard, focus-mode selection and Focus Horizon visual
- Responsive dark Material 3 interface

## Milestone 2 — local history and recovery

- Persist completed sessions locally
- Persist active countdown and stopwatch snapshots
- Restore a running countdown from its absolute deadline after app restart
- Restore stopwatch elapsed time after app restart
- Save a completed countdown automatically
- Save a stopwatch only when the user explicitly finishes it
- Show recent completed sessions in history

## Milestone 3 — personal progress

- Daily and weekly focus-time summaries
- XP calculated from completed focus minutes
- Streaks based on completed focus days and the documented local-calendar rule
- A small, clearly defined set of achievements
- Offline-first local storage
- Empty states and storage failure messaging

## Explicitly excluded from the initial release

- Android app blocking and AccessibilityService
- Installed-app discovery and app blocklists
- Website or VPN-based blocking
- YouTube Study Mode
- AI study coach
- Community, friends or leaderboards
- Parental controls
- Cloud account and cross-device sync
- Study pet evolution

App blocking is not merely hidden behind a feature flag: its UI, Flutter platform channel, native service/activity, Android manifest registration, flavor-specific implementation and dedicated tests are removed from this release branch. A future version must receive its own design, privacy review, Android implementation and current Play policy review.

## Acceptance principle

A feature is complete only when its user flow, state handling, failure cases, automated tests where practical, and target-device behavior have been verified. A placeholder screen or permission description alone does not count as implementation. A successful local build does not mean the app is ready for Play distribution.
