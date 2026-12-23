# TEST STATUS

## 2026-12-22 - v0.5.0 (2D broadcast, phone, training, finances)

| Test | Command | Result |
|---|---|---|
| Core tests (205 checks: RNG, world gen, real world, match engine, positional match, match depth (ratings, MOTM, subs, in-match AI), league sim, career, saves, season rollover, tactics, transfers, transfer windows/negotiation/scouting/youth academy, media/press conferences/board expectations, AI manager, training, finances, bye weeks) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 205/205** (~31 s) |
| UI smoke test (85 checks: boot, new career, dashboard, squad, player, tactics (incl. auto-subs toggle), transfers (buy/sell, bid panel, closed window, scouting), youth academy (promote/release), media tab (press conference + history), training, finances, phone apps, social, table, 2D/3D match, camera, ratings panel, MOTM, skip, autosave, load, next season) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 85/85** |
| Project boot (main scene) | `godot --headless --path godot --quit-after 3` | PASS, no errors |
| Local rendered visual check | `xvfb-run -a godot --path godot --rendering-driver opengl3 --script res://tests/_shot.gd` | PASS: menu, new career, dashboard, squad, player, table, tactics, transfers, live match, full time |
| 3D match visual review | `_shot_match.gd` at four timeline points | PASS: stadium, crowd, pitch lines, player figures with shadows, nets, celebration camera |
| Godot APK build (CI) | GitHub Actions `build-apk` | v0.3.0 run pending |
| Godot APK install/launch on device | - | PENDING (user action) |

### Measured numbers (local, arm64 tablet under PRoot)
- Real world build: ~2.1-2.6 s (23,753 players, 53 leagues)
- Matchday (53 leagues): ~1.1 s; preseason AI window: ~1.9 s
- Save: ~1 MB, write ~0.1-0.2 s, load+decompress ~0.05 s, rebuild ~1.3 s
- Positional match: ~1.4 s per match locally, deterministic, ~2.8 goals/match average; statistical engine 60-match average 2.38 goals/match
- See `PERFORMANCE_REPORT.md` for details.

### Notes
- `tests/_shot.gd` / `tests/_shot_match.gd` are developer helper scripts, not part of CI.
- The Kotlin prototype has no automated tests (legacy).
