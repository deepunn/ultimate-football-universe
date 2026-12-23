# CURRENT TASK

**Task:** v0.9.0 - boardroom, club facilities and player conversations on top of v0.8.0 media/press conferences and board expectations. 266 core + 97 UI tests pass on main (unreleased).

**Completed this iteration:**
- `scripts/core/boardroom.gd`: funding requests (transfer/wage, confidence-based full/half/reject, 3-round cooldown), four facilities x 3 levels (training, youth, medical, stadium) bought from the transfer budget with board approval, real effects wired into training development, youth development, injury recovery and matchday income, boardroom log.
- `scripts/core/talks.gd`: player conversations (praise, encourage, warn, playing-time promise, resolve transfer request), relationship score, one talk per player per week, talk history, weekly promise tracking, broken promises and unhappiness trigger transfer requests, news entries.
- Career persistence for facilities, board cooldown/log, player relations/talks/promises/transfer requests with defaults for old saves; weekly squad care hook.
- UI: Boardroom tab (overview cards, funding requests, facility upgrades, log), player talk panel on the player profile, Finances matchday bonus, sidebar compaction for 10 tabs.
- Tests: 266 core + 97 UI. Screenshots 21-23 (boardroom, funding approval, player talk).

**Next (agent):**
- Interactive in-match management: user substitutions and team talks at half time / during the 2D match.
- Set pieces, weather/replays/commentary, loans/free agents, dynamic events, cups/promotion-relegation, editor/mods, audio, accessibility, mobile narrow-layout pass.

**Next (user):**
- Install the latest APK on the tablet when convenient and verify on-device launch; authorize a release when ready.
