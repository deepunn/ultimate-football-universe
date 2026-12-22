# ARCHITECTURE DECISIONS

## ADR-001: Game engine and platform stack

- **Date:** 2026-12-22
- **Status:** Accepted (user directive said "do everything"; environment forces the choice)

### Context

The project directive prefers Unity 6 LTS + URP + C# for a 3D football game targeting an Android APK. The actual development environment is Termux/PRoot on an Android tablet. Unity Editor is a desktop application; it cannot run inside this environment, and there is no separate PC or cloud build machine configured.

### Decision

Build as a **native Android app in Kotlin**: Jetpack Compose for the management UI, Room/SQLite for the world database, a pure-Kotlin deterministic match engine, and a phased match visualization (2D tactical view first, stylized 3D later via OpenGL ES). Build real APKs on-device through Gradle + Android SDK in the PRoot Debian environment.

### Consequences

- Positive: the whole pipeline (code, build, install, test) runs on the one device the user owns.
- Positive: the match engine is testable on the JVM without a device.
- Negative: no Unity asset store, no prebuilt 3D pipeline; the 3D presentation will be simpler and must be built in-house.
- Revisit: if the user later provides a PC or cloud machine with Unity, a Unity presentation layer could be reconsidered - the simulation core is engine-agnostic Kotlin and could keep running behind it or be ported.

## ADR-004: Godot engine adoption and remote build pipeline

- **Date:** 2026-12-22
- **Status:** Accepted (user decision), with a verified environment constraint

### Context

User's final decision: Godot 4 + GDScript + Android APK + remote automated build pipeline. Verified facts in this environment:
- Godot 4.8 stable (latest, 10 Dec 2026) has official Linux arm64 builds and the binary runs in this PRoot environment (`--version` OK).
- GDScript executes headless: `godot --headless --script res://smoke.gd` prints and exits correctly.
- The **Godot editor crashes with SIGSEGV on startup** in PRoot: tested 4.6, 4.7, 4.8 (arm64 native) and 4.8 x86_64 under qemu-x86_64 - identical crash in `free()` on a worker thread during editor initialization. Not project-specific (empty project), not display-specific (headless and Xvfb both crash).

### Decision

- Godot 4.8 is the game engine; GDScript is the primary language.
- **Local (Termux/PRoot):** code editing, GDScript logic runs and tests via `--headless --script`, git. No editor, no local APK export.
- **Remote CI (GitHub Actions):** project import, Android APK export, artifact upload (`.github/workflows/android-build.yml`).
- Renderer: GL Compatibility (OpenGL ES 3) because the device GPU (Mali, MT6789) reports OpenGL ES 3.2 and Vulkan support is unconfirmed.
- The Kotlin prototype (tag `kotlin-prototype-checkpoint`) is preserved as a legacy reference; gameplay migrates to Godot.

### Consequences

- Requires a GitHub repository and the user's GitHub account/credentials for the remote pipeline - a genuine external dependency.
- Quick logic iteration is still possible locally; full APK verification happens via CI + device install.

## ADR-002: Project root

- The workspace `/root/projeler/ilk-proje` is the project root (it was empty; no nested directory).

## ADR-003: Documentation is state

- Project state lives in versioned markdown files (PROJECT_STATUS, NEXT_ACTIONS, etc.) so any future session can resume without prior conversation context.

## ADR-005: JSON save files instead of SQLite

- **Date:** 2026-12-22
- **Status:** Accepted

### Context

The world state is a single object graph (career + world + clubs + players + leagues) that is mutated in memory and must be persisted on Android. A native SQLite addon would require an extra GDExtension compiled per ABI; the Godot editor cannot run locally to manage addons.

### Decision

Serialize the whole career to JSON (`Career.to_dict()` / `from_dict`) and store each slot as a two-part file under `user://saves/slot_N.json`: a header line with format version, SHA-256 checksum, metadata and timestamp, followed by the JSON payload. Before overwriting, the previous file is copied to `slot_N.bak.json`; loading verifies the checksum and falls back to the backup if the main file is corrupt.

### Consequences

- No native dependencies; works identically on device and in headless CI tests.
- Save/load of the full 192-club world (~800 KB) takes ~0.1 s on the target tablet, acceptable for slot saves and match-end autosave.
- Fine for current scale; if the world grows to thousands of leagues, incremental/chunked saves or a database will be needed.

## ADR-006: Release pipeline on GitHub Actions

- **Date:** 2026-12-22
- **Status:** Accepted

### Decision

- Tests (core + UI smoke) run in CI before export; a failing test blocks the APK.
- All builds are signed with one committed debug keystore (`ci/debug.keystore.b64`, base64 of a standard debug key) so successive APKs can be installed over each other.
- Pushing a tag `v*` runs the same build job and then a `release` job (`permissions: contents: write`) that renames the APK to `ufu-<tag>-debug-arm64.apk`, writes `SHA256SUMS.txt` and publishes a GitHub Release with `softprops/action-gh-release@v2`.

### Consequences

- Users download a stable, checksummed APK from Releases; the user's tablet is never targeted directly.
- Still debug-signed; a proper release keystore (kept secret) is required before any store distribution.

## ADR-007: Local visual verification through Xvfb + OpenGL3

- **Date:** 2026-12-22
- **Status:** Accepted

### Context

The Godot editor crashes under PRoot, but the runtime was not tested with a real renderer until now.

### Decision

Run the project runtime (not the editor) under `xvfb-run` with `--rendering-driver opengl3` and save viewport screenshots from a SceneTree helper script (`tests/_shot.gd`). This works locally on the tablet under PRoot with Mesa software rendering and is used to visually review every screen.

### Consequences

- UI/3D regressions can be caught locally without CI round-trips or a device.
- Software rendering does not prove Mali GPU driver behaviour; final on-device launch remains a user-verified step.
