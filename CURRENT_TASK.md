# CURRENT TASK

**Task:** v0.15.0 - loans and free agents. 401 core + 136 UI tests pass on main (unreleased).

**Completed this iteration:**
- Loans: take a player from another club until the end of the season (no fee, borrowing club covers the wage, parent key-player/min-squad rules, max 5). The loanee joins the squad and can play, is marked "ON LOAN from X", cannot be sold, and returns to the parent at the next season rollover. `career.loans` persists with safe defaults for older saves.
- Free agents: persistent unattached-player pool (`career.free_agent_ids`), seeded at career start, fed by contract expiry at rollover (deterministic renew/release) and generated players, wage-only signings (no transfer window needed), AI clubs also sign them. No player is duplicated into a club; the pool survives save/load and older saves get a seeded pool.
- Transfer tab: loan summary, free-agent SIGN list, LOAN button next to BID; free agents removed from the paid market.
- Tests: 401 core + 136 UI. Docs updated (UFU_PROGRESS, UFU_TEST_REPORT, TEST_STATUS, PROJECT_STATUS, UFU_FEATURE_MATRIX, UFU_NIGHT_LOG, AUTONOMOUS_WORKLOG, UFU_MORNING_REPORT, ARCHITECTURE_DECISIONS ADR-022).

**Next (agent):**
- Live in-play substitutions/instructions; commentary variety; more set-piece choreography.
- Cup/continental competitions, dynamic events, database editor/mods, audio, colour-blind palette, mobile narrow-layout pass, skeletal animation.

**Next (user):**
- Install the latest APK on the tablet when convenient and verify on-device launch; authorize the big release when the remaining systems are complete.
