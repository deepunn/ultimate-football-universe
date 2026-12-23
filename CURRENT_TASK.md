# CURRENT TASK

**Task:** v0.80.0 batch - backroom staff system, on top of the v0.60.0 research/engine-calibration batch (main was v0.40.0, d4d53ea).

**Done in this batch (both suites green: 709 core + 172 UI):**
- Staff and coaching system: `scripts/core/staff.gd` with five specialist roles (coach, GK coach, fitness, scout, physio), one per role, deterministic candidate pool capped by club reputation, weekly wages, three-season contracts, and one real wired effect per role (training, academy, fitness, scouting, injury recovery). Career integration (pool at start/season, wages in the ledger, weekly physio recovery, contract rollover, save fields with old-save defaults) and a Staff tab with hire/dismiss.
- In-match coach review (`coach_stance`, ADR-036): the bench reacts to score, minute and man count during the half, not only at half time; cached per tick; four situation directions unit-tested.
- 16 new core checks (12 staff + 4 coach review) and 4 new UI checks (Staff tab).
- From the v0.60.0 batch already on main: `OPEN_FOOTBALL_RESEARCH.md`, `UFU_INTEGRATION_ROADMAP.md`, video-learning research + self-learning roadmap, calibration harness, and the calibrated positional engine (all nine real-football lines in band).

**Exact state to continue from:**
- Commit and push the coach-review follow-up (same 0.80.0 line).
- Then continue the roadmap from `UFU_INTEGRATION_ROADMAP.md`: Phase A engine items still open (individual instructions, GK distribution choices, coach stance review points), then Phase B management systems in order (transfer market realism, scouting depth, board/ownership, regulations/finance, advanced youth, national teams, development depth, analytics, media).
- Next batch versions at 1.00+ only if substantial; otherwise keep 0.80.x increments per the coarse cadence rule.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
