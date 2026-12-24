# CURRENT TASK

**Task:** Media & supporters batch (v0.99.x / v1.0.0-prep), on top of v0.99.0 (`3e41f1f`).

**Committed baseline:** v0.99.0 (`3e41f1f`, main pushed) - national teams (768 core + 173 UI).

**Uncommitted working-tree changes:** None yet - starting fresh on next system.

**Next roadmap priority: Media & supporters**
- Dynamic news/transfer rumors
- Manager statements/social posts
- Supporter expectations/reactions
- Protests/celebrations
- Derby events
- Builds on existing media.gd (press conferences)

**After media/supporters:**
- Player personalities/living world (dressing-room hierarchy, relationships)
- Save reliability (corruption recovery, migration, large DB stress)
- Live in-play management
- Skeletal animation
- Final presentation polish
- Long-term: video-learning AI (docs exist), no runtime Python.

**Rules:**
- Coarse commits only (large coherent batches), both suites green before commit.
- Version bumps consistent across project.godot/export_presets.cfg/menu_screen.gd/settings_screen.gd.
- No tag/GitHub release until v1.0.0 (user authorization required).
- Old-save compatibility with defaults/migrations.
- Determinism preserved.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
