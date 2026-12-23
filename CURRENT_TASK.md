# CURRENT TASK

**Task:** v0.26.0 - continental club competitions. 544 core + 154 UI tests pass on main (unreleased).

**Completed this iteration:**
- Continental club competitions (`scripts/core/continental.gd`): Champions League, Europa League and Conference League with an adaptive field (8/16/32 clubs per competition depending on the world size), groups of four (double round-robin, 6 matchdays) and a knockout bracket seeded from the group tables.
- Qualification is deterministic: top-division champions first (leagues ordered by average club reputation), then the remaining top-division places in table order, then lower divisions only if needed; the national cup winner enters the Europa League. At rollovers the final standings are snapshotted before the world resets; the first season uses club reputation.
- Matchdays interleave with the calendar every other league round (odd rounds so cup weeks never collide), do not advance the league, and resolve all three competitions each week. The user's match goes through the normal played-match flow; drawn knockouts go to penalties.
- Prize money (entry, group wins/draws, knockout rounds, champion), a season archive (`continental_history`), career-level persistence with old-save seeding, and a continental panel on the Table tab plus dashboard/nav integration.
- Tests: 27 new continental checks plus long-career checks for archiving and save roundtrips. 544 core + 154 UI checks pass.

**Next (agent):**
- Database editor: in-game editing of players/clubs/leagues/stadiums/kits with validation and JSON import/export as an override layer, persisted.
- Then: mod manager, live in-play management, skeletal animation (or documented procedural fallback), engine quality items from NEXT_ACTIONS.md, and the visual/UI overhaul last.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
