# CURRENT TASK

**Task:** Live in-play management batch (v1.0.0-rc3), on top of v1.0.0-rc2 (`70180e8`).

**Committed baseline:** v1.0.0-rc2 (`70180e8`, main pushed) - player personalities & living world (768 core + 173 UI).

**Uncommitted working-tree changes:** None yet - starting fresh on next system.

**Next roadmap priority: Live in-play management**
- Mid-half substitutions (user can sub players during match, not just at half time)
- Mid-half tactical changes (mentality, pressing, tempo, width, passing risk)
- Live instruction changes for individual players
- Determinism preserved: match replays identically from same state/seed
- Segmented approach: match state saved at each substitution point

**After live in-play management:**
- Skeletal animation
- Final presentation polish (2D/3D graphics, menus, phone, press conference, camera)
- v1.0.0 final release

**Rules:**
- Coarse commits only (large coherent batches), both suites green before commit.
- Version bumps consistent across project.godot/export_presets.cfg/menu_screen.gd/settings_screen.gd.
- No tag/GitHub release until v1.0.0 final (user authorization required).
- Old-save compatibility with defaults/migrations.
- Determinism preserved.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
