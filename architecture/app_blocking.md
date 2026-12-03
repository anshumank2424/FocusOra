# Android app blocking architecture

## Current increment: app discovery and saved selection

- Native app discovery is exposed through the `com.focusora/app_blocking` MethodChannel.
- Android returns only launchable activities queried with ACTION_MAIN and CATEGORY_LAUNCHER.
- The manifest declares this narrow intent query; it does not request QUERY_ALL_PACKAGES.
- The app picker excludes FocusOra itself and deduplicates package names.
- The selected package names are stored locally with SharedPreferences.
- This is configuration only. It does not monitor foreground apps or block launches.

## Enforcement decision

The enforcement mechanism is not enabled in this increment. Do not register an AccessibilityService or request Accessibility access until the full disclosure, consent, stop behavior, and policy review are implemented.

Candidate mechanism: a narrowly scoped AccessibilityService listening for window-state changes while a user-configured focus session is active. This API exposes sensitive UI context and is subject to Google Play policy. FocusOra must not claim to be an accessibility tool. Before Play distribution, the app must accurately complete the Accessibility API declaration, display an in-app prominent disclosure, obtain affirmative consent, and document its use in the Play listing. The service must never prevent the user from disabling or uninstalling apps or from disabling FocusOra's service.

UsageStatsManager may support usage reporting and status checks, but it is not treated as a reliable real-time enforcement mechanism. A usage-access special permission requires a user-controlled Settings handoff.

## Required enforcement safeguards

- Explicit opt-in separate from ordinary onboarding.
- Clear explanation of what app/window information is inspected and for what purpose.
- Block only packages deliberately selected by the user.
- Apply blocking only during an active focus session and only when the service is enabled.
- Always allow FocusOra itself, system-critical UI, emergency/system flows, and the user to stop/pause blocking.
- Never hide apps, lock the device, prevent uninstall, or prevent revocation of permissions.
- Graceful behavior when permission is denied, revoked, or the service is unavailable.
- Avoid polling loops and unnecessary wake locks; validate battery use on physical devices.
- Validate on Android 10 and newer, including at least one low-memory device.

This document is a design decision, not a statement that blocking is implemented.
