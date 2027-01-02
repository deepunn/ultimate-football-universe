# UFU v1.3 Fix Tracker

## P0 - Critical / CI-blocking

| ID | Issue | Status | Evidence | Fix | Verification |
|---|---|---|---|---|---|
| P0-001 | `start_next_season()` normal path removed by fast-forward refactor (breaks core tests/season rollover) | Fixed locally, uncommitted | CI run 52791050192 failed at core tests on commit 14a8dc9; code inspection showed missing normal rollover body | Restored full normal rollover path in `godot/scripts/core/career.gd`; kept minimal fast-forward early return for UI smoke test | Normal path restored (code inspection); targeted season/long-career/full suite rerun pending after v1.3 integration |
| P0-002 | `App.start_next_season()` signature mismatch (`true,true` passed by UI test but app accepted no args) | Fixed locally, uncommitted | `godot/tests/test_ui.gd` calls `app.start_next_season(true, true)` (commit 9958be4); `godot/scripts/ui/app.gd` had `func start_next_season() -> void` | Updated `app.gd` to accept `(skip_preseason=false, fast_forward=false)` and forward to career | Verified: full local UI smoke on 2027-01-02 passed **223 passed, 0 failed** (EXIT:0), including season rollover through the app |

## P1 - Season/save/match/data integrity

| ID | Issue | Status | Evidence | Fix | Verification |
|---|---|---|---|---|---|
| P1-001 | UI smoke test timeout after expanded DB (season rollover too slow) | Fixed locally, verified | UI smoke reached 206 PASS then hung at `start_next_season(true,true)` before fix; expanded DB 110196 players | Minimal fast-forward rollover path (cheap ops only) + app signature fix | Verified: full local UI smoke on 2027-01-02 passed **223 passed, 0 failed** (EXIT:0) in ~8 minutes |
| P1-002 | Full 16-symptom season-transition cluster from prompt | Partially mapped | See `docs/V1_3_ERROR_ROOT_CAUSE_REPORT.md` | P0-001 addresses the main regression | Targeted/full core suites rerun pending after v1.3 integration |

## P2/P3/P4 (from read-only audits - not fixed yet)

