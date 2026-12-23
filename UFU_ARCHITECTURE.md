# UFU ARCHITECTURE

Consolidated architecture reference. Decisions and rationale are recorded in `ARCHITECTURE_DECISIONS.md` (ADR-001..ADR-026); environment constraints are in `DEVELOPMENT_ARCHITECTURE.md` and `ENVIRONMENT_REPORT.md`.

## Stack

- **Engine:** Godot 4.8 stable, GDScript, GL Compatibility renderer (OpenGL ES 3).
- **Target:** Android arm64-v8a, minSdk 24, targetSdk 36, package `com.ufu.universe`; landscape orientation; 1280x800 base viewport with `canvas_items` stretch and `expand` aspect.
- **Build:** GitHub Actions exports a signed debug APK; tag `v*` publishes a GitHub Release. The Godot editor cannot run under PRoot (ADR-004), so local work is headless GDScript + Xvfb rendering.
- **Offline single-player**, no network calls, no runtime Python.

## Project layout (`godot/`)

```
scenes/main.tscn            single root scene; App swaps screens
scripts/core/               pure logic, no scene dependencies
  rng.gd                    deterministic RNG (seedable, range_i, chance, shuffle)
  save_system.gd            8 slots, gzip binary v2 + SHA-256, backup fallback, legacy JSON
  career.gd                 career state, weekly loop, season rollover, save dict
  transfers.gd              windows, valuation, wage demand, bid evaluation/submit
  cup.gd                    national knockout cup: bracket, rounds, prizes, history
  loans.gd                  season loans: eligibility, take, return at rollover
  free_agents.gd            free-agent pool, contract expiry, wage-only signings, AI signings
  scouting.gd               assignments, deterministic reports, expiry
  youth.gd                  intake, weekly development, promote/release
  training.gd               8 weekly focuses, development/fitness/injury/morale
  media.gd                  deterministic press conferences, board expectation/review
  boardroom.gd              funding requests, facility upgrades, facility effect functions
  talks.gd                  player conversations, relationships, promises, transfer requests
  team_talk.gd              half-time team talks: options, preview effects, post-match morale
  commentary.gd             deterministic varied broadcast lines for match events
  weather.gd                deterministic match weather + engine modifiers
  app_settings.gd           persistent UI scale / reduced motion / match view / colour mode / volume
  audio_synth.gd            procedural PCM sound effects and crowd ambience
scripts/data/               world model
  player.gd, club.gd, league.gd, names.gd
  world.gd                  world container + compact real-world serialization
  world_generator.gd        fictional and real world builders
scripts/sim/                simulation
  positional_match.gd       authoritative agent-based match for the user (two halves)
  match_engine.gd           fast statistical engine for AI fixtures
  league_sim.gd             fixtures, round simulation, standings, rollover
  ai_manager.gd             AI tactics, transfers, academy repair, weekly refresh
  in_match_ai.gd            AI half-time/in-match formation, mentality and subs
scripts/ui/                 screens and presentation
  app.gd                    root controller, screen switching, save/load, match launch
  menu_screen.gd, new_career_screen.gd, settings_screen.gd
  career_screen.gd          career shell: top bar, 10-tab sidebar, all management tabs
  match_screen.gd           match HUD, 2D/3D toggle, interactive half-time panel, ratings panel, skip/continue
  match_2d.gd               2D broadcast pitch drawn from the timeline
  match_3d.gd               3D stadium driven by the timeline
  phone_screen.gd           in-game smartphone with 8 apps
  ui.gd                     design system (colours, panels, buttons, labels, bars)
  responsive.gd             phone/compact/wide breakpoints and layout decisions
tests/                      headless suites and developer helpers
```

## Data flow

