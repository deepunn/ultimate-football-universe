# CURRENT TASK

**Task:** v0.27.0 - database editor. 578 core + 163 UI tests pass on main (unreleased).

**Completed this iteration:**
- Database editor (`scripts/core/db_editor.gd` + an Editor tab in the career shell): in-game editing of players (names, position, age, country, foot, attributes), clubs (name, short name, city, reputation), leagues (name), stadiums (name, capacity) and kits (home/away colours) with validation.
- Edits form an override layer stored on the Career (`database_overrides`) with tracked originals (`database_originals`) for exact single-field and full reverts. The shipped `world_real.json` is never modified; the layer is re-applied after loading a save.
- JSON import/export of the override layer with validation before applying (`user://database_overrides.json`); the same format will feed the mod manager.
- Tests: 32 new core checks and 9 new UI checks. 578 core + 163 UI checks pass.

**Next (agent):**
- Mod manager: mod folder scanning, manifest validation, enable/disable, conflict detection, backup, applying kit/logo/league/database overrides at load.
- Then: live in-play management, skeletal animation (or documented procedural fallback), engine quality items from NEXT_ACTIONS.md, and the visual/UI overhaul last.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
