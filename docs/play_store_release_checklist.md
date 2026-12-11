# FocusOra — Google Play release checklist

This checklist distinguishes repository-verified facts from tasks that require the Play Console owner. It is not a guarantee of Play approval.

## 1. Verified in the current release branch

- Android application ID: `com.anshumank.focusora`.
- Version name/code: `1.0.0` / `1`.
- Minimum SDK: 24; target SDK: 36; compile SDK: 37, as reported by the signed APK's `aapt dump badging` output.
- The final APK manifest requests `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `SCHEDULE_EXACT_ALARM` and `VIBRATE`; AndroidX also adds its generated dynamic-receiver permission.
- The APK does not declare `android.permission.INTERNET`.
- No account/sign-in flow, ads SDK, analytics SDK or crash-reporting SDK is included in this release.
- Session/task data is stored in local SQLite; preferences are stored with Android shared preferences.
- Android Auto Backup is not explicitly disabled. Android may back up app-private data depending on device/account settings; disclose this accurately.
- Release signing uses the FocusOra JKS upload key held in GitHub Actions secrets. Approved certificate SHA-256:
  `82:4B:5C:40:D0:17:4F:6F:32:3A:FE:56:51:25:AC:29:7D:8B:19:67:89:E9:4D:A6:7B:3C:32:5A:F3:90:A8:7C`.
- The Play publishing file must be the signed `.aab` artifact, not the sideload APK.

## 2. Before creating the Play Console app

- Confirm `com.anshumank.focusora` is the permanent application ID and available to register. Package ID cannot be changed for an existing Play app; a different ID creates a different app.
- Confirm the app title, developer/public name and support contact details.
- Confirm the adult who will legally own and verify the Play Console developer account. Google requires an account owner to be at least 18. Do not enter another person's identity as a workaround; the adult must genuinely own and manage the account and accept the developer agreement.
- Keep a secure offline backup of the JKS keystore and both passwords. Never commit it to this repository. If the JKS exists only in GitHub Actions secrets, arrange a safe owner-controlled backup before the first upload.
- On first upload, enable/accept Play App Signing and use the FocusOra certificate as the upload key. Google Play then manages the app-signing key.

## 3. Privacy and policy gates

- Complete `docs/privacy_policy_draft.md`: developer/legal identity, public contact email, effective date and intended minimum age.
- Host the final privacy policy on an active public HTTPS webpage that is globally accessible, non-login and not a PDF.
- Add an accessible Privacy Policy entry inside the app. The current release branch does not yet provide a completed in-app policy entry.
- Complete the Play Console Data safety form from the final signed build and its SDKs. Current code does not declare Internet access or include data-collection SDKs, but Android Auto Backup may transfer app-private data according to system settings; ensure your answers and policy accurately reflect the final implementation.
- Declare ads accurately: the current release contains no ads SDK and does not show ads.
- Complete the target-audience declaration accurately. FocusOra is described as a student study tool; do not select only adults if the actual intended audience includes teenagers. Do not select children under 13 unless the app is intentionally prepared for the applicable Families requirements.
- Complete the content-rating questionnaire truthfully.
- App access: no login is required in the current release; state this accurately in Play Console.
- Review the exact-alarm permission declaration/help text. The app uses `SCHEDULE_EXACT_ALARM`, not the restricted `USE_EXACT_ALARM`; it checks user-granted access and falls back to inexact scheduling. Explain the user-facing timer-completion use accurately.

## 4. Store listing assets and content

Prepare and review:
- High-resolution Play listing icon (512 × 512).
- Feature graphic (1024 × 500).
- Phone screenshots showing real, current app screens; avoid mockups that imply unavailable functions.
- App title, short description and full description matching the shipped build.
- Support email, privacy-policy URL and any required developer contact details.
- Content-rating and target-audience declarations consistent with the actual product.

## 5. Testing and release tracks

- Run the final CI pipeline and download the `focusora-play-release-aab` artifact.
- Verify its signature/certificate, package ID, version and target SDK; install/test the generated Play test build on real devices.
- Physically test notification Pause/Resume/Stop after swiping the app out of Recents (not Android Settings > Force stop), notification permission denied/granted, exact-alarm access denied/granted, reboot recovery, timer completion, task/history persistence, and upgrade from the prior build if applicable.
- Review crashes, ANRs, screen sizes, font scaling, low-memory behaviour and accessibility before production rollout.
- If the adult account is a new personal developer account created after 13 November 2023, Google Play currently requires a closed test with at least 12 opted-in testers continuously for at least 14 days before applying for production access. Check the current Console requirement for the actual account type.
- Start with internal testing, then the required closed test if applicable; request production access only after testing and policy declarations are complete.

## 6. Do not mark release-ready until

- The AAB build and its signing verification pass on the latest commit.
- The permanent package ID and account owner are confirmed.
- The privacy policy is complete, published and accessible in-app.
- Data safety, target audience, ads, content rating and permission declarations are completed accurately.
- Store listing assets and support details are final.
- Required physical-device and closed-track testing is complete.
