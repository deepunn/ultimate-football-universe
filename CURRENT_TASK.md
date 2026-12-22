# CURRENT TASK

**Task:** v0.2.0 vertical slice is built, tested locally and pushed. CI builds the APK, tests run before export,
and pushing a `v*` tag publishes a GitHub Release with the APK + SHA256SUMS.

**Next (agent):**
- Watch CI run for this push; verify APK artifact + signature fingerprint (stable debug keystore).
- Tag `v0.2.0` pushed; verify the release job publishes APK + SHA256SUMS to GitHub Releases.
- Then training / finances / expanded world.

**Next (user):**
- Download the APK from GitHub Releases and install it on the tablet; report whether it launches and renders.
