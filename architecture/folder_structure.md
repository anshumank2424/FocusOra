# FocusOra Folder Structure

Use a feature-first Flutter structure. A feature owns its presentation and application logic; add domain and data layers when a feature gains real business rules or persistence. Do not create empty directories in advance.

## Current implemented structure

```text
lib/
├── main.dart
├── app/
│   └── focusora_app.dart
├── core/
│   ├── theme/
│   │   ├── focusora_colors.dart
│   │   └── focusora_theme.dart
│   └── widgets/
│       ├── focus_horizon_art.dart
│       ├── focusora_bottom_navigation.dart
│       ├── focusora_brand_lockup.dart
│       └── focusora_horizon_visual.dart
├── features/
│   ├── analytics/
│   │   ├── application/
│   │   ├── domain/
│   │   └── presentation/
│   ├── dashboard/
│   │   ├── application/
│   │   └── presentation/
│   ├── focus/
│   │   ├── application/
│   │   ├── data/
│   │   ├── domain/
│   │   └── presentation/
│   ├── onboarding/
│   │   └── presentation/
│   ├── settings/
│   │   └── presentation/
│   └── tasks/
│       └── domain/
├── ui/
│   ├── app_colors.dart
│   └── widgets/
│       ├── flip_clock.dart
│       └── scene_layout.dart
```

## Placement rules

- `app/` contains app-wide setup, navigation and root configuration.
- `core/` contains reusable infrastructure and components not owned by one feature.
- `features/` contains product areas. Keep feature-specific state, models, repositories and UI inside their owning feature.
- `application/` contains controllers, providers and feature orchestration.
- `domain/` contains business rules, models and repository contracts.
- `data/` contains persistence and platform-facing data-source implementations.
- `presentation/` contains screens and feature-specific UI.
- `ui/` is a legacy shared presentation area that still owns the split-flap Flip Clock and scene layout. Do not relocate these files as part of unrelated work.
- Keep platform folders (`android/`, `ios/`, `web/`, etc.) at the project root.

Do not add Firebase, Hive, code generators, empty feature folders or native services just to match a diagram. Add infrastructure only when a real approved requirement needs it.
