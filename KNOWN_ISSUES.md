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
| 8 | 3D match players are procedural figures without skeletal animation | Visual fidelity below a AAA match engine | Improved stadium/presentation in v0.3.0; animation backlogged | Open |
| 9 | On-device launch of Godot APK not yet verified | Real-device rendering unconfirmed | User install + report | Open |
| 10 | World build/load takes ~2 s on the tablet | Slight delay on new career / loading a save | Loading screen on new career; save load happens on a menu action | Accepted |
| 11 | Real database covers 53 leagues, not the master prompt's ~298 | Less global depth | Pipeline can add more leagues (`tools/`); engine already scales | Open |
| 12 | Club names/squads come from Wikipedia at a point in time | Rosters drift from reality | Re-run the pipeline to refresh | Accepted |
