# UFU — FIRST ACTION AUDIT (Master Development Mission)

Generated at start of mission. Working tree clean; `origin/main` synced to local `main`.

## 1. Repository state (verified)

| Item | Value |
|------|-------|
| Current branch | `main` |
| Latest commit SHA | `9cade338e65ea87116ac70e152ef930eadfb3593` |
| Latest commit message | "Green full core suite (1042/0) + UI 206/0: match engine xG realism, AI tactics archetypes, transfer pricing & negotiation, match_analytics save attribution, loan window check, match_depth seed fix, 2.5D depth FX, menu polish" |
| origin/main SHA | `9cade338e65ea87116ac70e152ef930eadfb3593` (in sync) |
| Working tree | Clean (no uncommitted changes) |
| CI (GitHub Actions `android-build.yml`) | Latest run #105 @ `9cade33` = **success** |
| Engine | Godot 4.8, GDScript, GL Compatibility, `config/version="1.2.6"` |
| Target platform | Android ARM64 (Termux-compatible headless; editor blocked by PRoot) |

## 2. Verified test counts

- Core suite (`run_tests.gd`): **verifying in progress** (historical baseline at `9cade33`: **1042 passed, 0 failed**). Current background run: PASS count climbing (293+ at last check), no FAIL, no RESULT line yet.
- UI suite (`test_ui.gd`): **verifying in progress** (historical baseline at `9cade33`: **206 passed, 0 failed**).

Note: I will not claim current pass/fail until the background runs print their `== RESULT:` line. Historical baseline is green at CI.

## 3. Existing architecture (verified by reading source)

### Match engine
- `godot/scripts/sim/match_engine.gd` (377 lines): deterministic **statistical** model used for AI-vs-AI fixtures. Team scores from `best_xi`, tactics multipliers (mentality/pressing/tempo/width/passing_risk), xG, chances, goal/save/miss events, possession, passing, tackles, interceptions, crosses, fouls, cards, corners, PPDA, xA. Player stats/fitness applied post-match.
- `godot/scripts/sim/positional_match.gd` (3445 lines): full **positional agent** simulation for the user's match — 22 player agents with roles/stamina/attributes, physical ball, passing/shooting/dribbling/tackling/fouls/cards/penalties/offside/GK saves/injuries/substitutions/half-time, deterministic timeline recording.
- Two engines coexist: positional (user match) + statistical (rest of world). Risk of divergence; keep in sync.

### Tactical capabilities
- `godot/scripts/sim/ai_manager.gd` (951 lines): `choose_formation`, `choose_tactics` (5 sliders + club personality archetypes `style_bias` 0-4), `instructions_for`/`choose_instructions`, `_instruction_for` per slot, `prepare_club`, `adapt_tactics_in_match` (live: chasing/protecting/man-down/fatigue), `weekly_tactics`, `manager_quality`, `adaptation_multipliers`.
- `godot/scripts/core/instructions.gd` (110 lines): `CATALOG` of 11 instructions (balanced, attack, defend, press, hold, shoot, pass, wide, inside, tight, zonal) with bounded factors (y, x, shoot, pass, chase, tackle, mark, stamina).

### Opponent AI
- Covered by `ai_manager.gd`: formation/tactics selection, in-match adaptation, AI-to-AI transfers (`run_transfer_window`, `ai_bidding_war`, `ai_transfer`), squad repair (`ensure_squad_valid`), weekly refresh. No hardcoded win percentages.

### 2.5D match presentation
- `godot/scripts/ui/match_2d.gd`: timeline-driven broadcast top-down view, camera modes (broadcast/full/tactical/ball/free/important), pitch/stands/crowd/ad ring, confetti, replay, shake/goal-flash, real 90-minute clock (5400 s at 1x), reduced_motion support.
- `godot/scripts/ui/match_screen.gd`: match console, `_make_view` hardcodes "2d" ("Match presentation is always 2.5D"), touchline buttons, HT/FT panels, speed controls.
- README still prominently describes a **"3D match presentation"** (lines ~49, 64, 68) and ships `t3d_*.png` screenshots — **contradicts the 2.5D-only restriction** and must be corrected in README rewrite.

### Simulation laboratory
- `godot/tests/_measure_match.gd` and `_measure_tactics.gd`: developer calibration tools, **10 matches default, NOT part of CI, NOT a 20,000-match laboratory**. No batch/20k-match lab, no JSON/CSV reports, no regression benchmarks. **Not implemented** per mission Phase E.

