# State Management

Riverpod is the app-wide state management system. Keep timer rules outside widget build methods so they can be tested independently.

## Implemented

- focusSessionProvider: owns the current focus mode, countdown/stopwatch values and start/pause/reset behavior.

## Planned providers

- settingsProvider: durable user preferences
- sessionHistoryProvider: saved completed sessions
- dailyStatsProvider and weeklyStatsProvider: derived summaries from session history
- xpProvider, streakProvider and achievementProvider: derived gamification state
- installedAppsProvider and blockRulesProvider: Android app-blocking state after native integration exists

Do not expose providers for features that have no implementation yet. Derive analytics and gamification from saved session records instead of maintaining independent counters that can drift out of sync.
