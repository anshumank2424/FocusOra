# FocusOra Privacy Policy — Draft

> **Do not publish this draft unchanged.** Replace the developer identity, public privacy contact and effective date; verify the final app build; publish this as a public HTTPS webpage; and add an in-app Privacy Policy entry before submitting to Google Play.

**App:** FocusOra  
**Developer / legal entity:** [ENTER THE CORRECT DEVELOPER OR LEGAL ENTITY NAME]  
**Privacy contact:** [ENTER A PUBLIC SUPPORT/PRIVACY EMAIL ADDRESS]  
**Effective date:** [ENTER DATE]

## 1. Scope

This policy describes the current FocusOra Android release. FocusOra is an offline-first study timer and task planner. This version does not require an account or sign-in.

## 2. Information stored by FocusOra

FocusOra stores the following information on the device so its features can work:

- Focus-session mode, start/completion timestamps, elapsed/remaining time and completion status.
- Task titles, categories, estimated durations, planned date/time and completion status.
- Optional session notes and the task associated with a session.
- App preferences such as onboarding completion, daily focus goal, notification prompt state and notification settings.

The app stores session/task records in a local SQLite database and preferences in Android shared preferences. The current Android package does not declare the `INTERNET` permission and this release does not include an account backend, advertising SDK, analytics SDK or crash-reporting SDK. FocusOra does not transmit the above session/task records to the developer's servers.

## 3. Android backup and device transfer

The current Android manifest does not disable Android Auto Backup or device-to-device transfer. Depending on the user's Android version, manufacturer, Google account and system backup settings, Android may include app-private database/preferences in a device backup or transfer them to another device. This backup/transfer is controlled by Android and the user's device/account settings. The FocusOra developer does not receive or inspect the contents of those backups.

Users can review Android's backup and device-transfer settings on their device. Clearing FocusOra's local app storage or uninstalling the app removes the local app data, but a previously created Android-managed backup may remain subject to the user's backup settings and retention controls.

## 4. Notifications and Android permissions

FocusOra uses Android's notification and alarm facilities to show an active focus session and a session-completion alert.

- **Notifications:** `POST_NOTIFICATIONS` is used to show session and completion notifications.
- **Exact alarms:** `SCHEDULE_EXACT_ALARM` may be used for a more precisely timed completion alert when the user grants Android's special app access. If that access is unavailable, the app falls back to inexact scheduling.
- **After reboot:** `RECEIVE_BOOT_COMPLETED` supports restoring scheduled local notifications after the device restarts.
- **Vibration:** Android's `VIBRATE` permission supports notification behaviour.

These functions operate through Android's local notification/alarm APIs. FocusOra does not use location, contacts, camera or microphone access in this release.

## 5. Sharing and advertising

The current release does not contain an advertising SDK, analytics SDK, account provider or developer-operated server that receives the session/task information described above. FocusOra does not sell this information. Android system backup/transfer is described separately in Section 3.

## 6. Retention and deletion

The app keeps session, task and preference data in app-private storage until the user clears FocusOra's app storage or uninstalls the app. Android-managed backups, if enabled on the device, are controlled separately by Android and the user's account/device settings.

Because this release has no account system or developer backend, the developer does not have a server-side copy of these local records to retrieve or delete.

## 7. Children and intended audience

FocusOra is intended as a study-focus tool for students and general users. [CONFIRM THE INTENDED MINIMUM AGE AND MAKE THIS SECTION CONSISTENT WITH THE PLAY CONSOLE TARGET-AUDIENCE DECLARATION.] The app should not be declared as targeting children under 13 unless the product and its compliance setup are deliberately changed to meet the applicable child-directed app requirements.

## 8. Security

FocusOra stores its app data in Android's app-private storage. Device security, screen-lock configuration and Android backup settings remain under the user's control. No network transmission of the local session/task records is implemented in this release.

## 9. Changes to this policy

This policy will be updated if the app's data practices, permissions, SDKs, storage or features change. The effective date above will be updated when a revised policy is published.

## 10. Contact

For privacy questions, contact: **[ENTER THE PUBLIC PRIVACY CONTACT EMAIL]**.

---

**Release-owner verification required:** This draft is based on the code and Android manifest reviewed for the current release branch. Re-check it against the final signed AAB and every third-party SDK/dependency before publishing. Do not submit a Data safety declaration that contradicts the final app or this policy.
