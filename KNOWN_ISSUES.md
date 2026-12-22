# KNOWN ISSUES

| # | Issue | Impact | Workaround | Status |
|---|---|---|---|---|
| 1 | Low free RAM (~875 MiB) with heavy swap | Slow builds (5+ min for first build) | Gradle heap capped at 1536m, in-process Kotlin compiler, swap | Mitigated, watch it |
| 2 | No Java | Could not build | Installed JDK 21 via apt | Solved |
| 3 | Google's prebuilt aapt2 is x86_64 | AGP cannot use it on arm64 | aapt2 wrapper via qemu-x86_64 + amd64 multilib libs, `android.aapt2FromMavenOverride` | Solved |
| 4 | No Unity | 3D pipeline must be in-house | Phased 2D -> stylized 3D visualization | Accepted (ADR-001) |
| 5 | Shared storage not mounted in PRoot; `pm install` forbidden for app UID | APK cannot be installed from inside this shell | APK copied to Termux home (`~/ufu-godot-debug.apk`); user installs via `termux-open` | Workaround ready, needs user |
| 6 | Godot editor SIGSEGV under PRoot (all 4.x tested) | No local import/export | Remote CI builds; local GDScript runs still work | Open, documented (ADR-004) |
| 7 | Vulkan support unconfirmed on Mali GPU | Renderer choice | GL Compatibility renderer | Mitigated by design |
