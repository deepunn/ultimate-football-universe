# CURRENT TASK

**Task:** v0.30.0 - confederation architecture. 648 core + 167 UI tests pass on main (unreleased).

**Completed this iteration:**
- Confederation architecture for continental competitions: `COUNTRY_CONF` maps countries to UEFA / CONMEBOL / CONCACAF / AFC / CAF / OFC (unknown -> UEFA). Each confederation runs its own competition set (UEFA CL/EL/UECL, Libertadores/Sudamericana, CONCACAF, AFC, CAF, OFC) with globally unique keys, its own field size scaled to its top-division count, and qualification restricted to its leagues - cross-confederation matches are impossible by construction. The national cup winner enters the second competition of their own confederation. Confederations with fewer than four clubs in the world are skipped. All confederations share one interleaved calendar.
- Career continental state is version 3; older formats re-seed the current season on load (history kept).
- Tests: confederation membership of every entrant, no cross-confederation entries, competition counts, champions and position order, cup-winner placement, real world spanning several confederations. 648 core + 167 UI checks pass.

**Next (agent):**
- Continue the merged roadmap in NEXT_ACTIONS.md: realistic qualification (country coefficients/rankings, country-specific slots, preliminary rounds, eligibility/licensing), extra time and cross-round suspensions, then engine quality/depth, staff, advanced youth/transfers/analytics/economy, the living world (personalities, national teams, media), live in-play management, skeletal animation and the final presentation overhaul.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
