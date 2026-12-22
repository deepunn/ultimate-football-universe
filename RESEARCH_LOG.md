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

## Pending research topics

- aapt2 arm64 workaround with modern AGP
- Gradle memory tuning for low-RAM devices
- Football data legal sources / fictional world generation
- Compose performance on mid-range tablets
- Deterministic match simulation architectures
