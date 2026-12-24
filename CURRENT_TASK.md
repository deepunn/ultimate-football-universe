# CURRENT TASK

**Task:** National teams batch (v0.99.0), on top of v0.98.0 (`3bfc563`).

**Committed baseline:** v0.98.0 (`3bfc563`, main pushed) - advanced youth U19/U21 competitions (768 core + 173 UI).

**Uncommitted working-tree changes (verified this session, NOT committed):**
- National teams (`godot/scripts/core/national_teams.gd`):
  - National squad selection based on player.country
  - Call-up system: players go on international duty, unavailable for club matches
  - International match simulation using positional engine
  - Return from duty when weeks expire
  - `NationalTeams.apply_international_duty()` called weekly in career cycle
- Career: `apply_international_duty()` call added to `_weekly_scouting_youth`

**Latest verified test run (this worktree):** 768 core PASS / 0 FAIL; 173 UI PASS / 0 FAIL.

**Exact state to continue from:**
- Commit this batch as v0.99.0 (versionCode 99), bumping version consistently across project.godot/export_presets.cfg/menu_screen.gd/settings_screen.gd.
- Then continue roadmap: media/supporters, player personalities/living world, save reliability, live in-play management, skeletal animation, final presentation polish.
- Long-term: video-learning AI stays on roadmap (docs exist), no runtime Python, no training in game.
- Final: only when all major systems genuinely complete/tested, bump to 1.0.0 (versionCode 100), release notes, single big tag/GitHub Release.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
