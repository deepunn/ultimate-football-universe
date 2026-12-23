# CURRENT TASK

**Task:** v0.28.0 - mod manager. 599 core + 167 UI tests pass on main (unreleased).

**Completed this iteration:**
- Mod manager (`scripts/core/mod_manager.gd` + a mods panel in the Editor tab): scans `user://mods/<mod>/mod.json` manifests, validates them (id slug, name, known override sections, logo files, duplicate ids), lists each mod with its status, enables/disables them (persisted in `<root>/mods.cfg`) and detects conflicts between enabled mods.
- Applying mods rebuilds the override layer from the shipped values, applies mods in id order and then the user's editor layer (user edits win). Disabling a mod removes its changes; a backup (`user://mods_backup.json`) is written before applying and restorable. Mods apply on career create/load and are never baked into saves.
- Logo overrides resolve to real image files and render in the career top bar.
- Tests: 21 new core checks and 4 new UI checks. 599 core + 167 UI checks pass.

**Next (agent):**
- The user expanded the roadmap (continental quality/confederations, staff, advanced youth/transfers/analytics, living world, national teams, media, save reliability, deeper editor/mod features, performance, engine depth, final presentation). Next after this commit: audit the repo against the roadmap, merge it into NEXT_ACTIONS.md by dependency/importance/risk, then continue one feature at a time.
- Immediately queued from the earlier plan: live in-play management, skeletal animation (or documented procedural fallback), engine quality items.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
