# FocusOra Feature Map

## MVP

1. Pomodoro countdown (25-minute default)
2. Deep Focus countdown (50-minute default)
3. Custom countdown (1–180 minutes)
4. Stopwatch mode
5. Session history and local progress summaries
6. XP, streaks and a small achievements set
7. Android app blocking, implemented and validated as a separate native milestone

## Progress rules

- XP: 1 XP per cumulative completed focus minute across all saved sessions. Seconds are accumulated before converting to whole minutes.
- Streak: a local calendar day qualifies when its completed sessions total at least 25 minutes.
- Current streak: counts consecutive qualifying days ending today, or yesterday when today has not qualified yet.
- Best streak: longest consecutive run of qualifying local calendar days in saved history.
- Achievements are derived from saved records: first completed session, 60 cumulative minutes, five sessions, a three-day qualifying streak and 600 cumulative minutes.
- Paused, reset and running sessions do not count. A stopwatch counts only after the user explicitly finishes it.
- Achievements are recalculated from history instead of being stored separately, so progress cannot drift away from session records.

These figures describe focus time recorded by the app; they do not independently verify that studying took place.

## Future work

- Website blocking
- YouTube Study Mode
- AI study coach
- Study pet evolution
- Cloud sync and account-based backup
- Community features

See docs/mvp_scope.md for the milestone boundary and exclusions.
