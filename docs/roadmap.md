# FocusOra Implementation Roadmap

A milestone is complete only after its acceptance checks pass on CI and the target device.

## 1. Focus foundation — implemented; device validation continues

- [x] Flutter app bootstrap, dark Material 3 theme and brand palette
- [x] Riverpod and app-scoped GoRouter foundation
- [x] Dashboard and Focus Horizon artwork
- [x] Pomodoro, Deep Focus, custom countdown and stopwatch controls
- [x] Custom timer dialog lifecycle and input validation
- [x] Widget tests, Flutter analysis and Android release APK build on CI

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
- [ ] Physical-device check: complete a session, force close, reopen, verify history persists
- [ ] Physical-device check: start a timer, force close, reopen, verify timer recovery

## 3. Personal progress — analytics, XP and streaks implemented

- [x] Daily/weekly analytics calculated from saved session records
- [x] Focus time by mode and completed-session counts
- [x] Lifetime XP: 1 XP per cumulative completed focus minute
- [x] Streak day: 25 completed focus minutes in the device's local calendar day
- [x] Current streak continues through the next local day until that day ends
- [x] Best streak calculated across all saved qualifying days
- [x] Local calendar week and timezone-aware date boundaries
- [x] Empty states and zero-data handling
- [x] Five local achievements derived from completed history with progress indicators
- [x] Achievement unlock rules documented and unit-tested
- [ ] XP, streak and achievement display verified on a physical Android device

## 4. Android app blocking — Play Store flavor only; policy review pending

- [x] Native discovery of launchable apps without QUERY_ALL_PACKAGES
- [x] Searchable app picker and local user-managed blocklist
- [x] Separate in-app AccessibilityService disclosure and affirmative consent
- [x] User-controlled handoff to Android Accessibility settings and permission-status check
- [x] Native AccessibilityService listens only for window-state changes and reads package names only
- [x] Native app selection synchronised with Android preferences
- [x] Focus timer turns the native enforcement gate on/off for start, pause, reset and completion
- [x] Interruption screen provides allow-once and pause-blocking escape actions
- [x] Native countdown deadline disables blocking and dismisses an open interruption screen at expiry
- [x] AccessibilityService and interruption UI are isolated to the `playStore` product flavor
- [x] Direct sideload preview has no AccessibilityService declaration or compiled blocker code
- [x] FocusOra and known critical system packages are excluded from blocking
- [x] CI tests for the consent gate, app discovery contract and saved selections
- [ ] Physical Android 10 validation on the target tablet, including countdown expiry while the blocker screen is visible
- [ ] Test permission revocation, app restart, device reboot, multi-window and low-memory behaviour
- [ ] Battery/performance validation over a full focus session
- [ ] Complete Play Console Accessibility API declaration and confirm policy approval before Play release

## 5. Release readiness

- [ ] Notifications and background behavior
- [ ] Accessibility and low-end-device performance review
- [ ] Privacy/data handling review
- [ ] Unique application ID, app icon and production release signing
- [ ] Release build, store listing and Play Console checks

Firebase sync, website blocking, YouTube Study Mode, AI coaching and community remain deferred.
