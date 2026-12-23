# CURRENT TASK

**Task:** v0.60.0 batch - open-source research phase completed and the positional match engine calibrated to real-football bands. Working on top of v0.40.0 (commit d4d53ea).

**Done in this batch so far (both suites green: 674 core + 167 UI):**
- `OPEN_FOOTBALL_RESEARCH.md` - full source-level report on ZOXEXIVO/open-football (Apache-2.0, Rust) and openfootmanager/openfootmanager (GPLv3, Tauri+React+Rust), with categorised findings (adaptable / reimplement / idea only / not suitable). No code copied; GPLv3 code must never be copied into UFU.
- `UFU_INTEGRATION_ROADMAP.md` - prioritised plan Phases A-D with tests per item.
- `UFU_VIDEO_LEARNING_RESEARCH.md` + `UFU_SELF_LEARNING_AI_ROADMAP.md` - long-term video-learning AI track (outside-runtime training, permitted sources only, never replaces the engine).
- Engine calibration: `tests/_measure_match.gd` harness; ball rolling-friction bug fixed; passing model rebuilt (receiver control, distance risk, lane reach); penalty-area discipline; marking duties by possession; kickoff psychology with bounded modifiers; offside-line discipline for attackers; keeper line/height. Measured over 20 matches: all nine calibration lines in band (completion 45% -> 76%, penalties 1.6 -> 0.25, goals 4.6 -> 3.0).
- Tempo no longer inverts shot volume; width is attacking-only; passing risk priced.
- New regression tests: `_test_engine_calibration` (calibration bounds, psychology, marking duties, depleted-club cover).

**Exact state to continue from:**
- Run both suites, then update the remaining docs and commit/push v0.60.0 (see NEXT_ACTIONS.md "Open-source research & integration phase").
- After v0.60.0: continue Phase A engine items still open (individual instructions, GK distribution choices, coach stance review points) and then Phase B management systems (staff first), one substantial piece per batch, next batch versions at 0.80.
- Remaining known engine gaps are listed in NEXT_ACTIONS.md Phase 2.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
