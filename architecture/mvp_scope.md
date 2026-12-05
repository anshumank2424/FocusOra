# MVP Scope and Sequencing

docs/mvp_scope.md is the source of truth. This file records the architecture consequences of that scope.

## Build first

- Pomodoro, Deep Focus, custom countdown and stopwatch
- Dashboard and Focus Horizon session experience
- Riverpod-owned session state and GoRouter navigation

## Add after the timer flow is stable

- Durable session records and local analytics
- XP, streaks and achievements derived from completed session records
- Android app blocking through a small platform abstraction and native Android code

## Defer

Firebase sync, website blocking, VPN-based blocking, YouTube Study Mode, AI coaching, community features, leaderboards, parental controls and study-pet progression.

Do not create empty feature folders or add plugins before a milestone needs them. Every platform feature must have a documented permission model, failure behavior and device test plan.