### Career & personal-life systems
- `godot/scripts/core/career.gd`: manager, club, world, calendar, news, personal finances (`personal.bank`, `personal.salary`, `personal_history`), social_posts/followers, press, staff, youth, facilities, loans, cup, continental, board_history, player_relations/talks/promises, transfer_requests, country_coeffs, instructions, database/mod overrides.
- Personal finances exist (bank, salary, history). Housing/property/dating/marriage/children/naming — **not implemented**.
- National teams: **level 0 (not started)** per feature matrix.

### Database (real-data direction)
- `godot/data/world_real.json`: **124 countries, 166 leagues, 2517 clubs, 62,915 players** (verified by reading the JSON).
- Mission target ambition: **159 countries, 4,359 clubs** — large gap remains.

## 4. Outdated README sections (to fix in Phase I)
- Says v1.2.5; `project.godot` = 1.2.6.
- Prominently features "3D match presentation" and `t3d_*.png` screenshots — contradicts 2.5D-only restriction.
- Database ambition (159/4359) far above actual (124/166/2517).
- Some screenshots may predate current UI/menu polish.

## 5. Architectural risks
- Dual match engines (positional vs statistical) may diverge in stats/xG semantics.
- No 20,000-match simulation laboratory or regression benchmarks.
- National teams not started; personal-life (housing/dating/marriage/children) not implemented.
- README/3D references contradict the 2.5D-only constraint.
- CI Android build passes; on-device launch still pending (no physical device in env).

## 6. Agent ownership plan (100 specialties → controlled concurrency)

Given the OpenCode environment hit provider limits when 19 subagents were launched simultaneously, I will run **1–2 focused subagents at a time** (or act directly where faster), with explicit file ownership and no two writers on the same file.

Read-only auditors stay read-only. I (principal architect/orchestrator) own integration, diff review, test gating, and commits.

Proposed file-ownership groups:
- Match engine: `match_engine.gd`, `positional_match.gd`, `in_match_ai.gd`
- Tactical AI: `ai_manager.gd`, `instructions.gd`
- Career/personal life: `career.gd`, plus new files for housing/relationships/social
- Transfers/contracts/loans: `transfers.gd`, `loans.gd`, `contracts.gd`
- UI/2.5D: `match_2d.gd`, `match_screen.gd`, `menu_screen.gd`, `career_screen.gd`, `ui.gd`, `responsive.gd`
- Database/real-data: `world_generator.gd`, `world_real.json`, `tools/` pipeline
- Tests/QA: `run_tests.gd`, `test_ui.gd`, `_measure_match.gd`, `_measure_tactics.gd` + new lab
- README/docs: `README.md`, feature matrix, status docs

## 7. Prioritized execution roadmap (mission phases)

**PHASE A — Stability baseline** (now): confirm CI + tests green (done: green at `9cade33`), audit complete, add regression coverage.
**PHASE B — Match engine**: player decisions, ball physics, GK AI, events, stats, xG, fatigue, tactical integration.
**PHASE C — Tactical system**: formations, roles, duties, team/individual/opposition instructions, set pieces, match prep, tactical analysis.
**PHASE D — Opponent manager AI**: personalities, pre-match analysis, live adaptation, substitutions, historical analysis.
**PHASE E — Simulation laboratory**: headless batch sim, 20k-match capacity, JSON/CSV reports, regression benchmarks.
**PHASE F — 2.5D presentation**: pitch/stadium/players/camera/animations, match console, HUD, speed controls, shouts, bottom lineup strip.
**PHASE G — Football management**: transfers/contracts/scouting/training/finances/youth/competitions/club/media/supporters.
**PHASE H — Personal life**: personal money/salary, housing/property, social media + contextual reactions, dating/relationships/marriage/children/naming, family events.
**PHASE I — UI & README**: all screens, responsive layouts, current screenshots, README rewrite, remove outdated 3D references.
**PHASE J — Final QA**: first-time-player walkthrough, long-career, 20k-match lab benchmark, save/load, core+UI tests, Android export, diff review, docs audit.

## 8. Next step
Await confirmation of the in-progress test runs, then begin **PHASE B** (match engine) with the first controlled change. No refactor of working code without a clear technical reason; no commit of untested code; no push without explicit authorization.
