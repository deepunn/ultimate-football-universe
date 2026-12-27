# PROJECT STATUS

- **Phase:** 112 - Stoppage-time / 2.5D match-flow polish (local uncommitted work in progress)
- **Date:** 2026-12-26
- **Engine:** Godot 4.8 + GDScript (final decision, see ADR-004)
- **Version:** 1.2.5 (versionCode 125 in project/export settings)
- **Remote:** https://github.com/deepunn/ultimate-football-universe (public)
- **Latest pushed baseline:** `18028b2` (`Test and document stoppage-time support`) on `main`
- **Latest local verified run (before/around latest local changes):** **1041 core + 217 UI tests passed** (headless). Not re-run in this docs-only pass.
- **Working tree:** local uncommitted stoppage/polish work exists; agent work in progress. See `git status`.

## Current local uncommitted work (not pushed)

- Stoppage-time + 2.5D match-flow bugfix/polish pass is present in the working tree but **uncommitted** (user-requested no commit). Agent work is in progress.
- Known local changes (see `git status`): match/engine/UI/script/test/doc updates including `positional_match.gd`, `career.gd`, `match_2d.gd`, `match_screen.gd`, `run_tests.gd`, UI screens, and docs.
- Last verified local test run before/around latest local changes: **1041 core + 217 UI passed, 0 failed**. Not re-run in this docs-only pass.

## Pushed baseline / recent landed context (`18028b2` and prior)

- Deterministic stoppage-time simulation landed in pushed baseline (`a27dd76` + `18028b2` tests/docs): added minutes after each half, extra stoppage ticks simulated, 45+/90+ clock support, timeline/display-minute mapping, halftime/second-half flow fixes.
- Rebuilt real-world DB: **124 countries / 166 leagues / 2,517 clubs / 62,915 players** (57,889 real, 5,026 generated fillers; 2,221 clubs with real squads; 296 filled/short squads; 17,296 DOB ages from Wikidata; every club has GK; squad sizes 16-30; 8+ teams per league). `world_real.json` 3.1 MB compact.
- Data pipeline fixes: `build_realdata.py`/`realdata_lib.py`/`resolve_leagues.py` (squad cap 30, GK guarantee, duplicate-name dedupe, country/league mapping fixes incl. Nicaragua `NCA` vs Northern Ireland `NI`); `tools/leagues_extended.json` refreshed (180 candidate entries).
- Live match API (Career + App): `begin_match`, `replay_first_half`, `apply_live_changes`, `start_second_half` (no matchday commit), `replay_second_half`, `finalize_match`, backward-compatible `finish_match`. RNG-snapshot re-simulation of the current half only; world/matchday committed once at full-time finalisation.
- 2.5D match/UI: real 90-minute clock at 1x (5400 real seconds), speed/pause/skip, camera modes, zoom, touchline actions (tactics/shout/sub), HT/FT panels, own-XI strip.
- Assets: 124 country flags (1:1 with DB country codes); 13 licensed Wikimedia Commons portraits recorded (CC BY / CC BY-SA) in `docs/commons_photo_attribution.tsv`; no AI faces mixed with real photos; club crests remain procedural.

## Honest limits / not done

- **Real-data target not met:** 124/166/2,517 vs target 158/298/4,393. Missing leagues/clubs were not fabricated.
- **Stoppage time is simulated in baseline/local work:** deterministic added minutes / 45+/90+ support exists. However, **cup knockout extra time / penalty shootout flow is not simulated in positional match flow** (stat cup resolves draws by pens, but no extra-time play).
- **Android physical-device verification unavailable:** local Android export crashes under PRoot; no device attached. CI Android workflow is the build path; device QA must be reported separately.
- **2.5D art is procedural/stylised, not a full skeletal sprite production pipeline.** Animations are real but programmatic.
- **Portrait coverage is 13 licensed photos**; most players have no real photo and use non-photographic UI treatment.
- **Some UI copy remains English-only** (parts of half-time descriptive text/labels were localized, but full TR coverage is not complete across all career screens).

## Milestones (retained)

- [x] Godot 4.8 / GDScript vertical slice, CI Android build, saves, real-world DB pipeline, career loop, AI managers, match simulation, 2D/2.5D match view.
- [x] Live in-match interventions (subs/tactics/shouts) wired to actual simulation.
- [x] Real 90-minute match clock (1x = 90 real minutes) with speed/pause/skip.
- [x] Licensed asset records for bundled portraits/flags/fonts.
- [x] Deterministic stoppage time / 45+/90+ clock support in match simulation (baseline + local polish; local changes uncommitted).
- [ ] Physical Android device install/launch/smoke test (blocked/unavailable here).
- [ ] Full 158/298/4,393 playable real-world coverage.
- [ ] Extra time / penalty shootout flow for knockout positional matches.
