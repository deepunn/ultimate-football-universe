# PROJECT STATUS

- **Phase:** 111 - Live match / 2.5D / real-DB expansion batch (local, unpushed at time of writing this status)
- **Date:** 2026-12-26
- **Engine:** Godot 4.8 + GDScript (final decision, see ADR-004)
- **Version:** 1.2.4 (versionCode 120 in project/export settings)
- **Remote:** https://github.com/deepunn/ultimate-football-universe (public)
- **Latest pushed baseline:** `ed0a4b2` (v1.2.4) on `main`
- **Latest local verified run:** 967 core + 216 UI tests passed (headless, this batch)

## This batch (local working tree)

- Rebuilt real-world DB: **124 countries / 166 leagues / 2,517 clubs / 62,915 players** (57,889 real, 5,026 generated fillers; 2,221 clubs with real squads; 296 filled/short squads; 17,296 DOB ages from Wikidata; every club has GK; squad sizes 16-30; 8+ teams per league). `world_real.json` 3.1 MB compact.
- Data pipeline fixes: `build_realdata.py`/`realdata_lib.py`/`resolve_leagues.py` (squad cap 30, GK guarantee, duplicate-name dedupe, country/league mapping fixes incl. Nicaragua `NCA` vs Northern Ireland `NI`); `tools/leagues_extended.json` refreshed (180 candidate entries).
- Live match API (Career + App): `begin_match`, `replay_first_half`, `apply_live_changes`, `start_second_half` (no matchday commit), `replay_second_half`, `finalize_match`, backward-compatible `finish_match`. RNG-snapshot re-simulation of the current half only; world/matchday committed once at full-time finalisation.
- Match engine (`positional_match.gd`): live tactical changes/subs/talk events in plans, stamina export, deterministic half replay support, `apply_world_result`/`defer_world` path, merge keeps HT subs/events/ratings/timeline.
- 2.5D match (`match_2d.gd`): real 90-minute clock at 1x (5400 real seconds), speed 0.5/1/2/4x + pause/resume/skip, event_applied/refresh_result/resume_with APIs, 6 camera modes (broadcast/full/tactical/ball/free/important) with wheel/pinch zoom and clamped pan, key-event/goal toasts, deterministic Taso-style procedural player looks + action animations (pass/shot/header/dive/save/tackle/intercept/control/turn/celebrate/frustration), depth-scaled draw order/shadows.
- Match UI (`match_screen.gd`): top-right scoreboard with adjacent `CHANGE TACTICS` / `SHOUT AT PLAYERS`, bottom own-XI strip with energy/rating chips, player action sheet (call out/substitute) that freezes/resumes clock, tactics modal (formation + 5 levers), live re-sim refresh, half-time panel (talk/formation/subs), full-time summary panel (score/result, assessment, next match, key events, stats, top performers), Continue finalises then exits.
- i18n: EN/TR keys expanded; inline helper is `I18N.tr2(en,tr)` (not `tr`, which collides with Godot `Object.tr`).
- Assets: 124 country flags (1:1 with DB country codes) wired into UI; 13 licensed Wikimedia Commons portraits added/recorded (CC BY / CC BY-SA), per-file attribution in `docs/commons_photo_attribution.tsv`; no AI faces mixed with real photos; club crests remain procedural.
- Docs updated: `ATTRIBUTION.md`, `ASSET_CATALOG.md`, `MATCH_ENGINE_ARCHITECTURE.md`, `VISUAL_STYLE_GUIDE.md`, `UI_UX_AUDIT.md`, `PERFORMANCE_REPORT.md`, `TEST_REPORT.md`, `ROADMAP.md`, `CHANGELOG.md`, `CURRENT_TASK.md`.

## Honest limits / not done

- **Real-data target not met:** 124/166/2,517 vs target 158/298/4,393. Missing leagues/clubs were not fabricated.
- **Stoppage time not simulated:** engine halves are fixed 45:00 (2700 ticks); no 45+/90+ added time, no extra-time/penalty shootout flow in positional knockouts.
- **Android physical-device verification unavailable:** local Android export crashes under PRoot; no device attached. CI Android workflow is the build path; device QA must be reported separately.
- **2.5D art is procedural/stylised, not a full skeletal sprite production pipeline.** Animations are real but programmatic.
- **Portrait coverage is 13 licensed photos**; most players have no real photo and use non-photographic UI treatment.
- **Some UI copy remains English-only** (parts of half-time descriptive text/labels were localized, but full TR coverage is not complete across all career screens).

## Milestones (retained)

- [x] Godot 4.8 / GDScript vertical slice, CI Android build, saves, real-world DB pipeline, career loop, AI managers, match simulation, 2D/2.5D match view.
- [x] Live in-match interventions (subs/tactics/shouts) wired to actual simulation.
- [x] Real 90-minute match clock (1x = 90 real minutes) with speed/pause/skip.
- [x] Licensed asset records for bundled portraits/flags/fonts.
- [ ] Physical Android device install/launch/smoke test (blocked/unavailable here).
- [ ] Full 158/298/4,393 playable real-world coverage.
- [ ] Stoppage time / extra time / penalties for knockout positional matches.
