# CURRENT TASK

**Task:** v0.24.0 - match engine deepening pass 2. 497 core + 153 UI tests pass on main (unreleased).

**Completed this iteration:**
- Off-ball movement: players in possession drift away from their nearest marker to offer a cleaner passing option (combined with the passer's open-man preference from v0.23.0).
- Player roles now weight shot decisions (attackers shoot more, defenders recycle).
- Robust scenario tests: the red-card carry-over scenario is injected deterministically instead of hunting a rare seed; the injury scenario searches a suitable seed at runtime (excluding GK injuries) and asserts the actual substitution event.
- Tests: 497 core + 153 UI. Docs updated.

**Next (agent):**
- Continue the engine plan: pressing/defensive line/attacking transitions/team coordination, goalkeeper and defensive AI, opponent AI reactions, pass variety and ball physics.
- Remaining major systems: continental competitions, database editor, mod manager, live in-play management, skeletal animation.
- Visual/UI overhaul last (per the user's direction).

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
