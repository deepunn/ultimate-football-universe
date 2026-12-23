# UFU MORNING REPORT

## What was actually completed

- A positional, agent-based football match simulation (22 players, ball physics, duels, fouls, cards, penalties, offside, goalkeepers) that produces the score, events, statistics and a position timeline for the user's match.
- The 3D match view now replays that timeline instead of a scripted animation.
- A new professional 2D broadcast match view (default) with player figures, shirt numbers, run cycles, possession ring, ball height/shadow, five camera modes, a competition-styled scoreboard and a 2D/3D toggle.
- An in-game smartphone with eight working apps, weekly training, club and personal finances, a settings/credits screen and an expanded main menu - all persisted in saves.

## What was improved

- Real-world database integration (39 countries, 53 leagues, 920 clubs, 23,753 players) and compact ~1 MB saves.
- AI managers (tactics, adaptation, AI-to-AI transfers, academy intake).
- Match presentation, save format, matchday loading screen and bye-week handling.

## What was tested

- Core: 127 checks (RNG, world generation, real world, match engines, positional timeline, league simulation, career, saves, rollover, tactics, transfers, AI manager, training, finances, bye weeks).
- UI: 60 checks (full flow including training, finances, phone apps, social, 2D/3D match, camera, autosave, load, next season).
- Visual QA: all screens rendered and inspected via Xvfb screenshots.

## What failed

- Nothing in the committed test suites. The positional engine needed several calibration rounds before producing plausible scorelines, documented in the night log.

## What remains unfinished

- Skeletal animation, set-piece routines, substitutions, user transfer windows/negotiation, scouting, youth screens, media/press conferences, boardroom, database editor, mod manager, audio, accessibility, full 158-country scale.

## Latest commit / build

- v0.5.0 tagged after the docs update; APK built by GitHub Actions (see `BUILD_STATUS.md` / `APK_RELEASE_HISTORY.md`).

## Recommended next steps

1. Install the v0.5.0 APK on the tablet and check the 2D match on the Mali GPU.
2. Implement skeletal player animation on top of the simulation timeline.
3. Add set pieces, substitutions and AI in-match management.
4. Continue with transfer negotiation and scouting.

## Update - match depth (v0.6.0 work)

- Ratings and MOTM from real simulated actions, ratings panel after the match.
- Substitutions (half-time and in-match) with minutes and fatigue; AI managers respond to the score at half time; assistant auto-subs toggle in Tactics.
- Bug fix: appearances/fitness drain were applied twice per match.
- Tests now 145 core + 66 UI. APK for current main is built by CI; no release tagged for 0.6.0 yet.

## Update - transfer windows, negotiation, scouting, youth academy (v0.7.0 work)

- Transfer windows (Jan/Jul/Aug) gate user transfers; BID negotiation with fee/wage sliders and counter offers; scouting assignments produce two-week reports with ability/potential ranges; Youth Academy tab with seasonal intake, weekly development, promote and release.
- Tests now 181 core + 79 UI. Screenshots 17 (negotiation) and 18 (youth academy) added.
- No release tagged for 0.7.0; CI will build an APK on push/tag, publishing requires your go-ahead.

## Update - media, press conferences, board expectations (v0.8.0 work)

- New Media & Press tab: pre-match press conferences (3 questions, 3 answers with visible effects), press history, news feed integration, dashboard prompt.
- Board expectation derived from club stature with on-track status and end-of-season review (confidence, reputation, archive).
- Tests now 205 core + 85 UI. No release tagged for 0.8.0; publishing needs your authorization.

## Update - boardroom, facilities, player talks (v0.9.0 work)

- New Boardroom tab: funding requests (transfer/wage budget) approved by board confidence with a 3-round cooldown, four club facilities (training, youth, medical, stadium) with 3 upgrade levels and real effects on development, recovery and matchday income, and a boardroom log.
- Player conversations on the player profile: praise, encourage, demand more, playing-time promises and clearing the air over transfer requests, with relationship scores, weekly limits, history, weekly promise tracking and transfer requests for unhappy players.
- Tests now 266 core + 97 UI. Screenshots 21-23 added. No release tagged for 0.9.0; publishing needs your authorization.

## Update - interactive half-time management (v0.10.0 work)

- The live 2D/3D match now pauses at 45' with an interactive half-time panel: first-half score and stats, player ratings, five team talks with effect previews, up to five substitutions (GK-for-GK only, undo), formation switching and mentality/pressing/passing-risk instructions.
- Red-card carry-over fixed: sent-off players cannot play or be substituted in the second half; the team plays short and the panel marks them SENT OFF.
- Tests now 321 core + 119 UI. Screenshots 24-26 added (2D) plus m2b (3D half time). No release tagged for 0.10.0; publishing needs your authorization.

## Update - set pieces, weather and in-match injuries (v0.11.0 work)

