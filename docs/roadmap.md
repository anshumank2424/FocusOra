# FocusOra Implementation and Release Roadmap

A milestone is complete only after its acceptance checks pass on CI and the target device. Code completion, physical-device validation and store approval are separate states.

## 1. Focus foundation — implemented; device validation continues

- [x] Flutter app bootstrap, dark Material 3 theme and brand palette
- [x] Riverpod and app-scoped GoRouter foundation
- [x] Dashboard and Focus Horizon artwork
- [x] Pomodoro, Deep Focus, custom countdown and stopwatch controls
- [x] Custom timer dialog lifecycle and input validation
- [x] Widget tests, Flutter analysis and Android preview APK build on CI

## 2. Local session history and recovery — implemented; device validation continues

- [x] Session and snapshot models
- [x] SQLite schema and repository
- [x] Save active countdown/stopwatch snapshots on start and pause
- [x] Restore running countdown from its deadline after app restart
- [x] Restore stopwatch elapsed time after app restart
- [x] Save a completed countdown automatically
- [x] Save a stopwatch only when the user finishes it
- [x] Recent session history screen
- [x] CI analysis and tests pass on integrated storage source
- [x] Manual device check: countdown and stopwatch recover after app close/reopen
- [ ] Physical-device check: complete sessions and verify history remains after process restart and device reboot

## 3. Personal progress — implemented; device validation continues

- [x] Daily/weekly analytics calculated from saved session records
- [x] Focus time by mode and completed-session counts
- [x] Lifetime XP: 1 XP per cumulative completed focus minute
- [x] Streak day: 25 completed focus minutes in the device's local calendar day
- [x] Current and best streak calculations based on local calendar days
- [x] Empty states and zero-data handling
- [x] Five local achievements derived from completed history with progress indicators
- [x] Achievement unlock rules documented and unit-tested
- [x] Manual device check: history, analytics and XP display after a completed test session
- [ ] Verify streak boundary behavior around local midnight and timezone changes

## 4. Reference UI and personal planning — in progress

- [x] Integrate the exact logo lockup extracted from the supplied reference image
- [x] Apply the reference's near-black/violet brand palette
- [x] Add first-run welcome screen with local completion preference
- [x] Add SQLite v1-to-v2 migration for persistent daily tasks
- [x] Add editable daily focus goal and task create/edit/complete/delete flows
- [x] Add initial bottom navigation for Home, Sessions and Analytics
- [ ] Verify task/goal persistence on a physical Android device
- [ ] Complete screenshot-matched Home Dashboard layout review
- [x] Add dedicated Pomodoro screen with Focus, Short Break and Long Break modes
- [x] Exclude break records from focus totals, XP and streak calculations
- [ ] Verify focus/break switching and timer recovery on the Android 10 device
- [x] Add task association and notes to active/completed sessions with additive SQLite v2-to-v3 migration
- [x] Implement reference-matched Active Focus screen with pause/resume, End Session and Add Note
- [ ] Verify task selection, notes, partial completion and process-restart recovery on the Android 10 device
- [x] Build weekly/month-to-date Focus Time, Focus Trend and category breakdowns from real saved data
- [ ] Verify weekly/month selector, date buckets and category percentages on the Android 10 device

## 5. Initial release security and Google Play readiness — not started

- [x] Remove app-blocking code, AccessibilityService and installed-app discovery from the initial release branch
- [x] Remove the blocker MethodChannel, routes, screens, tests and Play Store-only Android source set
- [x] Remove the launcher-app discovery query from the main Android manifest
- [ ] Audit every remaining Android permission, intent query, exported component and manifest merge
- [ ] Audit direct and transitive dependencies; remove packages not used by the initial release
- [ ] Choose a unique, permanent application ID before the first Play upload
- [ ] Configure a protected production upload key and release signing; never commit keystores or passwords
- [ ] Verify the current Play target API, Android compatibility requirements and policy declarations at submission time
- [ ] Build a signed Android App Bundle (AAB) for the default production variant
- [ ] Verify AAB package ID, signing certificate, version code/name and supported device configuration
- [ ] Test clean installation, update-over-existing-install, low-storage behavior and uninstall/reinstall behavior
- [ ] Test on the target Android 10 device and a supported newer Android version
- [ ] Review crash handling, database initialization, backup/data behavior and privacy disclosures
- [ ] Complete Play Console app content, Data safety, privacy policy and store listing requirements
- [ ] Run internal/closed testing and resolve pre-launch report issues before production rollout

A CI sideload APK is only a development preview. It is not a production-signed AAB and cannot establish that Google Play will approve the app. Google Play approval and Play Protect outcomes cannot be guaranteed in advance.

## 6. Post-launch features — deferred

- [ ] Reassess Android app blocking as a separate feature, with fresh implementation and current policy review
- [ ] Consider website blocking and YouTube Study Mode only after feasibility and privacy review
- [ ] Consider cloud sync/account backup only after a separate data-protection design

Firebase sync, AI coaching and community features remain deferred. The first release should stay small until its installation, update, stability and privacy behavior are verified.
