# FocusOra Folder Structure

Use a feature-first Flutter structure. A feature owns its presentation and application logic; add domain and data layers when a feature gains real business rules or persistence. Do not create empty directories in advance.

## Current implemented structure

lib/
├── main.dart
├── app/
│   └── focusora_app.dart
├── core/
│   ├── theme/
│   │   ├── focusora_colors.dart
│   │   └── focusora_theme.dart
│   └── widgets/
│       └── focus_horizon_art.dart
└── features/
    ├── analytics/
    │   ├── application/
    │   ├── domain/
    │   └── presentation/
    ├── dashboard/
    │   └── presentation/
    └── focus/
        ├── application/
        ├── data/
        ├── domain/
        └── presentation/

## Future areas — add only after approval

- settings/
- app_blocking/ (only after a post-launch product, privacy, Android and policy review)

## Placement rules

- app/ contains app-wide setup, navigation and root configuration.
- core/ contains reusable infrastructure and components that are not owned by one feature.
- features/ contains product areas. Keep feature-specific state, models, repositories and UI inside their owning feature.
- application/ contains controllers, providers and feature orchestration.
- domain/ contains pure business rules and models when the feature needs that separation.
- data/ contains repositories and data sources when persistence or remote access is added.
- presentation/ contains screens and feature-specific UI.
- Keep platform-generated folders (android/, ios/, web/, etc.) at the project root.

Do not add Firebase, Hive, code generators, empty feature folders or native Android services just to match a diagram. Add each when its approved milestone requires it.
