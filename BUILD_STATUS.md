# BUILD STATUS

## 2026-12-23 - main-branch CI verification (v0.15.0-v0.25.0 work)

- Checked with the GitHub Actions API using the existing credentials (the token was never printed):
  - `15e8a95` (v0.22.0): Android Build - **success**
  - `b630e95` (v0.23.0): Android Build - **success**
  - `ae9be61` (v0.24.0): Android Build - **success**
  - `04142c6` (v0.25.0): run started (in progress at the time of the check)
- Earlier runs `17ab5f7`, `39387ca`, `bd9e651`, `09ec117` also completed successfully.
- Each run runs the core and UI suites before exporting, so the CI APK builds double as an independent test pass. No GitHub Release or tag was created for these versions.

## 2026-12-22 - v0.5.0 GitHub Release (PUBLISHED, VERIFIED)

- Tag `v0.5.0` -> commit `b746890`; workflow run **51160427313**: `build-apk` success, `release` success
- Release: https://github.com/deepunn/ultimate-football-universe/releases/tag/v0.5.0
- Assets: `ufu-v0.5.0-debug-arm64.apk` (28,100,035 bytes, SHA-256 `60be537e22697d75d6d9fa17931db60a7af7b21a2965c3f16e4099848489eab3`), `SHA256SUMS.txt`
- Post-download verification: checksum OK, aapt badging OK (0.5.0 / code 5 / minSdk 24 / target 36), arm64-v8a libs, real database, 2D match/phone/training scripts included, stable debug cert `CN=UFU Debug`

## 2026-12-22 - v0.4.0 GitHub Release (PUBLISHED, VERIFIED)

- Tag `v0.4.0` -> commit `a5a0a49`; workflow run **51151336247**: `build-apk` success, `release` success
- Release: https://github.com/deepunn/ultimate-football-universe/releases/tag/v0.4.0
- Assets: `ufu-v0.4.0-debug-arm64.apk` (28,042,037 bytes, SHA-256 `57680b2d2cd617267a6a887ceda291e6f58aa376b2918b7d215f80e8f042db3c`), `SHA256SUMS.txt`
- Post-download verification: checksum OK, aapt badging OK (0.4.0 / code 4 / minSdk 24 / target 36), arm64-v8a libs, real-world database and positional engine included, stable debug cert `CN=UFU Debug`

## 2026-12-22 - v0.3.0 GitHub Release (PUBLISHED, VERIFIED)

- Tag `v0.3.0` -> commit `6320696`; workflow run **51138482358** (`push` tag): `build-apk` success, `release` success
- Release: https://github.com/deepunn/ultimate-football-universe/releases/tag/v0.3.0
- Assets: `ufu-v0.3.0-debug-arm64.apk` (28,009,094 bytes, SHA-256 `f990c20a3a7811ad0b9af553cb42ecbb17f9974082934f603aa80b0ed00bcb41`), `SHA256SUMS.txt`
- Post-download verification: checksum OK, aapt badging OK (0.3.0 / code 3 / minSdk 24 / target 36), arm64-v8a libs, real-world database included, stable debug cert `CN=UFU Debug` (SHA-256 89:2B:86:09:...:AF:B3)
- Preceding main-branch runs for the same work: 51137191133 (38f9eec) success, 51137669552 (53934a5) success, 51138454619 (6320696) success

## 2026-12-22 - v0.2.0 GitHub Release (PUBLISHED, VERIFIED)

- Tag `v0.2.0` -> commit `1ff9c23`; workflow run **51120422404** (`push` tag): `build-apk` success, `release` success
- Steps verified green in the tag run: core tests, UI smoke test, export templates, keystore decode, import, export debug APK, APK verification, artifact upload, release publish
- Release: https://github.com/deepunn/ultimate-football-universe/releases/tag/v0.2.0
- Assets: `ufu-v0.2.0-debug-arm64.apk` (27,599,105 bytes, SHA-256 `0ceeede2baf97c777c2e324dd30c62e2845a3722c0282a984ce71ee247df192b`), `SHA256SUMS.txt`
- Post-download verification: checksum OK, aapt2 badging OK (0.2.0 / code 2 / minSdk 24 / target 36), arm64-v8a libs, stable debug cert `CN=UFU Debug` (SHA-256 89:2B:86:09:...:AF:B3)
- Main-branch run for the same commit: 51120396650 - success

## 2026-12-22 - v0.2.0 pipeline (tests + stable keystore + release job)

- Workflow: `.github/workflows/android-build.yml`
- Triggers: push to `main`, tags `v*`, `workflow_dispatch`
- Steps: checkout -> JDK 17 -> download Godot 4.8 -> **core tests** -> **UI smoke test** -> export templates ->
  decode stable debug keystore (`ci/debug.keystore.b64`) -> patch preset keystore path -> import -> export debug APK ->
  verify (aapt badging, apksigner verify, sha256) -> upload artifact `ufu-debug-apk`
- Release job (`if: refs/tags/v*`, `permissions: contents: write`): downloads artifact, renames to
  `ufu-<tag>-debug-arm64.apk`, writes `SHA256SUMS.txt`, publishes GitHub Release via `softprops/action-gh-release@v2`
- Version: 0.2.0 (versionCode 2), package `com.ufu.universe`, arm64-v8a, minSdk 24, target/compile 36
- Stable debug keystore: `ci/debug.keystore.b64` (alias `androiddebugkey`, CN=UFU Debug, O=Ultimate Football Universe, C=TR) -> all CI builds share one signing certificate (over-install updates work)
- Verified run with tests + stable keystore: **51119239059** (commit c83c24e) - success; artifact `ufu-debug-apk` 27,369,018 bytes; downloaded and inspected: versionCode 2, versionName 0.2.0, arm64-v8a libs, certificate `CN=UFU Debug, O=Ultimate Football Universe, C=TR`, SHA-256 `b3a758b7ae27f5724b6f162d43df05efdf3598eba02b19952a5ee72e93f975b6`
- Previous verified runs: 51114341990 (c18d21c), 51115108658 (8fcc9d1) - both success, 27 MB APK
- Note: the release tag `v0.2.0` is built after tactics + transfer market were added; its SHA-256 is recorded in APK_RELEASE_HISTORY.md once the release job completes

## 2026-12-22 - First Godot 4.8 APK via GitHub Actions (VERIFIED)

- Run: https://github.com/deepunn/ultimate-football-universe/actions/runs/51114341990
- Commit: `c18d21c`, result: **success**
- APK: 27 MB, package `com.ufu.universe`, versionName 0.1.0, minSdk 24, target 36
- Native libs: `lib/arm64-v8a/libgodot_android.so`, `lib/arm64-v8a/libc++_shared.so`
- Signed: Android Debug certificate (apksigner verify OK)
- Launcher: activity-alias `com.godot.game.GodotAppLauncher`
- SHA-256: `bc7fb68cc427e81c245f0fa4221a4d501cdbd67d6510d327490d683be7eb3ed4`

## 2026-12-22 - Kotlin prototype debug build (legacy)

- Command: `gradle :app:assembleDebug --no-daemon --console=plain` -> **BUILD SUCCESSFUL** in 5m 23s
- Output: `app/build/outputs/apk/debug/app-debug.apk` (8.3 MB), package `com.ufu.game`, versionName 0.1.0
