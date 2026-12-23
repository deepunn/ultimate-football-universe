# CURRENT TASK

**Task:** v0.18.0 - colour modes (accessibility). 421 core + 142 UI tests pass on main (unreleased).

**Completed this iteration:**
- Runtime colour palette with three persisted modes: Default, Colour-blind safe (Okabe-Ito blue/orange instead of green/red) and High contrast (black background, white text, brighter accents).
- `UI` palette constants became static vars with `UI.apply_palette(mode)`; `AppSettings.palette()` owns the definitions so UI and tests share one source of truth.
- The mode is loaded and applied at boot, saved with the other settings, and selectable in the Settings accessibility panel (screen rebuilds after a change).
- Tests: 421 core + 142 UI. Docs updated (incl. ADR-023).

**Next (agent):**
- Live in-play substitutions/instructions; cup/continental competitions; audio; database editor/mods; mobile narrow-layout pass; skeletal animation.

**Next (user):**
- Install the latest APK on the tablet when convenient and verify on-device launch; authorize the big release when the remaining systems are complete.
