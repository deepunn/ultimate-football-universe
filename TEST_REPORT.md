# TEST REPORT

Date: 2026-12-26 (local headless runs, Linux/PRoot environment).

## Commands run

```bash
cd godot
export GODOT_SILENCE_ROOT_WARNING=1
timeout 1800 godot --headless --path . --script res://tests/run_tests.gd
timeout 900  godot --headless --path . --script res://tests/test_ui.gd
```

Parse checks were also run during development for touched scripts (`--check-only`): `match_2d.gd`, `match_screen.gd`, `app.gd`, `i18n.gd`, `career.gd`, `positional_match.gd`, `team_talk.gd`, `test_ui.gd`.

## Results

| Suite | Result | Notes |
|---|---:|---|
| Core (`tests/run_tests.gd`) | **967 passed, 0 failed** (1221760 ms) | Includes DB generation/load/save smoke, career, match engine, live match API, transfers, training, finance, youth, etc. |
| UI (`tests/test_ui.gd`) | **216 passed, 0 failed** | Includes new-career flow, career tabs, match screen, live touchline buttons, XI strip action sheet, live talk/sub/tactics, halftime flow, second-half live change, full-time panel/finalization, settings/colour/audio checks. |

## Fixes made during verification

- Fixed GDScript parse error in `test_ui.gd` (`sc_live` typed as `Vector2i`).
- Fixed Match2D `_ellipse` polygon triangulation runtime errors on tiny radii by falling back to `draw_circle` for small radii.
- Fixed HT goalkeeper-rule notice to return English text in EN mode (test expects "goalkeeper" in notice).

## What was verified

- Real DB loads and saves: 124 countries / 166 leagues / 2,517 clubs / 62,915 players; compact save round-trip (probe; not committed).
- Match screen shows 2.5D live match, real-time 1x clock constant (`90/5400`), pause/resume, speed cycle 0.5x/1x/2x/4x, wheel zoom, top-right touchline buttons, own-XI strip (11 chips).
- Live call-out creates a real `talk` event; live formation/pressing change applies; live outfield substitution is recorded and updates XI/bench.
- Half-time panel pauses at 45', allows talk/formation/tactics/sub selection with GK rule validation, starts second half without committing round.
- Second-half live change re-simulates current half and keeps scoreboard in sync.
- Full-time finalizes match once, shows full-time panel with assessment/next match/key events/stats, then Continue autosaves and returns to career.

## Not verified / blocked

- **Android export / APK install / physical device behaviour:** not run. Local export crashes under PRoot; no physical Android device attached.
- **CI Android workflow:** not run by this local session (push required).
- **On-device performance/FPS/thermal/memory:** not measured.
- **Visual correctness on real phone/tablet aspect ratios:** only headless state checks; screenshots not recaptured for the redesigned match UI.
- **Stoppage time / extra time:** not implemented (by design gap), therefore not tested.
