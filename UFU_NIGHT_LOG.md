# UFU NIGHT LOG

## Iteration 1 - positional match engine

- Files: `scripts/sim/positional_match.gd` (new), `scripts/core/career.gd`, `scripts/ui/app.gd`, `scripts/ui/match_3d.gd`.
- Implemented an agent-based match simulation and connected the 3D view to its recorded timeline.
- Bugs found and fixed: ball tunneling on fast passes (substep checks), frozen ball when out of bounds (bounds check removed by mistake), kickoff loop producing unrealistic scorelines, one-sided numerical bias (fixed by exchanging team roles at half time), non-shot goals (keeper now gathers slow balls).
- Tests: positional determinism, timeline shape, plausible goal averages.
- Checkpoint: v0.4.0 release.

## Iteration 2 - 2D broadcast presentation

- Files: `scripts/ui/match_2d.gd` (new), `scripts/ui/match_screen.gd` (rewritten).
- Top-down pitch drawn from the timeline, player figures, five cameras, competition palette scoreboard, goal banner, 2D/3D toggle.
- Fixed: pitch zoom, shirt-number centring, away kit contrast, double "GOAL!" text.
- Tests: 2D default, camera cycling, 3D toggle (4 new UI checks).
- Checkpoint: pending v0.5.0.

## Iteration 3 - career systems

- Files: `scripts/core/training.gd` (new), `scripts/core/career.gd`, `scripts/ui/career_screen.gd`, `scripts/ui/phone_screen.gd` (new), `scripts/ui/settings_screen.gd` (new), `scripts/ui/menu_screen.gd`, `scripts/ui/app.gd`, `scripts/ui/match_screen.gd`.
- Training, finances, phone apps, settings/credits, menu expansion, save persistence of the new state.
- Bugs found and fixed: unsupported emoji glyphs in the phone icons; player attr key for natural fitness.
- Tests: 127 core + 60 UI.
- Checkpoint: pending v0.5.0.

## Iteration 4 - match depth (v0.6.0 work)

- Files: `scripts/sim/positional_match.gd`, `scripts/sim/in_match_ai.gd` (new), `scripts/core/career.gd`, `scripts/ui/match_screen.gd`, `scripts/ui/match_2d.gd`, `scripts/ui/career_screen.gd`, tests.
- Added per-player action tracking merged across both halves, match ratings (3.0-10.0), MOTM (winner-preferred within 0.2), a ratings panel with chips and substitutions on the match screen, half-time and in-match substitutions with minutes tracking, second-half fatigue, and AI half-time tactics/formation responses plus assistant auto-subs toggle.
- Bugs found and fixed: appearances and fitness drain were applied in both half simulations (double counted) - moved to a single post-merge step; ratings panel opened hidden because a new Control defaults to visible; first-half substitutions were not reflected in the half-time lineup (added end-of-half lineups); MOTM could come from a losing side by a wide margin (now prefers the winner within 0.2).
- Tests: core 127 -> 145, UI 60 -> 66; visual QA of the ratings panel and full-time screen.
- Checkpoint: commit on main, version bumped to 0.6.0 (unreleased).

## Iteration 5 - transfer windows, negotiation, scouting, youth academy (v0.7.0 work)

- Files: `scripts/core/transfers.gd` (window months, wage demand, evaluate_bid, submit_bid), `scripts/core/scouting.gd` (new), `scripts/core/youth.gd` (new), `scripts/core/career.gd` (backroom state, weekly scouting/youth hooks, seasonal intake, save fields), `scripts/ui/career_screen.gd` (window banner, BID negotiation panel, scout buttons + scouting panel, Youth Academy tab), tests, `tests/_shot.gd`, docs.
- Design notes: youth prospects live in `world.players` with empty `club_id` until promoted, so the compact real-world save format (which rebuilds squads from `club_id`) does not leak them into `player_ids` on load; `Youth.promote` sets `club_id` and the squad number.
- Scouting reports are deterministic per career/round/player hash and always bracket the true overall and potential; confidence derives from `career.scout_quality`.
- Tests: core 145 -> 181, UI 66 -> 79. Visual QA of transfer negotiation panel, scouting notice and youth academy.
- Checkpoint: commit on main, version bumped to 0.7.0 (unreleased). CI release workflow only runs on tags; no release without authorization.

