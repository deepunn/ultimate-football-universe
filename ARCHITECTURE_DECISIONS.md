# ARCHITECTURE DECISIONS

## ADR-001: Game engine and platform stack

- **Date:** 2026-12-22
- **Status:** Accepted (user directive said "do everything"; environment forces the choice)

### Context

The project directive prefers Unity 6 LTS + URP + C# for a 3D football game targeting an Android APK. The actual development environment is Termux/PRoot on an Android tablet. Unity Editor is a desktop application; it cannot run inside this environment, and there is no separate PC or cloud build machine configured.

### Decision

Build as a **native Android app in Kotlin**: Jetpack Compose for the management UI, Room/SQLite for the world database, a pure-Kotlin deterministic match engine, and a phased match visualization (2D tactical view first, stylized 3D later via OpenGL ES). Build real APKs on-device through Gradle + Android SDK in the PRoot Debian environment.

### Consequences

- Positive: the whole pipeline (code, build, install, test) runs on the one device the user owns.
- Positive: the match engine is testable on the JVM without a device.
- Negative: no Unity asset store, no prebuilt 3D pipeline; the 3D presentation will be simpler and must be built in-house.
- Revisit: if the user later provides a PC or cloud machine with Unity, a Unity presentation layer could be reconsidered - the simulation core is engine-agnostic Kotlin and could keep running behind it or be ported.

## ADR-004: Godot engine adoption and remote build pipeline

- **Date:** 2026-12-22
- **Status:** Accepted (user decision), with a verified environment constraint

### Context

User's final decision: Godot 4 + GDScript + Android APK + remote automated build pipeline. Verified facts in this environment:
- Godot 4.8 stable (latest, 10 Dec 2026) has official Linux arm64 builds and the binary runs in this PRoot environment (`--version` OK).
- GDScript executes headless: `godot --headless --script res://smoke.gd` prints and exits correctly.
- The **Godot editor crashes with SIGSEGV on startup** in PRoot: tested 4.6, 4.7, 4.8 (arm64 native) and 4.8 x86_64 under qemu-x86_64 - identical crash in `free()` on a worker thread during editor initialization. Not project-specific (empty project), not display-specific (headless and Xvfb both crash).

### Decision

- Godot 4.8 is the game engine; GDScript is the primary language.
- **Local (Termux/PRoot):** code editing, GDScript logic runs and tests via `--headless --script`, git. No editor, no local APK export.
- **Remote CI (GitHub Actions):** project import, Android APK export, artifact upload (`.github/workflows/android-build.yml`).
- Renderer: GL Compatibility (OpenGL ES 3) because the device GPU (Mali, MT6789) reports OpenGL ES 3.2 and Vulkan support is unconfirmed.
- The Kotlin prototype (tag `kotlin-prototype-checkpoint`) is preserved as a legacy reference; gameplay migrates to Godot.

### Consequences

- Requires a GitHub repository and the user's GitHub account/credentials for the remote pipeline - a genuine external dependency.
- Quick logic iteration is still possible locally; full APK verification happens via CI + device install.

## ADR-002: Project root

- The workspace `/root/projeler/ilk-proje` is the project root (it was empty; no nested directory).

## ADR-003: Documentation is state

- Project state lives in versioned markdown files (PROJECT_STATUS, NEXT_ACTIONS, etc.) so any future session can resume without prior conversation context.

## ADR-005: JSON save files instead of SQLite

- **Date:** 2026-12-22
- **Status:** Accepted

### Context

The world state is a single object graph (career + world + clubs + players + leagues) that is mutated in memory and must be persisted on Android. A native SQLite addon would require an extra GDExtension compiled per ABI; the Godot editor cannot run locally to manage addons.

### Decision

Serialize the whole career to JSON (`Career.to_dict()` / `from_dict`) and store each slot as a two-part file under `user://saves/slot_N.json`: a header line with format version, SHA-256 checksum, metadata and timestamp, followed by the JSON payload. Before overwriting, the previous file is copied to `slot_N.bak.json`; loading verifies the checksum and falls back to the backup if the main file is corrupt.

### Consequences

- No native dependencies; works identically on device and in headless CI tests.
- Save/load of the full 192-club world (~800 KB) takes ~0.1 s on the target tablet, acceptable for slot saves and match-end autosave.
- Fine for current scale; if the world grows to thousands of leagues, incremental/chunked saves or a database will be needed.

## ADR-006: Release pipeline on GitHub Actions

- **Date:** 2026-12-22
- **Status:** Accepted

### Decision

- Tests (core + UI smoke) run in CI before export; a failing test blocks the APK.
- All builds are signed with one committed debug keystore (`ci/debug.keystore.b64`, base64 of a standard debug key) so successive APKs can be installed over each other.
- Pushing a tag `v*` runs the same build job and then a `release` job (`permissions: contents: write`) that renames the APK to `ufu-<tag>-debug-arm64.apk`, writes `SHA256SUMS.txt` and publishes a GitHub Release with `softprops/action-gh-release@v2`.

### Consequences

- Users download a stable, checksummed APK from Releases; the user's tablet is never targeted directly.
- Still debug-signed; a proper release keystore (kept secret) is required before any store distribution.

## ADR-007: Local visual verification through Xvfb + OpenGL3

- **Date:** 2026-12-22
- **Status:** Accepted

### Context

The Godot editor crashes under PRoot, but the runtime was not tested with a real renderer until now.

### Decision

Run the project runtime (not the editor) under `xvfb-run` with `--rendering-driver opengl3` and save viewport screenshots from a SceneTree helper script (`tests/_shot.gd`). This works locally on the tablet under PRoot with Mesa software rendering and is used to visually review every screen.

### Consequences

- UI/3D regressions can be caught locally without CI round-trips or a device.
- Software rendering does not prove Mali GPU driver behaviour; final on-device launch remains a user-verified step.

## ADR-008: Real-world football database shipped as data

- **Date:** 2026-12-22
- **Status:** Accepted

### Context

The master prompt asks for global football coverage with real-world scale. Fabricating thousands of clubs would be both dishonest and less useful, while a full licensed database is not available.

### Decision

Collect public data from Wikipedia (2026-27 season league pages and club squad sections, plus Wikidata dates of birth) with a reproducible Python pipeline in `tools/`, and ship the result as `godot/data/world_real.json` (39 countries, 53 leagues, 920 clubs, 23,753 players; club names, squads, stadiums, cities, kit colours, player names and ages). All gameplay numbers (attributes, ratings, values, wages, budgets, tactics) are generated deterministically from the career seed. The engine keeps the fictional generator as a fallback. Attribution and license are recorded in `ATTRIBUTION.md` (CC BY-SA 4.0 for the Wikipedia-derived data).

### Consequences

- Real names and squads make the game credible; nothing pretends to be official ratings.
- The data file is ~1.2 MB and is re-read when a career is loaded, which keeps saves small.
- The database can be refreshed by re-running the pipeline; the schema is stable club/league/player ids.

## ADR-009: Compact binary save format (v2)

