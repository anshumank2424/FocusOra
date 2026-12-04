# FocusOra MVP Scope

FocusOra is a study-focus and productivity app. Its core purpose is helping students start focused sessions, maintain consistency, and understand their study time.

## Included in the MVP

- Focus Horizon timer
- Custom-duration focus timer
- Stopwatch mode
- Pomodoro focus and break cycles
- Completed-session records
- Session history
- Subject and session notes
- XP and streak tracking
- Weekly activity and subject analytics
- Local-first storage and reliable offline use
- Profile, timer preferences, and app information

## Explicitly excluded from FocusOra

These are not part of the product roadmap:

- App blocking or app interception
- Website blocking
- Accessibility Service
- VPN-based blocking
- YouTube restrictions or YouTube Study Mode

Do not add UI, navigation, permissions, native services, or dependencies for excluded features.

## Later decisions

Cloud sync, backup/export, notifications, and task planning are not assumed to be MVP features. They require a separate product decision before implementation.

## Product constraints

- Keep Android permissions to the minimum required by included features.
- Do not request Accessibility, VPN, usage-access, or overlay permissions for blocking.
- Preserve the approved FocusOra identity: exact spiral artwork, Deep Space palette, and Manrope typography.
- Build one approved substep at a time and run analysis, tests, and Android build checks before marking it complete.
