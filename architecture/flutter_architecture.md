# FocusOra Flutter Architecture

## Core stack

- Flutter and Dart
- Riverpod for feature state
- GoRouter for app navigation
- Material 3 for the visual system
- SQLite through sqflite for active and completed focus sessions
- Firebase is deferred until local-first behavior is stable and a real sync requirement exists

## Implemented areas

- lib/main.dart: opens SQLite, loads the active snapshot, then creates ProviderScope with repository overrides
- lib/app/focusora_app.dart: app-scoped GoRouter and routes
- lib/core/theme/: brand colors and Material 3 theme
- lib/core/widgets/: reusable Focus Horizon visual
- lib/features/dashboard/presentation/: dashboard UI
- lib/features/focus/application/: timer state, recovery and lifecycle operations
- lib/features/focus/domain/: session records, snapshots and repository contract
- lib/features/focus/data/: SQLite schema and repository implementation
- lib/features/focus/presentation/: focus timer and session history screens

## Boundaries

- Presentation: screens, widgets and user interaction
- Application: providers, controllers and orchestration
- Domain: session records, snapshots and repository contract
- Data: SQLite schema and persistence
- Native Android: future app-blocking capabilities behind a narrow platform interface

Do not add Firebase, code generators or native blocking services before their approved milestone.
