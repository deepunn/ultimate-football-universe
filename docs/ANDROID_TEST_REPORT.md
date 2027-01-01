# UFU Android Test Report

Date: 2026-12-30
Environment: Linux aarch64 (PRoot/Android-hosted), no physical Android device attached, no `adb` installed.

## What was verified
- Godot headless available: `4.8.stable.official.6b1d9928d` at `/usr/local/bin/godot`.
- Core tests command: `godot --headless --path godot --script res://tests/run_tests.gd` (CI-equivalent).
- UI smoke command: `godot --headless --path godot --script res://tests/test_ui.gd` (CI-equivalent).
- Project imports in headless mode (`godot --headless --path godot --quit`) without parse error.
- CI workflow reviewed: `.github/workflows/android-build.yml` runs core tests, UI smoke, export debug APK, verifies with aapt/apksigner.

## What was not verified (blocked)
- Real Android device install/launch.
- Logcat/crash logs from device.
- Touch performance/FPS/RAM/battery on physical device.
- APK install/update behavior on real handset.

## Local test status (this session)
- Core tests: started after P0 fixes; result pending (long-running).
- UI smoke: previous run exposed signature mismatch (`app.start_next_season` args) and rollover hang; fixed locally; rerun pending after core tests.

## Android build status
- Last GitHub Actions run `52791050192` (commit `14a8dc9`) failed at core tests; APK not built.
- No claim of installable APK from this session.

## Honest limitation
No physical-device Android verification was possible in this environment. Any device behavior is unverified.
