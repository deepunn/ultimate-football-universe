# NEXT ACTIONS

User direction (2026-12-23): engine and simulation quality first, then remaining systems, visuals last.

## UFU - ENGINE AND SIMULATION IMPROVEMENT PLAN (current roadmap)

### Priority bug fixes (correctness first) - DONE in v0.22.0
1. ~~Make the tempo and width tactics genuinely effective in the positional match engine.~~ Done (`tactic_factors`; tempo -> decision rate + stamina, width -> shape).
2. ~~Fix the offside check so it also takes the ball's position into account.~~ Done.
3. ~~Process injury recovery correctly for players of opponent clubs.~~ Done (`LeagueSim.weekly_recovery` for every club).
4. ~~Make the tactical-training `positioning` attribute consistent with the player data model.~~ Done (real attributes + filtering).
5. ~~When a youth player is released, prevent player ID/data drift in the real-world save/load system.~~ Done (presence bitmap; old saves unchanged).

### Deepen the match engine (in progress)
- Improve player decisions, off-ball runs and positioning behaviour.
- Improve pass variety, ball control, shot decisions and ball physics.
- Improve pressing, defensive line, attacking transitions and team coordination.
- Make player roles and tactical instructions genuinely affect the simulation.
- Make goalkeeper and defensive AI more realistic.
- Make the opponent AI change tactics in response to in-match developments.

### Measured weaknesses to fix during the engine work
- Positional engine corners (~2/match) and fouls (~9/match) are far below real football (~10 corners, ~22 fouls); penalties (~0.75/match) are far above (~0.25).
- Pass completion is under-counted (only the intended receiver counts as completed); the pass error model is also generous.
- xG in the positional engine (~3.8) runs well above actual goals (~2.7).

### After the engine work
- Continental competitions, database editor, mod manager, live in-play management, skeletal animation.
- Visual/UI overhaul last (2D match graphics, 3D match graphics, menus, phone UI, press-conference presentation with people on screen and a random journalist).

## Immediate / user actions

1. **User:** install the latest APK on the tablet and confirm the app launches; authorize the eventual v1.0.0 release (main is at v0.22.0 work, unreleased).

## Blocked

- On-device APK verification needs the user (shared storage not mounted in PRoot; `pm install` forbidden).
- Publishing a GitHub release requires explicit user authorization.
