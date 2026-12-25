# NEXT ACTIONS

User direction (2026-12-23, expanded roadmap): audit before implementing, expand existing systems instead of duplicating them, engine and simulation quality matter, and the visual/UI overhaul comes last. One feature at a time: implement end to end, add real tests, run both suites sequentially, update docs, bump the version, commit/push only when green.

Current state: v1.0.0 committed on main (`cec1ef3`, 768 core + 173 UI). v1.1.0 batch in working tree (906 core + 177 UI, pending commit).

## Update 2026-12-25 - v1.1.0 batch (living match / living world / living stadium)

Shipped in the v1.1.0 working tree (tests green, pending commit):
- **Match engine / opponent AI:** live AI tactic adaptation (`AiManager.adapt_tactics_in_match`), situational urgency, stamina fatigue in decisions/shooting/crossing/passing/pressing, coordinated numbers-based pressing, persistent goal-side marking cache, deterministic AI manager dismissals + points-per-game satisfaction.
- **Transfer realism (Phase 3 item 10):** bonus packages (signing/loyalty/appearance/goal), signing-bonus bridging, fee installments paid at rollovers, player exchanges, AI bidding wars; save fields with old-save defaults. Remaining gaps: loan fees/loan-to-buy options, explicit agent negotiation UI, in-app bonus sliders.
- **Player personalities & relationships (Phase 4 item 14):** confidence (20-90), leadership (1-99, captain = top leader), sparse symmetric relationships, squad chemistry, post-match updates, deterministic weekly dynamics, match head-state effects (`_psy`), compact-save columns with derived old-save values, UI + 2D/3D armbands. Remaining: richer dressing-room events, conflicts/mentoring UI, media reactions to confidence.
- **Presentation (Phase 5 item 20):** procedural textures (grass albedo+normal, crowd, glow, vignette, grain, beam), rebuilt 2D match, rebuilt 3D stadium (textured pitch, tilted crowd slabs, roofs/LED, floodlights, grading/glow/fog, hero camera), night-stadium menu key art + backdrop, procedural club crests, app icons, bundled OFL Barlow fonts, 14-cue original WAV audio pack (46 MB) with runtime loader + match layers + menu theme + UI sounds. Remaining: skeletal animation, tactical visualisations, on-device audio/touch verification.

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
- Advanced match analytics: DONE (match stats, xG, ratings, MOTM; xA, PPDA, heatmaps, passing networks, opponent weakness reports, written match reports - all from real simulation data).
- Club development and economy: DONE (stadium expansion/renovation, sponsorships, broadcasting income, debt/installments/sustainability, board objectives and consequences). Status: DONE in v0.96.0 batch (verified green): boardroom.gd adds debt borrow/repay with sustainability limit, sponsorship negotiations tier 1-5, stadium expansion, enhanced broadcasting with performance bonus; weekly finances include sponsorship income and debt interest.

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
8. **Engine depth** - coordinated pressing, defensive lines/compactness, transitions, off-ball runs/rotations, third-man combinations, individual instructions, GK decision-making, adaptive opponent AI. Tactics must have measurable effects. Risk: high. Status: DONE in v0.95.0 batch (verified green): calibration harness holds all nine real-football lines in band; ball rolling fixed; passing model rebuilt; penalty-area discipline; marking duties by possession; kickoff psychology; offside-line discipline; keeper height; tempo no longer inverts shots; width attacking-only; individual player instructions (A11); AI-managed sides refresh instructions during match review points from situational tactics (deficit/lead/man-down/tired) while human instructions stay locked; xA tracked from real pass->shot data; PPDA counters; penalty keeper read/dive; coach review points at 10/20/.../86 min. Remaining (post-1.0 candidates): richer GK distribution choices already in; more off-ball run types; further band tightening / pass-completion realism.

### Phase 3 - Management depth (big new systems, each independently shippable)
9. **Staff and coaching** - staff entities (assistant, coaches, GK/fitness, scouts, sporting director, physio), attributes, contracts, recruitment/dismissal negotiation, effects on training/tactics/scouting/development. Risk: medium. Status: PARTIAL in v0.80.0 (five roles with real effects, deterministic pool, wages, contracts, Staff tab, save roundtrip). Remaining: assistant influence on match decisions, personalities, negotiation depth, more roles.
10. **Advanced transfers and contracts** - agents, release clauses, bonuses, installments, exchanges, loan-to-buy, extensions, wage negotiation, playing-time expectations, AI market competition. Risk: medium-high. Status: TODO.
11. **Advanced youth** - U19/U21 competitions, youth scouting, individual development plans, mentoring, loan development monitoring, youth contracts, promotion paths. Risk: medium. Status: TODO.
12. **Match analytics** - xA, PPDA, heatmaps, passing networks, performance analysis, opponent weaknesses, match reports and season stats - all from real simulation data. Risk: medium. Status: DONE in v0.96.0 batch (verified green): match_analytics.gd computes team summaries (xG/xA/PPDA/possession/pass accuracy), shot maps with xG, passing networks (nodes/edges), team heatmaps (12×12 grids), opponent weaknesses from shot locations, and written match reports. Career.get_match_analytics() + Match Analytics tab in career UI. Pass events emitted on completion; goal/miss/save events carry xG.
13. **Club development and economy** - stadium expansion/renovation, sponsorships, broadcasting income, debt/installments/sustainability, board objectives and consequences. Risk: medium. Status: TODO.