## Iteration 6 - media, press conferences, board expectations (v0.8.0 work)

- Files: `scripts/core/media.gd` (new), `scripts/core/career.gd` (press state, season reset, board review, save fields), `scripts/ui/career_screen.gd` (Media & Press tab, dashboard prompt, board target sub-line, sidebar compaction for 9 nav items), tests, screenshots, docs.
- Media conference generation is deterministic from world seed, season, round and club id; option effects are explicit dictionaries applied on submit; board expectation sorts league clubs by reputation.
- UI fixes from visual QA: wrapped long notices instead of clipped single-line labels; short "Press held" toast so the top bar does not overflow at 1280 px; left-aligned answer buttons; dashboard media summary shortened to fit.
- Tests: core 181 -> 205, UI 79 -> 85. Screenshots 19/20 and updated dashboard.
- Checkpoint: commit on main, version bumped to 0.8.0 (unreleased).

## Iteration 7 - boardroom, facilities, player talks (v0.9.0 work)

- Files: `scripts/core/boardroom.gd` (new), `scripts/core/talks.gd` (new), `scripts/core/career.gd` (facility/board/talk state, weekly squad care, save fields), `scripts/core/training.gd` + `scripts/core/youth.gd` (facility multipliers), `scripts/ui/career_screen.gd` (Boardroom tab, player talk panel, finances bonus), tests, `tests/_shot.gd`, docs.
- Boardroom: funding requests are deterministic from board confidence (>=55 full, >=40 half, else reject), one per 3 rounds, approved requests cost confidence; facility upgrades cost transfer budget, need 40%+ confidence and cap at level 3. Effects are real: training multiplier 1 + 0.12/level, youth chance multiplier 1 + 0.15/level, medical recovery 2 + 2/level days per week, matchday income 1 + 0.10/level.
- Player talks: deterministic outcomes from morale/form/professionalism/loyalty/relationship; one talk per player per week (season + round stamped); playing-time promises need 3 appearances in 4 rounds and are tracked in the weekly squad-care hook; broken promises and low morale + low relationship create transfer requests that can be resolved by a good talk.
- UI polish from visual QA: funding request buttons disabled while on cooldown; wrapped notices; 10 nav items fit 800 px with 40 px buttons / 4 px gaps.
- Tests: core 205 -> 266, UI 85 -> 97. Screenshots 21 (boardroom), 22 (funding approved), 23 (player talk).
- Checkpoint: commit on main, version bumped to 0.9.0 (unreleased).

## Iteration 9 - interactive half-time management

- Files: `scripts/core/team_talk.gd` (new), `scripts/sim/positional_match.gd`, `scripts/sim/in_match_ai.gd`, `scripts/core/career.gd`, `scripts/ui/match_screen.gd`, `scripts/ui/match_2d.gd`, `scripts/ui/match_3d.gd`, `scripts/ui/app.gd`, tests.
- Split the positional match into `start_match` (first half) and `finish_match(session, user_plan)` (second half + merge + stats); `simulate` is now the empty-plan wrapper, so determinism is preserved.
- Half-time panel: score, stats line, five team talks with previews, on-pitch/bench lists with first-half ratings, substitution flow with GK rule, undo and max 5, formation and mentality/pressing/passing-risk steppers, start-second-half.
- 2D and 3D replay views gained `halted`, `pause_at(minute)`, `resume_with(full_result)` and `skip`.
- Bugs found and fixed: red-carded first-half players continued into the second half (now parked, finalized at the dismissal minute and excluded from substitutions); the half-time panel overflowed 1280x800 (compact 28 px rows, 12 px text, scroll containers); a sent-off player could be selected as the substitution "out".
- Tests: 321 core / 119 UI. Screenshots 24-26 (2D) and m2b (3D half time) inspected.

## Iteration 10 - set pieces, weather and in-match injuries