1. **World:** `WorldGenerator.generate_real(seed, countries)` parses `res://data/world_real.json` (shipped real database) and builds clubs, players, leagues and fixtures deterministically; `generate` builds a fictional world. Attributes, form, finances and values are derived from the seed.
2. **Career:** `Career.create_with_world(manager, club_id, world)` initializes backroom state (scout quality, youth intake), facilities, board/talk state and the first league round.
3. **Match week:** `Career.play_next_match(use_positional)` runs the user's match (positional engine by default, or statistical), simulates all other leagues, applies the weekly hooks in order: training (with training-facility multiplier), scouting/youth (with youth-facility multiplier), squad care (talks/promises/transfer requests + medical recovery), finances (with stadium multiplier), then advances the date and round. `MatchScreen` runs the same simulation for the user's match and calls back into `Career` to apply results.
4. **Season rollover:** `Career.start_next_season` returns every loan to its parent club, then runs the board objective review and `LeagueSim.advance_season` finishes any incomplete lower-division seasons, promotes/relegates between divisions of the same country, ages/develops players, counts down contracts and regenerates fixtures. Back in the career, contract expiries are resolved (renew or release into the free-agent pool), the pool is topped up, the career updates `league_id` to the user's club's new division, resets per-season state (press round, promises, transfer requests, board cooldown) and triggers the youth intake plus preseason AI business.
5. **Saves:** `Career.to_dict()` is stored by `SaveSystem`. For real-world careers the world is saved compactly (`World._to_real_dict`: packed columns per player, club state arrays, extra runtime players) and the shipped database is re-read on load. New career-level state is stored as named keys in the career dict with defaults on load, so older saves keep working. Free agents and loanees are ordinary world players (unattached / registered at the borrowing club), so the compact player columns already carry them; `career.free_agent_ids` and `career.loans` restore the logical state.

## Match simulation

- `PositionalMatch.simulate` runs two halves with exchanged team roles (removes numerical bias) and merges them (`merge_halves`): score, events, stats, ratings, timeline, end-of-half lineups. `apply_match_stats` applies appearances, goals/assists, fitness drain and morale once after the merge.
- Ratings come from tracked player actions (goals, assists, passes, tackles, saves, cards, minutes, result); MOTM prefers the winner within 0.2 rating.
- Substitutions (half-time and in-match) update lineups and minutes; second-half starters carry fatigue. `InMatchAI` makes deterministic half-time/in-match formation, mentality and substitution decisions for both sides; `career.auto_subs` controls the assistant for the user's team.
- The 2D and 3D views replay the recorded timeline; the timeline is stripped from saves.

## Interactive half time (v0.10.0)

- The user match is one positional simulation split in two: `PositionalMatch.start_match(...)` plays the first half and returns a session; `finish_match(session, user_plan)` plays the second half, merges both halves and applies match stats. `simulate(...)` is exactly `start_match` + `finish_match(session, {})`, so the deterministic baseline is unchanged.
- `Career.begin_match()` / `Career.finish_match(ht_plan)` keep the pending session in memory (not persisted) and advance the round only when the second half completes. `play_next_match(true)` remains the one-call wrapper.
- The half-time plan is `{side, team_talk, ht_subs: [{out, in}], formation2, tactics2}`. `InMatchAI.halftime` stays the single validator for substitutions (GK-for-GK only, max 5, unavailable players) and applies formation/tactics.
- Team talks live in `scripts/core/team_talk.gd`: five options, deterministic preview (`effect`) and post-match morale (`post_match_morale`).
- Red-card carry-over: players sent off in the first half are passed as `unavailable` to the second half, parked off the pitch, finalized at the dismissal minute and excluded from all substitutions.

## Weather, set pieces and injuries (v0.11.0)