- Real set pieces: corner routines with box positioning, free kicks with a dedicated taker and 9.15 m wall, penalty events with shot/xG accounting.
- Deterministic weather (8 conditions from seed + city + date) with real effects on passing, control, stamina, shooting and ball drift, shown in the HUD and drawn in 2D.
- In-match injuries: players leave the pitch, minutes stop, recovery time is applied at full time, the AI replaces them at half time and the user sees INJURED rows in the half-time panel.
- Tests now 360 core + 119 UI. Screenshot 27 (weather). No release tagged; publishing needs your authorization.

## Update - promotion and relegation (v0.12.0 work)

- Season rollovers now promote and relegate between divisions of the same country (3 up / 3 down), finish incomplete lower-division seasons first, and move the manager's league with their club.
- Tests now 369 core + 119 UI. No release tagged; publishing needs your authorization.

## Update - accessibility and persistent settings (v0.13.0 work)

- Settings now persist (match view, UI/text scale 90-130%, reduced motion) and apply at boot.
- Reduced motion turns off the 2D goal flash, weather particle animation and 3D goal celebrations.
- Tests now 372 core + 119 UI. No release tagged; publishing needs your authorization.

## Update - goal replay (v0.14.0 work)

- Slow-motion replay of the last goal in 2D and 3D, replay button with availability state, score in the goal line.
- Tests now 372 core + 121 UI. No release tagged; publishing needs your authorization.

## Update - loans and free agents (v0.15.0 work)

- Loans: borrow a player until the end of the season, no fee, wage covered by your club, returns automatically at the next season rollover; shown in the transfer tab, squad and profile.
- Free agents: a persistent pool of unattached players (contract expiries at rollover plus generated players), signable for wage only even outside the window; AI clubs sign them too.
- Tests now 401 core + 136 UI. No release tagged; publishing needs your authorization.

## Update - commentary variety (v0.16.0 work)

- The 2D and 3D match views now use a shared deterministic commentary module with varied lines for goals (with the running score), saves, misses, cards, offsides, corners, free kicks, penalties, injuries and substitutions.
- Tests now 407 core + 137 UI. No release tagged; publishing needs your authorization.

## Update - set-piece variety (v0.17.0 work)

- Corners can be played short, free kicks can be laid off indirectly, and saved penalties can rebound into play instead of always dying.
- Event data marks each variant; the scripted red-card test seed was refreshed.
- Tests now 416 core + 137 UI. No release tagged; publishing needs your authorization.

## Update - colour modes (v0.18.0 work)

- New colour modes in Settings: Default, Colour-blind safe (blue/orange) and High contrast; applied at boot and saved with the other accessibility settings.
- Tests now 421 core + 142 UI. No release tagged; publishing needs your authorization.

## Update - procedural audio (v0.19.0 work)

- Match audio: looping crowd ambience plus whistle, kick and goal-roar effects synthesised in GDScript (no assets), with a persisted volume setting in Settings.
- Tests now 438 core + 145 UI. No release tagged; publishing needs your authorization.

## Update - phone-width layout pass (v0.20.0 work)

- Narrow layouts now shrink margins, collapse the career sidebar behind NAV, stack the menu/settings columns and drop secondary squad columns.
- Tests now 438 core + 152 UI. No release tagged; publishing needs your authorization.

## Update - national cup (v0.21.0 work)

- A national knockout cup now runs alongside the league: your ties are played as matches, AI ties are simulated, draws go to penalties, winners earn prize money, and the winner is archived each season.
- Tests now 457 core + 153 UI. No release tagged; publishing needs your authorization.

## Update - engine correctness pass (v0.22.0 work)

- Fixed five engine/data bugs: tempo/width now affect the positional match, offside respects the ball, AI players recover from injuries, training focuses only real attributes, and released players no longer corrupt compact real-world saves.
- Tests now 473 core + 153 UI. No release tagged; publishing needs your authorization.

## Update - match engine deepening 1 (v0.23.0 work)

- The positional match now produces a much more realistic spread: corners ~8/match (was ~2), fouls ~17 (was ~9), penalties ~0.45 (was ~1.3), calibrated xG, and correctly counted pass completion (~44%). Remaining gaps (completion, fouls, penalties) are documented honestly.
- Tests now 483 core + 153 UI. No release tagged; publishing needs your authorization.

## Update - match engine deepening 2 (v0.24.0 work)

- Off-ball players now move away from markers to offer passing options, and player roles weight shot decisions. The rare red-card/injury scenarios are now self-healing instead of pinned to fragile seeds.
- Tests now 497 core + 153 UI. No release tagged; publishing needs your authorization.

## Update - long-career integration (v0.25.0 work)

- A two-season integration test now proves the world stays consistent across rollovers with cups, free agents, loans and save/load all active.
- Tests now 513 core + 153 UI. No release tagged; publishing needs your authorization.
