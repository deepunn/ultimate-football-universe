# CURRENT TASK

**Task:** v0.13.0 - accessibility (UI/text scale, reduced motion) and persistent app settings. 372 core + 119 UI tests pass on main (unreleased).

**Completed this iteration:**
- `scripts/core/app_settings.gd`: ConfigFile persistence in user://settings.cfg (match view, text scale, reduced motion) with clamping.
- `scripts/ui/app.gd`: loads settings at boot, applies content scale, saves on change.
- `scripts/ui/settings_screen.gd`: ACCESSIBILITY panel (interface & text scale, reduced motion).
- `scripts/ui/match_2d.gd`, `match_3d.gd`, `match_screen.gd`: reduced motion disables goal flash, weather animation and 3D celebrations.
- Tests: 372 core + 119 UI. Screenshot 15 re-rendered.

**Next (agent):**
- Colour-blind palette / high-contrast option.
- Live in-play management, replays/commentary, more set-piece variety, loans/free agents, cup competitions, editor/mods, audio, mobile narrow-layout pass.

**Next (user):**
- Install the latest APK on the tablet when convenient and verify on-device launch; authorize a release when ready.
