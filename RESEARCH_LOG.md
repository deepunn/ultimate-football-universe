# RESEARCH LOG

## 2026-12-22 - Initial environment discovery

Direct probes (uname, getprop, nproc, free, df, which, curl):
- Android 16 tablet, arm64-v8a, 8 cores, 3.7 GiB RAM + 4 GiB swap, 70 GB free.
- PRoot Debian 13 (trixie) userland; Termux-hosted.
- git, python3, node available; no Java, no Gradle, no Android SDK.

Concluded:
- Unity is not viable in this environment (ADR-001).
- On-device APK builds are the goal; Java + Android SDK must be installed into the Debian userland.

## Pending research topics

- aapt2 arm64 workaround with modern AGP
- Gradle memory tuning for low-RAM devices
- Football data legal sources / fictional world generation
- Compose performance on mid-range tablets
- Deterministic match simulation architectures
