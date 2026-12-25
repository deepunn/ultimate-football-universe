# UFU PROGRESS

## Current phase

Phase 110 - living match, living world, living stadium (v1.1.0, working tree pending commit): tactical AI in-match adaptation, engine fatigue/urgency/coordinated pressing, transfer realism (bonuses, installments, exchanges, AI bidding wars), player realism (confidence, leadership, relationships, chemistry), bundled 14-cue audio pack with runtime loader, OFL fonts, procedurally generated textures, rebuilt 2D/3D presentation, night-stadium menu key art, club crests and app icons.

- Version bumped consistently to 1.1.0 / versionCode 110 across project.godot, export_presets.cfg, menu_screen.gd, settings_screen.gd.
- Export preset includes raw `assets/*` files and generated launcher icons.

Tests: final v1.1.0 line: 906 core checks + 177 UI checks pass.

## Completed in the latest iteration (v1.1.0 work)

Match engine & opponent AI:
- `AiManager.adapt_tactics_in_match`: AI-managed sides now adapt team instructions live (mentality, tempo, pressing, passing risk, width) from score difference, minute, man advantage, squad fitness, manager quality, home/away and club reputation; a good manager reacts strongly, a weak one barely changes. The human side keeps its own tactics. Called from the engine at review points after kickoff only (`_minute > 0`), so pre-match tactics are never rewritten.
- Situational urgency in the engine: chasing sides (trailing late) shoot/cross/pass more ambitiously; leading sides protect the ball; playing a man down lowers urgency; applies to AI and human sides deterministically.
- Stamina fatigue: tired players decide slower (decision frequency down), shoot less (and less accurately through the head-state), cross less and pass more safely; pressing pressure scales with squad fitness.
- Coordinated pressing: pressure accumulates with the number of nearby defenders (extra weight inside 3 m), scaled by pressing tactic and squad fitness.
- Marking cache: goal-side marks persist across ticks for unassigned defenders instead of dropping duties; marking position formula kept in realistic range.
- Keepers do not shoot unless desperate; close-range shot floors raised slightly; `AiManager.manager_quality` used for AI adaptation.
- AI manager satisfaction now blends league points-per-game with board confidence; dismissals use the deterministic weekly rng instead of global `randf`.

