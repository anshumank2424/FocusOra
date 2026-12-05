# FocusOra — Approved UI Reference and Functional Specification

## Visual source of truth

Use the user's supplied five-screen FocusOra reference image as the visual source of truth. Do not substitute a new logo, invent a different visual identity, or make arbitrary layout changes.

### Brand identity

- Use the exact spiral and wordmark crop taken from the supplied reference artwork.
- Brand name: FOCUSORA.
- Tagline: Stay Focused. Build Habits. Achieve More.
- Background: near-black/navy.
- Primary action and focus accent: vivid violet/purple.
- Secondary accent: lavender.
- Surfaces: dark layered cards with soft borders and restrained purple glow.
- Typography: bold, clean sans-serif headings; readable, regular-weight supporting text.
- Prefer rounded cards and controls, consistent icon weight, and subtle transitions.
- Do not redraw or replace the selected spiral mark without explicit approval.

The logo assets in `assets/branding/` are cropped from the supplied reference. They are raster WebP assets, not editable vector source files. Keep their aspect ratio; do not stretch or recolor them.

## Initial release: five required scenes

The initial release includes the first five scenes only. App Blocking and YouTube Study Mode are deferred and must not appear as active destinations or non-functional controls.

### 1. Welcome / Onboarding

Visual composition:
- FocusOra logo lockup near the top.
- Full-width nighttime study illustration with a student at a desk.
- Headline: "Focus deeply." followed by the highlighted line "Achieve consistently."
- Short supporting copy about reducing distractions and building study habits.
- Three small page indicators and a prominent "Get Started" button.

Behavior:
- A short onboarding carousel with clear next/skip behavior.
- The final action opens Home.
- Persist onboarding completion locally so it is not shown on every launch.
- No account creation is required for the initial offline-first version.

### 2. Home Dashboard

Visual composition:
- Greeting row with menu and notification affordance.
- Today's Focus summary card with time, daily goal, and progress percentage.
- Quick Start grid: Pomodoro, Deep Focus, Custom, and Plan.
- Today's Tasks list with completion states and estimated durations.
- Bottom navigation for Home, Sessions, and Analytics. Do not show Blocks or YouTube until those features ship.

Behavior:
- Daily focus total is derived from completed focus records for the device's local calendar day.
- Daily goal is user-configurable and progress is calculated from recorded focus time.
- Tasks support create, edit, complete, and delete; task state persists locally.
- Quick Start launches the selected timer mode.
- Plan creates a scheduled task/session reminder only when notification behavior is implemented and permission is handled properly.
- Menu opens settings/profile controls; notification affordance must either open a real notifications screen or be omitted until notifications exist.

### 3. Pomodoro Timer

Visual composition:
- App bar with back navigation, "Pomodoro" title, and settings affordance.
- Segmented Focus / Short Break / Long Break selector.
- Large violet circular progress ring with central time display.
- Primary play/pause control and secondary reset control.
- A compact Today summary showing completed sessions, focus time, and completed tasks.

Behavior:
- Focus defaults to 25 minutes; Short Break defaults to 5 minutes; Long Break defaults to 15 minutes.
- All three modes must use the same deadline-based timer recovery model as the existing focus countdown.
- The Pomodoro cycle advances only through a clear user-visible transition; do not silently switch modes without user control.
- Timer pause, reset, completion, app backgrounding, and process restart must behave predictably.
- Settings can adjust durations only after validation and must not corrupt a running session.

### 4. Active Focus Session

Visual composition:
- Minimal top bar with close/minimize and expand affordances.
- Large high-contrast live countdown.
- Current task title and focus-mode chip.
- Purple night-horizon / layered mountain artwork near the lower half.
- Large central pause/resume control.
- Bottom actions: End Session and Add Note.

Behavior:
- The selected task and mode are attached to the session.
- Pause/resume and countdown recovery preserve the current deadline semantics.
- End Session asks for confirmation and records a completed session only when the completion rule is met.
- Add Note persists a note with the session; cancelled or abandoned notes are not silently saved.
- The timer remains functional if decorative artwork or animations fail to render.

### 5. Analytics

Visual composition:
- Analytics title and period selector.
- Focus Time card with weekly/day bars and comparison to the previous period.
- Focus Trend line chart.
- Focus by Category donut chart with labels and percentages.
- Same dark surfaces, violet data series, and readable chart labels.

Behavior:
- All values derive from saved completed sessions and task/category data; do not hard-code screenshot numbers.
- Period selector supports at least This Week and This Month.
- Focus trend uses actual local-calendar buckets.
- Category totals use a stable category model (for example Study, Homework, Reading) and display an empty state when records have no category.
- Percentages must add to 100% when there is valid categorized data; handle zero totals without division errors.
- The previous-period comparison must use equal-length date ranges and must state its comparison basis.

## Implementation and acceptance sequence

1. Integrate the exact reference logo and centralized brand tokens.
2. Build onboarding and persist its completion state.
3. Add a bottom-navigation shell for Home, Sessions, and Analytics.
4. Implement Home goal and task persistence.
5. Implement Pomodoro focus/short-break/long-break behavior.
6. Extend session data for task association and notes using a safe SQLite migration.
7. Build Analytics charts from stored data and category assignments.
8. Add widget/controller/repository tests, then verify on the user's Android 10 device.

## Non-goals for this release

- App Blocking / AccessibilityService
- YouTube Study Mode
- Website/VPN blocking
- Cloud sync, AI coach, community, or leaderboards

Do not claim a scene is complete because it looks similar. Every visible control must have a real action, and every displayed metric must be calculated from real persisted data.