- **Date:** 2026-12-22
- **Status:** Accepted (supersedes the file format part of ADR-005)

### Context

Serializing the 23,753-player real world as plain JSON produced a ~26 MB save that took seconds to write and parse. Most of it is repeated static identity data already shipped in `world_real.json`.

### Decision

- Real-world worlds serialize only dynamic state (clubs, league tables, player columns as base64-packed byte arrays, stats, extras) and rebuild identity from the shipped database on load. Fixtures are regenerated deterministically from the seed.
- Slots are written as gzip-compressed var streams with a header dictionary containing format id, SHA-256 of the payload, metadata and timestamp. Backup rotation and checksum fallback are kept from ADR-005.
- Legacy JSON slots remain readable.

### Consequences

- Save drops to ~1 MB; write ~0.1 s, load+decompress ~0.05 s, career reconstruction ~1.3 s.
- Saves depend on the shipped database version; changing player ids or ordering would break old saves, so the database schema is treated as stable.

## ADR-010: AI manager module

- **Date:** 2026-12-22
- **Status:** Accepted

### Decision

One module (`scripts/sim/ai_manager.gd`) owns all non-user club intelligence: formation and instruction selection from squad quality / reputation gap / home advantage, in-match adaptation multipliers, AI-to-AI transfer windows with budget and squad rules, academy intake for short squads and a periodic refresh. It is deterministic given the seeded Rng and is used by the career loop and unit-tested directly.

### Consequences

- The world moves on its own between user matches; AI decisions are explainable heuristics, not scripted outcomes.
- Weekly cost is bounded: opponent preparation every match, full-world refresh every 4 rounds, transfer windows at season start.

## ADR-011: Positional match simulation for the user's match

- **Date:** 2026-12-22
- **Status:** Accepted

### Context

The 3D view originally played back a scripted animation derived from a statistical match result. The requirement is that the 3D must visualize the actual simulation, and the match must involve all 22 players.

### Decision

- `scripts/sim/positional_match.gd` is an agent-based continuous simulation: 22 players with roles, formation shape, stamina and attributes; a physical ball (velocity, height, gravity, bounce, drag); attribute-driven passing, shooting, dribbling, tackles, fouls, cards, penalties, offside and goalkeeper behaviour; tactics modify behaviour; events, stats, xG and a per-tick position timeline are recorded from it.
- The user's fixture runs this engine; all AI-vs-AI fixtures keep the fast statistical engine so a whole world round stays cheap. The match result shape is identical, so league tables, news and saves work with either.
- Each match is simulated as two halves with the clubs' roles exchanged at the break, which cancels any residual numerical bias of one side (the same way teams change ends).
- The 3D presentation samples the recorded timeline: player positions are interpolated from real frames and the ball follows its recorded trajectory. The timeline is stripped from saves because it can be regenerated only by replaying the match.

### Consequences

- The 3D is a true replay of the simulation, not an animation pretending to be one.
- One positional match costs ~1.4 s locally (~2.5 s with the world round), covered by a loading screen.
- Further animation depth (skeletal rigs, motion matching) remains future work.

## ADR-012: 2D broadcast presentation as the primary match view

- **Date:** 2026-12-22
- **Status:** Accepted

### Context

The 3D stadium view is expensive on mobile GPUs and harder to read on a phone in landscape. The user asked for a professional 2D match presentation as the primary direction while keeping the 3D work.

### Decision

`scripts/ui/match_2d.gd` is a Control that draws a top-down broadcast pitch from the same simulation timeline used by the 3D view (positions, ball path, events). It renders the pitch markings, player figures with kit colours, shirt numbers, skin tones, run cycles, a possession ring and the ball with height and shadow, with five camera modes (broadcast, full, tactical, ball, free). The match screen defaults to 2D, shows a competition-styled scoreboard, and can toggle to 3D.

### Consequences

- The match is readable and cheap on mobile, and both views replay exactly the same simulation.
- Broadcast packages are driven by competition palettes; deeper per-competition packages remain future work.

## ADR-013: Career systems - phone, training, finances, settings

- **Date:** 2026-12-22
- **Status:** Accepted

### Decision

- The in-game phone (`phone_screen.gd`) is the manager's hub: apps read and write the real career state (news, bank, calendar, contacts, social, table, settings). No app is decorative.
- Training is a weekly simulation (`training.gd`) with eight focus areas; it mutates attributes, fitness, injuries and morale and produces a report.
- Finances are applied every match week in the career: club income (sponsors, broadcast, matchday) minus expenses (wages, stadium) changes the transfer budget, and salary minus living costs changes the personal bank; both keep a bounded history.
- New career fields persist in saves with defaults, so older saves keep loading.

### Consequences

- The career now has real weekly consequences beyond match results.
- All new state round-trips through the save system (tested).

## ADR-014: Match depth - ratings, substitutions and in-match AI

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The positional match had per-tick simulation and presentation, but no player-level output beyond appearances/goals, no substitutions, and no tactical response during the match. Appearances were also being applied in both half instances.

### Decision

- Each half instance records per-player actions (passes, shots, tackles, saves, conceded) and minutes, finalized when a player is substituted or the half ends. `merge_halves` combines them across halves and applies events (goals, assists, cards) to compute 3.0-10.0 ratings and a MOTM; `apply_match_stats` applies appearances/goals/fitness/morale once per match.
- `simulate(world, home, away, rng, plans_in)` runs a pre-match AI plan, half 1, a half-time AI plan (score-dependent formation/mentality and substitutions) and half 2 with swapped roles, carrying second-half fatigue and freshness for substitutes.
- `InMatchAI` is deterministic and also drives the user's assistant manager when `career.auto_subs` is on; explicit user instructions (`ht_subs`, `subs`, `formation2`, `tactics2`, `ai:false`) are supported by the simulation API.
- Substitutions are events (`type: "sub"`, `out`, `player`), so the 2D view updates shirt numbers and the ticker, and the ratings panel lists them.

### Consequences

- Match results carry `player_ratings`, `motm`, `player_stats` and `end_lineups`, persisted in `last_match` (timeline stripped).
- The user's in-match control is currently pre-set/assistant-driven; interactive in-match substitutions during the 2D presentation remain future work.

## ADR-015: Transfer windows, negotiation, scouting and academy prospects

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

Transfers were instant purchases at asking price available at any time; there was no scouting, and only AI clubs had academy intake.

### Decision

- `Transfers` gains `window_open(month)` (January, July, August), `wage_demand`, `evaluate_bid` (accepted / counter / rejected with reasons) and `submit_bid` (completes the move on acceptance). The quick BUY path stays for one-click deals at asking price; the UI blocks both BUY and BID outside windows.
- `Scouting` stores assignments and reports on the career (`scout_assignments`, `scout_reports`, `scout_quality`) rather than in the world; reports are deterministic from world/career/player state and bracket true overall/potential with a confidence band.
- `Youth` stores prospects as world players referenced by `career.youth_ids`. Prospects keep `club_id = ""` until promoted so that club squads (`club.player_ids`) stay authoritative and the compact real-world save format, which rebuilds squads from `club_id`, round-trips them without leaking into the senior squad. Promotion assigns `club_id` and a shirt number after squad-size and wage-budget checks.
- `Career` hooks scouting advancement and weekly academy development into the post-match week, adds a forced intake after season rollover, and persists all new state in `to_dict`/`from_dict` with defaults for old saves.

