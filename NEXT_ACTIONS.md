# NEXT ACTIONS

User direction (2026-12-23, expanded roadmap): audit before implementing, expand existing systems instead of duplicating them, engine and simulation quality matter, and the visual/UI overhaul comes last. One feature at a time: implement end to end, add real tests, run both suites sequentially, update docs, bump the version, commit/push only when green.

Current state: v0.28.0 on main (599 core + 167 UI checks). Latest commit: mod manager.

## Audit of the expanded roadmap against the codebase

Legend: DONE (exists, integrated, tested), PARTIAL (exists but shallow vs the roadmap), MISSING.

### Part 1 - Continental competition quality
- Confederation architecture: MISSING (no country/league confederation data; one global Champions/Europa/Conference set).
- Realistic qualification: PARTIAL (deterministic pool from final league positions + national cup winner; no coefficients, country slots, preliminary rounds or licensing).
- Competition rules: PARTIAL (groups + knockout + penalties; no two-legged ties, extra time, away-goals option, head-to-head tiebreakers, or cross-round suspensions).
- Calendar/simulation reliability: PARTIAL (continental weeks interleave with league + cup, weekly systems run once per week, save roundtrips tested; no dedicated audit for eliminated/non-qualified clubs or fixture conflicts).

### Part 2 - Missing management features
- Staff and coaching: MISSING (scouting quality and facilities exist; no staff entities, contracts or influence).
- Advanced youth: PARTIAL (academy intake, weekly development, promote/release; no U19/U21 competitions, youth scouting, development plans, mentoring, loan monitoring or youth contracts).
- Advanced transfers/contracts: PARTIAL (windows, negotiated fee/wage bids, counter offers, loans, free agents, playing-time promises; no agents, release clauses, bonuses, installments, exchanges, loan-to-buy, extensions or AI market competition).
- Advanced match analytics: PARTIAL (match stats, xG, ratings, MOTM; no xA, PPDA, heatmaps, passing networks, opponent weakness reports or written match reports).
- Club development and economy: PARTIAL (4 facilities with real effects, funding requests, weekly finance ledger; no stadium expansion, sponsorship negotiation, broadcasting model, debt or sustainability consequences).

### Part 3 - Living football world
- Player personalities and relationships: PARTIAL (personality traits, morale, talks and transfer requests; no dressing-room hierarchy, player-to-player relationships or confidence/pressure model).
- Dynamic ecosystem: PARTIAL (AI managers pick tactics and trade, managers adapt in matches; no AI manager careers/dismissals, ownership events, rivalries, referee profiles or future-star generation beyond youth intake).
- National teams: MISSING (player.country exists but there are no national squads, competitions or call-ups).
- Media and supporters: PARTIAL (press conferences, social posts, fan confidence, news; no dynamic rumours, manager statements, protests or derby events).

### Part 4 - Save system, modding, technical quality
- Save reliability: PARTIAL (8 slots, autosave, checksum, backup fallback, legacy JSON, compact real saves, long-career roundtrips; no explicit migration framework or cross-platform verification).
- Database editor: PARTIAL (edits of players/clubs/leagues/stadiums/kits with validation, revert and JSON I/O; no create/delete, competition editing or reference validation for new entities).
- Mod manager: PARTIAL (scan, manifest validation, enable/disable, conflicts, backup/restore, overrides + logos at load; no install/remove UI, dependencies or manual load order).
- Performance and stability: PARTIAL (measured world build/matchday/save/positional match; no profiling harness, no Windows verification, no configurable simulation speed).

### Part 5 - Engine and gameplay depth
- PARTIAL: positional engine has passing error/receiver logic, pressing, mentality, roles (shot weights), off-ball drift, set pieces, GK saves, weather, tactics multipliers. Still short: pass completion (~44%), coordinated pressing/defensive lines/transitions, third-man runs, individual instructions, GK decision-making, adaptive opponent AI beyond half-time multipliers, shots on target (~26%).

### Part 6 - Final presentation
- PARTIAL: 2D broadcast view, 3D stadium view with procedural figures, career menus, phone, press-conference screens. Missing: skeletal animation, broadcast overlays/tactical visualisations, press-conference presentation with people on screen and a random journalist, Windows/Android performance validation.

### Already complete from the roadmap's spirit (do not rebuild)
Leagues/world simulation, promotion/relegation, saves, transfers/loans/free agents, scouting, youth academy basics, training, finances, boardroom/facilities, player talks, press conferences, social posts, phone apps, 2D/3D match views, half-time management, ratings/MOTM, national cup, continental competitions, database editor, mod manager, accessibility settings, responsive layout.

## Merged plan (dependency, gameplay importance, technical risk)

Each entry: goal, why here, risk, status. "Unlocks" lists what depends on it.

### Phase 0 - Foundations (low risk, unblocks measurement of everything else)
1. **Performance measurement harness** - headless benchmark (world build, AI matchday, positional match, save/load, UI boot) with recorded numbers in PERFORMANCE_REPORT. Required before major engine changes. Risk: low. Status: TODO.
2. **Save reliability and migration audit** - corruption recovery test, old-save migration regression (a save from the previous version loads with defaults), large-database and long-career save stress, document that the gzip+checksum format is platform-independent (Windows/Android). Risk: low. Status: TODO.

