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
- ~~Corners and fouls far below real football; penalties far above.~~ Addressed in v0.23.0 (~8 corners, ~17 fouls, ~0.45 penalties per match over 20 matches). Still short of ~10 corners / ~22 fouls and above ~0.25 penalties.
- Pass completion is now counted correctly and is ~44% (real ~75-85%): the engine still has too many interceptions.
- Shots on target ~26% (real ~33%); xG is now calibrated against goals.
- No off-ball run variety, role-specific behaviour or mid-half opponent AI reaction yet.

### After the engine work
- ~~Continental competitions~~ (done in v0.26.0), ~~database editor~~ (done in v0.27.0), mod manager, live in-play management, skeletal animation.
- Visual/UI overhaul last (2D match graphics, 3D match graphics, menus, phone UI, press-conference presentation with people on screen and a random journalist).

## Immediate / user actions

1. **User:** install the latest APK on the tablet and confirm the app launches; authorize the eventual v1.0.0 release (main is at v0.22.0 work, unreleased).

## Blocked

- On-device APK verification needs the user (shared storage not mounted in PRoot; `pm install` forbidden).
- Publishing a GitHub release requires explicit user authorization.