### Consequences

- New real-world squad players created at runtime (academy graduates after promotion) are stored in the `extra` array of the compact save; unpromoted prospects also appear there until released, with `club_id` empty.
- Existing saves load with empty scouting/academy state; the first intake is created on a new career, not retroactively on old saves.

## ADR-016: Media, press conferences and board expectations

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

Manager life had results, finances, social posts and news, but no pre-match media obligations or season-level board target. Board and fan confidence only moved with match results.

### Decision

- `scripts/core/media.gd` builds a deterministic pre-match conference from the next fixture, league table position and a seeded RNG (`seed * 131 + season * 977 + round * 31 + hash(club_id)`). Each of three questions has three options with explicit effect dictionaries (`morale`, `fans`, `board`, `rep`) and a human-readable effect line.
- `Media.hold(career, picks)` validates the picks, applies clamped effects to the club, squad players and manager reputation, records `press_round` (one conference per round) and pushes a `press_history` entry plus a news line. State persists via `career.to_dict`/`from_dict`.
- `Media.board_expectation(career)` derives the season target from the club's reputation rank within its league (top 4 / top half / avoid bottom two). `Media.review_objective` runs in `start_next_season` before the rollover, adjusts board confidence and reputation, adds a review news line and stores `objective_met`/`objective_target` in `season_archive`.
- UI: "Media & Press" nav tab (press card, board expectation, history) and a dashboard prompt card. Press is optional and never blocks playing a match, so existing flows and tests remain valid.

### Consequences

- Press conferences are optional upside/trade-off choices; AI clubs do not hold them.
- Existing saves load with `press_round = -1` and empty history; the next fixture immediately offers a conference.

## ADR-017: Boardroom, club facilities and player conversations

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

Board and fan confidence only moved with match results and press conferences; clubs had no way to invest in facilities, and players had no individual relationship with the manager. The master prompt asks for board requests, facility upgrades, player conversations and dressing-room dynamics.

### Decision

- `scripts/core/boardroom.gd` owns funding requests and facility upgrades. All state lives on the career (`facilities` dict, `board_request_round`, `board_history`) so it persists in every save format without touching the compact real-world club/player columns. Approval is deterministic from `club.board_confidence` (>=55 full, >=40 half, else reject); one request per 3 rounds; approved requests cost confidence. Facility upgrades cost transfer budget, require 40%+ confidence and cap at level 3.
- Facility effects are exposed as pure functions (`training_multiplier`, `youth_multiplier`, `medical_recovery_days`, `matchday_multiplier`) and consumed by `Career._weekly_training`, `Youth.weekly`, `Boardroom.medical_weekly` and `Career._weekly_finances` (and the Finances screen), so the bonuses are real simulation inputs rather than UI-only numbers.
- `scripts/core/talks.gd` owns player conversations. Outcomes are deterministic from the player's morale/form/personality/loyalty and the stored `player_relations` score; one talk per player per week (season + round stamped in `player_talks`). Playing-time promises are stored in `player_promises` and resolved by `Talks.weekly` inside the new `Career._weekly_squad_care` hook, which also creates transfer requests for broken promises or very unhappy players and prunes state for departed players.
- UI: Boardroom nav tab (overview, funding requests, facility rows, log) and a talk panel on the player profile. Funding buttons are disabled while the cooldown is active.

### Consequences

- Existing saves load with level-0 facilities, no board log, neutral relationships and empty talk/promise/request state.
- Transfer requests are advisory: they do not block selling or force a move, but they surface on the player profile and can be resolved through conversation.
- AI clubs do not use facilities or talks; their development stays on the existing reputation-based curve.

## ADR-018: Split positional match sessions and interactive half time

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The match was a single `PositionalMatch.simulate` call: the player could only watch (or skip) it, and the manager had no influence between the halves beyond the assistant's automatic substitutions. The master prompt asks for interactive in-match management (team talks, substitutions, tactical changes). The second half also restarted with a fresh lineup state, which silently let first-half red-carded players back onto the pitch.

### Decision

- `simulate` is split into `start_match(world, home, away, rng, plans) -> session` (first half) and `finish_match(session, user_plan) -> result` (second half, merge, stats). `simulate` calls both with an empty plan, so every existing caller and determinism test stays valid.
- `Career` keeps the session in `_pending_match` (in memory only, never serialized) and advances the round only when the second half completes. `begin_match`/`finish_match` are the interactive API; `play_next_match(true)` remains the one-call wrapper.
- The user plan is `{side, team_talk, ht_subs, formation2, tactics2}`. `InMatchAI.halftime` remains the single place that validates substitutions and applies shape changes; `team_talk.gd` owns talk effects.
- Sent-off first-half players are passed to the second half as `unavailable`: the lineup slot stays but is parked off the pitch, finalized at the dismissal minute and blocked from subs.
- `Match2D`/`Match3D` gained `halted`, `pause_at`, `resume_with` and `skip`; `MatchScreen` owns the half-time panel.

### Consequences

- The pending session lives only for the duration of the match screen; leaving the match cancels it and nothing half-finished is saved.
- Team talks and formation/tactics changes change the simulation outcome deterministically, not just the displayed metadata.
- AI-vs-AI fixtures still use the fast statistical engine and are unaffected.

## ADR-019: Weather, real set pieces and in-match injuries

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The match had generic restarts (a corner was a blind ball velocity, a free kick could be given to the wrong player), no environmental variation and no way for a player to leave the pitch injured. The master prompt asks for set-piece organisations, weather and physical/psychological match factors.

### Decision

- `scripts/core/weather.gd` derives a JSON-safe weather dictionary from the world seed, the home club's city and the career date. It is passed as `plans["weather"]` (top level, not per side) into both halves and echoed in results. The engine consumes numeric modifiers; UI consumes presentation fields. Weather consumes no RNG draws, so it cannot shift the deterministic stream.
- Set pieces remain inside the positional simulation rather than scripted cutscenes: `_corner` arranges the box and crosses the physical ball, `_free_kick` selects a taker and either shoots (with `_arrange_wall`) or crosses, and `_penalty` records an event and shot/xG. This keeps 2D/3D playback driven by the same timeline.
- Injuries are `injury` events carrying `days`. The player is parked and finalized at the injury minute; at half time they are passed as `unavailable` (cannot play) and `injured` (can be substituted). `InMatchAI.halftime` performs automatic replacements only when the side is AI-managed, so a manual manager keeps control. `apply_match_stats` writes `injury_days`.

### Consequences

- Weather is presentation plus modifiers for the user's match; AI-vs-AI statistical fixtures ignore it.
- An unreplaced injured player leaves the team a man short for the rest of the half/second half; the half-time panel warns the manager.
- New event types (`corner`, `freekick`, `penalty`, `injury`) flow through the existing event list, so replay and ticker need no special casing (the 2D view only styles cards).

