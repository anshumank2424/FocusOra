# Deferred Android app-blocking feature

## Status

App blocking is deliberately excluded from the initial FocusOra release. This document is a future-planning note only; it does not describe code that is currently shipped.

The initial-release branch removes the previous implementation completely:

- No Flutter blocker screens, blocklist or installed-app discovery service
- No blocker route or dashboard entry point
- No `com.focusora/app_blocking` MethodChannel
- No Android AccessibilityService or interruption Activity
- No AccessibilityService manifest registration, metadata or XML configuration
- No launcher-app discovery intent query in the main manifest
- No Play Store-only Android product flavor or blocker-specific tests

There is no dormant app-blocking switch in this release. The feature must be designed and implemented separately if it is approved for a later update.

## Re-entry requirements for a future version

Before implementation begins:

1. Reconfirm the actual user problem and define the smallest feature that solves it.
2. Research the current Android platform APIs and Google Play policies in force at that time. Do not assume old policy summaries remain valid.
3. Compare available APIs and choose the narrowest capability that can legitimately support the use case. Do not assume AccessibilityService is automatically permitted or necessary.
4. Complete a data-flow and privacy review. Identify precisely what is observed, processed, stored and transmitted.
5. Design a prominent in-app disclosure, meaningful consent, permission-denial behavior and a user-controlled way to stop the feature.
6. Test the full lifecycle on physical devices, including permission revocation, process restart, device reboot, low memory and failure/escape paths.
7. Treat Play Console declarations and policy approval as separate release gates. Approval cannot be guaranteed.

The future implementation must never prevent users from disabling the feature, accessing device settings, or uninstalling FocusOra. Do not ask users to disable Google Play Protect.

## Release boundary

Do not add blocker permissions, services, activities, platform channels or app-discovery queries to the initial release as placeholders. Keep the first release limited to focus sessions and local progress.
