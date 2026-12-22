# KNOWN ISSUES

| # | Issue | Impact | Workaround | Status |
|---|---|---|---|---|
| 1 | Low free RAM (~875 MiB) with heavy swap | Slow local builds | CI builds; local only headless tests + xvfb renders | Mitigated |
| 2 | No Java (resolved) | - | Installed JDK 21 via apt | Solved |
| 3 | Google's prebuilt aapt2 is x86_64 | AGP cannot use it on arm64 | aapt2 wrapper via qemu-x86_64 (legacy Kotlin build) | Solved (legacy) |
| 4 | No Unity | 3D pipeline must be in-house | Godot 4.8 | Closed (ADR-004) |
| 5 | Shared storage not mounted in PRoot; `pm install` forbidden | APK cannot be installed from this shell | Publish via GitHub Releases; user installs | Workaround ready, needs user |
| 6 | Godot editor SIGSEGV under PRoot | No local import/export | Remote CI builds; local GDScript runs + xvfb OpenGL3 rendering work | Open (ADR-004) |
| 7 | Vulkan support unconfirmed on Mali GPU | Renderer choice | GL Compatibility renderer | Mitigated by design |
| 8 | Stylized 3D match is simple (capsule players, scripted ball, no skeletal animation) | Visual fidelity far from "realistic 3D match" in master prompt | Treated as v1 presentation; polish planned | Accepted for v0.2.0 |
| 9 | On-device launch of Godot APK not yet verified | Real-device rendering unconfirmed | User install + report | Open |