### Phase 1 - Continental quality (gameplay importance: high; builds on the newest system)
3. **Continental calendar/simulation reliability review** - exactly-once weekly systems, eliminated/non-qualified/qualified paths, no duplicate matchdays, league + cup + continental coexistence, season transitions, old-save compat. Risk: low-medium. Status: DONE in v0.29.0 (reliability tests in the core suite: one matchday per continental week, league unchanged, calendar and finances exactly once; v1->v2 save migration).
4. **Competition rules depth** - two-legged ties with aggregate, extra time, single-match finals, configurable away-goals rule (off by default), head-to-head group tiebreakers, suspensions/cards/injuries carried across rounds, eligibility. Risk: medium. Status: PARTIAL in v0.29.0 (two legs, aggregate, away-goals option, single-match final, H2H, migration). Remaining: extra time and cross-round suspensions.
5. **Confederation architecture** - country/league confederation data (UEFA, AFC, CAF, CONMEBOL, CONCACAF, OFC), separate competitions per confederation, no cross-confederation entries, confederation-specific structures. Risk: medium-high (touches qualification, saves). Status: DONE in v0.30.0 (per-confederation competition sets, shared calendar, state v3 migration).
6. **Realistic qualification** - country coefficients/rankings from results, country-specific slots, preliminary/qualifying rounds, league + cup qualification, eligibility/licensing, reacts to promotion/relegation and cup results. Risk: medium. Status: DONE in v0.35.0 (coefficients/rankings, slots, licensing). Remaining: preliminary/qualifying rounds.

### Phase 2 - Engine depth (gameplay importance: highest; measure first with Phase 0)
7. **Engine quality pass** - pass completion, fouls, penalties, shots on target, xG calibration (measured weaknesses). Risk: medium. Status: TODO.
8. **Engine depth** - coordinated pressing, defensive lines/compactness, transitions, off-ball runs/rotations, third-man combinations, individual instructions, GK decision-making, adaptive opponent AI. Tactics must have measurable effects. Risk: high. Status: IN PROGRESS (v0.40.0 work: measurement harness `tests/_measure_tactics.gd`, tackles in team stats, pressing now drives pressure/tackle success/stamina, tempo directness, mentality defensive line). Remaining: tempo still reduces shot volume at the top end (measured 19 -> 10 shots), width shows no significant match effect, passing risk is weak, no individual instructions yet. Also open: the positional engine is fragile when a club can field fewer than 11 players (out-of-bounds in 22-slot loops) - harden or guarantee 11.

### Phase 3 - Management depth (big new systems, each independently shippable)
9. **Staff and coaching** - staff entities (assistant, coaches, GK/fitness, scouts, sporting director, physio), attributes, contracts, recruitment/dismissal negotiation, effects on training/tactics/scouting/development. Risk: medium. Status: TODO.
10. **Advanced transfers and contracts** - agents, release clauses, bonuses, installments, exchanges, loan-to-buy, extensions, wage negotiation, playing-time expectations, AI market competition. Risk: medium-high. Status: TODO.
11. **Advanced youth** - U19/U21 competitions, youth scouting, individual development plans, mentoring, loan development monitoring, youth contracts, promotion paths. Risk: medium. Status: TODO.
12. **Match analytics** - xA, PPDA, heatmaps, passing networks, performance analysis, opponent weaknesses, match reports and season stats - all from real simulation data. Risk: medium. Status: TODO.
13. **Club development and economy** - stadium expansion/renovation, sponsorships, broadcasting income, debt/installments/sustainability, board objectives and consequences. Risk: medium. Status: TODO.

### Phase 4 - Living world (systems feeding each other; highest complexity)
14. **Player personalities and relationships** - dressing-room hierarchy, relationships/conflicts, morale/confidence/pressure with development and career effects. Risk: medium-high. Status: TODO.
15. **Dynamic ecosystem** - AI manager recruitment/dismissal/careers, ownership events, rivalries/derbies, referee profiles, future-star generation, interconnected consequences. Risk: high. Status: TODO.
16. **National teams** - squads, call-ups, international competitions, rankings, stats/history, manager career hook. Risk: high (calendar + squad ownership). Status: TODO.
17. **Dynamic media and supporters** - rumours, interviews, manager statements, supporter expectations/reactions, protests/celebrations, derby events, consequences. Risk: medium. Status: TODO.

### Phase 5 - Match experience and presentation (last, per the user)
18. **Live in-play management** - mid-half substitutions/instructions without breaking two-half determinism (segmented approach with documented limits if needed). Risk: high. Status: TODO.
19. **Skeletal animation** - if the headless pipeline allows; otherwise procedural animation upgrades documented as not skeletal. Risk: high (asset pipeline). Status: TODO.
20. **Final presentation overhaul** - 2D and 3D match presentation, stadium/crowd/atmosphere, broadcast overlays, tactical visualisations, menus/responsive layouts, phone/media/press interfaces with people on screen and a random journalist, camera settings; keep Android/Windows performance. Risk: medium. Status: TODO.

## Rules for every feature

- Audit existing code first; expand instead of duplicating; placeholders do not count.
- Real tests: unit + integration (career, world sim, saves, AI), both suites run sequentially and green before a commit.
- Determinism preserved; measure performance before/after major engine changes.
- Old saves keep loading (new state with safe defaults); never mark partial work done.
- Update CURRENT_TASK.md, UFU_PROGRESS.md, NEXT_ACTIONS.md, UFU_FEATURE_MATRIX.md, FEATURE_COMPLETION_MATRIX.md and the technical docs with dependencies, limitations and remaining work.
- Single writer; no release or tag without explicit user authorization.

## Immediate / user actions

1. **User:** install the latest APK on the tablet and confirm the app launches; authorize the eventual v1.0.0 release.

## Blocked

- On-device APK verification needs the user (shared storage not mounted in PRoot; `pm install` forbidden).
- Publishing a GitHub release requires explicit user authorization.
