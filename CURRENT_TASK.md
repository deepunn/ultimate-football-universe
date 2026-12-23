# CURRENT TASK

**Task:** v0.10.0 - interactive half-time management in the live match plus red-card carry-over. 321 core + 119 UI tests pass on main (unreleased).

**Completed this iteration:**
- `scripts/core/team_talk.gd`: five team talks with deterministic previews, second-half tactical/stamina effects and post-match morale.
- `scripts/sim/positional_match.gd`: match split into `start_match` / `finish_match(session, user_plan)`; plan applies talk, half-time subs, formation and three tactical instructions; red-carded players are unavailable in the second half.
- `scripts/sim/in_match_ai.gd`: sent-off players excluded from explicit and automatic substitutions.
- `scripts/core/career.gd`: `begin_match` / `finish_match` with an in-memory pending session; half-time block with lineup, bench, ratings, sent-off list.
- UI: half-time panel on `MatchScreen` (stats, talks, subs with GK rule/undo/max 5, formation + tactics), halt/resume in `Match2D` and `Match3D`.
- Tests: 321 core + 119 UI. Screenshots 24-26 (2D) and m2b (3D half time).

**Next (agent):**
- Set-piece routines (corners, free kicks, penalties), in-match injuries, live in-play management, weather/replays/commentary.
- Loans/free agents, dynamic events, cups/promotion-relegation, editor/mods, audio, accessibility, mobile narrow-layout pass.

**Next (user):**
- Install the latest APK on the tablet when convenient and verify on-device launch; authorize a release when ready.