## ADR-020: Promotion and relegation between divisions

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The world had multiple divisions per country (TR_L1/TR_L2, EN 4 levels, ...) but clubs never moved between them, so the football world was static across seasons and a manager could never be promoted.

### Decision

- `LeagueSim.promote_relegate(world)` groups leagues by `country_code`, sorts by `tier` and swaps the bottom three of each division with the top three of the next one down, using final standings. Club `league_id` fields are updated; team counts per division are unchanged.
- `advance_season` first finishes any league that still has rounds left with the statistical engine. Lower divisions can have more clubs/rounds than the user's league, so without this a promotion decision would use a partial table.
- `Career.start_next_season` re-points `league_id` to the user's club's new division and publishes a promotion/relegation news line; board expectations then use the new division.

### Consequences

- The user's club can be promoted or relegated at the end of each season, changing its league, schedule and board target.
- Promotion/relegation is deterministic from the season's tables; no extra state is persisted (the world's club list and club league ids are already saved).
- Cup competitions and continental qualification are still missing and remain separate work.

## ADR-021: Persistent app settings and accessibility

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

UI preferences were in-memory only (the match view reset on every launch) and there was no accessibility support. The master prompt asks for text scaling and reduced motion.

### Decision

- `scripts/core/app_settings.gd` stores `default_match_view`, `text_scale` (clamped 0.9-1.5) and `reduced_motion` in `user://settings.cfg` via ConfigFile. It is deliberately separate from career saves: preferences apply to the whole app, not a career.
- `App` loads settings at boot, applies `get_window().content_scale_factor` for the UI scale and passes `reduced_motion` to the match views. The Settings screen edits and immediately saves them.
- Reduced motion suppresses the 2D goal flash, freezes weather particle animation and skips 3D celebration camera work; it does not change simulation results.

### Consequences

- Preferences survive restarts and are shared across careers.
- Scaling is a final canvas transform: layout logic and tests are unaffected, but very large scales on small screens may require scrolling (the screens already scroll).
- A colour-blind palette and high-contrast theme are still open.

## ADR-022: Loans and free agents

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The transfer market only handled permanent moves between clubs. Players whose contracts ran out stayed at their club forever, and a manager could never borrow a player. The master prompt asks for loans and free agents as part of the transfer system.

### Decision

- A loan is a squad move with ownership recorded separately: the loanee is removed from the parent's `player_ids` and added to the user's, while `career.loans[player_id] = {parent_club_id, season, wage}` remembers the parent. This keeps selection, training, ratings and the match engine unchanged. The borrowing club covers the full wage (the existing wage-budget rule), pays no fee, and the parent keeps key players and a minimum squad. `Loans.return_all` runs at the start of `start_next_season` before the world rolls over.
- Free agents are normal world players with `club_id == ""`, tracked in `career.free_agent_ids`. Keeping them in the world (instead of a separate table) means the compact real-world save already persists them (club index 65535 / extras) and every existing squad query ignores them. The pool is seeded at career start, fed by contract expiry at rollover and drained by wage-only signings (user or AI). Signing needs no transfer window; loans do.
- Contract expiry is a deterministic policy rather than a random cull: small squads, the user's club and young/key players renew; capped releases feed the bounded pool. This keeps tests stable and avoids gutting AI squads.
- Both states are saved as career-level dicts/arrays with defaults on load; older saves simply load without loans and get a seeded pool.

### Consequences

- Loanees can be injured, trained and played like any squad member, but cannot be sold (UI blocks it) and leave automatically at season end.
- Free agents never appear in a club squad twice; a signed free agent leaves the pool and a stale pool id is dropped on load.
- The user's own expiring players are renewed automatically for now (there is no renewal UI yet); this is noted as a future improvement.

## ADR-023: Runtime colour palette for accessibility

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The design system exposed its colours as `const` tokens, so a colour-blind or high-contrast theme could only be added by rewriting every call site. The master prompt asks for accessibility options and the project already persists UI preferences in `user://settings.cfg`.

### Decision

- The palette tokens in `scripts/ui/ui.gd` are now `static var`s applied by `UI.apply_palette(mode)`. `AppSettings.palette(mode)` is the single source of truth for the three modes: default, colour-blind safe (Okabe-Ito blue/orange instead of the green/red pair) and high contrast (black background, white text, brighter accents).
- `App` loads the persisted mode at boot, applies it before building any screen, and saves it with the other settings. The Settings accessibility panel exposes the selector and rebuilds the screen after a change so every control uses the new palette.
- Helper functions with palette defaults (`label`, `panel`, `progress`, `hex_color`) take untyped optional parameters and resolve the current palette when called, because static vars are not valid default-argument expressions.

### Consequences

- Themes apply immediately and persist; no call site changed.
- Controls already created keep their old colours until their screen is rebuilt (the settings screen rebuilds itself; other screens are rebuilt on navigation).

## ADR-024: Procedural audio instead of shipped sound assets

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The repository has no sound assets and no licensed audio pipeline, but the master prompt asks for SFX and crowd ambience, and the original audio row was "not started".

### Decision

- `scripts/core/audio_synth.gd` synthesises short 16-bit mono PCM effects (referee whistle, kick, goal roar) and a looping crowd bed at 22,050 Hz in GDScript, with a static cache. `stream_for` wraps the bytes in an `AudioStreamWAV` (loop enabled for the crowd).
- The match screen owns two `AudioStreamPlayer`s: an ambience loop and a one-shot effect player driven by the commentary flow (goal -> roar, shot/save/set piece -> kick, half/full time -> whistle).
- Volume is a persisted app setting (Off/25/50/75/100%) applied to the master bus; 0 maps to -80 dB.
- This keeps the project asset-free and licence-clean while giving the match real sound.

### Consequences

- Headless tests can only verify the generated PCM data, format and settings - actual device sound quality needs the user's tablet.
- No music or recorded chants; a future asset pipeline can replace the synth behind the same `sound()`/`stream_for()` interface.

## ADR-025: National cup as a career-level competition with interleaved weeks

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The world had leagues only. A cup needs a bracket, a calendar slot, and a way for the user to actually play their ties without corrupting the league schedule or the two-half determinism.

### Decision

- `scripts/core/cup.gd` owns a single-elimination bracket for every club of the user's country (all divisions), padded to a power of two with byes. State lives on the Career (`cup`, `cup_history`) rather than the World, so the compact world save format is untouched and older saves can seed a cup on load.
- Cup rounds are scheduled every four league rounds. `Career._prepare_fixture` returns the user's cup tie when a round is due (the league does not advance that week) and resolves AI-only rounds otherwise. AI ties use the statistical engine; the user's tie comes from the played match. Drawn ties are settled by a deterministic shootout.
- The Table tab hosts the cup panel; the dashboard and nav report the cup fixture; the match screen reads the competition name from the career.

### Consequences

- Cup weeks extend the calendar by a few weeks per season, but the league round count is unchanged and all league/rollover invariants hold.
- Only the user's country cup is simulated in detail; continental competitions and other countries' cups remain separate work.

