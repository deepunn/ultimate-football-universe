# CURRENT TASK

**Task:** v0.29.0 - continental competition quality. 647 core + 167 UI tests pass on main (unreleased).

**Completed this iteration:**
- Two-legged continental knockouts (every round except the single-match final): aggregate scoring, optional away-goals rule (off by default), penalties when still level, venue swap for the second leg, and the aggregate shown in the status line. The user plays both legs through the normal match flow; other legs are simulated.
- Group tiebreakers now include head-to-head (points, goal difference, goals scored) before overall goal difference.
- Versioned continental state with v1->v2 migration (in-progress knockouts restart from the group tables; finished competitions keep their winner).
- Calendar reliability tests: exactly one matchday per continental week, league round unchanged, calendar advances once, weekly finances exactly once.
- 48 new core checks. 647 core + 167 UI checks pass.

**Next (agent):**
- Continue the merged roadmap in NEXT_ACTIONS.md. Next up: confederation architecture (UEFA/AFC/CAF/CONMEBOL/CONCACAF/OFC with separate competitions), then realistic qualification (coefficients, country slots, preliminary rounds), then extra time and cross-round suspensions for continental ties.
- Full roadmap: performance harness, save reliability audit, engine quality/depth, staff, advanced youth/transfers/analytics/economy, living world, national teams, media, live in-play management, skeletal animation, final presentation last.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
