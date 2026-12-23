# UFU PROGRESS

## Current phase

Phase 6 - match depth on top of the 2D broadcast presentation, smartphone, training and finances (v0.6.0, unreleased on main).

## Completed in the latest iteration (v0.6.0 work)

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

- `run_tests.gd`: 145 passed, 0 failed.
- `test_ui.gd`: 66 passed, 0 failed.

## Known bugs

- None known in the tested flows. On-device launch still unverified (needs the user).
