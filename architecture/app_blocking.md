# Android app blocking architecture

## Implementation status

The AccessibilityService blocker is isolated to the Android `playStore` product flavor. The direct-download `sideload` preview has no service registration, service metadata, compiled blocker classes or blocker UI. Never sideload the Play Store flavor or disable Play Protect.

The Play Store flavor is not device-validated or Play-approved. It requires the applicable Accessibility API declaration, policy review and production signing before release.

## App discovery and local configuration

- Native app discovery is exposed through the `com.focusora/app_blocking` MethodChannel.
- Android returns launchable activities queried with ACTION_MAIN and CATEGORY_LAUNCHER.
- The manifest declares this narrow intent query; it does not request QUERY_ALL_PACKAGES.
- FocusOra itself and known system-critical packages are excluded.
- The selected package names are stored locally and synchronised to Android's native preferences.

## Permission, consent and data handling

- The app has a separate, prominent in-app disclosure before sending the user to Android Accessibility settings.
- Enabling the service requires both the user's affirmative in-app consent and the user-controlled Android system toggle.
- FocusOra does not set `isAccessibilityTool=true`; the app is a productivity tool, not a disability-support tool.
- The service listens only for `TYPE_WINDOW_STATE_CHANGED`, reads only `AccessibilityEvent.packageName`, and sets `canRetrieveWindowContent=false`.
- It does not query the accessibility tree, read text or inspect messages, passwords, keystrokes or other screen contents.
- Foreground package names are compared locally against the user's selected list. This implementation does not transmit them to a server.
- Withdrawing consent turns off the native session gate. Disabling the service in Android Settings stops event delivery.

## Enforcement flow

1. The user chooses launchable apps in the app picker.
2. The user reads the separate disclosure, actively accepts it, and independently enables FocusOra in Android Accessibility settings.
3. The focus controller turns the native session gate on only while a focus timer is running. It turns the gate off on pause, reset, stopwatch completion or countdown completion.
4. The service checks only the foreground package name against the local selected package set.
5. For a selected app, FocusOra opens its interruption screen. The user can allow that app once or pause app blocking. FocusOra itself and protected system-critical packages are never blocked.
6. The service fails open if it cannot launch the interruption screen.

## Distribution boundary

Google Play Protect documents that internet-sideloaded apps declaring sensitive `ACCESSIBILITY`, SMS or notification-listener capabilities may be automatically blocked in supported markets. FocusOra's direct-download preview therefore excludes AccessibilityService entirely. See Google's [Play Protect warning guidance](https://developers.google.com/android/play-protect/warning-dev-guidance).

The Play Store flavor retains app-blocking code only for a future reviewed Play distribution. It must not be delivered through browser downloads, messaging apps or file managers, and users must not be asked to disable Play Protect.

## Important platform and store-policy caveat

AccessibilityService is a sensitive Android capability. Google Play requires non-accessibility-tool apps to provide a prominent in-app disclosure and affirmative consent, complete the applicable Accessibility API declaration and document the use in the store listing. The API must not be used to prevent users from disabling or uninstalling apps or from disabling FocusOra's service. Google's guidance also cautions developers to use narrower APIs where possible. Approval is not guaranteed; the final use case and implementation must be reviewed against the policy in force at submission time.

Official references:
- https://support.google.com/googleplay/android-developer/answer/10964491
- https://support.google.com/googleplay/android-developer/answer/16909972
- https://developer.android.com/guide/topics/ui/accessibility/service

## Remaining acceptance checks

- Physical Android 10 test on the user's tablet: service appears in Accessibility settings and can be enabled/revoked.
- Confirm selected-app interruption works for a normal third-party app while a focus timer is running.
- Confirm allow-once bypass works until the user leaves that app.
- Confirm pause, timer pause/reset/completion and permission revocation stop enforcement.
- Confirm FocusOra, Settings, phone/dialer, emergency, permission-controller, package-installer and launcher flows remain usable.
- Check app process restart while blocking is manually paused; the timer may recover, but app blocking must remain paused.
- Check device reboot, multi-window behaviour and a low-memory device.
- Measure battery impact over a realistic focus session.
- Complete Play Console declaration and obtain policy review before any Play release.

This implementation does not add VPN, website filtering, root access, device-owner management or app-uninstall restrictions.
