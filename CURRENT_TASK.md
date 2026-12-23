# CURRENT TASK

**Task:** v0.12.0 - promotion/relegation between divisions. 369 core + 119 UI tests pass on main (unreleased).

**Completed this iteration:**
- `scripts/sim/league_sim.gd`: `promote_relegate` (3 up / 3 down between adjacent tiers per country, club league ids updated), `advance_season` finishes any incomplete lower-division seasons before the swap.
- `scripts/core/career.gd`: the manager's league follows their club after the rollover, promotion/relegation news line, board expectations use the new division.
- Tests: 369 core + 119 UI.

**Next (agent):**
- Live in-play substitutions/instructions, replays/commentary, more set-piece variety.
- Loans/free agents, cup competitions, editor/mods, audio, accessibility, mobile narrow-layout pass.

**Next (user):**
- Install the latest APK on the tablet when convenient and verify on-device launch; authorize a release when ready.
