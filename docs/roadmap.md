# FocusOra Implementation Roadmap

The roadmap is milestone-based rather than date-based. A milestone moves to complete only after its acceptance checks pass.

## 1. Focus foundation — in progress

- [x] Flutter app bootstrap, dark Material 3 theme and brand palette
- [x] Riverpod and GoRouter foundation
- [x] Dashboard and Focus Horizon artwork
- [x] Pomodoro, Deep Focus, custom countdown and stopwatch controls
- [ ] Run dependency resolution and commit the regenerated lockfile
- [ ] Run formatter, analyzer and widget tests in Codespaces
- [ ] Build and install a debug APK on the Android test device
- [ ] Fix any failures found by those checks

## 2. Personal progress — next

- [ ] Define a session record model and local repository
- [ ] Persist completed sessions and recover safely after app relaunch
- [ ] Build daily and weekly analytics from real records
- [ ] Add XP, streaks and achievements with documented rules

## 3. Android app blocking

- [ ] Finalize the supported Android-version and permission matrix
- [ ] Implement app discovery and blocklist management
- [ ] Implement the native blocking service and communication boundary
- [ ] Handle permission revocation, reboot, stop and failure cases
- [ ] Test on physical devices before enabling the feature in the UI

## 4. Release readiness

- [ ] Background-safe timer recovery and optional notifications
- [ ] Accessibility and low-end-device performance review
- [ ] Privacy/data handling review
- [ ] App icon, package identifier and release signing decisions
- [ ] Release build, store listing and Play Console checks

## Later, not MVP blockers

Firebase sync, website blocking, YouTube Study Mode, AI coach, community and study-pet progression.
