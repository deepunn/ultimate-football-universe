# CURRENT TASK

**Task:** Final presentation polish batch (v1.0.0-rc4), on top of v1.0.0-rc3 (`d5dbba4`).

**Committed baseline:** v1.0.0-rc3 (`d5dbba4`, main pushed) - live in-play management (768 core + 173 UI).

**Uncommitted working-tree changes:** None yet - starting fresh on next system.

**Next roadmap priority: Final presentation polish**
- 2D/3D match presentation improvements (broadcast overlays, scoreboards, stadium atmosphere)
- Camera settings and tactical visualizations
- Phone/menu/press-conference presentation with people on screen and random journalist (already partially done)
- Performance optimization for Android/Windows
- Final visual polish across all screens

**After final presentation:**
- v1.0.0 final release (versionCode 100)
- Release notes, tag, GitHub Release with APK + SHA256SUMS

**Rules:**
- Coarse commits only (large coherent batches), both suites green before commit.
- Version bumps consistent across project.godot/export_presets.cfg/menu_screen.gd/settings_screen.gd.
- No tag/GitHub release until v1.0.0 final (user authorization required).
- Old-save compatibility with defaults/migrations.
- Determinism preserved.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
