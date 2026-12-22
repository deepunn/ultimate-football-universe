# RESEARCH LOG

## 2026-12-22 - Initial environment discovery

Direct probes (uname, getprop, nproc, free, df, which, curl):
- Android 16 tablet, arm64-v8a, 8 cores, 3.7 GiB RAM + 4 GiB swap, 70 GB free.
- PRoot Debian 13 (trixie) userland; Termux-hosted.
- git, python3, node available; no Java, no Gradle, no Android SDK.

Concluded:
- Unity is not viable in this environment (ADR-001).
- On-device APK builds are the goal; Java + Android SDK must be installed into the Debian userland.

## 2026-12-22 - On-device Android build pipeline

Findings:
- Debian 13 provides JDK 21, apksigner, zipalign, aapt (arm64) - but not aapt2.
- Google's SDK aapt2 (build-tools 35.0.0) is x86_64-only. Solution that worked:
  amd64 multilib libs (`libc6:amd64`, `libstdc++6:amd64`, `zlib1g:amd64`) + `qemu-user`,
  then a wrapper script placed at the build-tools `aapt2` path, wired via
  `android.aapt2FromMavenOverride`.
- AGP 8.9.1 + Gradle 8.13 + Kotlin 2.1.10 + Compose BOM 2025.02.00 built successfully on-device
  (5m 23s first build, no daemon, 1536m heap).

## 2026-12-22 - Godot engine verification

Findings:
- Godot 4.8 stable: official Linux arm64 build runs natively here (`4.8.stable.official`).
- `--headless --script` GDScript execution works.
- Editor mode (import/export path) SIGSEGVs under PRoot on every 4.x version tested (4.6/4.7/4.8 arm64, 4.8 x86_64 via qemu), even under Xvfb, with seccomp off, single-thread and malloc tunables. Stripped binary, no symbols; crash inside `free()` on a worker thread during editor init.
- Conclusion: remote CI for import/export is mandatory (ADR-004).
- Device GPU: Mali (MT6789 / Helio G99 class), OpenGL ES 3.2, `/dev/mali0` present; Vulkan not confirmed.

## 2026-12-22 - GitHub Actions pipeline

- GitHub repo: deepunn/ultimate-football-universe (public, main branch).
- Token: fine-grained PAT stored outside repo (chmod 600); after permission fix (Contents/Workflows/Actions read+write) push works.
- First CI run failed at `android-actions/setup-android@v3` (old sdkmanager, package `tools` removed).
  Fix: drop the action, use runner's preinstalled SDK at /usr/local/lib/android/sdk via ANDROID_HOME; setup-java@v5.
- Second run: success. Godot 4.8 imported and exported the project on ubuntu-latest; APK artifact verified locally
  (arm64-v8a, debug-signed, 27 MB).

## Pending research topics

- aapt2 arm64 workaround with modern AGP
- Gradle memory tuning for low-RAM devices
- Football data legal sources / fictional world generation
- Compose performance on mid-range tablets
- Deterministic match simulation architectures
