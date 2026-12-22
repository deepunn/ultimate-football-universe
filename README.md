# Ultimate Football Universe Mobile

A football management + 3D match game for Android, built with **Godot 4.8 + GDScript**.

- **Engine:** Godot 4.8, GL Compatibility renderer (OpenGL ES 3)
- **Platform:** Android (arm64-v8a, minSdk 24, targetSdk 36), package `com.ufu.universe`
- **Build:** GitHub Actions (`.github/workflows/android-build.yml`) -> debug APK artifact; tag `v*` publishes a GitHub Release with the APK + SHA256SUMS
- **Legacy:** the earlier Kotlin/Compose prototype is preserved at tag `kotlin-prototype-checkpoint` (see `app/`)

## Download

See **Releases** on GitHub: https://github.com/deepunn/ultimate-football-universe/releases

Install the APK on an Android device (allow "install unknown apps" for your browser/file manager).

## Screenshots (rendered locally from the real build)

| Menu | New career | Dashboard |
|---|---|---|
| ![Menu](docs/screenshots/01_menu.png) | ![New career](docs/screenshots/02_new_career.png) | ![Dashboard](docs/screenshots/03_dashboard.png) |

| Squad | Tactics | Transfer market |
|---|---|---|
| ![Squad](docs/screenshots/04_squad.png) | ![Tactics](docs/screenshots/09_tactics.png) | ![Transfers](docs/screenshots/10_transfers.png) |

| 3D match (full time) |
|---|
| ![Match](docs/screenshots/08_match_end.png) |

## What works today (v0.2.0 vertical slice)

- **Fictional world generator (deterministic from a seed):** 6 countries (Türkiye, England, Spain, Germany, Italy, France), 12 leagues, 192 clubs, 4,608 players with 30 attributes, positional roles, potential, value, wage, contracts, personality, morale/form/fitness. Real country names, fully fictional clubs and players.
- **New career:** manager name, country, league and club selection with club profile.
- **Career shell:** dashboard (next fixture, league position, squad, budgets, board/fan confidence, manager record, news feed), squad list, player profiles (attribute groups, season/career stats), league table.
- **Tactics:** 4 formations with projected best XI, mentality / pressing / tempo / width / passing risk sliders that directly change match engine multipliers and pass accuracy.
- **Transfer market:** buy players from any club (asking price with key-player / potential / age premiums; budget, wage-budget and squad-size rules) and sell your own players to AI clubs.
- **Match engine:** deterministic, ratings from best XI, tactics, condition; xG, chances, goals, scorers, assists, cards, possession, passing, shots, corners, player stats and fitness. Average ~2.4 goals per match.
- **3D match presentation:** stylized pitch with stripes and lines, goals, 22 animated capsule players, ball, 24-second event timeline (goals, saves, misses, cards), broadcast scoreboard, skip, full-time stats.
- **League simulation:** 16-club double round-robin (30 rounds), all 12 leagues advance each matchday, standings, season rollover with aging, growth/decline, contract countdown and new fixtures.
- **Saves:** 8 slots in `user://saves` as JSON with SHA-256 checksum, automatic backup and fallback on corruption; autosave after every match.

Not yet implemented (see `FEATURE_COMPLETION_MATRIX.md` for honest levels): realistic 3D animation, full master-prompt scale (158 countries etc.), training, finances screens, media/social, youth academy, in-game phone, editor, audio, settings.

## Run and test locally (no editor needed)

```bash
# Core logic tests (82 checks)
godot --headless --path godot --script res://tests/run_tests.gd

# UI flow smoke test (42 checks, headless)
godot --headless --path godot --script res://tests/test_ui.gd

# Rendered screenshots (needs Xvfb + OpenGL3; works under PRoot)
xvfb-run -a -s "-screen 0 1280x800x24" godot --path godot --rendering-driver opengl3 --resolution 1280x800 --script res://tests/_shot.gd
```

The Godot editor cannot run in the tablet's PRoot environment (see ADR-004); APKs are built by CI.

## Documentation map

- `PROJECT_STATUS.md` - phase and progress
- `CURRENT_TASK.md` - what is being worked on right now
- `NEXT_ACTIONS.md` - ordered backlog
- `FEATURE_COMPLETION_MATRIX.md` - per-feature completion levels (0-6)
- `ARCHITECTURE_DECISIONS.md` - decision records (ADR-001..007)
- `BUILD_STATUS.md` / `TEST_STATUS.md` / `APK_RELEASE_HISTORY.md` - verified build, test and release results
- `KNOWN_ISSUES.md` - known problems and workarounds
- `ENVIRONMENT_REPORT.md`, `MOBILE_ENVIRONMENT.md`, `DEVELOPMENT_ARCHITECTURE.md`, `SKILL_INVENTORY.md`, `RESEARCH_LOG.md` - background

## Ground rules

- No fabricated builds, tests, screenshots or features.
- Every feature in the matrix maps to real working code; levels are assigned from verified evidence only.
- The APK is the deliverable; menus without behavior do not count.
