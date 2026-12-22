# BUILD STATUS

## 2026-12-22 - Godot 4.8 APK via GitHub Actions (VERIFIED)

- Workflow: `.github/workflows/android-build.yml`
- Run: https://github.com/deepunn/ultimate-football-universe/actions/runs/51114341990
- Commit: `c18d21c` (CI fix), run result: **success**
- Artifact: `ufu-debug-apk` (27 MB) - downloaded and inspected locally
- APK: package `com.ufu.universe`, versionName 0.1.0, minSdk 24, target 36
- Native libs: `lib/arm64-v8a/libgodot_android.so`, `lib/arm64-v8a/libc++_shared.so` (arm64 only, as configured)
- Signed: Android Debug certificate (apksigner verify OK)
- Launcher: activity-alias `com.godot.game.GodotAppLauncher`
- Local copy for install: `/data/data/com.termux/files/home/ufu-godot-debug.apk`

### CI notes
- `android-actions/setup-android@v3` fails on current runners (old sdkmanager looks for removed `tools` package).
  Removed; the runner's preinstalled SDK at `/usr/local/lib/android/sdk` is used via `ANDROID_HOME`.
- Godot 4.8 + export templates downloaded from official downloads.godotengine.org in the workflow.
- Reproducibility: a second run triggered by the docs checkpoint push (see `APK_RELEASE_HISTORY.md`).

## 2026-12-22 - Kotlin prototype debug build (legacy)

- Command: `gradle :app:assembleDebug --no-daemon --console=plain`
- Result: **BUILD SUCCESSFUL** in 5m 23s (35 tasks)
- Output: `app/build/outputs/apk/debug/app-debug.apk` (8.3 MB)
- Signing: Android Debug certificate (apksigner verify OK)
- Manifest: package `com.ufu.game`, versionCode 1, versionName 0.1.0, minSdk 26, compileSdk 35
- Launchable activity: `com.ufu.game.MainActivity`

### Toolchain notes (legacy)
- JDK 21 (Debian), Gradle 8.13, AGP 8.9.1, Kotlin 2.1.10, Compose BOM 2025.02.00
- aapt2 workaround: Google's aapt2 is x86_64; it runs under `qemu-x86_64` with amd64 multilib libraries.
  `/opt/android-sdk/build-tools/35.0.0/aapt2` is a wrapper script calling `aapt2-x86_64` via qemu,
  wired into Gradle with `android.aapt2FromMavenOverride`.

## Pending verification

- [ ] Install and launch the Godot APK on the device (user action: `termux-open ~/ufu-godot-debug.apk` in Termux)