Transfer realism (`transfers.gd`):
- Bonus packages: `bid_with_bonuses`, `evaluate_bid_with_bonuses`, `submit_bid_with_bonuses`; signing bonus can bridge the gap when the wage offer is below demand (half a season's wage gap), otherwise the player counters with the needed signing bonus.
- Fee installments: deals above 5M can be split across 2-4 windows; the buyer pays the first installment plus bonuses, the seller receives each installment, and `process_installments` (called from `Career.start_next_season`) pays the original seller (`installment_payee_id`) at the due month.
- Player exchanges: validated swap deals balancing the value gap and agent fees, squad numbers reassigned; swapped players must belong to the right clubs.
- AI bidding wars (`ai_manager.gd`): multiple interested clubs compete for a listed target; the winning club completes the deal.
- All fields (bonuses, installment state, payee) persist in compact saves with defaults for old saves.

Player realism (`scripts/core/player_realism.gd`, wired through `career.gd`, `positional_match.gd`, `world.gd`, UI):
- Confidence (20-90): starts from morale/form, blended into the match head state `_psy`, updated post-match (wins/ratings/goals/assists raise it, poor ratings in defeats dent it; high leadership softens the drop).
- Leadership (1-99): derived from attributes; captain = highest-leadership player; team leadership averages the top three leaders and softens nerves on the big occasion.
- Relationships: sparse symmetric dressing-room map (-80..90 clamp, neutral 50 not stored), `relationship`, `set_relationship`, `adjust_relationship`, `squad_chemistry`; post-match bonds build between winning team-mates.
- Weekly dynamics (`PlayerRealism.weekly`): mentoring and chemistry drift from a deterministic rng (`seed*97 + season*2081 + round*59 + 17`), called from `Career._weekly_squad_care` with news lines.
- Save format: optional `confidence`/`leadership` byte columns and `relationships` appended to the compact real save; old saves derive values from attributes/morale/form.
- UI: CONF column in squad table, captain marker in squad/profile, confidence/leadership bars and squad chemistry on the dashboard/profile; 2D and 3D players show the captain's armband.

Audio:
- `tools/gen_audio.py` (python3 stdlib) synthesises an original 14-cue 44.1 kHz stereo 16-bit WAV pack into `godot/assets/audio/` (46 MB): 90 s stadium ambience, 37 s crowd chant, goal/boo crowds, 24 s rain loop, 84 s menu theme, short/long whistles, kick, net swish, post hit, victory sting, UI click and hover.
- `scripts/core/audio_library.gd`: raw runtime loading (`AudioStreamWAV.load_from_file`, no import cache needed), loop configuration for ambience/chant/rain/theme, canonical aliases for legacy cue names, caching, synth fallback if an asset is missing.
- Match screen layers ambience + chant + weather rain + one-shot SFX; app plays a looping menu theme in menu/new-career and stops it in career/match; all buttons play a click and hover sound (headless-safe).

Fonts & typography:
- Bundled OFL fonts: Barlow (Regular/Medium/SemiBold/Bold) and Barlow Condensed (Medium/SemiBold/Bold/ExtraBold) in `godot/assets/fonts/` with licence texts in `godot/assets/licenses/`.
- `ui.gd` loads raw TTFs via `FontFile.load_dynamic_font` with SystemFont fallback: `regular_font()`, `medium_font()`, `bold_font()`, `display_font()`, `display_black_font()`; applied across UI and used by crests/icons.

Graphics overhaul:
- `godot/tools/gen_textures.gd` renders procedural textures under xvfb (grass albedo + normal 2048², crowd stands 4096x2048, glow, vignette, grain, beam) and `gen_icons.gd` renders app icons (192 legacy, 432 adaptive foreground/background, 512 store).
- 2D match: raw runtime texture loading with mipmaps, tiled high-res grass, mown stripes, wear patches, stadium bowl bands (concrete, upper/lower stands, LED ribbon, ad ring, runoff), tiled crowd sub-regions, floodlight glow, vignette, confetti, ball trail, kit patterns, detailed player sprites (legs/socks/boots/arms/hair/numbers/celebration/captain armband).
- 3D match: per-stripe pitch with textured albedo+normal and anisotropic mipmaps, runoff/technical area plane, tilted two-tier crowd slabs with tiled crowd texture, concrete walls/walkways, roofs with emissive LED fascia, corner pylons carrying floodlight heads with halo layers and omni lights, filmic tonemapping with contrast/saturation grading, glow and fog, closer broadcast camera, hero camera mode (`set_hero_camera`).
- Menu: `tools/render_hero.gd` renders a 1920x1080 night-stadium key art from the 3D match into `assets/textures/menu_hero.png`; `hero_backdrop.gd` draws it with broadcast-style readability gradients and vignette behind the restyled menu.
- Club crests: `scripts/ui/club_crest.gd` procedural shield (stripes/halves/sash/hoop, gold trim, monogram, captain star) integrated in the career top bar and dashboard fixture.

## Completed in the latest iteration (v0.96.0 work)

Club development & economy (`godot/scripts/core/boardroom.gd`):
- Debt system: borrow/repay money with board confidence check (50%+), sustainability limit (reputation × 250k), weekly interest (1.5%), board concern when debt high.
- Sponsorship system: negotiate tier 1-5 deals (Local→Global) with weekly payments, duration, board confidence cost, slot limits based on reputation/stadium capacity.
- Stadium expansion: expand capacity with board confidence check (60%+), cost scales with capacity/reputation.
- Enhanced broadcasting: tier-based TV income (rep-based base) + performance bonus for top-half finish.
- Weekly finances now include sponsorship income and debt interest.

Match analytics (`godot/scripts/core/match_analytics.gd`):
- Heatmaps (team possession, 12×12 grid), passing networks (nodes=players, edges=completed passes with count+xG), xG/xA shot maps with locations, PPDA counters (defensive actions per opponent pass in own half), opponent weakness zones from shot locations, written match reports - all derived from real simulation events/stats/timeline, nothing fabricated.
- Career integration: `club_debt`, `club_sponsorships` state with save roundtrip; `get_match_analytics()` returns home/away team summaries, shot maps, passing networks, heatmaps, weaknesses, and report.
- Career UI: new "Match Analytics" tab showing team cards, match report, xG/xA/PPDA, passing network stats, shot map, opponent weaknesses, possession heatmaps.

Match engine:
- Pass events emitted on completion (passer/receiver, xG, third-man flag).
- Goal/miss/save events carry xG for shot map analytics.

## Completed in the latest iteration (v0.90.0 work)

Individual player instructions (roadmap A11):
- `scripts/core/instructions.gd`: eleven instructions (balanced, attack, defend, press, hold, shoot, pass, wide, inside, tight, zonal), each a bounded factor set - shape y/x, shot and pass weights, chase membership, tackle attempt, marking weight and stamina cost - with a cycle order and a description. Unknown ids fall back to balanced.
- Engine integration in `scripts/sim/positional_match.gd`: instructions are read from the match plan (both halves and substitutes carry their own), shape duty shifts the player's target up/back and his lateral width, press/hold add or remove him from the chase set, shoot/pass tilt his decision, tackle scales the duel attempt, marking tightness sets how hard a defender sticks to his man and stamina scales the drain. The chase computation was extracted as `_chase_set` so the duty is directly testable.
- Career: `Career.instructions` (player id -> instruction id) persists in saves with an empty default for older saves, stale entries (sold players, unknown ids) are pruned on load, and `instruction_plan()` feeds only real club players to the engine. The Tactics tab has an INDIVIDUAL INSTRUCTIONS panel with a cycle button per starting-XI player.
- Behavioural proofs in the core suite: shot-decision counts (shoot 102 vs balanced 62 vs pass 43 in the fixed scan), chase-set membership (press joins, hold stays), shape position after 20 updates (attack -16.4 > balanced -23.4 > defend -30.4), lateral position (wide 30.6 vs inside 20.6), distance to the marked man (tight 1.61 < balanced 4.40 < zonal 6.84), plus a deterministic full match with instructions and a career save roundtrip with old-save defaults and pruning.
- 45 new core checks and 2 new UI checks (instruction cycling through the Tactics tab and the plan). Final 0.90 line: 754 core checks + 173 UI checks pass.

## Completed in the latest iteration (v0.80.0 work)

Staff and coaching:
- `scripts/core/staff.gd`: five roles (first-team coach, goalkeeping coach, fitness coach, chief scout, club physio), one specialist per role, deterministic candidate pool capped by club reputation, weekly wages against the wage budget, three-season contracts.
- Real effects wired into existing systems: training development, academy development, weekly fitness, scouting report quality and injury recovery - each measured by a test rather than a label.
- Career integration: pool at career start and each season, wages in the weekly finance ledger, physio recovery each week, contract rollover, and save fields with empty defaults for older saves.
- Staff tab in the career shell: every role with holder or vacancy + effect, the wage bill, candidates with HIRE and DISMISS on filled roles.
- In-match coach review (ADR-036): `coach_stance` reads the score, minute and man count and shifts the side's instructions during the half (chasing raises commitment, a lead protects, a man down eases pressing), cached once per tick; the four situation directions are unit-tested.
- A split-match test that assumed a post-match best XI was made incident-aware (an in-match injury can promote a player who never played into it).
- 12 new core checks (staff) + 4 coach-review checks, and 4 new UI checks. Final 0.80 line: 709 core checks + 172 UI checks pass.

## Completed in the latest iteration (v0.60.0 work)

Open-source research and engine calibration:
- Researched ZOXEXIVO/open-football (Apache-2.0, Rust) and openfootmanager/openfootmanager (GPLv3, Tauri+React+Rust) at source level - module trees, architecture specs, match-engine code, calibration tables, test strategy - never from the README alone. `OPEN_FOOTBALL_RESEARCH.md` now holds the full report (architecture, match engine, management systems, testing, comparison with UFU, categorised findings 1-4) and `UFU_INTEGRATION_ROADMAP.md` the prioritised integration plan (Phases A-D).
- New permanent calibration harness `tests/_measure_match.gd`: plays N healthy matches and prints every line against its real-football band. Initial state: only 4 of 9 lines in band (pass completion 45%, penalties 1.6/match, goals 4.6/match).
- Engine fixes at the causes: the ball's bounce damping fired every physics substep while rolling, so long passes died short (rolling friction vs landing now separated); the receiver now controls an expected pass while others need a fast ball to come within a stride; pass selection prices distance risk so the side keeps the ball short; defenders challenge and foul far less in their own box (penalties ~0.25); marking duties belong only to the defending side; kickoff psychology (confidence/nerves from morale, form, temperament, step-up, occasion) with bounded continuous modifiers moved by goals/saves/interceptions; attackers hold the offside line instead of standing beyond it; the keeper tracks the ball's line and shot height matters.
- Measured over 20 matches (seed 2026): all nine lines in band - goals 3.00, shots 29.15, on-target 28.3%, save 64.9%, pass completion 76.3%, fouls 27.7, corners 11.6, offsides 3.6, penalties 0.25.
- Tempo no longer reduces shot volume at the top end (15 -> 18 shots), width now only stretches the attacking shape while the side defends compact, and passing risk is priced into both pass choice and error.
- New core checks: calibration batch bounds, psychology neutrality/monotonicity/bounds, marking duties by possession, depleted-club emergency cover. The pinned pressing and pass-completion assertions were re-pinned to the measured behaviour.
- Long-term AI documents written: `UFU_VIDEO_LEARNING_RESEARCH.md` and `UFU_SELF_LEARNING_AI_ROADMAP.md` (safe pipeline, no runtime Python, no training in the game, permitted sources only).

## Completed in the latest iteration (v0.40.0 work)

Engine/AI quality pass, first iteration (the user's bar: 10/10, measured, not just UI labels):
- Measurement harness `tests/_measure_tactics.gd`: runs identical matches at instruction value 1 vs 5 and reports goals, shots, on target, xG, possession, passes and completion, opponent completion, tackles, fouls, corners and saves. Every engine change is measured with it.
- Team stats now include tackles (pressing was invisible before); pressing drives the pressure a carrier feels, tackle success and stamina drain; pressure now increases pass error; tempo increases directness and shooting eagerness on top of the decision rate; mentality sets the defensive line height out of possession.
- Measured over paired matches (documented values): pressing 1 -> 5 raises tackles from ~11 to ~25 and fouls ~9 to ~11 (regression test: 60 -> 92 tackles). Tempo 1 -> 5 raises passes (~249 -> ~321) but still lowers shot volume (~22 -> ~12) - a known remaining weakness. Mentality and width effects are small/noisy at 10 matches (width shows no significant match effect); passing risk barely moves completion. These gaps are tracked in NEXT_ACTIONS.md.
- Fixed a latent engine fragility found while measuring: the harness reused a world across matches until injuries left a side below 11 players and the engine indexed past its player array. The harness now restores fitness/injuries between matches; the under-11 robustness gap is documented for the engine.
- 2 new core checks (measured pressing and tempo effects). 654 core checks + 167 UI checks pass.

## Completed in the v0.35.0 iteration

- Country coefficients: continental results earn points per country (group win 2, draw 1, knockout tie won 1, champion +2), accumulated during the season and stored per country at the rollover with the last five seasons kept. The coefficient drives a country ranking inside each confederation.
- Country-specific slots: every country with a top division is guaranteed one continental place; the remaining places are distributed round by round in coefficient order. Entrants come from each country's table-ordered club pool up to its slot count, so promotion, relegation and cup results feed back into the next season's field.
- Licensing: clubs without a playable squad (11+) or a stadium are not entered; their place passes to the next club.
- The Table-tab continental panel shows the user country's coefficient and rank.
- 7 new core checks (slot totals, guaranteed slot, coefficient ordering, rank reporting, licensing, coefficient persistence and rollover accumulation). 655 core checks + 167 UI checks pass.

## Completed in the v0.30.0 iteration

- Confederation architecture: countries map to UEFA, CONMEBOL, CONCACAF, AFC, CAF or OFC, and each confederation runs its own competition set (UEFA three, the others two, OFC one) with its own field size scaled to the number of its top divisions. Qualification is restricted to the confederation's leagues, so cross-confederation matches are impossible by construction, and the national cup winner enters their own confederation's second competition.
- All confederations share one interleaved calendar (single matchday counter); confederations with a smaller bracket finish earlier, and confederations with no clubs in the world are skipped.
- Career continental state moved to version 3 with a migration that re-seeds the current season (history kept) for older formats.
- Tests: confederation membership per entrant, no cross-confederation entries, per-confederation competition counts, champions and position order, cup winner in the right confederation, real world spans several confederations. 648 core checks + 167 UI checks pass.

## Completed in the v0.29.0 iteration

- Two-legged continental knockouts: every round except the single-match final is home and away, with aggregate scoring, an optional away-goals rule (off by default, `career.continental.away_goals`) and penalties when the aggregate is still level. The user plays both legs through the normal match flow (venue swaps for the second leg); other legs use the statistical engine. The status line shows the aggregate before the second leg.
- Group tiebreakers now include head-to-head (points, goal difference, goals scored between the tied pair) ahead of overall goal difference.
- Save migration: continental state is versioned; v1 single-leg saves convert to v2 on load (an in-progress knockout restarts from the group tables, a finished competition keeps its winner).
- Calendar reliability tests: exactly one continental matchday per continental week, the league round unchanged on a continental week, the calendar advancing once per week and weekly finances processed exactly once.
- 48 new core checks. 647 core checks + 167 UI checks pass.
- Still open in this area (tracked in NEXT_ACTIONS.md): extra time, confederation split, coefficients/slots/preliminary rounds, cross-round suspensions.

## Completed in the v0.28.0 iteration

- Mod manager (`scripts/core/mod_manager.gd` + a mods panel in the Editor tab): scans `user://mods/<mod>/mod.json` manifests (id, name, version, author, description, overrides, logos), validates them (id slug, name, known override sections, logo files exist, duplicate ids) and lists each mod with its status.
- Enable/disable persists in `<root>/mods.cfg`. Enabled mods merge in id order (later wins) into the same override layer as the editor, with conflict detection (same field, different values) surfaced in the panel.
- Applying mods rebuilds the layer from the shipped values first, applies mods and then the user's editor layer (user wins), so disabling a mod truly removes its changes. A backup (`user://mods_backup.json`) is written before applying and can be restored. Mods are applied when a career is created or loaded; saves carry no mod data.
- Club logo overrides are resolved to real image files and shown in the career top bar when present.
- 21 new core checks and 4 new UI checks. 599 core checks + 167 UI checks pass.

## Completed in the v0.27.0 iteration

- Database editor (`scripts/core/db_editor.gd` + an Editor tab in the career shell): edit players (names, position, age, country, foot, attributes), clubs (name, short name, city, reputation), leagues (name), stadiums (name, capacity) and kits (home/away colours) in-game. Every edit is validated (known entity/field, ranges, enums, hex colours, attribute keys) and applied to the live world immediately.
- The editor is an override layer stored on the Career (`database_overrides`) plus tracked originals (`database_originals`): single-field revert and full revert restore the pre-edit values exactly, and the layer is re-applied after loading a save (critical for the compact real-world save, whose identity comes from the shipped database). The shipped `world_real.json` is never written.
- JSON import/export of the layer (`user://database_overrides.json`), with validation before applying and clear error messages; this file format is reused by the mod manager.
- 32 new core checks (edits, validation, revert, JSON/file roundtrip, save re-apply, real-save override survival) and 9 new UI checks.
- 578 core checks + 163 UI checks pass.

## Completed in the v0.26.0 iteration

- Continental club competitions (`scripts/core/continental.gd`): Champions League, Europa League and Conference League run every other league round. The field adapts to the world (8/16/32 clubs per competition), each competition is a 6-matchday group stage (groups of four, double round-robin) followed by a knockout bracket seeded from the group tables, with penalties for drawn ties.
- Qualification: top-division champions first (leagues by average club reputation), then every remaining top-division place in table order, then lower divisions only if the pool is short; the national cup winner enters the Europa League. Final standings are snapshotted at the rollover before the tables reset; the first season uses club reputation.
- Integration: continental weeks do not advance the league, dashboard/nav show the next continental fixture, the match screen shows the competition name, and the Table tab has a continental panel (status, group table, prize earned, last winners). Prize money flows into club budgets and the season archive keeps the three winners.
- Saves: `continental` and `continental_history` are career-level fields with old-save defaults (a competition is seeded on load), so the compact world format is untouched.
- 544 core checks + 154 UI checks pass.

## Completed in the v0.25.0 iteration

- Long-career integration test: two complete seasons in a fictional world (league rounds plus cup weeks, with rollovers in between) verifying that the world stays consistent (no duplicate or ghost players, no negative club budgets), the national cup is archived each season, the free-agent pool stays bounded, loans are cleared at rollover, the user's squad stays valid, and the career save roundtrips after each season.
- 513 core checks + 153 UI checks pass.

## Completed in the v0.24.0 iteration

- Off-ball movement: players whose team has the ball now drift away from their nearest opponent to create a cleaner passing option (and the passer already prefers open receivers).
- Player roles now weight shot decisions: attackers shoot more often, defenders recycle the ball more.
- Test robustness: the rare red-card scenario is injected deterministically into a half-time session (no more fragile pinned seeds), and the injury scenario searches for a suitable seed at runtime, excluding goalkeeper injuries; the substitute assertion checks the actual substitution event.
- 497 core checks + 153 UI checks pass.

## Completed in the v0.23.0 iteration

Match-engine deepening (measured over 20 positional matches before/after):
- Passing: reduced aim error, the intended receiver now chases the ball and gets extended reach, the passer prefers open receivers (crowding penalty) and the lane-clearance check matches the real pickup reach. Pass completion (correctly counted) rose from ~19% to ~44% and a new `interceptions` stat makes the remaining gap visible.
- Corners: keeper parries and deflected off-target shots now produce corners - ~8 per match instead of ~2.
- Fouls and penalties: defenders are more careful inside their own box while the general foul chance was raised - ~17 fouls per match (was ~9) and ~0.45 penalties (was ~1.3).
- Shooting and xG: tighter shot spread, and the xG model recalibrated so match xG tracks the scoreline instead of over-predicting (was ~3.8 vs ~2.7 goals).
- Regression tests for plausible pass completion, corner/foul generation, penalty share and xG-vs-goals calibration, plus xG distance monotonicity.
- Scripted red-card/injury scenario seeds refreshed after the RNG stream changed (the injury test now reuses the same seed for its no-substitution control).
- 483 core checks + 153 UI checks pass.

## Completed in the v0.22.0 iteration

Engine quality pass, priority fixes 1-5 from the user's improvement plan:
- **Tempo and width are effective in the positional engine:** a `tactic_factors` helper feeds tempo into the decision rate and stamina drain and width into the off-ball shape (previously both were ignored outside the statistical engine). Regression test compares high vs low tempo pass counts over the same seeds.
- **Ball-aware offside:** a receiver level with or behind the ball is now onside, per the Laws of the Game (previously only the second-last defender line was checked).
- **Opponent-club injury recovery:** the weekly recovery step (extracted as `LeagueSim.weekly_recovery`) now heals AI players 3 days per week too; before this, only the user's squad recovered and the rest of the world stayed injured until the season reset.
- **Training attribute consistency:** the tactical focus referenced a non-existent `positioning` attribute (silently ignored by `set_attr`); it now uses real attributes and `Training.weekly` filters any unknown attribute defensively. A regression test asserts every focus trains only attributes in the player model.
- **Compact real-world save id-gap safety:** the save now stores the real player slot count plus a presence bitmap, and decoding advances by present players instead of assuming contiguous ids. Releasing a youth player (erasing a mid id) and adding a higher-id player no longer shifts every packed column. Old saves without the bitmap keep loading with the legacy contiguous behaviour. Regression test in `_test_real_world`.
- 473 core checks + 153 UI checks pass.

## Completed in the v0.21.0 iteration

- National cup (`scripts/core/cup.gd`) for every club of the user's country: deterministic bracket with byes, one round every four league rounds, AI ties resolved with the statistical engine, the user's tie played through the normal match flow (it replaces the league match for that week, so the league round does not advance), penalty shootouts for drawn ties, prize money per round win, board-confidence effects, news lines and a `cup_history` archive at rollover.
- Cup state lives on the Career (`cup`, `cup_history`) with defaults for older saves (a cup is seeded on load); the Table tab shows the cup panel (status, current ties, prize earned, last winner), the dashboard/nav show the cup tie as the next match, and the match screen shows the cup name.
- Save compatibility: the cup is career-level data; the compact world format is untouched.
- 457 core checks + 153 UI checks pass.

## Completed in the v0.20.0 iteration

- Mobile narrow-layout pass: a new pure `scripts/ui/responsive.gd` defines the breakpoints (phone <640, compact <900, wide) and layout decisions. The career shell shrinks its content margins on narrow widths, narrows the sidebar and hides it behind a NAV toggle on phones; the main menu and settings screen stack their two columns vertically and use tighter page margins; the squad table drops secondary columns (number, age, value, morale) on narrow widths.
- Found and fixed while validating: conditionally created labels that were never added to the tree leaked at exit (RID/ObjectDB leak warnings); they are now only created when shown.
- 438 core checks + 152 UI checks pass.

## Completed in the v0.19.0 iteration

- Procedural audio (`scripts/core/audio_synth.gd`): no sound assets are shipped, so a referee whistle, ball kick, goal roar and a looping crowd ambience bed are synthesised as deterministic 16-bit mono PCM (22,050 Hz) in GDScript, with a cached stream builder.
- The match screen plays the crowd loop during every match and one-shot effects driven by the commentary flow (goal -> roar, save/miss/penalty/corner/free kick -> kick, half/full time -> whistle, kickoff whistle). Sound volume (Off/25/50/75/100%) is a persisted setting in the Settings accessibility panel and is applied to the master bus at boot.
- 438 core checks + 145 UI checks pass.

## Completed in the v0.18.0 iteration

- Colour modes: the design-system palette is now applied at runtime from the persisted setting - Default, Colour-blind safe (Okabe-Ito blue/orange instead of the green/red pair) and High contrast (black background, pure white text, brighter accents). The Settings accessibility panel has a colour-mode selector that applies and saves immediately and rebuilds the screen. The palette tokens live in `AppSettings.palette()` so the UI and tests share one source of truth.
- `UI`'s palette constants became static vars with `UI.apply_palette(mode)`; helper defaults now resolve the current palette at call time.
- 421 core checks + 142 UI checks pass.

## Completed in the v0.17.0 iteration

- More set-piece choreography in the positional engine: corners are sometimes played short to a teammate who comes to the ball (instead of always being crossed), free kicks in the attacking half can be indirect lay-offs to a better-placed shooter, and saved penalties now either rebound into open play (loose ball scramble) or are gathered by the keeper. Event data marks short corners, indirect free kicks and penalty rebounds.
- Found and fixed while testing: the scripted red-card scenario's fixed seed no longer produced a sending-off after the new RNG draws; the scenario seed was updated (the engine behaviour itself was correct).
- 416 core checks + 137 UI checks pass.

## Completed in the v0.16.0 iteration

- Commentary variety: a new deterministic `scripts/core/commentary.gd` turns engine events into varied broadcast lines (goals with the running score, saves, misses, cards, offsides, corners, free kicks, penalties, injuries, substitutions, half time) with a stable per-event pick, shared by the 2D and 3D match views instead of their fixed strings. Unknown events fall back to the engine text.
- 407 core checks + 137 UI checks pass.

## Completed in the v0.15.0 iteration

- Free agents: a career-level pool of unattached players (`career.free_agent_ids`) seeded at career start, fed by contract expiry at the season rollover (deterministic policy: veterans leave, young/key players and small squads renew, capped so the pool stays bounded) and topped up with generated players. Signing costs wage only (no fee), needs no transfer window, respects the squad limit and wage budget, and never duplicates a player into a club. AI clubs also sign free agents in the weekly market block and at preseason. The pool persists in saves; old saves load with an empty default and get a seeded pool.
- Loans: take a player from another club until the end of the season - no transfer fee, the borrowing club covers the full wage (same wage-budget rule as transfers), parent-club key-player and squad-size rules, max 5 loans. The loanee joins the squad, can be selected/trained/played, is marked "ON LOAN from X" in the squad and profile, cannot be sold, and returns to the parent club at the next season rollover. Loan state lives on Career (`loans`) with safe defaults for older saves.
- Transfer tab: loans summary, free-agent section with SIGN buttons, LOAN button next to BID, and free agents removed from the paid market (they can no longer be "bought").
- 401 core checks + 136 UI checks pass.

## Completed in the v0.14.0 iteration

- Goal replay in both match views: a REPLAY button (enabled once a goal has happened) rewinds to just before the last goal, plays the segment at 45% speed and returns to the live minute; it is purely presentational and never changes the result.
- Goal ticker lines now include the running score ("GOAL! Name 2-1 (34')").
- Replay is cancelled cleanly by skip/half-time/resume, and first-half goals stay replayable after the break.
- 372 core checks + 121 UI checks pass.

## Completed in the v0.13.0 iteration

- Persistent app settings (`scripts/core/app_settings.gd`): ConfigFile in `user://settings.cfg` for default match view, interface scale and reduced motion; loaded at boot and applied to the window content scale.
- Accessibility panel in Settings: interface & text scale (90/100/115/130%) and a reduced-motion toggle. Reduced motion disables the 2D goal flash, freezes weather particle animation and skips 3D goal celebrations.
- Settings now survive restarts (previously the match-view choice was session-only).
- 372 core checks + 119 UI checks pass; the settings screen was re-rendered and inspected.

## Completed in the v0.12.0 iteration

- Promotion/relegation at every season rollover: within each multi-division country the bottom three of a division swap with the top three of the division below (based on the final table), club league ids are updated and division sizes are preserved.
- Unfinished lower-division seasons are completed with the statistical engine before the rollover, so every table is final (lower divisions can have more rounds than the user's league).
- The user's career league follows their club; promotion/relegation is announced in the news, and board expectations use the new division.
- 369 core checks + 119 UI checks pass.

## Completed in the v0.11.0 iteration

- Set pieces in the positional engine: free kicks are awarded to the fouled side with a dedicated taker (a wrong-taker bug was fixed), direct free kicks use set-piece skill and a real 9.15 m wall, corners run a real routine (best crosser, attackers and markers arranged in the box, a crossed ball), and penalties now emit an event and count as a shot/on target/xG.
- Weather (`scripts/core/weather.gd`): deterministic from seed + home city + date, eight conditions (clear, cloudy, rain, heavy rain, snow, wind, fog, heat) with temperature and wind. Real modifiers for passing error, ball control, stamina drain, shot spread and ball drift are consumed by the engine; the match HUD shows the conditions and the 2D view draws rain/snow/fog. Weather travels in the match result and `last_match`.
- In-match injuries: injuries in tackles/fouls, the player leaves the pitch immediately, minutes stop at that moment, a recovery time (2-45 days) is applied to `injury_days` at full time, the AI/assistant replaces injured players at half time, and the user's half-time panel marks them INJURED so they can be substituted.
- 360 core checks + 119 UI checks pass; the weather overlay and the match HUD were visually verified (screenshot 27).

## Completed in the v0.10.0 iteration

- Interactive half time in the live match (2D and 3D): the replay halts at 45', the match screen shows first-half score/possession/shots/on target/xG and per-player ratings, and the second half only starts when the user confirms.
- Five team talks (calm, demand, praise, warn, none) with explicit previews; deterministic effects on second-half tactics/stamina and post-match morale (`scripts/core/team_talk.gd`).
- Half-time substitutions with the GK-only-for-GK rule, max 5 per match, undo, bench filtering (injured/on-pitch/already subbed) and first-half ratings.
- Shape & tactics at half time: formation switch and mentality/pressing/passing-risk instructions wired into the second-half simulation.
- Red-card carry-over fix: a player sent off in the first half cannot play or be substituted in the second half; the slot stays empty (playing with 10), minutes stop at the dismissal and the half-time panel marks them SENT OFF.
- Full-time stats merge both halves; `play_next_match(true)` still produces exactly the same result as the one-call simulation.
- 321 core checks + 119 UI checks pass; half-time and second-half screenshots visually verified in 2D and 3D.

## Completed in the v0.9.0 iteration

- Boardroom tab: board confidence, fan confidence, transfer/wage budgets, funding requests (transfer or wage budget; full approval at 55%+ board confidence, half at 40%+, rejection below; one request every 3 rounds; approved requests cost board confidence) and a boardroom log.
- Club facilities (Training Ground, Youth Academy, Medical Centre, Stadium), 3 levels each, bought from the transfer budget with board approval (confidence 40%+). Real effects wired into the simulation: training development +12%/level, youth prospect development +15%/level, injury recovery 2 extra days/week/level, matchday income +10%/level. Shown on the Finances tab too.
- Player conversations on the player profile: praise, encourage, demand more, promise playing time (4-round deadline, 3 appearances) and clear the air over a transfer request. Deterministic effects from morale/form/personality/loyalty, one talk per player per week, relationship score 0-100, talk history, news entries.
- Weekly squad care: playing-time promises are tracked and resolved (kept = morale/relationship boost; broken = morale/relationship hit and a transfer request), very unhappy players with a poor relationship hand in a transfer request, and the medical centre runs weekly recovery.
- All new state (facilities, board request cooldown, board log, player relations, talks, promises, transfer requests) persists in saves with safe defaults for older saves.
- 266 core checks + 97 UI checks pass; Boardroom, funding approval and player talk screenshots visually verified.

## Completed in the v0.8.0 iteration

- Media & Press tab with pre-match press conference: three deterministic questions (upcoming opponent, key player, season target by table position), three answers each with explicit effects on squad morale, fan confidence, board confidence and manager reputation; one conference per round, press history, news entry, persisted.
- Board season expectation derived from club reputation rank (continental places / top half / avoid relegation) shown on the dashboard, Media tab and end-of-season review; the review adjusts board confidence and reputation and is archived in `season_archive`.
- 205 core checks + 85 UI checks pass; Media screenshots (questions, history, dashboard prompt) visually verified.

## Completed in earlier iterations

- v0.7.0: transfer windows (Jan/Jul/Aug), BID negotiation with fee/wage sliders and counter offers, scouting assignments/reports, Youth Academy tab (intake, weekly development, promote/release), compact real-save safety.
- v0.6.0: player match ratings, MOTM, ratings panel, half-time and in-match substitutions, fatigue carry-over, in-match AI management, assistant auto-subs toggle.
- v0.5.0: positional match simulation, 3D timeline playback, 2D broadcast match view (default) with five cameras, in-game smartphone (8 apps), weekly training, club/personal finances, settings & credits.
- Real-world database (39 countries, 53 leagues, 920 clubs, 23,753 players), compact ~1 MB saves, AI managers, league simulation and rollover.

## In progress

- Nothing partially applied; the working tree is the v1.1.0 verified state.

## Remaining backlog (priority order)

1. Commit/push v1.1.0, export the Android APK and verify its size/hash; refresh docs screenshots.
2. On-device audio loudness/touch scrolling verification (user).
3. Skeletal/animation depth for 3D players if the headless pipeline allows; tactical visualisations; more broadcast overlays.
4. Remaining roadmap gaps: national cups for all countries, preliminary continental rounds, extra time, transfer loan-to-buy/loan fees, U19/U21 competitions, national teams, dynamic events, Windows verification.

## Latest tests

- `run_tests.gd`: 906 passed, 0 failed (384091 ms).
- `test_ui.gd`: 177 passed, 0 failed.

## Known bugs

- None known in the tested flows. On-device launch/audio loudness still unverified (needs the user).
