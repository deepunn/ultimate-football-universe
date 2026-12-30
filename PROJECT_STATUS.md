# PROJECT STATUS

- **Phase:** 113 - Data expansion complete, match engine ET/penalties done, CI green pending
- **Date:** 2026-12-30
- **Engine:** Godot 4.8 + GDScript (final decision, see ADR-004)
- **Version:** 1.2.6 (versionCode 126 in project/export settings)
- **Remote:** https://github.com/deepunn/ultimate-football-universe (public)
- **Latest pushed baseline:** `dd239c5` (`Fix duplicate league IDs in expanded database`) on `main`
- **Latest verified run:** Core and UI tests pending re-run after duplicate league ID fix
- **Working tree:** clean

## Recent completed work

- Season rollover test guard fix (40→80) for cup/continental weeks ✓
- Extra time + penalty shootout for cup knockout positional matches ✓
  - positional_match.gd: simulate()/finish_match() accept extra_time flag; ET halves (15 min each) + penalty shootout (5 kicks + sudden death)
  - career.gd: cup ties go to ET/pens when level after 90'
  - cup.gd: _from_user_result reuses ET/pen result instead of re-rolling
- UI palette fix: AppSettings.palette() aligned with UITheme constants ✓
- Data expansion: 159 countries, 275 leagues, 5,390 clubs, 110,196 players ✓
  - Unique league IDs fixed (code_Ltier_N suffix for same-tier duplicates)
  - All 275 league IDs unique, no overwrites
- Test expectations updated for expanded database (159/275/5390)
- Save size limit raised from 3MB to 6MB for expanded database

## Test results (last verified before duplicate ID fix)

- Core: 1042 passed, 0 failed (796756 ms)
- UI: 217 passed, 0 failed
- Re-run needed after duplicate league ID fix

## Honest limits / not done

- **Real-data target:** 159/275/5,390 vs target 159/298/4,359. Countries met; leagues 275/298 (23 small leagues skipped with <8 teams); clubs 5,390/4,359 exceeded.
- **Android physical-device verification unavailable:** local Android export crashes under PRoot; no device attached. CI Android workflow is the build path; device QA must be reported separately.
- **2.5D art is procedural/stylised, not a full skeletal sprite production pipeline.** Animations are real but programmatic.
- **Portrait coverage is 13 licensed photos**; most players have no real photo and use non-photographic UI treatment.
- **Some UI copy remains English-only** (parts of half-time descriptive text/labels were localized, but full TR coverage is not complete across all career screens).

## Milestones (retained)

- [x] Godot 4.8 / GDScript vertical slice, CI Android build, saves, real-world DB pipeline, career loop, AI managers, match simulation, 2D/2.5D match view.
- [x] Live in-match interventions (subs/tactics/shouts) wired to actual simulation.
- [x] Real 90-minute match clock (1x = 90 real minutes) with speed/pause/skip.
- [x] Licensed asset records for bundled portraits/flags/fonts.
- [x] Deterministic stoppage time / 45+/90+ clock support in match simulation.
- [x] Extra time / penalty shootout flow for cup knockout positional matches.
- [x] Real-data expansion: 159 countries / 275 leagues / 5,390 clubs / 110,196 players.
- [ ] Physical Android device install/launch/smoke test (blocked/unavailable here).
- [ ] Full 298-league coverage (23 small leagues skipped, <8 teams on Wikipedia).
