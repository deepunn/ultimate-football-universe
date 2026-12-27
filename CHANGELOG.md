# CHANGELOG

## Unreleased (local working tree, uncommitted — 2026-12-26)

**Status:** agent work in progress; local changes are **not committed/pushed**. Latest pushed baseline on `main`: `18028b2` (`Test and document stoppage-time support`).

**Last verified tests (local, 2026-12-26, before/around latest local changes):** core **1041 passed, 0 failed** (`tests/run_tests.gd`); UI **217 passed, 0 failed** (`tests/test_ui.gd`). Not re-run in this docs-only pass.

### Local uncommitted stoppage/polish work (uncommitted)
- Stoppage-time / match-flow polish and related UI/engine/test updates exist in the working tree (see `git status`); not claimed as a clean pushed batch.
- Docs refreshed to reflect honest current state (this pass).

### Pushed baseline context (`18028b2` / recent pushed commits)
- Deterministic stoppage-time simulation support landed (`a27dd76`, tests/docs `18028b2`): added minutes after halves, extra stoppage ticks simulated, 45+/90+ clock support, timeline/display mapping and half-flow fixes as recorded in tests/docs.
- Live match control API: `Career.apply_live_changes()`, `start_second_half()`, `finalize_match()`, `replay_second_half()` plus App wrappers; deterministic re-simulation of the current half from RNG snapshots.
- Match 2.5D: real 90-minute clock (1x = 5400s), timeline sync, key-event/goal overlays, camera modes, wheel/pinch zoom, procedural player looks/action animations.
- Match UI: touchline buttons, own-XI strip, player action sheet, tactics modal, HT/FT panels.
- Real-world DB rebuilt in prior batch: 124 countries, 166 leagues, 2,517 clubs, 62,915 players (57,889 real, 5,026 generated fillers). Pipeline hardened (squad cap, GK guarantee, dedupe, country-code fixes).
- 124 country flags mapped 1:1 to DB country codes (including `nca` for Nicaragua). Licensed Wikimedia Commons portraits recorded with attribution.

### Known gaps (honest)
- Real-device Android test/export not run in this environment; CI/device smoke still required.
- Cup knockout extra time / penalties not simulated in positional match flow (stat cup resolves draws by pens, but no extra-time play).
- Real-data target **158/298/4393 not reached** (current 124/166/2517; no fabricated data).
- Full Turkish localization and on-device visual polish still incomplete.

## v1.2.4 (pushed)
- UI localization polish and match/day UX.

## v1.2.3 (pushed)
- TR language toggle and licensed player portraits.

## v1.2.2 (pushed)
- Watchable match speed, day advance, press-room and menu polish.
