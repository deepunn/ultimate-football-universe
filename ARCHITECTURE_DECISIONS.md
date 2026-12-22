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

## ADR-002: Project root

- The workspace `/root/projeler/ilk-proje` is the project root (it was empty; no nested directory).

## ADR-003: Documentation is state

- Project state lives in versioned markdown files (PROJECT_STATUS, NEXT_ACTIONS, etc.) so any future session can resume without prior conversation context.
