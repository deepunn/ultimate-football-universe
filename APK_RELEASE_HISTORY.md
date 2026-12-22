# APK RELEASE HISTORY

| # | Date | Engine | Version | Package | Size | Arch | Signing | Source | Verification |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 2026-12-22 | Kotlin/Compose (legacy prototype) | 0.1.0 (code 1) | com.ufu.game | 8.3 MB | universal (no native libs) | debug | local Gradle build | apksigner OK, aapt badging OK, install pending |
| 2 | 2026-12-22 | Godot 4.8 (GL Compatibility) | 0.1.0 (code 1) | com.ufu.universe | 27 MB | arm64-v8a only | debug (Android Debug cert) | GitHub Actions run 51114341990, commit c18d21c | apksigner OK, aapt badging OK, native libs arm64-v8a verified, install pending |
| 3 | 2026-12-22 | Godot 4.8 (GL Compatibility) | 0.2.0 (code 2) | com.ufu.universe | 27,599,105 bytes | arm64-v8a only | debug, stable keystore (`CN=UFU Debug`) | GitHub Actions tag run 51120422404, commit 1ff9c23, tag `v0.2.0` | **GitHub Release published**; SHA-256 matches SHA256SUMS.txt; aapt badging OK (0.2.0/code 2); arm64-v8a libs verified; cert SHA-256 89:2B:86:09:...:AF:B3; install pending |
| 4 | 2026-12-22 | Godot 4.8 (GL Compatibility) | 0.3.0 (code 3) | com.ufu.universe | 28,009,094 bytes | arm64-v8a only | debug, stable keystore (`CN=UFU Debug`) | GitHub Actions tag run 51138482358, commit 6320696, tag `v0.3.0` | **GitHub Release published**; SHA-256 matches SHA256SUMS.txt; aapt badging OK (0.3.0/code 3, minSdk 24, target 36); arm64-v8a libs verified; `assets/data/world_real.json` present; cert SHA-256 89:2B:86:09:...:AF:B3; install pending |
| 5 | 2026-12-22 | Godot 4.8 (GL Compatibility) | 0.4.0 (code 4) | com.ufu.universe | 28,042,037 bytes | arm64-v8a only | debug, stable keystore (`CN=UFU Debug`) | GitHub Actions tag run 51151336247, commit a5a0a49, tag `v0.4.0` | **GitHub Release published**; SHA-256 matches SHA256SUMS.txt; aapt badging OK (0.4.0/code 4); arm64-v8a libs + real database + positional engine verified in APK; cert SHA-256 89:2B:86:09:...:AF:B3; install pending |
| 6 | 2026-12-22 | Godot 4.8 (GL Compatibility) | 0.5.0 (code 5) | com.ufu.universe | 28,100,035 bytes | arm64-v8a only | debug, stable keystore (`CN=UFU Debug`) | GitHub Actions tag run 51160427313, commit b746890, tag `v0.5.0` | **GitHub Release published**; SHA-256 matches SHA256SUMS.txt; aapt badging OK (0.5.0/code 5); arm64-v8a libs + real database + 2D match/phone/training scripts verified in APK; cert SHA-256 89:2B:86:09:...:AF:B3; install pending |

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

## GitHub Release v0.2.0 (PUBLISHED)

- Release URL: https://github.com/deepunn/ultimate-football-universe/releases/tag/v0.2.0
- Tag: `v0.2.0` -> commit `1ff9c23` (tactics screen, transfer market v1, neutral=3 tactics balance, 82+42 tests, docs)
- Workflow run: https://github.com/deepunn/ultimate-football-universe/actions/runs/51120422404 (jobs: `build-apk` success, `release` success)
- Assets:
  - `ufu-v0.2.0-debug-arm64.apk` - 27,599,105 bytes - SHA-256 `0ceeede2baf97c777c2e324dd30c62e2845a3722c0282a984ce71ee247df192b`
  - `SHA256SUMS.txt`
