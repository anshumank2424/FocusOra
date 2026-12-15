# State Management

Riverpod is the app-wide state management system. Keep timer rules outside widget build methods so they can be tested independently.

## Current providers and responsibilities

- `focusSessionProvider`: timer mode, countdown/stopwatch state, start/pause/reset/finish behavior and startup restoration.
- `focusSessionRepositoryProvider`: session repository boundary; production startup overrides it with SQLite, while tests and storage-failure fallback can use the in-memory implementation.
- `initialFocusSessionSnapshotProvider`: active-session snapshot loaded before the first app frame.
- `recentFocusSessionsProvider`: newest completed-session records for history and invalidation when analytics need to refresh.
- `storageWarningProvider`: non-fatal warning when durable SQLite storage is unavailable.
- `focusTaskRepositoryProvider` and `todayFocusTasksProvider`: task persistence boundary and tasks for the current local day.
- `dailyFocusGoalMinutesProvider`: saved daily focus goal from Shared Preferences.
- `focusAnalyticsProvider`: derived daily, weekly, monthly and lifetime progress from completed session records.
- `focusSessionNotificationServiceProvider`: notification service boundary.
- `focusSessionEndAlertStyleProvider`, `focusSessionNotificationStyleProvider` and `focusSessionNotificationHintProvider`: notification preferences and recoverable user-facing status.

## Persistence and lifecycle rules

- The timer controller uses UTC timestamps and absolute countdown deadlines. UI ticks update display state; the saved timestamps support process-death recovery.
- Notification actions may run outside the foreground UI isolate. `SessionActionHandler` applies them against the persisted snapshot and uses conditional repository operations to avoid stale writes.
- Session history, XP, streaks and achievements are derived from saved completed-session records. Do not create independent counters that can drift away from history.
- Daily goal and notification preferences are small Shared Preferences values; session and task records remain in SQLite.
- The SQLite repository is the production data source. The in-memory repository is a deliberate fallback and test implementation, not durable storage.

## Scaling note

The current analytics provider reads completed records across the saved history so lifetime XP and best-streak calculations remain accurate. Keep that behavior correct when optimizing; use measured data-volume evidence before adding aggregate tables, caches or schema changes.
