# DEVELOPMENT ARCHITECTURE

## Stack (Phase 1 decision)

- **Language:** Kotlin
- **UI:** Jetpack Compose (Material 3 based custom design system)
- **Persistence:** SQLite via Room; JSON for save metadata
- **Match engine:** Pure Kotlin deterministic simulation core, decoupled from rendering
- **Match visualization:** Phase A: 2D tactical pitch (Canvas). Phase B: stylized 3D (OpenGL ES) once the simulation is solid.
- **Build:** Gradle + Android Gradle Plugin, Android SDK in the PRoot Debian environment, APK signed and installed on the device.

## Why not Unity

See `ARCHITECTURE_DECISIONS.md` ADR-001. Short version: Unity Editor cannot run in Termux/PRoot on this tablet, so a Unity pipeline would require a separate PC or cloud build machine that is not part of this setup.

## Module map (planned packages)

```
core/            simulation clock, events, RNG, shared types
database/        Room entities, DAOs, world data generation
simulation/      world simulation, competition progression
football/        players, clubs, tactics, attributes, contracts
match-engine/    deterministic match simulation (pure Kotlin, no Android deps)
club-management/ transfers, finances, training, staff
economy/         club and personal finances
career/          manager career, reputation, life simulation
media/           news, press, social feed
ui/              Compose screens, design system, navigation
audio/           sound and atmosphere
rendering/       match visualization (2D now, 3D later)
tools/           database editor, mod loader
save/            save slots, autosave, migration
android/         app shell, lifecycle, permissions
```

Every package is created only when it has real code. No placeholder scripts.

## Build pipeline

1. JDK (Debian apt)
2. Gradle 8.x (official distribution)
3. Android SDK command-line tools (platforms + build-tools)
4. aapt2 arm64 workaround (Google's prebuilt aapt2 is x86_64; use an arm64 build and point Gradle at it)
5. `./gradlew assembleDebug` -> APK
6. Install and launch on the device for verification

## Testing

- Unit tests for simulation and match engine (JVM, no device needed)
- Instrumented/manual checks for UI, save/load and lifecycle on the device
