# Flutter Architecture

## Core stack

- Flutter and Dart
- Riverpod for app and feature state
- GoRouter for declarative navigation
- Material 3 for the design system
- Local-first data access; choose a structured local store when session history is implemented
- Firebase is deferred until local-first behavior is stable and a real sync requirement exists

## Architectural direction

Use feature-first organization. A feature owns its presentation and application logic; add domain and data layers when the feature has real business rules or persistence. Keep shared infrastructure in core/ and app-wide configuration in app/.

## Current foundation

- lib/main.dart: app bootstrap and ProviderScope
- lib/app/focusora_app.dart: MaterialApp.router and route definitions
- lib/core/theme/: brand colors and Material 3 theme
- lib/core/widgets/: reusable Focus Horizon visual
- lib/features/dashboard/presentation/: dashboard UI
- lib/features/focus/application/: timer state and session controller
- lib/features/focus/presentation/: focus-mode and timer UI

## Planned boundaries

- Presentation: screens, widgets and user interaction
- Application: feature controllers, providers and orchestration
- Domain: pure business rules and models where complexity justifies it
- Data: repositories and data sources when persistence or remote access is added
- Native Android: app-blocking capabilities behind a narrow platform interface

Do not add Firebase, Hive, code generators or native services before the milestone that needs them. Avoid empty folders and speculative abstractions.