- Files: `scripts/core/weather.gd` (new), `scripts/sim/positional_match.gd`, `scripts/sim/in_match_ai.gd`, `scripts/core/career.gd`, `scripts/ui/match_screen.gd`, `scripts/ui/match_2d.gd`, tests.
- Set pieces: free kicks now go to the fouled side with a proper taker (previously the restart could hand the ball to whoever had it), direct free kicks reuse the shot pipeline with set-piece skill and a wall, corners arrange the box and cross a physical ball, penalties emit an event and count as shots/xG.
- Weather: deterministic from seed + home city + date, JSON-safe dict carried in match plans; engine modifiers for passing, control, stamina, shooting and wind drift; HUD label and 2D rain/snow/fog overlay.
- Injuries: tackle/foul injuries, player parked and finalized at the injury minute, recovery days applied at full time, AI/assistant half-time replacement, INJURED rows in the user's half-time panel.
- Bugs found and fixed: weather was initially attached to the per-side plan instead of the half plan, so no modifier reached the engine (caught by the "weather changes the match" test); the red-card test seed shifted because the new set-piece RNG draws changed the match stream (re-found seed 30).
- Tests: 360 core / 119 UI. Screenshots 27 (weather) plus the regenerated match and 3D shots.

## Iteration 11 - promotion and relegation

- Files: `scripts/sim/league_sim.gd`, `scripts/core/career.gd`, tests.
- `LeagueSim.promote_relegate` swaps the bottom three of each division with the top three of the division below in the same country, updating club league ids; `advance_season` first completes any lower divisions with rounds left so tables are final.
- `Career.start_next_season` re-points `league_id` at the club's new division and announces promotion/relegation.
- Found and fixed: lower divisions can have more rounds than the user's league, so their tables were partial at rollover - they are now completed with the statistical engine before the swap.
- Tests: 369 core / 119 UI.

## Iteration 12 - accessibility and persistent settings

- Files: `scripts/core/app_settings.gd` (new), `scripts/ui/app.gd`, `scripts/ui/settings_screen.gd`, `scripts/ui/match_screen.gd`, `scripts/ui/match_2d.gd`, `scripts/ui/match_3d.gd`, tests.
- ConfigFile-backed settings (`user://settings.cfg`) for match view, UI/text scale and reduced motion, loaded at boot.
- Settings screen gained an ACCESSIBILITY panel; reduced motion disables the goal flash, weather animation and 3D celebrations.
- Fixed: the match-view preference was session-only and was lost on restart.
- Tests: 372 core / 119 UI. Screenshot 15 re-rendered with the accessibility panel.

## Iteration 13 - goal replay

- Files: `scripts/ui/match_2d.gd`, `scripts/ui/match_3d.gd`, `scripts/ui/match_screen.gd`, `tests/test_ui.gd`.
- REPLAY button (enabled after a goal) rewinds to the last goal, plays it at 45% speed and restores the live minute; goal ticker text now includes the score.
- Fixed: a replay interrupted by skip/half-time left the slow replay speed active for the second half; `_cancel_replay` restores it.
- Tests: 372 core / 121 UI.
- Follow-up: goals now queue an automatic slow-motion replay after the celebration, and corner/free-kick/penalty/injury events get their own ticker lines.

## Iteration 14 - loans and free agents (v0.15.0 work)

- Files: `scripts/core/loans.gd` (new), `scripts/core/free_agents.gd` (new), `scripts/core/career.gd`, `scripts/core/transfers.gd`, `scripts/ui/career_screen.gd`, tests.
- Loans move a player from the parent squad into the user's squad for the rest of the season: no fee, the borrowing club covers the full wage, parent key-player/min-squad rules, max 5. Parent ownership is stored in `career.loans`; `return_all` runs first in `start_next_season`.
- Free agents are unattached world players tracked in `career.free_agent_ids`: seeded at career start, fed by contract expiry at rollover with a deterministic renew/release policy, topped up with generated players, signed for wage only (no window) by the user or AI.
- Transfer tab gained a loan summary, a free-agent list with SIGN and a LOAN button next to BID; the squad list/profile mark loanees and block selling them. Free agents were removed from the paid market.
- Kept the compact real-world save intact: free agents are stored as unattached players (club 65535/extras) and loans as a career-level dict.
- Tests: 401 core / 136 UI (new core checks for pool seeding/roundtrip, wage limits, no duplication, loan rules, save/load, expiry policy and rollover return; new UI checks for free-agent signing outside the window, LOAN status and the closed window).

