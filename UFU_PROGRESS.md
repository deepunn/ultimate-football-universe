# UFU PROGRESS

## Current phase

Phase 8 - media, press conferences and board expectations on top of transfer windows/negotiation/scouting/youth, match depth, 2D broadcast presentation, smartphone, training and finances (v0.8.0, unreleased on main).

## Completed in the latest iteration (v0.8.0 work)

- Media & Press tab with pre-match press conference: three deterministic questions (upcoming opponent, key player, season target by table position), three answers each with explicit effects on squad morale, fan confidence, board confidence and manager reputation; one conference per round, press history, news entry, persisted.
- Board season expectation derived from club reputation rank (continental places / top half / avoid relegation) shown on the dashboard, Media tab and end-of-season review; the review adjusts board confidence and reputation and is archived in `season_archive`.
- 205 core checks + 85 UI checks pass; Media screenshots (questions, history, dashboard prompt) visually verified.

## Completed in the previous iteration (v0.7.0 work)

- Transfer windows for the user (January, July, August); transfers blocked with a clear banner outside windows.
- Negotiated transfers: BID opens a panel with fee and wage sliders; seller can accept, counter or reject; lowball and under-demand wage offers rejected; signing updates budgets, squad, wage and shirt number.
- Scouting: assign up to 3 scouts for two match weeks (EUR 25K each); deterministic reports with estimated overall/potential ranges and confidence driven by scout quality; shown on transfer rows, in the scouting panel and in club news.
- Youth academy tab and model: 5-prospect seasonal intake, weekly attribute development, promote (squad limit + wage budget checks, squad number) and release; persisted in saves, including the compact real-world save format (prospects stay out of senior squads).
- 181 core checks + 79 UI checks pass; transfer negotiation and youth academy screenshots visually verified.

## Completed in the previous iteration (v0.6.0 work)

- Player match ratings from simulated actions, man of the match and a post-match ratings panel.
- Substitutions at half time and during the half, with fatigue carry-over for second-half starters and credited minutes.
- In-match AI management: losing/drawing/winning half-time responses (formation and mentality changes plus substitutions), assistant auto-subs toggle in Tactics.
- Fixed a bug where appearances and fitness drain were applied once per half (twice per match).
- 145 core checks + 66 UI checks pass; new ratings panel screenshot visually verified.

## Completed this session

- Positional match simulation for the user's match (22 agents, ball physics, duels, fouls, cards, penalties, offside, goalkeepers, two halves with exchanged roles).
- 3D match view now replays the simulation timeline (real positions and ball path).
- Professional 2D broadcast match view (default) with player figures, shirt numbers, run cycles, possession ring, ball height/shadow and five camera modes; competition-styled scoreboard; 2D/3D toggle.
- In-game smartphone with eight working apps (messages, news, bank, calendar, contacts, social, table, settings) using real career data; social posts change confidence/reputation.
- Weekly training system (eight focuses, development, fitness, injuries, morale, report) with a Training tab.
- Weekly club/personal finances with a ledger and history, plus a Finances tab.
- Settings & credits screen, save management, expanded main menu.
- 127 core checks + 60 UI checks pass; visual QA of all screens via Xvfb screenshots.

## In progress

- Nothing partially applied; the working tree is the last verified state.

## Remaining backlog (priority order)

1. Skeletal animation and richer player sprites in the 2D/3D match.
2. Set-piece routines and interactive in-match management (user subs during the match).
3. Transfer windows and negotiation for the user, scouting, youth academy screens.
4. Media/press conferences, player conversations, boardroom meetings.
5. Database editor, mod manager, audio, accessibility.

## Latest tests

- `run_tests.gd`: 205 passed, 0 failed.
- `test_ui.gd`: 85 passed, 0 failed.

## Known bugs

- None known in the tested flows. On-device launch still unverified (needs the user).
