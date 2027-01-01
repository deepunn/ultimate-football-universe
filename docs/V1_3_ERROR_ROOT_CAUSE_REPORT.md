# UFU v1.3 Error Root Cause Report

Date: 2026-12-30
Scope: active CI failures around season rollover / UI smoke timeout, focusing on commit `14a8dc9` and recent fast-forward fixes.

## Evidence sources
- Live GitHub Actions runs (API): `52791050192` (14a8dc96, failure), `52784058150` (740f8fcb, failure).
- Job steps (API): run 52791050192 failed at `Run core tests (headless)`; UI smoke/export skipped.
- Local code inspection: `godot/scripts/core/career.gd`, `godot/scripts/sim/league_sim.gd`, `godot/tests/test_ui.gd`, `.github/workflows/android-build.yml`.
- Local runtime observation: UI smoke test previously hung after 206 PASS at season rollover (`start_next_season(true,true)`) with expanded DB; process still CPU-active long after.

## Issue A (active, CI-blocking) - Core tests fail after fast-forward rollover refactor

- **Failing CI run:** 52791050192, commit `14a8dc969e5a001fff8bfdab6d254fa0dff5f419`.
- **Failing step:** `Run core tests (headless)` (`godot --headless --path . --script res://tests/run_tests.gd`).
- **Expected behavior:** `start_next_season()` must perform full season rollover in normal mode (advance world season, archive season, return loans, advance leagues/fixtures, reset date/round state, process free agents/installments/cup/continental rollover, promotion/relegation news, preseason/youth/staff as before).
- **Actual behavior (from code):** commit `14a8dc9` replaced `start_next_season()` with a fast-forward-only early-return block and accidentally removed the normal (non-fast-forward) rollover path body. The broken version fell through to youth/staff lines only after return, leaving normal rollover incomplete.
- **Root cause:** refactor for UI smoke performance removed normal rollover logic instead of gating only the fast-forward branch.
- **Culprit change:** `14a8dc9` "Minimal fast-forward season rollover for UI tests" (`godot/scripts/core/career.gd`).
- **Affected systems:** season progression, season archive, league reset/fixtures, loans return, free-agent expiry/pool, transfer installments, cup/continental rollover, promotion/relegation, board/media rollover news, youth intake, staff rollover, any core tests covering season transition.
- **Fix applied locally (uncommitted):** restored full normal `start_next_season()` path; kept a minimal fast-forward early return used by UI smoke test only.
- **Verification:** pending local core test run + UI smoke run after fix.

## Issue B - UI smoke test timeout on expanded DB (previous blocker)

- **Observed symptom:** UI smoke test reached 206 PASS then hung (exit 124 under timeout) around season rollover in `godot/tests/test_ui.gd` (`start_next_season(true, true)`), and CI UI smoke step timed out on earlier runs.
- **Expected behavior:** UI smoke test completes within CI timeout.
- **Actual behavior:** season rollover in test mode triggered expensive full-world operations on expanded DB (110,196 players / 275 leagues / 5,390 clubs).
- **Root cause:** `start_next_season`/season rollover performed heavy operations (league simulation loops, player aging/stats reset, contract expiry/free-agent pool scans, installments, cup/continental rollover, staff/youth work) even for UI test fast-forward scenario.
- **Changes made (before regression):** `6771030`, `bf0b16a`, `72f54ff`, `740f8fc`, `14a8dc9` progressively added fast-forward skipping.
- **Current fix direction:** keep minimal fast-forward branch for UI test; **do not** remove normal path. Local uncommitted fix follows this rule.
- **Verification:** UI smoke test running locally (in progress during report writing).

## Mapping to the 16 reported CI symptom areas

The "16 failures" list from the prompt was treated as symptom areas, not assumed to be 16 independent root causes. Current evidence shows:

| Reported area | Status | Evidence / note |
|---|---|---|
| 1. World season advance | Likely impacted by Issue A | Normal rollover path removed in 14a8dc9; would break season advance assertions. |
| 2. Round counter reset | Likely impacted | League round reset happens in normal rollover/league sim path. |
| 3. Player aging | Likely impacted | `LeagueSim.advance_season()` bypassed in broken normal path. |
| 4. Season archive creation | Likely impacted | Archive append removed from broken normal path. |
| 5. New season fixtures | Likely impacted | `LeagueSim.advance_season()`/start season path bypassed. |
| 6. Promotion/relegation | Likely impacted | Advance season / league reassignment bypassed. |
| 7. Loaned players return | Likely impacted | `Loans.return_all()` removed from broken normal path. |
| 8. Domestic cup archive | Likely impacted | `Cup.rollover()` bypassed. |
| 9. Continental cup winners archive | Likely impacted | `Continental.rollover()` bypassed. |
| 10. Press week reset | Likely impacted | `press_round` reset removed. |
| 11. Board objective archived | Likely impacted | season archive/objective review removed. |
| 12. Board review news | Likely impacted | review/news generation removed. |
| 13. Long-career cup archives | Likely impacted | cup rollover/archives bypassed. |
| 14. Long-career continental archives | Likely impacted | continental rollover bypassed. |
| 15. Invalid index in continental winner data | Not reproduced in this pass | Needs log-confirmed reproduction after normal path restored. |
| 16. Season transition systems breaking each other | Confirmed pattern | Fast-forward perf fix broke normal rollover path (regression coupling). |

## Notes
- No tests were deleted or weakened.
- No claims of green CI are made until the fixed code is tested locally and pushed.
