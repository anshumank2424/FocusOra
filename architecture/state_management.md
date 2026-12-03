# State Management

Riverpod is the app-wide state management system. Keep timer rules outside widget build methods so they can be tested independently.

## Implemented

- focusSessionProvider: current timer mode, countdown/stopwatch state, start/pause/reset/finish behavior and restoration from an initial SQLite snapshot.
- focusSessionRepositoryProvider: local session repository boundary.
- recentFocusSessionsProvider: recent completed records for the history screen.
- initialFocusSessionSnapshotProvider: startup snapshot loaded before the app UI is shown.
- storageWarningProvider: non-fatal warning when durable storage is unavailable.

## Planned providers

- settingsProvider: durable user preferences
- dailyStatsProvider and weeklyStatsProvider: derived summaries from saved session history
- xpProvider, streakProvider and achievementProvider: derived gamification state
- installedAppsProvider and blockRulesProvider: Android app-blocking state after native integration exists

Analytics and gamification must be derived from saved session records instead of independent counters that can drift out of sync.
