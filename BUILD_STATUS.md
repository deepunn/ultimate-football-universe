# BUILD STATUS

## 2026-12-22 - First successful debug build

- Command: `gradle :app:assembleDebug --no-daemon --console=plain`
- Result: **BUILD SUCCESSFUL** in 5m 23s (35 tasks)
- Output: `app/build/outputs/apk/debug/app-debug.apk` (8.3 MB)
- Signing: Android Debug certificate (apksigner verify OK)
- Manifest: package `com.ufu.game`, versionCode 1, versionName 0.1.0, minSdk 26, compileSdk 35
- Launchable activity: `com.ufu.game.MainActivity`

### Toolchain notes
- JDK 21 (Debian), Gradle 8.13, AGP 8.9.1, Kotlin 2.1.10, Compose BOM 2025.02.00
- aapt2 workaround: Google's aapt2 is x86_64; it runs under `qemu-x86_64` with amd64 multilib libraries.
  `/opt/android-sdk/build-tools/35.0.0/aapt2` is a wrapper script calling `aapt2-x86_64` via qemu,
  wired into Gradle with `android.aapt2FromMavenOverride`.

## 2026-12-22 - Godot foundation

- Godot 4.8 stable (official Linux arm64 build) runs in this PRoot environment.
- Godot editor cannot start under PRoot (SIGSEGV, ADR-004) -> APK export happens on remote CI.
- Godot project created: `godot/` with a first 3D scene (pitch, camera, sun, animated ball) and Android export preset.
- Android export templates 4.8 installed locally for reference.
- No Godot APK built yet; the Kotlin prototype APK remains the only verified APK.

## Pending verification

- [ ] Install and launch the APK on the device (blocked: needs user action - shared storage not mounted in PRoot and `pm install` is not permitted for the app UID)
