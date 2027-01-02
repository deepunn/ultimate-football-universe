# UFU Android Test Report

Date: 2027-01-02
Environment: Linux aarch64 (PRoot/Android-hosted), no physical Android device attached, no `adb` installed.

## What was verified
- Godot headless available: `4.8.stable.official.6b1d9928d` at `/usr/local/bin/godot`.
- Core tests command: `godot --headless --path godot --script res://tests/run_tests.gd` (CI-equivalent) → **1207 passed, 0 failed, EXIT:0**.
- UI smoke command: `godot --headless --path godot --script res://tests/test_ui.gd` (CI-equivalent) → **223 passed, 0 failed** (previous verified run; new UI checks added, re-run in progress).
- Project imports in headless mode without parse error.
- CI workflow reviewed: `.github/workflows/android-build.yml` runs core tests, UI smoke, export debug APK, verifies with aapt/apksigner.
- New v2 remaining-feature modules compile and integrate (club_history, club_management, inbox, medical, stats_history).

## What was not verified (blocked)
- Real Android device install/launch.
- Logcat/crash logs from device.
- Touch performance/FPS/RAM/battery on physical handset.
- APK install/update behavior on real device.
- OOM/raw-asset crash hypotheses on device.

## Android build status
- CI Android workflow builds the debug APK; last known good CI core run `53159215340` (`3446e66`) succeeded.
- Release APK is stale (versionCode 126 / versionName 1.2.6) and must be refreshed to versionCode 130 / versionName 1.3 after verified fixes and green CI.
- No claim of installable APK from this session.

## Honest limitation
No physical-device Android verification was possible in this environment. Any device behavior is unverified.
