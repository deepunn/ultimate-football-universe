# CURRENT TASK

**Task:** v0.21.0 - national cup competition. 457 core + 153 UI tests pass on main (unreleased).

**Completed this iteration:**
- `scripts/core/cup.gd`: single-elimination national cup for every club of the user's country, deterministic bracket padded with byes, one round every four league rounds, AI ties resolved with the statistical engine, the user's tie played through the normal match flow (league round does not advance that week), penalty shootouts for draws, prize money per round win, board-confidence effects, news and a season archive.
- Career state `cup` / `cup_history` with old-save seeding and save/load persistence; the compact world save format is untouched.
- UI: cup panel on the Table tab (status, current ties, prize earned, last winner), cup fixture shown on the dashboard and nav, cup name on the match screen.
- Tests: 457 core + 153 UI (also updated two round-count assumptions in older tests and parked the cup before the UI test's final league round). Docs updated (incl. ADR-025).

**Next (agent) - new user direction:**
- PRIORITY 1: quality pass on the existing systems/engines (positional match, AI, transfers, finances, training, injuries, set pieces, weather, half-time flow, world simulation) - measure, fix weaknesses, add regression tests.
- PRIORITY 2: visuals - 2D match graphics, 3D match graphics, menu, phone UI, press-conference presentation with on-screen people and a random journalist.
- Still missing: continental competitions, database editor, mod manager, live in-play management, skeletal animation.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