## Iteration 15 - commentary variety (v0.16.0 work)

- Files: `scripts/core/commentary.gd` (new), `scripts/ui/match_2d.gd`, `scripts/ui/match_3d.gd`, tests.
- The fixed per-event strings in both match views were replaced by one deterministic commentary module: goals keep the running score, saves/misses/cards/offsides/corners/free kicks/penalties/injuries/subs get varied phrasings picked by a stable event hash; unknown events fall back to the engine text.
- Goal-specific presentation state (replay, flash, celebration, scorer) stays in the views; only the text is shared.
- Tests: 407 core / 137 UI.

## Iteration 16 - set-piece variety (v0.17.0 work)

- Files: `scripts/sim/positional_match.gd`, `tests/run_tests.gd`.
- Corners can now be played short (one attacker comes to the ball, the taker makes a short pass), free kicks in the attacking half can be indirect lay-offs to a better-placed teammate, and saved penalties either rebound into open play or are gathered by the keeper. Events mark `short`, `indirect`, `penalty` and `rebound` so the variety is observable.
- Added `_add_event(extra)` to attach presentation fields without changing existing events; `_best_taker` accepts an exclude index.
- Found and fixed: the scripted first-half red-card scenario used a fixed seed that no longer produced a red card after the new RNG draws - searched a new seed (47) with a fresh world per candidate and updated the test; no engine behaviour was wrong.
- Tests: 416 core / 137 UI.

## Iteration 17 - colour modes (v0.18.0 work)

- Files: `scripts/core/app_settings.gd`, `scripts/ui/ui.gd`, `scripts/ui/app.gd`, `scripts/ui/settings_screen.gd`, tests.
- The design-system palette moved from constants to static vars with `UI.apply_palette(mode)`; `AppSettings.palette()` is the single source of truth for the three modes (default, colour-blind safe with the Okabe-Ito blue/orange pair, high contrast).
- The colour mode is loaded and applied at boot, saved with the other settings, and selectable in the Settings accessibility panel (the screen rebuilds so every control picks up the new palette).
- Helper defaults (`label`, `panel`, `progress`, `hex_color`) resolve the current palette at call time instead of binding constants.
- Tests: 421 core / 142 UI.

## Iteration 18 - procedural audio (v0.19.0 work)

- Files: `scripts/core/audio_synth.gd` (new), `scripts/core/app_settings.gd`, `scripts/ui/app.gd`, `scripts/ui/match_screen.gd`, `scripts/ui/settings_screen.gd`, tests.
- No sound assets exist in the project, so audio is synthesised: whistle (vibrato chirp), kick (thump + transient), goal roar (swelling filtered noise) and a 3 s looping crowd bed, all 16-bit mono PCM at 22,050 Hz with a cached stream builder.
- The match screen starts the crowd loop and plays one-shots from the commentary flow; volume is persisted (Off-100%) and applied to the master bus at boot.
- Tests: 438 core / 145 UI.

## Iteration 19 - phone-width layout pass (v0.20.0 work)

- Files: `scripts/ui/responsive.gd` (new), `scripts/ui/career_screen.gd`, `scripts/ui/menu_screen.gd`, `scripts/ui/settings_screen.gd`, `tests/test_ui.gd`.
- Breakpoints (phone <640, compact <900, wide) drive: tighter career content margins, a narrower sidebar that collapses behind a NAV toggle on phones, vertically stacked menu/settings columns with smaller page margins and titles, and a reduced squad table (name/pos/overall/view) on narrow widths.
- Found and fixed: labels created for optional columns but not added to the tree leaked at exit (RID/ObjectDB leak warnings); they are now created only when shown.
- Tests: 438 core / 152 UI.

