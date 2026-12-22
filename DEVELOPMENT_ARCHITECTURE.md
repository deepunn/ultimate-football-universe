# DEVELOPMENT ARCHITECTURE

## Stack (final engine decision - ADR-004)

- **Engine:** Godot 4.8 stable (official Linux arm64 build runs locally in PRoot)
- **Language:** GDScript
- **Renderer:** GL Compatibility (OpenGL ES 3), matching the Mali GPU / OpenGL ES 3.2 on the device
- **Persistence:** SQLite (via godot-sqlite or built-in ResourceSaver for saves; decided at implementation time)
- **Match engine:** deterministic GDScript simulation core, decoupled from presentation
- **Version control:** git (local), GitHub for remote CI
- **Build:** GitHub Actions x86_64 runner -> Godot headless export -> signed debug APK artifact
- **Device testing:** install APK on the tablet

## Legacy prototype

The original Kotlin/Jetpack Compose prototype lives at the repository root (`app/`, `build.gradle.kts`, ...). It is preserved at git tag `kotlin-prototype-checkpoint` and a tarball backup. Its useful flows (new career, adaptive nav, dashboard) are the reference for migration into Godot. It will not develop independently.

## Local capability split (verified)

| Operation | Local (Termux/PRoot) | Remote CI |
|---|---|---|
| Edit GDScript / scenes / project files | Yes | - |
| Run GDScript logic (`--headless --script`) | Yes | - |
| Godot editor (import, export) | **No** - PRoot crash (ADR-004) | Yes |
| Export Android APK | No | Yes |
| Install + test APK on device | Needs user action | - |

## Project layout

```
godot/                      Godot 4.8 project (the game)
  project.godot
  scenes/                   .tscn scenes
  scripts/                  .gd scripts
  export_presets.cfg        Android export configuration
.github/workflows/          remote build pipeline
app/                        legacy Kotlin prototype (frozen)
*.md                        project state documentation
```

New modules are created only when they contain real code.
