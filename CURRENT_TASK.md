# CURRENT TASK

**Task:** v0.22.0 - engine correctness pass (user's priority bug fixes 1-5). 473 core + 153 UI tests pass on main (unreleased).

**Completed this iteration:**
- Tempo and width are now effective in the positional engine (decision rate, stamina drain, team shape) via `PositionalMatch.tactic_factors`.
- Offside now takes the ball position into account (a player level with or behind the ball is onside).
- Opponent-club players recover from injuries weekly (`LeagueSim.weekly_recovery`); previously only the user's squad did.
- The tactical training focus no longer references the non-existent `positioning` attribute; unknown attributes are filtered defensively.
- Compact real-world saves now store a presence bitmap and the real slot count, so released youth ids and higher new ids no longer corrupt the packed player columns (old saves keep the legacy path).
- Regression tests for each fix; 2 positional half-matches added for the tempo comparison. Docs updated (ADR-026).

**Next (agent):**
- Continue the engine improvement plan: deepen the match engine (decisions, off-ball runs, passing, pressing, defensive line, roles/instructions, GK/defensive AI, opponent AI reactions), fixing the measured weaknesses (corners, fouls, penalties, pass-completion stat, xG).
- Then the remaining major systems (continental competitions, editor, mods, live in-play, skeletal animation) and the visual overhaul last.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