## Iteration 20 - national cup (v0.21.0 work)

- Files: `scripts/core/cup.gd` (new), `scripts/core/career.gd`, `scripts/ui/career_screen.gd`, `scripts/ui/match_screen.gd`, tests.
- The national cup for the user's country runs as knockout rounds every four league rounds: deterministic bracket with byes, AI ties via the statistical engine, the user's tie played through the normal match flow (the league round does not advance that week), penalty shootouts for draws, prize money per win, board effects, news and history.
- Cup state is career-level (`cup`, `cup_history`) with old-save seeding; the Table tab shows a cup panel and the dashboard/nav announce cup fixtures.
- Found and fixed: tests that assumed exactly 30 matchdays / 4-match promise windows now follow the league round instead; the UI test parks the cup before the final league round because the world preview is time-seeded.
- Tests: 457 core / 153 UI.

## Iteration 21 - engine correctness pass (v0.22.0 work)

- Files: `scripts/sim/positional_match.gd`, `scripts/sim/league_sim.gd`, `scripts/core/training.gd`, `scripts/data/world.gd`, tests.
- Tactics: tempo now drives decision rate and stamina drain, width stretches the shape (`tactic_factors`); previously both were ignored in the positional engine.
- Offside: a receiver level with or behind the ball is onside (ball position is now part of the check).
- Injuries: weekly recovery extracted to `LeagueSim.weekly_recovery` and applied to every club, so AI players heal instead of staying injured all season. Medical-centre tests updated to baseline + bonus expectations.
- Training: the tactical focus referenced a non-existent `positioning` attribute; focuses now use real attributes and unknown ones are filtered.
- Compact save: real slot count + presence bitmap; decoding advances by present players, so released youth and higher ids no longer shift packed columns. Old saves keep the legacy path.
- Tests: 473 core / 153 UI.

## Iteration 22 - match engine deepening pass 1 (v0.23.0 work)

- Files: `scripts/sim/positional_match.gd`, `tests/run_tests.gd`.
- Measured a 20-match sample before tuning: ~2.7 goals, ~23 shots, ~2 corners, ~9 fouls, ~1.3 penalties, xG ~3.8, pass completion ~19%.
- Passing: smaller aim error, the intended receiver chases the pass and gets extra reach, passers penalise crowded receivers, lane clearance raised to the real reach. Completion (now counted on the first receiver, teammate = completed / opponent = intercepted) reached ~44%; an `interceptions` stat was added.
- Corners: keeper parries and deflected off-target shots now go behind for corners (~8/match).
- Fouls/penalties: higher foul chance but defenders are much more careful in their own box (~17 fouls, ~0.45 pens).
- Shooting/xG: tighter spread, calibrated xG (~2.5 vs ~3 goals).
- Refreshed the scripted red-card (seed 4) and injury (seed 2) scenarios; the no-substitution injury control now uses the same seed.
- Tests: 483 core / 153 UI.

## Iteration 23 - match engine deepening pass 2 (v0.24.0 work)

- Files: `scripts/sim/positional_match.gd`, `tests/run_tests.gd`.
- Off-ball movement: players in possession drift away from their nearest marker to offer a cleaner passing option; role now weights shooting (attackers shoot more, defenders recycle).
- Test robustness: the rare red-card scenario is now injected deterministically into a half-time session instead of hunting a seed; the injury scenario searches a seed at runtime (excluding goalkeeper injuries) and the substitute assertion checks the sub event plus minutes instead of exactly 45.
- Tests: 497 core / 153 UI.

## Iteration 24 - long-career integration (v0.25.0 work)

- Files: `tests/run_tests.gd`.
- Two complete seasons in a fictional TR world (league + cup weeks), with a rollover between them: verifies the world stays consistent (no duplicate/ghost players, no negative budgets), the cup is archived, the free-agent pool stays bounded, loans are cleared, the user squad stays valid and the career save roundtrips after each season.
- Tests: 513 core / 153 UI.