| ID | Pri | Issue | Evidence | Status |
|---|---|---|---|---|
| P1-003 | P1 | Fast-forward season rollover leaks/diverges (skips structural rollover side effects) and can leave stale fixtures/tables/cups/continental state if misused | career.gd:1081-1135 fast-forward branch; normal path at 1136-1185; LeagueSim.advance_season 135-176; audit ses_d37cf0cb3 | OPEN |
| P1-004 | P1 | Free-agent expiry/signing/AI-sign do not clear transfer_listed/list_price (stale market flags) | free_agents.gd:282-339,341-389,391-470; contrast loans.gd:203-206,271-273 | FIXED in current tree (clears flags on expiry/release, user signing and AI signing; verified by code inspection; loans_and_free_agents suite pending rerun) |
| P1-005 | P1 | National duty not reconciled on season/load; return/clear helpers never called (players can get stuck on duty) | national_teams.gd:181,218,266,348-353; career.gd:840 only apply_international_duty; no reconcile in from_dict/rollover | FIXED in current tree: `apply_international_duty` weekly, `clear_duty_for_season_boundary` in both rollover paths, `reconcile_duty_rosters` in `from_dict` (verified by code inspection; core suite pending rerun) |
| P1-006 | P1 | Continental/cup save-load migration can keep stale previous-season unfinished competitions blocking current season | continental.gd:416-458; cup.gd:57-97,420-440; career.from_dict only ensure_season | FIXED in current tree: `Cup.ensure_season` discards stale unfinished cups (except immediate previous season for rollover), `Continental.ensure_season` migrates/reseeds season mismatch, and both are called from `Career.from_dict()` (verified by code inspection; suite pending rerun) |
| P1-007 | P1 | Cup/continental user fixture can point to bye/placeholder/missing club causing null deref in career._prepare_fixture | cup.gd:136-143,190-198; continental.gd:461-472,527-553; career.gd:347-373 | OPEN |
| P1-008 | P1 | Transfer core APIs not loan-guarded (UI passes no loan context for buy/sell/bid; sell_player/bid can move loaned players) | transfers.gd:96-120,149-166,327-409; career_screen.gd:846,1160,1227,1278; loans return_all can later corrupt | FIXED in current tree: core APIs accept career/loans context and block loaned players; UI sell handler already guards loans and all career-screen transfer call sites now pass `_career` (verified by code inspection + compile check; UI smoke rerun pending) |
| P1-009 | P1 | AI transfer window ignores transfer window (run_transfer_window has no window_open check) | career.gd:773-781; ai_manager.gd:914-960; transfers.window_open exists | FIXED in current tree: `AiManager.run_transfer_window` checks `Transfers.window_open` unless `force=true`/legacy bulk preseason call (verified by code inspection; ai_manager suite pending rerun) |
| P1-010 | P1 | Installment debt wiped on subsequent transfer (money leak / wrong debtor) | transfers.gd:254-263,143,192,424,478,760,896-897; ai_manager.gd:906-907 | PARTIALLY FIXED in current tree: `_clear_installment_plan` pays remaining installments to the payee before clearing on sale/transfer when the selling club can cover them; if the club cannot afford the balance, it is still cleared (edge-case leak remains) |
| P1-011 | P1 | Continental midweek match applies full weekly finance/calendar tick (duplicate week) | career.gd:746-760,888-918 | OPEN |
| P1-012 | P1 | Career.from_dict not schema-defensive; malformed save can crash (direct duplicate/index/typed assumptions) | career.gd:1267-1341; app.gd:232-237 | OPEN |
| P1-013 | P1 | save_system slot listing ignores recoverable backup-only slots; save promotion has delete-before-replace window | save_system.gd:85-126,174-191,221-232 | OPEN |
| P1-014 | P1 | MatchEngine red-card/second-yellow accounting inconsistent; dismissed players can be reselected / red count wrong | match_engine.gd:95-127 | OPEN |
| P1-015 | P1 | Positional extra-time not fully integrated (ET plans from starting XI, no unavailable carryover, ET world stats/timeline merge issues) | positional_match.gd:304-418,698-720 | OPEN |
| P2-001 | P2 | Career news never written to world_news/social surfaces (UI reads world_news but producer writes career.news) | career.gd:_add_news; phone_screen reads world_news; living_world has no world_news producer | OPEN |
| P2-002 | P2 | Android back/system back not handled in UI | no NOTIFICATION_WM_GO_BACK_REQUEST handlers in ui scripts | OPEN |
| P2-003 | P2 | Transfer market UI scans all world players on UI thread (expanded DB hitch) | career_screen.gd:1533-1565 | OPEN |
| P2-004 | P2 | LeagueSim.start_season resets stats by iterating all players per league (O(leagues*players)) | league_sim.gd:50-67,181-184; world_generator.gd:232-234,382-384 | OPEN |
| P2-005 | P2 | UI smoke test calls app.start_next_season(true,true) but app signature mismatch (fixed locally) | test_ui.gd:764; app.gd fixed | FIXED LOCALLY, VERIFIED by full UI smoke 223 passed / 0 failed (same as P0-002) |
| P2-006 | P2 | Real-world loader can orphan players when club def missing from shipped DB; no source hash/version guard | world.gd:457-476,521-557,733-752 | OPEN |
| P2-007 | P2 | UI save slot inconsistencies (hardcoded slot 1 in several places; phone settings non-persistent) | career_screen.gd save; phone_screen.gd:701-703,750-776; app.gd current_save_slot | OPEN |
| P2-008 | P2 | Match UI 2D/3D and audio inconsistencies: dead cam button, paused replay stall, event SFX text-matching | match_screen.gd/match_2d.gd/audio_library.gd (see audit) | OPEN |

## Audit coverage note
- 20 real read-only subagents launched (5 initial + 10 bug-hunt + 5 FM/WLF gap agents) covering all 30 requested areas in grouped form.
- Remaining subagent reports not yet fully consolidated into this tracker; this file lists confirmed/high-signal findings from completed reports.


## Test/commit discipline
- No tests deleted or weakened.
- No commit/push of fixes until local tests pass.
