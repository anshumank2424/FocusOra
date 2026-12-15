# FocusOra

FocusOra is an offline-first Flutter study-focus app for students preparing for JEE, NEET, UPSC and other demanding study goals. It uses a calm dark Material 3 interface and the Focus Horizon timer visual.

## Included app functionality

- Dashboard with Pomodoro, Deep Focus, custom timer and stopwatch entry points
- Dedicated Pomodoro timer with Focus (25m), Short Break (5m) and Long Break (15m) segments
- Focus Horizon progress artwork and the existing split-flap Flip Clock
- Countdown and stopwatch controls, including pause/resume and early finish
- Timestamp-based active-session persistence and restart recovery
- Ongoing Android notification with background Pause, Resume and Stop actions
- Completion notifications and follow-up actions
- Task creation, editing, completion, categories and planned time
- Local completed-session history, attached task metadata and session notes
- Daily/weekly/month-to-date analytics, XP, streaks, achievements and daily goal progress

## Local data and privacy behaviour

- Session records, active-session snapshots and tasks are stored in the app's local SQLite database.
- Onboarding, daily goal and notification preferences are stored with Android shared preferences.
- The app has no account system, ads SDK, analytics SDK or crash-reporting SDK in this release.
- The built Android package does not declare the `INTERNET` permission; FocusOra does not send the session/task records to a developer backend.
- Android Auto Backup is not disabled in the current manifest. Depending on the user's Android backup settings and device, Android may back up app-private data and restore it later. The developer does not receive those backup contents.
- Users can remove local data by clearing FocusOra's app storage or uninstalling the app. Android-managed backups are controlled separately in device/account backup settings.
- The privacy policy must accurately describe the final app and remain available both publicly and from inside the app before Play submission. See `docs/privacy_policy_draft.md`.

XP and streaks count focus time recorded by the app. They do not independently verify that a person was studying.

## App blocking is deferred

Android app blocking, AccessibilityService, installed-app discovery and blocker permission onboarding are not included in this release. No dormant app-blocking service is shipped in this branch.

## Android release configuration

| Property | Current project value |
|---|---|
| Application ID | `com.anshumank.focusora` |
| Version name | `1.0.0` |
| Version code | `1` |
| Minimum Android SDK | `24` |
| Target Android SDK | `36` |
| Compile Android SDK | `37` |

The application ID above is the current release candidate. Confirm it is the permanent ID before creating the app in Play Console; changing the ID after the Play app is created means creating a different app.

The release workflow is configured to produce:
- `focusora-play-release-aab`: signed Android App Bundle for Play Console.
- `focusora-release-arm64`: signed ARM64 APK for sideload/device testing.
- `focusora-release-universal`: signed APK containing ARM64, ARMv7 and x86_64 native libraries for broader sideload/device compatibility.

The Android App Bundle is the Play publishing artifact. Do not upload either sideload APK as the Play release. New Google Play apps are required to publish using an Android App Bundle.

The release build uses the FocusOra upload keystore from GitHub Actions secrets. Its approved certificate SHA-256 is:

`82:4B:5C:40:D0:17:4F:6F:32:3A:FE:56:51:25:AC:29:7D:8B:19:67:89:E9:4D:A6:7B:3C:32:5A:F3:90:A8:7C`

Keep a separate secure offline backup of the upload keystore and its passwords. Never commit `android/key.properties`, a keystore, or signing credentials. On first Play upload, configure Play App Signing and register this project key as the upload key; Google Play manages the app-signing key.

## Validate locally

Run from the repository root:

- `flutter pub get`
- `dart format lib test`
- `flutter analyze`
- `flutter test`
- `flutter build appbundle --release`

The CI workflow also verifies release signing, package ID, target SDK and supported ABIs, then uploads the AAB and sideload APKs as separate artifacts. A passing CI run does not replace installation tests on physical Android devices or guarantee Google Play approval.

See `docs/play_store_release_checklist.md` for the remaining console, policy and store-listing steps.

## Tech stack

- Flutter / Dart
- Material 3
- Riverpod
- GoRouter
- SQLite through sqflite
- Shared Preferences
- Android local notifications
