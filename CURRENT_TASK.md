# CURRENT TASK

**Task:** v1.2.0 batch - data integrity, finance ledger, match analytics and youth competitions (committed/pushed on `main`, release tag v1.2.0).

**Previous baseline:** v1.1.0 (`19a7fb5`) - 906 core + 177 UI.

**Completed in this batch:**
- Finance: sponsorship double-credit fixed (credited once through the ledger); matchday gate income for home matches only; `Career.weekly_finance_breakdown()` shared by ledger and Finances UI; notify on debt borrow/repay rejects non-positive input; stadium expansion has a real construction period (4 weeks per started 5000 seats) persisted in `career.stadium_projects`; ledger rows carry the breakdown.
- Compact real-world save: stores negotiated wage/value (when different from derived defaults), contract/market fields (release clause, agent fee, transfer listed/price, extension fee, bonuses, installments), extra `season_stats` keys (international duty, relations) and club `stadium_capacity`; old saves fall back to derived wages/defaults/static capacity; load no longer overwrites stored wages/values.
- Match analytics: event team is text (no int cast); pass events carry real receiver ids (`pass_to_id`), slot index and presentation target coordinates; shot maps/weakness zones use real x/z; passing networks resolve receivers with a half-aware fallback; player heatmaps resolve player ids through lineups; PPDA counters are recorded in the positional engine (own-half opponent passes, pressing tackles/interceptions/fouls in opponent half); xA/xG per player in ratings, team xA rounded to 2 decimals; report uses the team summary.
- Youth competitions: per-club youth squads; match squad topped up to a playable eleven (under-21 seniors, then persisted academy trialists); opponent fillers are temporary; real `ClubData` dummy (engine/AI pre-match used to crash); deterministic weekly matches with shared rng; U21 league table + results persisted in `career.youth_league`; youth stats saved; clean-sheet development checks the player's own side; Youth tab shows the U21 table and recent results.
- Version: 1.2.0 / versionCode 120.
- Handoff/OpenCode brief: `FREEBUFF_HANDOFF.md`, `OPENCODE_BRIEF.md`.

**Tests:** see `FREEBUFF_HANDOFF.md` (new core checks: finance_and_save_integrity 25, match_analytics 21, youth_competitions 15). Full suites run before push.

**Remaining / next:**
- National teams fixes (country code/name resolution, call-up return, ClubData national team, separate international stats, competitions, UI).
- Remaining audit risks from the master prompt (transfers, training/injuries, continental qualification, mod manager, DB editor, world simulation, AI).
- Visual/UI + 2.5D match overhaul and real assets (see `OPENCODE_BRIEF.md` visual-quality rules).

**Rules:**
- Both test suites must be green before committing.
- Old saves must keep loading; never claim tests without running them.
