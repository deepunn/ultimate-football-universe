# TEST STATUS

## 2026-12-22 - v0.2.0 vertical slice

| Test | Command | Result |
|---|---|---|
| Core tests (82 checks: RNG, world gen, match engine, league sim, career, saves, season rollover, tactics, transfers) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 82/82** (~4.7 s) |
| UI smoke test (42 checks: boot, new career, dashboard, squad, player, tactics, transfers, table, 3D match, skip, autosave, load, next season) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 42/42** |
| Project boot (new main scene) | `godot --headless --path godot --quit-after 3` | PASS, no errors |
| Local rendered visual check | `xvfb-run -a godot --path godot --rendering-driver opengl3 --resolution 1280x800 --script res://tests/_shot.gd` | PASS: 10 screenshots (menu, new career, dashboard, squad, player, table, tactics, transfers, live match, full time) inspected |
| CI tests | GitHub Actions `Run core tests` + `Run UI smoke test` (run 51119239059, commit c83c24e) | PASS (both steps green, APK exported) |
| Godot APK build (CI) | GitHub Actions run 51114341990 / 51115108658 | PASS (27 MB, arm64-v8a, debug-signed) |
| Godot APK install/launch on device | - | PENDING (user action) |

### Measured numbers (local, arm64 tablet under PRoot)
- World generation (192 clubs, 4,608 players, 12 leagues fixtures): ~600 ms
- Match simulation: deterministic; 60-match average 2.38 goals/match
- Save slot write (full world JSON ~800 KB): ~107 ms
- Load + full career reconstruction: tested, passes

### Notes
- `tests/_shot.gd` is a developer screenshot helper, not part of CI.
- The Kotlin prototype has no automated tests (legacy).
