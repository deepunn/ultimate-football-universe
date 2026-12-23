# CURRENT TASK

**Task:** v0.40.0 - measured tactical engine effects (first iteration of the engine/AI quality bar). 657 core + 167 UI checks pass on main (unreleased).

**Completed this iteration:**
- Measurement harness `tests/_measure_tactics.gd` for all five instructions (paired matches, identical seeds) with a documented baseline table.
- Engine: team tackles stat, pressing drives pressure + tackle success + stamina drain, pressure increases pass error, tempo increases directness/shooting eagerness, mentality sets the defensive line out of possession.
- Regression tests proving the measured directions (pressing raises tackles and fouls; tempo raises pass volume).
- Fixed the harness-induced under-11 crash; documented the engine's under-11 robustness gap.

**Measured state (10 matches per setting):** pressing 1->5: tackles 11->25, fouls 9->11; tempo 1->5: passes 249->321 but shots 22->12 (known gap); mentality: small/noisy; width: no significant match effect; passing risk: weak. Target remains 10/10, so this is not done.

**Next (agent):**
- Continue engine work in NEXT_ACTIONS.md Phase 2: tempo/width/passing-risk effectiveness, transitions, compactness, individual instructions, GK decisions, opponent AI reactions - each measured with the harness and pinned by tests.
- Then the rest of the merged roadmap (staff, advanced youth/transfers/analytics/economy, living world, national teams, media, live in-play management, skeletal animation, final presentation).

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