- Verified after download: `sha256sum -c SHA256SUMS.txt` OK; `aapt2 dump badging`: package `com.ufu.universe`, versionCode 2, versionName 0.2.0, minSdk 24, targetSdk 36; `lib/arm64-v8a/libgodot_android.so` + `libc++_shared.so`; certificate `CN=UFU Debug, O=Ultimate Football Universe, C=TR` (stable debug keystore, so future debug builds install over this one).
- Local copy of verified APK: `/tmp/release_v020/ufu-v0.2.0-debug-arm64.apk`
- Not yet verified: installation and launch on a physical Android device.


## GitHub Release v0.3.0 (PUBLISHED)

- Release URL: https://github.com/deepunn/ultimate-football-universe/releases/tag/v0.3.0
- Tag: `v0.3.0` -> commit `6320696`
- Workflow run: https://github.com/deepunn/ultimate-football-universe/actions/runs/51138482358 (jobs: `build-apk` success, `release` success)
- Assets:
  - `ufu-v0.3.0-debug-arm64.apk` - 28,009,094 bytes - SHA-256 `f990c20a3a7811ad0b9af553cb42ecbb17f9974082934f603aa80b0ed00bcb41`
  - `SHA256SUMS.txt`
- Verified after download: `sha256sum -c SHA256SUMS.txt` OK; `aapt dump badging`: package `com.ufu.universe`, versionCode 3, versionName 0.3.0, minSdk 24, targetSdk 36; `lib/arm64-v8a/libgodot_android.so` + `libc++_shared.so`; `assets/data/world_real.json` (1,174,307 bytes) included; certificate `CN=UFU Debug, O=Ultimate Football Universe, C=TR` (stable debug keystore).
- Local copy of verified APK: `/tmp/release_v030/ufu-v0.3.0-debug-arm64.apk`
- Not yet verified: installation and launch on a physical Android device.


## GitHub Release v0.4.0 (PUBLISHED)

- Release URL: https://github.com/deepunn/ultimate-football-universe/releases/tag/v0.4.0
- Tag: `v0.4.0` -> commit `a5a0a49`
- Workflow run: https://github.com/deepunn/ultimate-football-universe/actions/runs/51151336247 (build-apk + release success); main-branch run 51151309643 also success
- Assets:
  - `ufu-v0.4.0-debug-arm64.apk` - 28,042,037 bytes - SHA-256 `57680b2d2cd617267a6a887ceda291e6f58aa376b2918b7d215f80e8f042db3c`
  - `SHA256SUMS.txt`
- Verified after download: checksum OK; aapt: `com.ufu.universe` 0.4.0 (code 4); apksigner: `CN=UFU Debug`; APK contains arm64-v8a libs, `assets/data/world_real.json` and `assets/scripts/sim/positional_match.gdc`.
- Local copy of verified APK: `/tmp/release_v040/ufu-v0.4.0-debug-arm64.apk`
- Not yet verified: install and launch on a physical Android device.


## GitHub Release v0.5.0 (PUBLISHED)

- Release URL: https://github.com/deepunn/ultimate-football-universe/releases/tag/v0.5.0
- Tag: `v0.5.0` -> commit `b746890`
- Workflow run: https://github.com/deepunn/ultimate-football-universe/actions/runs/51160427313 (build-apk + release success); main-branch run 51160401610 also success
- Assets:
  - `ufu-v0.5.0-debug-arm64.apk` - 28,100,035 bytes - SHA-256 `60be537e22697d75d6d9fa17931db60a7af7b21a2965c3f16e4099848489eab3`
  - `SHA256SUMS.txt`
- Verified after download: checksum OK; aapt: `com.ufu.universe` 0.5.0 (code 5); apksigner: `CN=UFU Debug`; APK contains arm64-v8a libs, the real database and the 2D match / phone / training scripts.
- Local copy of verified APK: `/tmp/release_v050/ufu-v0.5.0-debug-arm64.apk`
- Not yet verified: install and launch on a physical Android device.