## ADR-026: Presence bitmap for compact real-world saves

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The compact real-world save packs one column entry per player and rebuilt the world by iterating ids P00001..P0000n, assuming the id space was contiguous. Releasing a youth player erases a mid-range id and new players get higher ids, so the columns shifted and later players loaded with the wrong attributes (a silent data-corruption bug).

### Decision

- `World._to_real_dict` now stores `player_slots` (the highest numeric id) and `present` (a bit-packed presence bitmap base64-encoded through `Marshalls`), and writes every packed column in present-player order.
- `World._from_real_dict` reads the bitmap when present and advances a separate present-player cursor for all columns; slot ids still drive real-database identity and `extra` entries. Club squads are rebuilt from the decoded players, not from slot indices.
- Saves without the bitmap keep the legacy contiguous behaviour, so old saves load unchanged.

### Consequences

- Id gaps from releases, academy promotions and generated players roundtrip correctly; the cost is ~3 KB raw (under 1 KB gzipped) per real save.
- The save version stays 2 because the change is additive and backward compatible.

## ADR-027: Continental competitions as career-level state with an adaptive field

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The world had domestic leagues and one national cup, but no European-style club competitions. The master prompt asks for Champions League / Europa League / Conference League with qualification from league positions and cup winners, groups and knockouts interleaved with the calendar, prize money and history. The world database has no confederation field, and the fictional and real worlds differ wildly in size (6 vs 39 top divisions), so a fixed 32-club format would either overflow or starve the small world.

### Decision

