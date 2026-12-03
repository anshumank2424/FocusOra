# FocusOra Product Requirements Document

## Product goal

FocusOra helps students reduce digital distractions and build consistent, sustainable study sessions. The first target groups are JEE, NEET and UPSC aspirants, plus college students.

## Product principles

- Make starting a focus session fast and predictable.
- Keep the interface calm, dark, readable and low-clutter.
- Use the Focus Horizon as the signature timer visual; do not use a generic circular timer ring as the primary identity.
- Work offline for the core timer and personal progress experience.
- Ask for sensitive Android permissions only when the related feature is introduced, and explain why they are needed.
- Do not reward misleading metrics. XP, streaks and analytics must be derived from recorded sessions.

## Core user loop

1. Open the dashboard.
2. Choose Pomodoro, Deep Focus, a custom countdown or Stopwatch.
3. Start, pause or reset the session.
4. Complete the session and later review recorded progress.
5. Use optional Android app blocking only after the user explicitly configures it.

## Functional requirements by milestone

### Milestone 1: focus foundation

- Provide dashboard-to-session navigation.
- Provide 25-minute, 50-minute, custom 1–180 minute countdowns and stopwatch mode.
- Support start, pause and reset without losing state when navigating between the app's screens.
- Render a Focus Horizon progress visual that reflects countdown progress.

### Milestone 2: personal progress

- Save completed sessions locally.
- Derive daily and weekly focus time from saved session records.
- Award XP only for completed sessions; define anti-abuse rules before implementation.
- Calculate streaks from local calendar days with a documented timezone policy.
- Provide transparent empty states when there is no history.

### Milestone 3: app blocking

- Let users choose apps and configure blocking behavior.
- Explain Android permissions before launching system settings.
- Handle permission denial, revocation, device restarts and emergency stop behavior.
- Validate on supported Android API levels and physical devices.

## Non-functional requirements

- Responsive layouts for narrow Android phones and larger screens.
- Avoid unnecessary animations and heavyweight dependencies.
- Keep timer calculations based on clock deadlines/elapsed time rather than assuming every periodic tick fires exactly on time.
- Keep personal study records local by default until a separate cloud-sync decision is made.
- Do not represent a feature as complete until it passes tests and device validation.

## Out of scope for the first MVP

VPN or website blocking, YouTube Study Mode, AI coaching, community features, leaderboards, parental controls and cloud sync.
