# FocusOra Development Roadmap

This is the approved sequential roadmap. Work on one substep at a time. Do not start a later substep until the current one has been implemented, checked, and reported.

## Point 1 — Brand Identity

- 1.1 Official spiral logo integration — complete
- 1.2 Colour system — complete
- 1.3 Manrope typography — complete
- 1.4 Android launcher icon — complete
- 1.5 Native splash screen — complete

## Point 2 — UI/UX

- 2.1 Home and focus workspace — implemented
- 2.2 Pomodoro, completion, and supporting focus screens — implemented
- 2.3 Analytics and session history screens — implemented
- 2.4 Profile and settings — implemented
- 2.5 Responsive phone layouts — tested in CI
- 2.6 Remove out-of-scope blocker and YouTube UI/routes — current cleanup step

## Point 3 — Core Functionality

- 3.1 Focus timer / stopwatch lifecycle audit and edge-case tests
- 3.2 Custom timer duration and mode selection reliability
- 3.3 Pomodoro cycle rules, pause/resume, skip, reset, and completion
- 3.4 Session metadata and local persistence reliability
- 3.5 XP and streak calculation edge cases
- 3.6 Session history ordering, limits, and data recovery
- 3.7 Weekly and subject analytics correctness

Existing implementations are not automatically considered complete; each substep must be verified against its acceptance checks.

## Point 4 — Privacy, Security, and Data Reliability

- 4.1 Android manifest and permission audit for the approved feature set
- 4.2 Local data validation, corruption handling, and migration checks
- 4.3 Privacy disclosures and data-handling documentation
- 4.4 Release signing and build configuration review

No app blocking, website blocking, Accessibility Service, VPN blocking, or YouTube restrictions may be added in this point.

## Point 5 — Testing and Release Readiness

- 5.1 Unit and widget test coverage for approved flows
- 5.2 Android 10 physical-device testing
- 5.3 Low-end device performance and memory checks
- 5.4 Regression and release build verification
- 5.5 Google Play policy and store-listing readiness

## Rules

- Main branch remains untouched until the owner approves merging.
- Preserve the approved visual identity and existing working behaviour.
- No new feature outside this roadmap without explicit approval.
- Never claim a build, test, or device check passed unless its result was observed.