- `scripts/core/continental.gd` owns three competitions (Champions League, Europa League, Conference League) as **career-level state** (`career.continental`, `career.continental_history`), exactly like the national cup: the compact world save format is untouched and older saves get a seeded competition on load.
- Field size adapts to the world: 8 clubs per competition for up to 4 top divisions, 16 for up to 12, 32 otherwise. Each competition is split into groups of four (double round-robin, 6 matchdays) followed by a knockout bracket seeded from the group tables (winners vs the next group's runners-up).
- Qualification is a deterministic pool: top-division champions first (leagues ordered by average club reputation), then every remaining top-division place in table order rank by rank, then lower divisions only if more clubs are needed. The pool is split CL / EL / CL3 and the national cup winner is pushed into the EL. At the first season of a career (no final tables yet) club reputation stands in for the table; at rollovers the final standings are snapshotted before the world resets.
- Matchdays are scheduled every `step` league rounds starting at round 5 (odd rounds, so cup weeks at multiples of 4 never collide); a continental week does not advance the league, like a cup week. The step shrinks to 1 for short leagues so the full bracket fits the calendar.
- The user's match in a continental week is played through the normal match flow (positional engine with half time, or the statistical engine in the fast path); all other ties use the statistical engine with deterministic RNGs. Drawn knockout ties are decided by a shootout.
- Prize money: a participation prize, group win/draw bonuses, per-knockout-round prizes and a champion bonus, paid into club budgets (the user's competition tracks the user's own earnings).

### Consequences

- Saves stay compatible in both directions; a mid-season old save gets a competition seeded from the current tables (an approximation, documented).
- Every top-division champion enters a competition, and position order within a league is respected - tested.
- When the user's league is very short and the bracket outruns it, remaining matchdays are resolved at the season rollover (the user may miss a final); this is the same fallback the cup already uses and is documented as a limit.
- Only the user's country has a simulated national cup, so only its winner can qualify through a cup; other countries' cup winners are represented by league positions only.

## ADR-028: Database editor as a tracked override layer

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The shipped real-world database (`res://data/world_real.json`) is a read-only resource rebuilt on every load, and the compact save stores only state, not identity. An in-game editor must therefore never write the shipped data, must survive save/load, and must be undoable - but once an override is baked into the in-memory world, the original value is gone.

### Decision

- `scripts/core/db_editor.gd` owns an override layer: a JSON-compatible dictionary (`{"version", "players", "clubs", "leagues", "stadiums", "kits"}`) of per-entity field values. It is stored on the Career and persisted with the save; on load it is re-applied to the world right after the shipped database is rebuilt.
- Every edit goes through validation (known entity and field, non-empty text, numeric ranges, enum membership, hex colours, known attributes 1-99) and is applied to the live world immediately.
- The original value of every touched field is tracked in a parallel `database_originals` structure so a field edit, or the whole layer, can be reverted exactly. JSON import reverts the old layer first and re-applies the imported one with tracking enabled.
- Export/import use a plain JSON file (`user://database_overrides.json` by default) - this doubles as the mod format for the mod manager work.

### Consequences

- The shipped database is never modified; a bad override file can at worst be rejected by validation (the game skips invalid entries when applying).
- Overrides are part of the career save, which grows by a few KB for normal edits.
- Because names of base entities are re-read from the shipped database on load, overrides are the only way identity edits persist - tested for the compact real-world save.

## ADR-029: Mods as folder-scanned override layers applied on load

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The database editor introduced a validated override layer with tracked originals (ADR-028). Mods need to feed the same layer, but they come from arbitrary folders, must be enable/disable-able, must not corrupt saves, and users need to see conflicts before they bite.

### Decision

- `scripts/core/mod_manager.gd` scans a mods root (`user://mods` by default) for folders with a `mod.json` manifest (`id`, `name`, optional `version`/`author`/`description`/`game_version`, `overrides` in the editor schema, `logos` mapping club ids to image paths). Bad manifests are reported per mod and never applied.
- Enabled mod ids are stored app-level in `<root>/mods.cfg` (not in a career save). Applying mods merges the enabled layers in id order (later mod wins), detects conflicts where two mods set the same field to different values, and resolves logos to real files.
- Application rebuilds the layer from scratch: tracked originals are restored first, then the merged mod layer plus the user's editor layer (user edits win) is applied with tracking. Disabling a mod therefore really removes its changes, and a before-apply backup (`user://mods_backup.json`) allows restoring the previous state.
- Mods are applied when a career is created or loaded, so a save never bakes mod data in: `database_overrides` stays the user's own layer, while `mod_overrides`/`mod_logos` are transient.

### Consequences

- The shipped database and existing saves are never modified by mods; a broken mod set can be rolled back from the backup.
- On Android the mods root lives in the app's user data directory, so mods are installed by copying folders there (documented limit; no in-app mod browser yet).
- Load order is the sorted mod id (no manual reordering yet); conflicts are surfaced in the editor's mods panel.

## ADR-030: Two-legged continental knockouts and tie resolution

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The first continental implementation played single-leg knockouts with penalties on a draw. Real continental football uses home-and-away ties with aggregate scores, an optional away-goals rule and a single-match final, and the user asked for those rules. The competition state is career-level JSON, so the tie format is also a save-format concern.

### Decision

- Knockout ties are dictionaries (`home`, `away`, `legs`, `pens`, `winner`): the better seed hosts the first leg, the other club hosts the second. Every round is two-legged except the final. The user's played match fills the current leg (with venue swapped for the second leg) through the normal match flow; all other legs use the statistical engine.
- Aggregate = leg1 home goals + leg2 away goals vs leg1 away goals + leg2 home goals. A level aggregate is decided by the away-goals rule when enabled (`career.continental.away_goals`, off by default) and otherwise by a shootout. Extra time is not simulated yet - documented as the remaining gap for this area.
- Group tiebreakers now apply head-to-head (points, goal difference, goals scored between the tied pair) before overall goal difference, as in UEFA competitions.
- The continental state carries a `version`; v1 single-leg saves migrate to v2 on load. A knockout in progress is restarted from the group tables (group results and a finished competition's winner are kept) because the old pair arrays cannot be converted losslessly.

### Consequences

- A continental season is now 13 matchdays for a 32-club field (6 group + 7 knockout), scheduled every `step` league rounds; short leagues use step 1 so the bracket still fits.
- The away-goals rule is configurable but has no UI toggle yet (set in the career state or by a mod).
- Suspensions across rounds are still not modelled; that is a separate feature.

## ADR-031: Confederations for continental competitions

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The continental competitions were one global Champions/Europa/Conference set, so a Brazilian club could meet a Turkish club and every league in the world fed the same three competitions. The user's roadmap asks for real confederations (UEFA, AFC, CAF, CONMEBOL, CONCACAF, OFC), no cross-confederation entries, and confederation-specific structures. The world data has no confederation field, and the same code must serve the 39-country real database and small fictional worlds.

### Decision

- `COUNTRY_CONF` in `scripts/core/continental.gd` maps country codes to a confederation (covering the shipped database; unknown codes fall back to UEFA). `confederation_of(country_code)` is the single lookup.
- Each confederation gets its own competition set from `COMP_DEFS` with globally unique competition keys (`CL/EL/UECL` for UEFA, `LIB/SUD`, `CCC/CCL`, `ACL/AFC`, `CAFCL/CAFCC`, `OFC`): UEFA runs three competitions, the others two, OFC one. Qualification is restricted to the leagues of that confederation, and the national cup winner enters the second competition of their own confederation.
- Field size per confederation scales with its number of top divisions (8/16/32), and confederations with fewer than four clubs in the world are skipped entirely (e.g. OFC in the shipped database).
- All confederations share one calendar: a single matchday counter and the same interleaved weeks (every `step` league rounds); confederations whose brackets are shorter simply finish earlier. Competition keys being unique keeps UI and history lookups flat.
- Career state moves to version 3 (`confs` -> per-confederation `comps` + `user_conf`/`user_comp`). Older states cannot be split by confederation, so they are re-seeded from the current tables on load; archived history is untouched.

### Consequences

- No cross-confederation matches are possible by construction (tested), and every top-division champion still enters their own confederation's competitions.
- A world with only one country (tests, small saves) has one active confederation; the real database spans five.
- The shared matchday means a small confederation's season ends early while others continue - no wasted matchdays for it.

## ADR-032: Country coefficients, slots and licensing for continental entry

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

After the confederation split every country fed the same ordered pool, so a country with many strong clubs could not earn more places and there was no notion of eligibility. The roadmap asks for country coefficients and rankings, country-specific slots, licensing and qualification that reacts to league and cup results.

### Decision

- Coefficient points are earned by club results in every continental competition: 2 per group win, 1 per group draw, 1 per knockout tie won and 2 extra for lifting a trophy. Points are credited to the club's country and accumulated in `career.continental.coeff` during the season, then appended to `career.country_coeffs[country_code]` at the rollover (last five seasons kept, older seasons decay out of the sum).
- `country_slots` gives every country with a top division one guaranteed slot and distributes the remaining places of the confederation round by round in coefficient order (club prestige and country code break ties). The seeded career starts from club prestige, so season one is sensible without coefficients.
- Entrants per country are taken from its table-ordered club pool (top divisions first) up to its slot count, round by round across countries, preserving "champion first, then position order".
- Licensing: a club enters only if it has at least 11 players and a stadium capacity above zero; an ineligible club's place passes to the next club in its country's pool.
- Promotion/relegation and cup results feed back naturally because the pool comes from the current season's standings snapshot and `cup_history`.

### Consequences

- Strong countries gradually earn more places and the ranking is visible in the Table tab panel.
- Coefficients persist in the save with a `{}` default for older saves.
- Preliminary rounds (entrants above group places) are still not modelled: slots exactly fill the competitions. Tracked in NEXT_ACTIONS.md.

## ADR-033: Measured tactical effects instead of UI-only instructions

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

An external review scored the tactical simulation 4/10. The five instructions (mentality, pressing, tempo, width, passing risk) were wired into the positional engine, but a paired measurement (10 matches per setting, identical seeds, `tests/_measure_tactics.gd`) showed that pressing barely changed anything except fouls, tackles were not even tracked in the team stats, and tempo/width seemed to reduce shot volume. "Functional" is not the bar: every instruction must change real simulated behaviour and outcomes, provably.

### Decision

- `tests/_measure_tactics.gd` is the measurement harness: for each instruction it runs the same matches at value 1 and 5 and prints goals, shots, on target, xG, possession, passes and completion, opponent completion, tackles, fouls, corners and saves. Engine changes are measured with it before/after and the numbers are recorded in the progress docs.
- Team stats now include tackles, so pressing can be measured directly (previously only the per-player acts counted).
- Pressing affects the pressure a carrier feels (not just tackle attempts), tackle success, and stamina drain; tempo makes play more direct and more shot-happy on top of the decision rate; mentality shifts the defensive line out of possession as well as attacking runs.
- Regression tests in the core suite assert the *measured direction* of each effect on paired matches, not the existence of a slider.

### Consequences

- The paired-match tests cost real suite time (each positional match is ~2.7 s); only the instructions with the strongest expected signal are asserted in CI, while the harness covers all five for manual measurement.
- Further engine depth (transitions, compactness, roles, goalkeeper decisions, opponent reactions) continues in later iterations against the same harness.

## ADR-034: Calibrating the positional engine against real-football bands

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The tactical measurement harness (ADR-033) showed the instructions moving, but the engine's own output was far from football: pass completion was ~45%, penalties ~1.6 a match, and there was no permanent record of what a "realistic" match even looks like. The open-source research phase (OPEN_FOOTBALL_RESEARCH.md) found a mature reference: open-football keeps an explicit calibration table with real-football acceptance bands for every engine line, and fails its seeded batch when a line leaves its band.

### Decision

- `tests/_measure_match.gd` is a permanent developer tool that prints every calibration line next to its band: goals 2.3-3.4, shots 18-32, on-target 28-42%, save% 62-76%, pass completion 75-88%, fouls 18-32, corners 7-13, offsides 2-6, penalties 0.18-0.35.
- `_test_engine_calibration` in the core suite pins wide but meaningful bounds on a six-match batch (completion > 60%, penalties < 0.8/match, goals 1.2-5.0, shots 12-48, corners >= 3, fouls 8-45, offsides < 12, yellows < 10) plus the psychology and short-handed facts.
- The engine was fixed at the causes, not the counters:
  - **Rolling friction**: the bounce damping fired every physics substep while the ball was on the ground, so long passes died short of the receiver. A real bounce only damps when the ball lands with downward speed; rolling uses light friction.
  - **Passing**: passes are aimed at the receiver's feet (a predicted lead measured worse), the receiver controls a pass he expects with a high probability while others need a fast ball to come within a stride, the passer avoids lanes a defender could reach, and long passes are priced as riskier so the side keeps the ball short.
  - **Penalty-area discipline**: defenders reduce their challenge rate in their own box and foul far less there, bringing penalties from ~1.6 to ~0.25 a match.
  - **Marking duties** belong only to the side without the ball.
  - **Psychology**: kickoff confidence/nerves are seeded from morale, form, pressure handling, composure, step-up and occasion; the modifier is continuous, bounded (0.86-1.14) and exactly neutral at neutral; goals, saves, conceded goals and intercepted passes move it.
  - **Offside discipline**: attackers time their runs to the last defender instead of standing beyond him; the keeper now tracks the ball's line and height matters for saves.

### Consequences

- Measured over 20 matches (seed 2026): all nine calibration lines now fall inside their bands - goals 3.00, shots 29.15, on-target 28.3%, save 64.9%, pass completion 76.3%, fouls 27.7, corners 11.6, offsides 3.6, penalties 0.25 - up from four lines in band (completion 45%, penalties 1.6, goals 4.6).
- Tempo no longer lowers shot volume at the top end (measured 15 -> 18 shots, 268 -> 381 passes); width is an attacking instruction only (the side defends compact) and passing risk now prices the pass choice and its error.
- The bands are a reference, not a promise: a 20-match sample carries noise and the suite asserts wide bounds so a real regression is caught without flaky failures.

## ADR-035: Backroom staff as career-level specialists with real effects

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

Facilities existed (four upgrades with real effects) but the roadmap's staff and coaching system did not: there were no staff entities, contracts or influence. The open-source research (open-football's coaching plan, openfootmanager's staff system) confirmed that staff matter most when each role owns one concrete effect rather than being a flat bonus.

### Decision

- `scripts/core/staff.gd` owns five roles - coach, goalkeeping coach, fitness coach, chief scout, club physio - each with exactly one effect wired into an existing system: training development, academy development, weekly fitness, scouting quality and injury recovery.
- One specialist per role. Candidates come from a deterministic pool generated from the world seed, the season and the club's reputation cap; hiring costs no fee but the weekly wage counts against the wage budget and is paid from the club budget in the weekly ledger. Contracts last three seasons and tick down at the season rollover; the pool regenerates each season.
- State is career-level (`staff`, `staff_pool`) with empty defaults so older saves keep loading; the save roundtrip is tested.
- The Staff tab shows each role (holder or vacancy with its effect), the wage bill and the candidates with HIRE, and DISMISS on a filled role.

### Consequences

- Every effect is a multiplier or small integer added to an existing calculation, so no simulation path is forked and the positional engine is untouched.
- Role quality is bounded by club reputation, so a small club cannot hire elite staff.
- Further staff depth (assistants influencing match decisions, staff personalities, negotiations) remains in NEXT_ACTIONS.md.

## ADR-036: The coach reviews the match situation, not only half time

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

The in-match AI adapted formations, substitutions and tactics only at half time. Real benches react to the score, the minute and a sending-off while the half is running. The open-source research showed both reference projects give the coach a continuous situational read.

### Decision

- `PositionalMatch.coach_stance(goals_for, goals_against, minute, man_diff)` is a pure function returning bounded deltas to a side's own instructions: chasing raises mentality/tempo (more so two goals down), a two-goal lead protects, a one-goal lead late protects, a level side late goes for the winner, and a man down eases pressing and commitment.
- `_team_tac(side)` applies the stance on top of the side's instructions, cached once per tick (`_tac_cache` reset in `_tick`) so the many per-player calls cost nothing extra.
- The stance is unit-tested directly (the four situation directions), so the behaviour is proven without a flaky full-match assertion.

### Consequences

- The AI bench now reacts during the half, and the same code serves the user's assistant manager.
- The extra dictionary is built at most twice per tick.
- A test that assumed a post-match best XI after a split match was made incident-aware: an in-match injury can promote a player who never played into that XI.

## ADR-037: Individual player instructions as bounded engine factors

- **Date:** 2026-12-23
- **Status:** Accepted

### Context

Team instructions existed (five sliders wired into the engine) but no per-player instructions - a named gap in the feature matrix and roadmap item A11. The open-source research (open-football's role/duty plans) showed instructions work best when each one changes one concrete behaviour rather than being a flat bonus.

### Decision

- `scripts/core/instructions.gd` owns the catalogue: eleven instructions (balanced, attack, defend, press, hold, shoot, pass, wide, inside, tight, zonal), each a bounded factor set read by the engine where the behaviour happens - shape y/x, shot and pass weights, chase membership, tackle attempt, marking weight and stamina cost.
- Instructions are career-level (`Career.instructions`, player id -> instruction id) with a Tactics-tab cycle button per starting player. They are passed to the engine in the match plan and applied to the first half, the second half and substitutes (a substitute carries his own instruction).
- Factors are bounded (shoot/x 0.4-2.0, stamina 0.7-1.5, mark 0-1) so an instruction tilts decisions but never overrides attributes, pressure or the match situation. Unknown ids and stale entries (sold players, old saves) fall back to balanced.
- Every instruction family is proven behaviourally in the core suite: shot-decision counts (shoot vs pass), chase-set membership (press/hold), shape position after updates (attack/defend), lateral position (wide/inside) and distance to the marked man (tight/zonal), plus a deterministic full match with instructions and a career save roundtrip.

### Consequences

- The engine stays deterministic: default instructions are exactly neutral, so calibration and every existing regression are unchanged.
- The AI side currently plays balanced (the same default); AI managers choosing instructions remains in NEXT_ACTIONS.md.
- Instructions are per player id, so a sold player's entry is pruned on load instead of leaking into his new club.

### ADR-038: Engine depth + graphics presentation batch (v0.95.0)

- **Date:** 2026-12-24
- **Status:** Accepted

### Context

The match engine needed deeper tactical behaviour beyond per-player instructions: AI managers should adapt duties mid-match, off-ball movement should be meaningful (runs in behind, drops, overlaps, underlaps, third-man combinations), goalkeepers should choose distribution (short/long/counter) rather than a fixed behaviour, and xA/PPDA analytics should derive from real simulation events. On the presentation side, the press conference needed people on screen (manager + random journalists) and the 2D pitch needed corner arcs; the broadcast scoreboard already lived in match_screen.gd for both views.

### Decision

- **AI instruction adaptation:** `_refresh_ai_instructions` runs at coach review points (10/20/.../86 min) for AI-managed sides only (`ai_plan` flag), redrawing per-player duties via `_situational_tactics_for_instructions` (score deficit/lead, man down, squad fit) while leaving the human side's instructions untouched.
- **Off-ball runs & third-man:** `_assign_runs` selects runs in behind, drops, overlaps, underlaps and third-man runners deterministically from attributes, positions and lane openness; `_track_runs` counts each run once; `_choose_third_man` designates a runner after a completed pass; passing favors third-man/in_behind runners.
- **GK distribution:** `_gk_distribute` uses `gk_release_weights` (bounded short/long/counter weights by pressure, tactics, keeper instruction, score, minute) with `_gk_short_best`/`_gk_long_best`/`_gk_counter_best` target selection.
- **xA / PPDA:** `xa` credited to the passer on a shot following a recent completed pass; `def_actions_opp_half`/`opp_passes_own_half`/`ppda` tracked.
- **Penalties:** keeper read/dive driven by anticipation/composure/reflexes vs taker composure; centre share; shot_side/keeper_side recorded.
- **Presentation:** press-conference journalist randomization (`_journalist`) + press-room people panel (`_press_person_card`); 2D corner arcs; removed duplicate canvas scoreboard from match_2d.gd (match_screen.gd overlay serves both 2D and 3D).

### Consequences

- Determinism preserved: all new behaviour is seeded-RNG or rule-based; calibration band (nine real-football lines) still holds.
- AI side now chooses instructions mid-match; human side keeps full control of its own instructions.
- Graphics additions are lightweight procedural draws (panels, labels, arcs) with no asset dependencies, safe for Android/Windows.
- Version bumped to 0.95.0 / versionCode 95 consistently across project.godot, export_presets.cfg, menu_screen.gd, settings_screen.gd.

## ADR-039: v1.1.0 living match, living world, living stadium batch

- **Date:** 2026-12-25
- **Status:** Accepted

### Context

After v1.0.0 the user asked for a continuous quality push: deeper match-engine tactical/opponent AI, transfer realism, player realism, and a top-tier graphics/audio presentation with a 100-200 MB footprint. The engine had to stay deterministic and old saves had to keep loading, while the Godot importer segfaults in this environment (raw assets must ship and load without the import cache).

### Decision

- **Opponent AI in-match:** `AiManager.adapt_tactics_in_match` returns a new tactics dict derived from score difference, minute, man count, squad fitness, manager quality, home/away and club reputation. `positional_match.gd` applies it only to AI-managed sides at coach review points after kickoff (`_minute > 0`); the human side keeps its own tactics. Weak managers change little (`quality` scales response). `AiManager.manager_quality` is shared with the engine.
- **Engine situational play:** urgency (chasing/leading/man down) tilts shot, pass and cross decisions; stamina fatigue scales decision frequency, shooting appetite, cross/pass probability and pressing pressure; pressure accrues with nearby-defender counts (coordinated press) and squad fitness; goal-side mark positions are cached across ticks for unassigned defenders; keepers effectively never shoot; close-range shot floors raised. `living_world.gd` AI manager satisfaction = points-per-game (60%) + board confidence (40%) and dismissals use the passed deterministic rng.
- **Transfer realism:** `transfers.gd` adds bonus packages (signing/loyalty/appearance/goal) with `bid_with_bonuses`/`evaluate_bid_with_bonuses`/`submit_bid_with_bonuses`; a signing bonus covering half the annual wage gap bridges a low wage offer, otherwise the player counters with the required bonus. Fees above 5M can be split into 2-4 installments paid one per season rollover by `Transfers.process_installments` to the original seller (`PlayerData.installment_payee_id`, safe with id gaps). Player exchanges validate ownership and balance the value gap plus agent fees. `ai_manager.gd` adds AI bidding wars over listed targets. All new player fields persist in the compact real save with defaults for old saves.
- **Player realism (`scripts/core/player_realism.gd`):** confidence 20-90 (from morale/form; blended into `_psy` as a +/-0.1 head-state nudge; post-match and goal/assist updates; leadership softens drops) and leadership 1-99 (captain = highest in squad; team leadership = top-3 average softening nerves by up to ~0.07). Sparse symmetric relationships (pid -> -80..90, neutral 50 omitted), `squad_chemistry`, post-match bonding, and weekly deterministic mentoring/chemistry drift (`seed*97 + season*2081 + round*59 + 17`) called from `Career._weekly_squad_care`. Compact save appends optional `confidence`/`leadership` byte columns and a `relationships` map; old saves derive values from attributes/morale/form.
- **Audio:** `tools/gen_audio.py` (python3 stdlib) synthesises an original 14-cue 44.1 kHz stereo 16-bit WAV pack (46 MB) into `assets/audio/`. `scripts/core/audio_library.gd` loads raw WAVs at runtime (`AudioStreamWAV.load_from_file`), sets `LOOP_FORWARD` for ambience/chant/rain/theme, maps legacy aliases, caches streams and falls back to `AudioSynth`. Match screen layers ambience + chant + weather rain + one-shot SFX; `app.gd` runs a looping menu theme; `ui.gd` plays click/hover on every button (headless-safe).
- **Typography:** bundled OFL Barlow + Barlow Condensed TTFs in `assets/fonts/` with license texts in `assets/licenses/`; `UI` loads them with `FontFile.load_dynamic_font` (SystemFont fallback) exposing regular/medium/bold/display/black fonts.
- **Graphics pipeline:** `tools/gen_textures.gd` renders procedural textures through SubViewports under xvfb (grass albedo/normal 2048², crowd stands 4096x2048, glow, vignette, grain, beam). 2D match loads textures raw with mipmaps, tiles grass/crowd, adds bowl bands/LED ribbon/ad ring/runoff/floodlight glow/vignette and upgrades sprites (kit patterns, limbs, hair, numbers, celebration arms, captain armband) plus ball trail/confetti. 3D match builds a per-stripe textured pitch with normal maps and anisotropic filtering, tilted two-tier crowd slabs with tiled crowd texture, concrete walls/walkways, roofs with emissive LED fascia, corner pylons carrying floodlight heads/halos/omni lights, filmic grading/glow/fog and a closer broadcast camera; `set_hero_camera` supports key-art rendering (`tools/render_hero.gd` -> `assets/textures/menu_hero.png`). Menu uses `hero_backdrop.gd`; `club_crest.gd` draws procedural crests (top bar + dashboard fixture); `tools/gen_icons.gd` renders launcher icons.
- **Packaging:** version 1.1.0 / versionCode 110; `export_presets.cfg` `include_filter` packs raw `assets/*` (and subfolders) and launcher icons are wired. All raw assets load at runtime, avoiding dependence on the Godot import cache.

### Consequences

- Determinism preserved: new engine/AI paths are rule-based or seeded; human tactics stay untouched by AI adaptation; engine defaults remain neutral where existing regressions rely on them.
- Old saves remain compatible: new transfer/realism fields have defaults; compact save columns are optional and derived when absent.
- Bundle size grows ~58 MB (audio 46 MB + textures/fonts ~12 MB), placing the packaged game in the requested 100-200 MB envelope; cold audio load ~0.9 s once, then cached.
- New UI nodes (hero backdrop, crests, fonts, audio players) are covered by core + UI tests; visual/audio output still needs on-device confirmation.
