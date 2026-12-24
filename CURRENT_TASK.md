# CURRENT TASK

**Task:** Graphics/presentation + engine-depth batch (v0.95.0), on top of v0.90.0 (`3818ef5`).

**Committed baseline:** v0.90.0 (`3818ef5`, main pushed) - individual player instructions (754 core + 173 UI).

**Uncommitted working-tree changes (verified this session, NOT committed - coarse cadence):**
- Engine depth / AI (`positional_match.gd`, `ai_manager.gd`, `in_match_ai.gd`):
  - AI-managed sides redraw individual instructions on review points (kickoff/goal/red/clock) via `_refresh_ai_instructions` + `_situational_tactics_for_instructions` (chasing lead/deficit, man down, tired legs). Human side never overwritten (`ai_plan` flag per side, carried through halves).
  - Off-ball runs & third-man combinations: `_assign_runs` (in_behind, drop, overlap, rotate, underlap, third_man), `_choose_third_man`, `_track_runs`, stats counters.
  - Goalkeeper distribution: `_gk_distribute` with `gk_release_weights`, `_gk_short_best`, `_gk_long_best`, `_gk_counter_best` (bounded short/long/counter weights by pressure, tactics, keeper instruction, score, minute).
  - xA (expected assists): passer credited with shot xG; `xa` in team/player stats.
  - PPDA counters (`def_actions_opp_half`, `opp_passes_own_half`, `ppda`).
  - Penalty improvements: keeper read/dive, centre share, shot_side/keeper_side tracking.
  - Coach review points at REVIEW_MINUTES (10..86 min) applying stance to both sides.
- Real-world data fixes (`world_real.json`, `world_generator.gd`): EN_L1/EN_L2 3↔3 club swap (Burnley/West Ham/Wolves up; Coventry/Hull/Ipswich down), UA_L1 dedupe, reputation anchors for famous clubs, compressed-league reputation normalization + budget tie-in.
- Graphics / presentation (Part 6):
  - 2D pitch: corner arcs drawn at all four corners.
  - Press conference: random journalist per question (`_journalist` names/outlets), press-room panel with stylized manager + journalist "people on screen" cards (`_press_person_card`), journalist label on each question.
  - Removed redundant canvas `_draw_scoreboard()` from match_2d.gd (match_screen.gd already provides a shared Control-based broadcast scoreboard for both 2D and 3D views).
- Tests: `ai_instruction_adaptation` + save-reliability migration tests added to run_tests.gd.
- Docs: ADR updates, feature matrices, progress log.

**Latest verified test run (this worktree):** 760 core PASS / 0 FAIL; 173 UI PASS / 0 FAIL.

**Exact state to continue from:**
- Commit this large coherent batch as v0.95.0 (versionCode 95), bumping version consistently in project.godot/export_presets.cfg/menu_screen.gd/settings_screen.gd.
- Do NOT create a tag or GitHub release (single big v1.0.0 release only, with explicit user authorization).
- Continue roadmap after commit: remaining management systems (transfer market realism, advanced youth U19/U21, national teams, match analytics xA/PPDA/heatmaps/passing networks, media/supporters, living world), save reliability, live in-play management, then 1.0.0 release notes + single big tag/GitHub Release.
- Long-term: video-learning AI stays on roadmap (docs exist), no runtime Python, no training in game.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