- `Weather.for_match(world, home_club, day, month, year)` derives a JSON-safe weather dict from the world seed, home city, date and a seasonal temperature table. It travels as `plans["weather"]` into both halves and is echoed in the half/merged results. The engine reads `pass_error`, `control`, `stamina`, `shot_spread` and `wind_x/z`; the UI reads `label`, `temp_c`, `rain`, `snow`, `fog`.
- Set pieces are ordinary simulation states: corners place attackers and markers in the box and cross a physical ball (or are played short to a teammate), direct free kicks line up a wall and reuse the shot pipeline, indirect free kicks lay the ball off to a better-placed shooter, penalties emit an event and count as a shot with 0.76 xG, and saved penalties can rebound into open play. Event dictionaries carry variant flags (`short`, `indirect`, `penalty`, `rebound`) so presentation and tests can see them.
- Injuries are recorded as `injury` events with a `days` field. The player is parked and finalized at the injury minute. `finish_match` passes injured ids as `unavailable` (parked) and `injured` (substitutable) to the second half; `InMatchAI.halftime` replaces them when the side is AI-managed. `apply_match_stats` writes the recovery time to `injury_days`.

## Loans and free agents (v0.15.0)

- `Loans` (core) owns loan eligibility and state. A loan moves the player from the parent squad into the user squad (so selection, training, ratings and the match engine treat him normally), charges no fee and puts the full wage on the borrowing club (the same wage-budget rule as a transfer). `career.loans[player_id] = {parent_club_id, season, wage}` records ownership; `return_all` puts the player back at the parent (or the free-agent pool if the parent is gone) and runs first in `start_next_season`.
- `FreeAgents` (core) owns the unattached-player pool (`career.free_agent_ids`). Free agents are normal world players with `club_id == ""`, which keeps them out of every club squad and lets the compact real-world save store them as extras/65535. The pool is seeded at career start, topped up with generated players, fed by contract expiry at rollover (`process_contract_expiry`: deterministic renew/release policy with squad and pool caps) and drained by user or AI signings. Signing costs wage only and works outside the transfer window.
- The transfer tab shows the active-loan summary, the free-agent list with SIGN, and a LOAN button beside BID; the squad list and player profile mark loanees "ON LOAN from X" and block selling them.

## UI architecture


- `AppSettings` stores UI preferences in `user://settings.cfg` (ConfigFile); `App` loads them at boot, applies the colour palette (`UI.apply_palette`) and `content_scale_factor`, and passes reduced motion to the match views.
- `App` owns the current screen and career; screens are plain `Control` trees built in code with the `UI` helper library (dark/gold palette, panels, buttons, labels, progress bars, wrapped labels).
- `CareerScreen` has a fixed top bar (club, date, budget, phone/save/menu), a 10-item sidebar (Dashboard, Squad, Tactics, Transfers, Youth Academy, Training, Finances, Boardroom, League Table, Media & Press), a scrollable content area and a bottom "PLAY NEXT MATCH" button. `Responsive` breakpoints shrink margins, narrow the sidebar and collapse it behind a NAV button on phones; menus and settings stack vertically on narrow screens and dense tables drop secondary columns.
- `MatchScreen` hosts the 2D/3D view, scoreboard, ticker, controls, ratings panel and full-time summary, and owns the match audio (crowd ambience loop plus one-shot commentary-driven effects).

## Testing architecture

- `tests/run_tests.gd`: headless core checks (473) using slots 4-7.
- `tests/test_ui.gd`: headless full-flow UI checks (153) driving the real `main.tscn` with slot 1.
- `tests/_shot.gd`: Xvfb screenshot harness (27 shots) driving the real UI; `_shot_match.gd` captures the 3D view (5 shots); both clean slot 1 before and after.
- Run suites sequentially (shared `user://saves`).

## Extension points

- New career-level systems: add state fields to `Career` with defaults in `from_dict`, a pure-logic module under `scripts/core/`, a weekly hook in `Career.play_next_match` if needed, a tab or panel in `CareerScreen`, and tests in both suites.
- New world data: extend the `tools/` pipeline and `world_real.json`; the compact save format already handles extra runtime players.
- New match features: extend `PositionalMatch` events/timeline and `InMatchAI`, then surface them in `MatchScreen`/`Match2D`/`Match3D`.
