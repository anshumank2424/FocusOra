# FocusOra Folder Structure

FocusOra uses a feature-first Flutter structure. Each feature owns its presentation and application logic, with domain and data layers added where the feature needs them. This keeps related code together without creating unused folders.

## Target structure

```text
lib/
├── main.dart
├── app/
│   ├── focusora_app.dart
│   ├── router/
│   └── theme/
├── core/
│   ├── constants/
│   ├── errors/
│   ├── services/
│   ├── storage/
│   ├── utils/
│   └── widgets/
├── features/
│   ├── dashboard/
│   │   ├── application/
│   │   ├── domain/
│   │   ├── data/
│   │   └── presentation/
│   ├── focus/
│   │   ├── application/
│   │   ├── domain/
│   │   ├── data/
│   │   └── presentation/
│   ├── blockers/
│   │   ├── application/
│   │   ├── domain/
│   │   ├── data/
│   │   └── presentation/
│   ├── analytics/
│   ├── gamification/
│   └── settings/
└── shared/
    ├── models/
    └── widgets/
```

## Placement rules

- `app/` contains app-wide setup: the root app widget, navigation, and theme configuration.
- `core/` contains reusable infrastructure and utilities that are not owned by one feature.
- `features/` contains user-facing product areas. Keep feature-specific state, models, repositories, and UI inside their owning feature.
- Within a feature, add `application/`, `domain/`, and `data/` only when that layer has real code to contain. Do not create empty folders just to match this diagram.
- `presentation/` contains screens and feature-specific UI.
- `shared/` is reserved for genuinely cross-feature models and widgets. Avoid moving a component here until more than one feature needs it.
- Keep platform-generated folders (such as `android/`, `ios/`, and `web/`) at the project root; they are not part of `lib/`.

## Scope guidance

Build the dashboard and focus-session flow first. Add blockers, analytics, gamification, and settings incrementally when their MVP requirements are implemented. Do not add Firebase, background services, or app-blocking integrations merely to satisfy this folder layout.
