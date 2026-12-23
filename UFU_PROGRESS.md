# UFU PROGRESS

## Current phase

Phase 10 - interactive half-time management (team talks, substitutions, formation/tactics changes) in the live 2D/3D match, red-card carry-over into the second half, on top of boardroom/facilities/player talks, media/press conferences, transfer windows/negotiation/scouting/youth, match depth, 2D broadcast presentation, smartphone, training and finances (v0.10.0, unreleased on main).

## Completed in the latest iteration (v0.10.0 work)

- Interactive half time in the live match (2D and 3D): the replay halts at 45', the match screen shows first-half score/possession/shots/on target/xG and per-player ratings, and the second half only starts when the user confirms.
- Five team talks (calm, demand, praise, warn, none) with explicit previews; deterministic effects on second-half tactics/stamina and post-match morale (`scripts/core/team_talk.gd`).
- Half-time substitutions with the GK-only-for-GK rule, max 5 per match, undo, bench filtering (injured/on-pitch/already subbed) and first-half ratings.
- Shape & tactics at half time: formation switch and mentality/pressing/passing-risk instructions wired into the second-half simulation.
- Red-card carry-over fix: a player sent off in the first half cannot play or be substituted in the second half; the slot stays empty (playing with 10), minutes stop at the dismissal and the half-time panel marks them SENT OFF.
- Full-time stats merge both halves; `play_next_match(true)` still produces exactly the same result as the one-call simulation.
- 321 core checks + 119 UI checks pass; half-time and second-half screenshots visually verified in 2D and 3D.

## Completed in the previous iteration (v0.9.0 work)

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

- Nothing partially applied; the working tree is the last verified state.

## Remaining backlog (priority order)

1. Set-piece routines (corners, free kicks, penalties), in-match injuries, live in-play substitutions/instructions and richer 2D presentation: weather, replays, commentary variety.
2. Loans and free agents; dynamic events; media questions reacting to form and transfers.
3. Expanded world: promotion/relegation, cup competitions, more leagues from the pipeline.
4. Database editor, mod manager, audio (SFX + crowd ambience), accessibility settings.
5. Mobile narrow-layout pass (collapsible sidebar, table columns) guided by `MOBILE_UI_QA_REPORT.md`.
6. Skeletal animation and richer player sprites in the 2D/3D match.

## Latest tests

- `run_tests.gd`: 321 passed, 0 failed (~48 s).
- `test_ui.gd`: 119 passed, 0 failed.

## Known bugs

- None known in the tested flows. On-device launch still unverified (needs the user).
