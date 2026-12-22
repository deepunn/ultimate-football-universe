# APK RELEASE HISTORY

| # | Date | Engine | Version | Package | Size | Arch | Signing | Source | Verification |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 2026-12-22 | Kotlin/Compose (legacy prototype) | 0.1.0 (code 1) | com.ufu.game | 8.3 MB | universal (no native libs) | debug | local Gradle build | apksigner OK, aapt badging OK, install pending |
| 2 | 2026-12-22 | Godot 4.8 (GL Compatibility) | 0.1.0 (code 1) | com.ufu.universe | 27 MB | arm64-v8a only | debug (Android Debug cert) | GitHub Actions run 51114341990, commit c18d21c | apksigner OK, aapt badging OK, native libs arm64-v8a verified, install pending |

## Godot APK #2 details

- Workflow: `.github/workflows/android-build.yml` (ubuntu-latest x86_64 runner)
- Artifact: `ufu-debug-apk` (GitHub Actions artifact, 30-day retention)
- Local copy for device: `/data/data/com.termux/files/home/ufu-godot-debug.apk`
- SHA-256: `bc7fb68cc427e81c245f0fa4221a4d501cdbd67d6510d327490d683be7eb3ed4`
- Contents: `lib/arm64-v8a/libgodot_android.so`, `lib/arm64-v8a/libc++_shared.so`, exported `assets/` (main.scn, ball.gdc)
- Launcher: activity-alias `com.godot.game.GodotAppLauncher` (MAIN/LAUNCHER)
- minSdk 24, targetSdk/compileSdk 36

## Verification still pending

- Install and launch on the tablet; confirm the 3D scene (pitch, animated ball) renders with GL Compatibility on the Mali GPU.
