# Autonomous Worklog

Chronological log of autonomous development iterations. Details per session are in `UFU_NIGHT_LOG.md`; test counts are re-run after every change.

## Iteration 4 - match depth (commit 0734fa8, v0.6.0)
- Player action tracking merged across halves, 3.0-10.0 match ratings, MOTM, post-match ratings panel.
- Half-time and in-match substitutions, fatigue carry-over, AI half-time formation/mentality responses, assistant auto-subs toggle.
- Fixed double appearances/fitness drain bug.
- Tests: 145 core / 66 UI. Verified shots 08 and 16.

## Iteration 5 - transfers, scouting, youth (commit 95a2e16, v0.7.0)
- Transfer windows (January, July, August) enforcing the user market.
- BID negotiation panel with fee/wage sliders, counter offers, wage demands.
- Scouting department (assignments, two-week reports with ability/potential ranges and confidence).
- Youth Academy tab (seasonal intake, weekly development, promote/release) and compact real-save safety (prospects have empty club_id until promoted).
- Tests: 181 core / 79 UI. Verified shots 10, 17, 18.

## Iteration 6 - media & boardroom (v0.8.0)
- `media.gd`: deterministic pre-match press conferences (3x3 options with explicit effects), press history, news integration.
- Board expectations from reputation rank with on-track status, dashboard prompt, end-of-season objective review in `season_archive`.
- UI polish from QA: wrapped notices, shorter toast, left-aligned answer buttons, tighter sidebar for 9 tabs.
- Tests: 205 core / 85 UI. Screenshots 19 and 20.

## Iteration 7 - boardroom, facilities, player talks (v0.9.0)
- `boardroom.gd`: funding requests with confidence-based approval/cooldown, 4 facilities x 3 levels with real effects (training, youth, medical, matchday income), boardroom log.
- `talks.gd`: player conversations (praise/encourage/warn/playing-time promise/resolve transfer request), relationship score, weekly limit, history, weekly promise tracking, transfer requests.
- UI: Boardroom tab, player talk panel, finances matchday bonus, 10-tab sidebar fit.
- Tests: 266 core / 97 UI. Screenshots 21, 22, 23.

## Iteration 8 - interactive half-time management (v0.10.0)
- Split the positional match into first/second half sessions with a user plan between them; `simulate` remains the empty-plan wrapper.
- `team_talk.gd`: five talks with deterministic previews, second-half tactical/stamina effects and post-match morale.
- Half-time panel in the live match: stats, ratings, talks, substitutions (GK rule, max 5, undo), formation and three tactical instructions; 2D and 3D views halt/resume.
- Fixed red-card carry-over (sent-off players absent from the second half and blocked from substitution).
- Tests: 321 core / 119 UI. Screenshots 24, 25, 26 and 3D half time m2b.

## Iteration 9 - set pieces, weather, injuries (v0.11.0)
- `weather.gd`: deterministic 8-condition weather from seed + city + date, engine modifiers and 2D overlay.
- Positional set pieces: corner routine with box arrangement, free kicks with taker/wall, penalty event + xG.
- In-match injuries: parked player, frozen minutes, recovery days, AI half-time replacement, user INJURED rows.
- Fixed the free-kick taker bug and re-found the deterministic red-card seed after RNG shifts.
- Tests: 360 core / 119 UI. Screenshot 27 plus regenerated match shots.

## Iteration 10 - promotion/relegation (v0.12.0)
- `LeagueSim.promote_relegate`: 3-up/3-down between adjacent tiers per country, club league ids updated, sizes preserved.
- `advance_season` completes unfinished lower-division seasons before the swap; the career's league follows the user's club and the news announces promotion/relegation.
- Tests: 369 core / 119 UI.

## Iteration 11 - accessibility & persistent settings (v0.13.0)
- `app_settings.gd`: ConfigFile persistence for match view, text scale and reduced motion.
- Settings ACCESSIBILITY panel; reduced motion wired into 2D/3D match effects.
- Tests: 372 core / 119 UI.

## Iteration 12 - goal replay (v0.14.0)
- 2D/3D slow-motion replay of the last goal with a REPLAY button, score-aware goal commentary, replay-safe skip/half-time.
- Tests: 372 core / 121 UI.

## Iteration 13 - loans & free agents (v0.15.0)
- `loans.gd`: season loans with no fee, full wage on the borrowing club, parent-club key-player/min-squad rules, max 5, saved on the career and returned automatically at rollover.
- `free_agents.gd`: bounded unattached-player pool seeded at career start, contract-expiry releases at rollover (deterministic renew/release), wage-only signings (no window), AI signings; persisted in saves with old-save defaults.
- UI: loan summary, free-agent SIGN list, LOAN button, ON LOAN markers, no selling loanees, free agents removed from the paid market.
- Tests: 401 core / 136 UI.

## Iteration 14 - commentary variety (v0.16.0)
- `commentary.gd`: deterministic, varied broadcast lines for every match event, shared by the 2D and 3D views; goals carry the running score.
- Tests: 407 core / 137 UI.

## Iteration 15 - set-piece variety (v0.17.0)
- Short corners, indirect free-kick lay-offs and penalty rebounds (with event markers) in the positional engine.
- Refreshed the scripted red-card scenario seed after the RNG stream shifted.
- Tests: 416 core / 137 UI.

## Iteration 16 - colour modes (v0.18.0)
- Runtime palette with three persisted colour modes (default, colour-blind safe, high contrast) in AppSettings + UI.apply_palette.
- Settings selector applies immediately; accessibility matrix raised to 4.
- Tests: 421 core / 142 UI.

## Iteration 17 - procedural audio (v0.19.0)
- `audio_synth.gd`: asset-free whistle/kick/cheer/crowd synthesis; match screen ambience + effects from the commentary flow; persisted volume setting.
- Tests: 438 core / 145 UI.

## Iteration 18 - phone-width layout pass (v0.20.0)
- `responsive.gd` breakpoints + collapsible career sidebar (NAV), adaptive margins, stacked menu/settings, reduced squad columns.
- Fixed an orphan-label leak found by the RID leak report.
- Tests: 438 core / 152 UI.

## Iteration 19 - national cup (v0.21.0)
- `cup.gd`: knockout bracket with byes for all clubs of the user's country, cup weeks interleaved with the league, user ties played, penalties, prizes, board effects and history.
- UI: cup panel on the Table tab, cup fixture on the dashboard/nav, cup name on the match screen; old saves seed a cup.
- Tests: 457 core / 153 UI.

## Iteration 20 - engine correctness pass (v0.22.0)
- Tempo/width wired into the positional engine, ball-aware offside, AI injury recovery, training attribute consistency, compact-save presence bitmap.
- Tests: 473 core / 153 UI.

## Iteration 21 - match engine deepening 1 (v0.23.0)
- Passing model, receiver chasing, open-man preference, corner sources, foul/penalty balance, xG calibration, interceptions stat.
- Tests: 483 core / 153 UI.

## Iteration 22 - match engine deepening 2 (v0.24.0)
- Off-ball drift into space, role-weighted shooting, self-healing red-card/injury scenarios.
- Tests: 497 core / 153 UI.

## Iteration 23 - long-career integration (v0.25.0)
- Two-season integration test covering world consistency, cups, free agents, loans and save/load.
- Tests: 513 core / 153 UI.
