# FocusOra Product Requirements Document

## Product goal

FocusOra helps students build consistent, sustainable study sessions and review their recorded progress. The first target groups are JEE, NEET and UPSC aspirants, plus college students.

## Product principles

- Make starting a focus session fast and predictable.
- Keep the interface calm, dark, readable and low-clutter.
- Use the Focus Horizon as the signature timer visual; do not use a generic circular timer ring as the primary identity.
- Work offline for the core timer and personal progress experience.
- Avoid unnecessary permissions and request only capabilities required by the initial release.
- Do not reward misleading metrics. XP, streaks and analytics must be derived from recorded sessions.
- Treat app blocking and other sensitive capabilities as separate post-launch decisions, not assumptions in the first release.

## Core user loop

1. Open the dashboard.
2. Choose Pomodoro, Deep Focus, a custom countdown or Stopwatch.
3. Start, pause or reset the session.
4. Complete the session and review recorded progress.
5. Return for another focused block.

## Functional requirements by milestone

### Milestone 1: focus foundation

- Provide dashboard-to-session navigation.
- Provide 25-minute, 50-minute, custom 1–180 minute countdowns and stopwatch mode.
- Support start, pause and reset without losing state when navigating between the app's screens.
- Render a Focus Horizon progress visual that reflects countdown progress.

### Milestone 2: local history and recovery

- Save completed sessions locally.
- Persist active countdown and stopwatch snapshots.
- Restore valid active sessions after process restart.
- Provide useful failure messaging if local storage is unavailable.

### Milestone 3: personal progress

- Derive daily and weekly focus time from saved session records.
- Award XP only for completed sessions, using the documented cumulative-minute rule.
- Calculate streaks from local calendar days with a documented timezone policy.
- Provide transparent empty states when there is no history.
- Derive achievements from saved history rather than separate mutable counters.

## Deferred post-launch work

- Android app blocking: requires a fresh product/privacy review, current Android implementation research and current Google Play policy assessment before work starts.
- Website blocking and YouTube Study Mode.
- AI coaching, community, leaderboards and cloud sync.

## Non-functional requirements

- Responsive layouts for narrow Android phones and larger screens.
- Avoid unnecessary animations and heavyweight dependencies.
- Keep timer calculations based on clock deadlines/elapsed time rather than assuming every periodic tick fires exactly on time.
- Keep personal study records local by default until a separate cloud-sync decision is made.
- Do not represent a feature as complete until it passes tests and device validation.
- Use a unique permanent Android application ID and protected production signing before store distribution.
