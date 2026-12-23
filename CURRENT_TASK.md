# CURRENT TASK

**Task:** v0.11.0 - set pieces, weather and in-match injuries on top of interactive half-time management. 360 core + 119 UI tests pass on main (unreleased).

**Completed this iteration:**
- `scripts/core/weather.gd`: deterministic weather from seed + home city + date (8 conditions), engine modifiers, HUD label and 2D overlay.
- `scripts/sim/positional_match.gd`: corner routines with box arrangement, free kicks with a dedicated taker and wall, penalty events with shot/xG, in-match injuries with recovery days, weather effects.
- `scripts/sim/in_match_ai.gd`: automatic half-time replacement of injured players when the side is AI-managed.
- `scripts/core/career.gd`: weather passed into the match and kept in `last_match`; injured players exposed in the half-time block; injury line in the match report.
- UI: weather label in the match HUD, rain/snow/fog in the 2D view, INJURED rows and warning in the half-time panel.
- Tests: 360 core + 119 UI. Screenshot 27 (weather) plus regenerated match/3D shots.

**Next (agent):**
- Live in-play substitutions/instructions, replays and commentary variety, more set-piece choreography.
- Loans/free agents, dynamic events, cups/promotion-relegation, editor/mods, audio, accessibility, mobile narrow-layout pass.

**Next (user):**
- Install the latest APK on the tablet when convenient and verify on-device launch; authorize a release when ready.
