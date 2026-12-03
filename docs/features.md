# FocusOra Feature Map

## Initial release

1. Pomodoro focus timer (25-minute default) with 5-minute Short Break and 15-minute Long Break modes
2. Deep Focus countdown (50-minute default)
3. Custom countdown (1–180 minutes)
4. Stopwatch mode
5. Session history and local progress summaries
6. XP, streaks and a small achievements set
7. Offline-first local session storage and recovery

## Progress rules

- XP: 1 XP per cumulative completed focus minute across all saved sessions. Seconds are accumulated before converting to whole minutes.
- Streak: a local calendar day qualifies when its completed sessions total at least 25 minutes.
- Current streak: counts consecutive qualifying days ending today, or yesterday when today has not qualified yet.
- Best streak: longest consecutive run of qualifying local calendar days in saved history.
- Achievements are derived from saved records: first completed session, 60 cumulative minutes, five sessions, a three-day qualifying streak and 600 cumulative minutes.
- Paused, reset and running sessions do not count. Short and Long Break records are kept in session history but excluded from focus time, XP, daily goals and streaks. A stopwatch counts only after the user explicitly finishes it.
- Achievements are recalculated from history instead of being stored separately, so progress cannot drift away from session records.

These figures describe focus time recorded by the app; they do not independently verify that studying took place.

## Deferred features

- Android app blocking and AccessibilityService
- Website or VPN-based blocking
- YouTube Study Mode
- AI study coach
- Study pet evolution
- Cloud sync and account-based backup
- Community features

App blocking has no dormant implementation in the initial release branch. It must be separately designed, reviewed and implemented after the first release decision.

See docs/mvp_scope.md for the release boundary and exclusions.