### Phase 4 - Living world (systems feeding each other; highest complexity)
14. **Player personalities and relationships** - dressing-room hierarchy, relationships/conflicts, morale/confidence/pressure with development and career effects. Risk: medium-high. Status: TODO.
15. **Dynamic ecosystem** - AI manager recruitment/dismissal/careers, ownership events, rivalries/derbies, referee profiles, future-star generation, interconnected consequences. Risk: high. Status: TODO.
16. **National teams** - squads, call-ups, international competitions, rankings, stats/history, manager career hook. Risk: high (calendar + squad ownership). Status: TODO.
17. **Dynamic media and supporters** - rumours, interviews, manager statements, supporter expectations/reactions, protests/celebrations, derby events, consequences. Risk: medium. Status: TODO.

### Phase 5 - Match experience and presentation (last, per the user)
18. **Live in-play management** - mid-half substitutions/instructions without breaking two-half determinism (segmented approach with documented limits if needed). Risk: high. Status: TODO.
19. **Skeletal animation** - if the headless pipeline allows; otherwise procedural animation upgrades documented as not skeletal. Risk: high (asset pipeline). Status: TODO.
20. **Final presentation overhaul** - 2D and 3D match presentation, stadium/crowd/atmosphere, broadcast overlays, tactical visualisations, menus/responsive layouts, phone/media/press interfaces with people on screen and a random journalist, camera settings; keep Android/Windows performance. Risk: medium. Status: PARTIAL in v0.95.0 batch: shared broadcast scoreboard overlay (score/minute/weather/live) in match_screen.gd for both 2D and 3D; 2D pitch corner arcs; pre-match press conference with stylized manager + random journalist "people on screen" and journalist name/outlet per question (media.gd + career_screen.gd). Remaining: stadium/crowd/atmosphere, tactical visualisations, camera settings, phone UI polish, skeletal animation (item 19).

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

## Added 2026-12-23 (after v0.40.0)

### Open-source research & integration phase - DONE in v0.60.0
- Full report in `OPEN_FOOTBALL_RESEARCH.md`, plan in `UFU_INTEGRATION_ROADMAP.md`, long-term AI in `UFU_VIDEO_LEARNING_RESEARCH.md` + `UFU_SELF_LEARNING_AI_ROADMAP.md`.
- Both projects were cloned and inspected at source level (module trees, architecture specs, engine code, calibration tables, test strategy). Findings categorised: adaptable / reimplement for UFU / idea only / not suitable.
- Licence facts to keep: open-football is Apache-2.0 (attribution required if code is ever reused); openfootmanager is GPLv3 - its code must never be copied into UFU, ideas only.
- The first integration (Phase A1-A3) is the v0.60.0 engine calibration.

Original research brief (kept for traceability):
- Research https://github.com/ZOXEXIVO/open-football (actual source, tests, architecture, licence - not just the README): match simulation, player decision AI, ball physics, tactics, manager/opponent AI, off-ball movement, transfers/scouting/valuation, development/training, economy, world simulation, performance, statistical realism, automated testing.
- Research https://github.com/openfootmanager/openfootmanager separately for management systems, data models, career mechanics and technical structure. Never mix the two projects; never copy their UI/visual design.
- Compare every system with UFU's source and categorise findings: (1) directly adaptable, (2) must be reimplemented for UFU, (3) idea/algorithm reference only, (4) not suitable.
- Integration rules: keep Godot/GDScript, saves and identity; evaluate Rust/GDExtension/IPC technically if relevant; Android APK and mobile performance are mandatory; prototype + performance comparison + correctness tests before integrating; no replacement of working systems without a rollback path; respect Apache-2.0 notices and attribution.
- Deliverables: `OPEN_FOOTBALL_RESEARCH.md` and `UFU_INTEGRATION_ROADMAP.md` in the repo, then merge into this plan and continue.

### UFU self-learning football AI - video learning system (LONG-TERM, after the core roadmap)
- Goal: extract football knowledge from real matches/tactical analyses/movements/coaching content (YouTube via permitted API access, user-provided videos, licensed datasets only - respect copyright and platform terms), evaluate ideas in simulation and improve the simulation over time.
- CV extraction research: player/ball positions, run paths, pass/shot events, distances, team shape, pressing, space creation, off-ball runs, defensive line, GK positioning, transitions - temporal multi-frame analysis, explicit handling of camera angle, overlap, occlusion and image quality.
- Learning research (honest suitability evaluation, dataset first, never feed raw extracts into the game): supervised, imitation, behaviour cloning, RL, offline RL, self-play, multi-agent RL, trajectory prediction, tracking, tactical pattern recognition. Generalise football logic, don't copy.
- Targets: decisions, off-ball runs, coordination, pressing/defensive organisation, positioning, opponent prediction, GK decisions, transitions, manager changes, adaptive behaviour - attributes/roles/physical state still shape outcomes.
- Evaluation: thousands of controlled scenarios (e.g. high press vs build-up), success by decision quality, shot selection, turnovers, pressing success, defensive integrity, movement quality, tactical fit and statistical closeness - not just goals.
- Mandatory safe pipeline: collect -> validate -> learn -> train -> simulation tests -> compare with previous model -> performance/realism evaluation -> controlled version -> regression tests -> safe integration; rollback always possible, previous model stays.
- Infrastructure: dataset/model versioning, validation against low-quality/repeated data, trend tracking, error detection, scenario generation.
- Technical: keep Godot/GDScript runtime and Android APK; training/analysis outside the runtime (PC/separate environment), Python only for external research/training; measure model size, latency, RAM, CPU/GPU. Never train inside the game.
- Deliverables: `UFU_VIDEO_LEARNING_RESEARCH.md` and `UFU_SELF_LEARNING_AI_ROADMAP.md`; inspect existing UFU code first; prototype and measure before any integration; never replace the current match engine.
