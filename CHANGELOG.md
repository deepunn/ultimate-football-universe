# CHANGELOG

## Unreleased local batch (2026-12-26, based on v1.2.4)

### Added
- Live match control API: `Career.apply_live_changes()`, `start_second_half()`, `finalize_match()`, `replay_second_half()` plus App wrappers; deterministic re-simulation of the current half from RNG snapshots.
- Match 2.5D: `event_applied` signal, `refresh_result()`, real 90-minute clock (1x = 5400s), key-event/goal toast overlays, camera modes including `important`, wheel/pinch zoom, procedural Taso-style player looks and action animations.
- Match UI: top-right scoreboard with adjacent `CHANGE TACTICS` / `SHOUT AT PLAYERS`, bottom own-XI strip, player action sheet (call out / substitute), tactics modal (formation + mentality/pressing/tempo/width/passing risk), full-time summary panel.
- 124 country flags mapped 1:1 to DB country codes (including `nca` for Nicaragua).
- 2 licensed Wikimedia Commons player portraits (Cristiano Ronaldo, Bruno Fernandes) with TSV attribution records.
- Documentation: `ASSET_CATALOG.md`, `MATCH_ENGINE_ARCHITECTURE.md`, `VISUAL_STYLE_GUIDE.md`, `UI_UX_AUDIT.md`, refreshed `ROADMAP.md`/`PERFORMANCE_REPORT.md`/`PROJECT_STATUS.md`/`TEST_REPORT.md`.

### Changed
- Real-world DB rebuilt: 124 countries, 166 leagues, 2,517 clubs, 62,915 players (was 124/166/2517 in prior local probe; prior pushed baseline documented smaller coverage). Pipeline hardened (squad cap, GK guarantee, dedupe, country-code fixes).
- Match flow: round is committed at full-time finalization; half-time start no longer commits the matchday. Continue exits after autosave.
- `tools/leagues_extended.json` refreshed from resolved league pool (180 entries).
- EN/TR localization expanded for match HUD/panels; `I18N.tr2(en,tr)` added (avoids `Object.tr` name collision).

### Fixed
- Match clock no longer uses the old 150-second presentation limit; 1x is real-time 90-minute pacing.
- Live substitutions/tactics/talks now affect the actual simulation (current-half re-sim) instead of only UI state.
- Small-radius Match2D ellipse drawing no longer emits polygon triangulation errors.
- DB/career consistency for expanded country codes (Nicaragua/Northern Ireland collision).

### Known gaps
- Stoppage time / extra time / knockout penalties not simulated.
- Real-data target (158/298/4393) not reached.
- Android physical-device QA unavailable locally; CI build required.
- Full Turkish localization and on-device visual polish still incomplete.

## v1.2.4 (pushed)
- UI localization polish and match/day UX.

## v1.2.3 (pushed)
- TR language toggle and licensed player portraits.

## v1.2.2 (pushed)
- Watchable match speed, day advance, press-room and menu polish.
