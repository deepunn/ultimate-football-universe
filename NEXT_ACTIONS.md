# NEXT ACTIONS

New user direction (2026-12-23): quality of the existing engines first, then visuals, before more new systems.

1. **User:** install the latest APK on the tablet and confirm the app launches; authorize the eventual v1.0.0 release (main is at v0.21.0 work, unreleased).
2. PRIORITY 1 - quality pass: positional match engine, AI, transfers, finances, training, injuries, set pieces, weather, half-time flow, world simulation. Measure, find weaknesses, fix them, add regression tests.
3. PRIORITY 2 - visuals: 2D match graphics, 3D match graphics, menu, phone UI, press-conference presentation (people on screen, random journalist asking questions).
4. Remaining major systems: continental competitions, database editor, mod manager, live in-play management, skeletal animation.

## Blocked

- On-device APK verification needs the user (shared storage not mounted in PRoot; `pm install` forbidden).
- Publishing a GitHub release requires explicit user authorization.
