# CURRENT TASK

**Task:** v0.8.0 - media, pre-match press conferences and board expectations on top of v0.7.0 transfer windows/scouting/youth and v0.6.0 match depth. 205 core + 85 UI tests pass on main (unreleased).

**Completed this iteration:**
- Media & Press tab: 3-question pre-match press conference (deterministic per round) with three answers each and explicit effects on squad morale, fan confidence, board confidence and manager reputation; one per round; press history; club news entry; persisted.
- Board expectation from club reputation rank (continental places / top half / avoid relegation) shown on dashboard and Media tab; end-of-season objective review adjusts board confidence/reputation and is stored in `season_archive`.
- Dashboard media prompt; sidebar compacted to fit 9 tabs at 800 px.
- QA docs added: `VISUAL_QA_REPORT.md`, `MOBILE_UI_QA_REPORT.md`, `AUTONOMOUS_WORKLOG.md`, `RESUME_INSTRUCTIONS.md`.

**Next (agent):**
- Continue backlog: interactive in-match user substitutions/team talks, set-piece routines, weather/replays/commentary, loans/free agents, board requests, editor/mods, audio, accessibility, world expansion (promotion/relegation, cups), mobile narrow-layout pass.

**Next (user):**
- Install the latest APK on the tablet when convenient and verify on-device launch; authorize a release when ready.
