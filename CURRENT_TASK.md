# CURRENT TASK

**Task:** Advanced youth U19/U21 competitions batch (v0.98.0), on top of v0.97.0 (`7a2f0b3`).

**Committed baseline:** v0.97.0 (`7a2f0b3`, main pushed) - transfer market realism (768 core + 173 UI).

**Uncommitted working-tree changes (verified this session, NOT committed):**
- Advanced youth competitions (`godot/scripts/core/youth_competitions.gd`):
  - U19 league structure per country with double round-robin fixtures
  - Youth squads drawn from academy prospects (career.youth_ids, aged 21 or under)
  - Youth match simulation using the positional engine (real match results)
  - Youth match development: playing time, goals, assists, clean sheets improve attributes
  - `YouthCompetitions.advance_week()` called weekly in career cycle
  - Career integration: `last_youth_match` field with save roundtrip
- Career: `advance_week` call added to `_weekly_scouting_youth`
- Tests: youth competition tests added to run_tests.gd

**Latest verified test run (this worktree):** 768 core PASS / 0 FAIL; 173 UI PASS / 0 FAIL.

**Exact state to continue from:**
- Commit this batch as v0.98.0 (versionCode 98), bumping version consistently across project.godot/export_presets.cfg/menu_screen.gd/settings_screen.gd.
- Then continue roadmap: national teams, media/supporters, player personalities/living world, save reliability, live in-play management, skeletal animation, final presentation polish.
- Long-term: video-learning AI stays on roadmap (docs exist), no runtime Python, no training in game.
- Final: only when all major systems genuinely complete/tested, bump to 1.0.0 (versionCode 100), release notes, single big tag/GitHub Release.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
