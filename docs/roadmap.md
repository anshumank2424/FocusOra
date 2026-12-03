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

## 4. Android app blocking — in progress

- [x] Native discovery of launchable apps without QUERY_ALL_PACKAGES
- [x] Searchable app picker and local user-managed blocklist
- [x] CI tests for app discovery contract and saved selections
- [ ] Finalize supported Android versions and permission model
- [ ] Implement explicit permission disclosure and affirmative consent
- [ ] Native Android blocking implementation behind a platform interface
- [ ] Clear pause, stop, permission-revocation and failure behavior
- [ ] Physical-device and battery/performance testing

## 5. Release readiness

- [ ] Notifications and background behavior
- [ ] Accessibility and low-end-device performance review
- [ ] Privacy/data handling review
- [ ] Unique application ID, app icon and production release signing
- [ ] Release build, store listing and Play Console checks

Firebase sync, website blocking, YouTube Study Mode, AI coaching and community remain deferred.
