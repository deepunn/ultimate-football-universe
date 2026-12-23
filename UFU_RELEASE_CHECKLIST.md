# UFU RELEASE CHECKLIST

Policy: no small/public releases. Publish one big release when the major systems are complete, tested and the APK is built by CI. The user waived the physical-device verification gate on 2026-12-23 (device verification is still recommended). Publishing a GitHub Release/tag requires explicit user authorization.

Current state: main at v0.18.0 work (unreleased); last published release v0.5.0. Version is 0.18.0 / versionCode 18.

## Before tagging a release

- [ ] All major systems in `UFU_FEATURE_MATRIX.md` at level 4+ (or explicitly deferred in release notes)
- [ ] Core tests pass: `godot --headless --path godot --script res://tests/run_tests.gd` (currently 421/421)
- [ ] UI tests pass: `godot --headless --path godot --script res://tests/test_ui.gd` (currently 142/142)
- [ ] Main scene boots clean: `godot --headless --path godot --quit-after 3`
- [ ] Screenshots regenerated and inspected (`tests/_shot.gd` + `tests/_shot_match.gd` -> `docs/screenshots/`)
- [ ] Version bumped consistently: `godot/project.godot` (`config/version`), `godot/export_presets.cfg` (`version/code`, `version/name`), `menu_screen.gd`, `settings_screen.gd`
- [ ] Docs updated: `PROJECT_STATUS.md`, `UFU_PROGRESS.md`, `UFU_FEATURE_MATRIX.md`, `UFU_TEST_REPORT.md`, `UFU_PERFORMANCE_REPORT.md`, `UFU_RELEASE_CHECKLIST.md`, `TEST_STATUS.md`, `BUILD_STATUS.md`, `APK_RELEASE_HISTORY.md`, `README.md`, `CURRENT_TASK.md`, `NEXT_ACTIONS.md`, `KNOWN_ISSUES.md`
- [ ] No secrets/tokens/keystores in the repo (`git status`, `git diff --cached`)
- [ ] Working tree clean and pushed to `main`
- [ ] CI `build-apk` run for the release commit is green (tests + import + export + aapt/apksigner verification)
- [ ] **User authorization obtained** for the release tag

## Tagging and publishing

- [ ] Tag `vX.Y.Z` on the verified commit and push the tag (triggers the release workflow)
- [ ] Confirm the GitHub Release has `ufu-vX.Y.Z-debug-arm64.apk` and `SHA256SUMS.txt`
- [ ] Download the APK, verify `sha256sum -c SHA256SUMS.txt`, `aapt dump badging` (package `com.ufu.universe`, versionCode/versionName, minSdk 24, targetSdk 36), arm64-v8a libs, stable debug certificate
- [ ] Record the run ID, APK size, checksum and verification in `APK_RELEASE_HISTORY.md` and `BUILD_STATUS.md`

## Device verification (requires the user)

- [ ] (Waived by the user 2026-12-23) Install the APK on the Android tablet (allow unknown apps)
- [ ] Launch, create a new career with the real database, play a match in 2D and 3D
- [ ] Check boardroom, player talk, interactive half time, transfers, youth, media, phone, save/load, next season
- [ ] Capture landscape and portrait screenshots; record device model, Android version and any issues in `MOBILE_UI_QA_REPORT.md` / `KNOWN_ISSUES.md`

## Post-release

- [ ] Update `PROJECT_STATUS.md` and `README.md` download links
- [ ] Close the release checklist items in `UFU_NIGHT_LOG.md` / `AUTONOMOUS_WORKLOG.md`
