# CURRENT TASK

**Task:** Toolchain bring-up - JDK, Gradle, Android SDK, aapt2 arm64 workaround, first debug APK.

**Steps:**
1. Install JDK via apt
2. Download Gradle 8.x
3. Download Android command-line tools, accept licenses, install platform + build-tools
4. Configure aapt2 override for arm64
5. Create minimal app module and build a debug APK
6. Install and launch on the device

**Done when:** `app-debug.apk` exists, is signed, installs, and opens a real screen on the tablet.
