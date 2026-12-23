# UFU TEST REPORT

Consolidated test evidence. Detailed per-release history is in `TEST_STATUS.md`; visual checks are in `VISUAL_QA_REPORT.md`; mobile limits are in `MOBILE_UI_QA_REPORT.md`.

Last run: 2026-12-23, v0.80.0 work (unreleased).

## Automated suites

| Suite | Command | Result | Time |
|---|---|---|---|
| Core logic (`tests/run_tests.gd`) | `GODOT_SILENCE_ROOT_WARNING=1 godot --headless --path godot --script res://tests/run_tests.gd` | **686 passed, 0 failed** | ~250 s |
| UI flow (`tests/test_ui.gd`) | `GODOT_SILENCE_ROOT_WARNING=1 godot --headless --path godot --script res://tests/test_ui.gd` | **171 passed, 0 failed** | not separately timed |
| Main scene boot | `godot --headless --path godot --quit-after 3` | PASS, no errors | <5 s |
| Rendered screenshots (`tests/_shot.gd`) | `xvfb-run -a -s "-screen 0 1280x800x24" godot --path godot --rendering-driver opengl3 --resolution 1280x800 --script res://tests/_shot.gd` | 27 PNGs written, inspected | ~1-2 min |
| 3D match screenshots (`tests/_shot_match.gd`) | same Xvfb command with `_shot_match.gd` | 5 PNGs written (kickoff, mid, half time, late, end), inspected | ~1 min |

Run core and UI suites sequentially: both use `user://saves` and would race on slot files.

## Core coverage (686 checks)

- RNG determinism, name generation, world generation (fictional and real), real database integrity.
- Player/club data: attributes, overall/potential, value/wage, contracts, best XI, formations.
- Match engine (statistical): determinism, goal averages, stats, player application.
- Positional match: determinism, timeline shape, plausible scorelines, events, ratings, MOTM, substitutions, fatigue carry-over, half merge, in-match AI.
- League simulation: fixtures, round simulation, standings, season rollover, aging/development/contracts.
- Career: weekly loop, finances, training, press conferences, board expectations/review, season archive, bye weeks, save/load roundtrips (fictional + compact real + legacy JSON).
- Transfers: windows, asking price, wage demand, bid evaluation (accept/counter/reject), submit, sell rules.
- Loans and free agents: seeded pool (unattached, unique, separate from the academy), wage-only free-agent signing, wage-budget block, single-club registration, loan acceptance (window, squad, wage, parent-club rules), no fee, wage moves to the borrowing club, loan persistence through save/load, old-save defaults (no loans, seeded pool), deterministic contract-expiry policy (veteran released, young keeper renewed), loan return at the season rollover.
- Scouting: assignments, report ranges bracket true values, confidence, expiry.
- Youth: intake, weekly development, promote/release, compact real-save safety (prospects do not leak into senior squads).
- Boardroom: funding request approval tiers (full/half/reject), cooldown, confidence costs, facility upgrade rules (cost, board confidence, budget, max level), real effects on training/youth/medical/matchday income, persistence and old-save defaults.
- Player talks: relationship defaults, option availability, weekly limit, praise/encourage/warn outcomes by player state and personality, playing-time promises (kept and broken paths), transfer requests from broken promises and unhappiness, resolve-request conversation, persistence.
- Half-time management: team-talk effects and post-match morale, split match equals the one-call simulation, half-time talk/sub events/minutes/appearances/morale, GK substitution rule, formation/tactics changes alter the second half, career begin/finish flow, finish without a pending match, red-card carry-over (minutes stop at the dismissal, no second-half involvement, no substitution of a sent-off player).
- Set pieces and weather: corner stat/event invariants, corner/free-kick takers are outfield players, short corners and indirect free kicks are actually played, penalty events name the taker, saved penalties either rebound into play (loose ball) or are gathered by the keeper, weather determinism and field ranges, weather changes the simulation while staying deterministic, weather carried in the result.
- In-match injuries: injury recorded with days, minutes stop at the injury, slot listed at half time, AI replaces the injured player, user half-time substitution works, no second-half involvement either way, recovery time applied.
- Promotion/relegation: direct swap of bottom/top clubs with bookkeeping, division sizes preserved, league membership union unchanged across a real season rollover, user league follows the club.
- App settings: defaults without a file, ConfigFile roundtrip, clamping of the text scale, colour-mode roundtrip and clamping, palette contrast/colour-blind invariants, audio volume clamping.
- Match quality guards: plausible pass completion, corner/foul generation, penalty-to-foul share and xG-vs-goals calibration over a fixed sample; xG falls with distance.
- Engine quality regressions: tempo/width factors and a real pass-volume comparison, ball-aware offside cases, weekly injury/fitness recovery for opponent clubs, and every training focus attribute existing in the player model.
- Cup competitions: cup creation for every club of the country, first-round scheduling, a full cup resolving to one real winner over its full round count, a cup week played without advancing the league, round prize money on a win, knockout on a loss, penalty shootout for a draw, `next_match` reporting the cup tie when due, save/load persistence, old-save cup seeding and season-rollover archive/new cup.
- Audio: every synthesised sound has non-empty 16-bit PCM, is audible and within sample range, is deterministic; the crowd stream has the right format and loops; short effects do not loop.
- Commentary: deterministic per event, player names, varied phrasings for repeated events, goal lines carry the running score, every kind produces a line, unknown events fall back to the engine text.
- AI manager: tactics selection, in-match adaptation, AI transfers, academy repair, weekly refresh.

## UI coverage (153 checks)

Boot -> new career -> dashboard -> squad -> player profile -> player talk (held + weekly block) -> boardroom (funds request, cooldown block, facility upgrade) -> tactics (incl. auto-subs toggle) -> transfers (buy/sell, bid panel, closed window, scouting, free-agent signing outside the window, LOAN with squad/profile status, loan blocked outside the window) -> youth academy (promote/release) -> media (press conference + history) -> training -> finances -> phone apps -> social -> table -> 2D/3D match -> half-time panel (halt at 45, talk, formation, tactics, GK rule, GK-for-GK sub + undo, outfield sub) -> replay availability/start -> second half -> camera -> ratings panel -> MOTM -> skip -> autosave -> load (persistence of training focus, facility level, talk history, loans) -> next season (loans returned, free-agent pool carried over).

## Visual QA

27 screenshots (2D) plus 5 3D match shots rendered from the real `main.tscn` at 1280x800 under Xvfb/OpenGL3 and inspected manually; see `VISUAL_QA_REPORT.md` for the shot list and the issues found and fixed during QA.

## Not covered / known gaps

- No on-device (Android tablet) test run: PRoot cannot install APKs; requires the user.
- No phone-width or portrait layout tests.
- No automated performance regression test; numbers are measured manually (see `UFU_PERFORMANCE_REPORT.md`).
- No CI run recorded yet for the v0.25.0 commit; CI runs core + UI tests before export on push/tag.
