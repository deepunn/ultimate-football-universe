# BUILD STATUS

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
- Previous verified runs: 51114341990 (c18d21c), 51115108658 (8fcc9d1) - both success, 27 MB APK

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
