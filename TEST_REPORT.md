# TEST REPORT

Date: 2026-12-26 (local headless runs, Linux/PRoot environment). **Agent work in progress; local uncommitted stoppage/polish work exists.**

## Commands run

```bash
cd godot
export GODOT_SILENCE_ROOT_WARNING=1
timeout 1800 godot --headless --path . --script res://tests/run_tests.gd
timeout 900  godot --headless --path . --script res://tests/test_ui.gd
```

## Results (last verified, before/around latest local changes)

| Suite | Result | Notes |
|---|---:|---|
| Core (`tests/run_tests.gd`) | **1041 passed, 0 failed** | Includes DB generation/load/save smoke, career, match engine, live match API, stoppage-time checks, transfers, training, finance, youth, etc. |
| UI (`tests/test_ui.gd`) | **217 passed, 0 failed** | Includes new-career flow, career tabs, match screen, live touchline buttons, XI strip action sheet, live talk/sub/tactics, halftime flow, second-half live change, full-time panel/finalization, settings/colour/audio checks. |

These counts were last verified locally; they were **not re-run in this docs-only pass**. Working tree has uncommitted stoppage/polish changes (see `git status`).

## What was verified (by those passing runs / current baseline)

- Stoppage-time simulation support (pushed baseline `18028b2` includes tests/docs): deterministic added minutes after halves, extra stoppage ticks simulated, 45+/90+ clock support, timeline/display mapping and half-flow fixes.
- Real DB loads/saves baseline: 124 countries / 166 leagues / 2,517 clubs / 62,915 players (compact save round-trip probe; not committed).
- Match screen live flow: 2.5D match, real-time 1x clock constant (`90/5400`), pause/resume, speed cycle, wheel zoom, touchline buttons, own-XI strip.
- Live call-out creates a real `talk` event; live formation/pressing change applies; live outfield substitution recorded and updates XI/bench.
- Half-time panel pauses at stoppage-end/45+ flow, allows talk/formation/tactics/sub selection with GK rule validation, starts second half without committing round.
- Second-half live change re-simulates current half and keeps scoreboard in sync.
- Full-time finalizes match once, shows full-time panel, then Continue autosaves and returns to career.

## Not verified / blocked

- **Android export / APK install / physical device behaviour:** not run. Local export crashes under PRoot; no physical Android device attached.
- **CI Android workflow:** not confirmed by this local docs pass (push/CI required).
- **On-device performance/FPS/thermal/memory:** not measured.
- **Visual correctness on real phone/tablet aspect ratios:** only headless state checks; screenshots not recaptured.
- **Cup knockout extra time / penalties in positional flow:** not simulated (gap), therefore not tested as full ET/pen shootout match flow.
