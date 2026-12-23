# CURRENT TASK

**Task:** v0.35.0 - realistic continental qualification. 655 core + 167 UI tests pass on main (unreleased).

**Completed this iteration:**
- Country coefficients/rankings: continental results earn points per country (group win 2, draw 1, KO tie win 1, champion +2), stored per country at the rollover (last 5 seasons), driving a per-confederation country ranking.
- Country-specific slots: one guaranteed place per country with a top division, remaining places distributed round by round in coefficient order; entrants come from each country's table-ordered pool up to its slot count (promotion/relegation/cup results feed back).
- Licensing: clubs without 11+ players or a stadium are skipped and their place passes down.
- The Table-tab continental panel shows the user country's coefficient and rank.
- 7 new core checks. 655 core + 167 UI checks pass.

**Next (agent):**
- ENGINE/AI QUALITY BAR (user directive): the tactical engine scored 4/10 in an external review; target 10/10 with measurable effects. Plan: a headless measurement harness for every tactic slider (goals, shots, xG, possession, passes, completion, tackles, fouls, corners over fixed seeds), regression tests asserting the measured directions and minimum effect sizes, then engine work on defensive line/compactness, pressing coordination, transitions, off-ball movement, roles/instructions, GK decisions and opponent AI reactions - measured before/after.
- Then the rest of the merged roadmap in NEXT_ACTIONS.md (staff, advanced youth/transfers/analytics/economy, living world, national teams, media, live in-play management, skeletal animation, final presentation).

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
