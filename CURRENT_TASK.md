# CURRENT TASK

**Task:** post-v1.2.0 sync + presentation/asset/quality batch (in progress, local). Sync with Freebuff v1.2.0 done; visual/engine/DB work continuing.

**Latest pushed baseline:** `fc939a8` (v1.2.1) on `main` — 967 core + 177 UI green.
**Latest pushed:** v1.2.4 on main.
**State:** 967 core + 177 UI green on latest batch. Continuing phases (graphics/engine/DB/localization).

**Previous baseline:** v1.1.0 (`19a7fb5`) - 906 core + 177 UI.

**Completed in this batch:**
- Finance: sponsorship double-credit fixed (credited once through the ledger); matchday gate income for home matches only; `Career.weekly_finance_breakdown()` shared by ledger and Finances UI; notify on debt borrow/repay rejects non-positive input; stadium expansion has a real construction period (4 weeks per started 5000 seats) persisted in `career.stadium_projects`; ledger rows carry the breakdown.
- Compact real-world save: stores negotiated wage/value (when different from derived defaults), contract/market fields (release clause, agent fee, transfer listed/price, extension fee, bonuses, installments), extra `season_stats` keys (international duty, relations) and club `stadium_capacity`; old saves fall back to derived wages/defaults/static capacity; load no longer overwrites stored wages/values.
- Match analytics: event team is text (no int cast); pass events carry real receiver ids (`pass_to_id`), slot index and presentation target coordinates; shot maps/weakness zones use real x/z; passing networks resolve receivers with a half-aware fallback; player heatmaps resolve player ids through lineups; PPDA counters are recorded in the positional engine (own-half opponent passes, pressing tackles/interceptions/fouls in opponent half); xA/xG per player in ratings, team xA rounded to 2 decimals; report uses the team summary.
- Youth competitions: per-club youth squads; match squad topped up to a playable eleven (under-21 seniors, then persisted academy trialists); opponent fillers are temporary; real `ClubData` dummy (engine/AI pre-match used to crash); deterministic weekly matches with shared rng; U21 league table + results persisted in `career.youth_league`; youth stats saved; clean-sheet development checks the player's own side; Youth tab shows the U21 table and recent results.
- Version: 1.2.0 / versionCode 120.
- Handoff/OpenCode brief: `FREEBUFF_HANDOFF.md`, `OPENCODE_BRIEF.md`.

**Tests:** see `FREEBUFF_HANDOFF.md` (new core checks: finance_and_save_integrity 25, match_analytics 21, youth_competitions 15). Full suites run before push.

**Post-sync local work (uncommitted, being validated):**
- Sync audit: `OPENCODE_SYNC_AUDIT.md` (remote v1.2.0 preserved, local patch rebased cleanly, backup branch `backup/local-2d5d-dd5b748`).
- 2.5D match: perspective pitch projection (`_screen` depth scaling), perspective grass/stripe polygons, depth-scaled player figures; 3D renderer removed from UI path (modes map to 2.5D view for compat).
- Press room: fake drawn face/body models removed; broadcast-style speaker badges/podium panel (no face placeholders).
- Menu/visual: hero backdrop banding fix; menu screenshot refreshed.
- Assets: 39 real country flags (`godot/assets/flags/`, Flagcdn) wired into new-career country selector and career top bar.
- Licensed-photo infrastructure: `UI.portrait_tex()` / `UI.club_logo_tex()` (real photo/crest auto-used when present), player profile portrait slot, career crest prefers real logo file.
- Tooling: `tools/import_commons_photos.py` (Commons CC BY/CC BY-SA/CC0/PD license check + attribution TSV).
- Attribution updated with flag source + photo-license policy + user-provided permission statement (must still keep verifiable per-file records).

**Remaining / next (honest):**
- Run core+UI after this batch; commit/push as one big green update.
- Engine: further match-AI/tactics/ball physics realism passes (careful, deterministic, test-backed).
- 2.5D visual quality: stronger broadcast camera feel, better player silhouettes/kits, richer crowd/stadium depth, better lighting; no fake human faces.
- Real licensed photos/crests: import only files with verifiable license/permission records; map to player/club IDs.
- DB expansion toward master target (158/298/4393): currently 39/53/919/23730 from Wikipedia pipeline; requires staged licensed/verified data collection (no invented data).
- National teams, transfers/training/injuries/continental/mod/DB-editor/world-sim/AI audit items remain open per master directive.

**Rules:**
- Both test suites must be green before committing.
- Old saves must keep loading; never claim tests without running them.
