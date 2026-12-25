# TEST STATUS

## 2026-12-25 - v1.1.0 work (living match, living world, living stadium)

| Test | Command | Result |
|---|---|---|
| Core tests (906 checks: adds audio-library checks for all 14 cues/loops/aliases/fallback, transfer-realism checks for bonuses/installments/exchanges/bidding wars/save roundtrip, player-realism checks for confidence/leadership/captain/relationships/chemistry/post-match/weekly dynamics/compact save, plus the match-engine tactical AI + fatigue + pressing + marking checks) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 906/906** (384091 ms) |
| UI smoke test (177 checks: adds menu hero-key-art backdrop + theme music wiring, UI click sound player initialisation, and procedural ClubCrest rendering in the career shell on top of the existing 173 flow checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 177/177** |
| Android debug export (local, arm64, launcher icons + raw assets) | `godot --headless --path godot --export-debug "Android" build/ufu-debug.apk` | Local export crashes with the known PRoot editor segfault (libc free, same as `--import`); deferred to CI Android Build workflow (runs on push) |
| Screenshots (27 career/menu screens + 2D/3D match captures + night-stadium hero art) | `xvfb-run ... res://tests/_shot.gd`, `_shot_2d.gd`, `_shot_3d.gd` | refreshed in `docs/screenshots/` |

## 2026-12-23 - v0.80.0 work (backroom staff)

| Test | Command | Result |
|---|---|---|
| Core tests (709 checks: adds staff pool determinism, hiring rules, wage bill, real effects, physio recovery, save roundtrip and old-save defaults; coach-review stance directions; incident-aware split-match appearance check) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 709/709** (~254 s) |
| UI smoke test (172 checks: adds the Staff tab render, hire and dismiss flows) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 172/172** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.60.0 work (research + engine calibration)

| Test | Command | Result |
|---|---|---|
| Core tests (674 checks: adds the calibration batch bounds, psychology neutrality/monotonicity/bounds, marking duties by possession, depleted-club emergency cover; re-pins pressing and pass completion; the engine now holds all nine real-football calibration lines in band over 20 matches) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 674/674** (~236 s) |
| UI smoke test (167 checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 167/167** |
| Match calibration harness (developer tool) | `godot --headless --path godot --script res://tests/_measure_match.gd` | 9/9 lines in band (seed 2026, 20 matches) |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.40.0 work (measured tactical engine effects)

| Test | Command | Result |
|---|---|---|
| Core tests (654 checks: adds paired-match proofs that high pressing wins more tackles (60 -> 92) and commits at least as many fouls, and that high tempo moves the ball more; half-time scenario checks made incident-aware) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 654/654** (~192 s) |
| UI smoke test (167 checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 167/167** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.35.0 work (realistic qualification)

| Test | Command | Result |
|---|---|---|
| Core tests (655 checks: adds country slot totals, guaranteed slot, coefficient ordering, country rank, licensing, coefficient persistence and rollover accumulation) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 655/655** (~144 s) |
| UI smoke test (167 checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 167/167** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.30.0 work (confederations)

| Test | Command | Result |
|---|---|---|
| Core tests (648 checks: adds confederation membership of every entrant, no cross-confederation entries, per-confederation competition counts, empty confederations skipped, cup winner in the right confederation, real world spanning several confederations) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 648/648** (~150 s) |
| UI smoke test (167 checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 167/167** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.29.0 work (continental quality)

| Test | Command | Result |
|---|---|---|
| Core tests (647 checks: adds two-legged ties, aggregate, away-goals on/off, single-match final, head-to-head tiebreakers, v1->v2 migration and calendar reliability - one matchday per week, league waits, weekly systems exactly once) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 647/647** (~142 s) |
| UI smoke test (167 checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 167/167** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.28.0 work (mod manager)

| Test | Command | Result |
|---|---|---|
| Core tests (599 checks: adds mod scanning/metadata, manifest validation errors, enabled persistence, database/kit/logo application, pre-apply backup, conflict detection and winner, disable reverts, backup restore, broken mods skipped, user layer priority, shipped database untouched) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 599/599** (~144 s) |
| UI smoke test (167 checks: adds the mods panel listing, apply through the UI, summary notice and disable revert) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 167/167** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.27.0 work (database editor)

| Test | Command | Result |
|---|---|---|
| Core tests (578 checks: adds editor edits for players/clubs/leagues/stadiums/kits, attribute edits with overall recompute, validation rejects, field/full revert, JSON + file roundtrip, fresh-world apply, save re-apply and real-save override survival) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 578/578** (~140 s) |
| UI smoke test (163 checks: adds the editor tab render, select + form, apply, validation notice, export/import and revert all) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 163/163** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.26.0 work (continental competitions)

| Test | Command | Result |
|---|---|---|
| Core tests (544 checks: adds continental field/qualification order, cup-winner entry, group integrity, knockout seeding, full-season winner, determinism, played continental week, prize tracking, save/load + old-save seeding, rollover archive; long-career archiving/roundtrip checks) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 544/544** (~140 s) |
| UI smoke test (154 checks: adds the continental panel on the table tab; final-round continental interference removed) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 154/154** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.25.0 work (long-career integration test)

| Test | Command | Result |
|---|---|---|
| Core tests (513 checks: two full seasons with cups, free agents, loans and save/load roundtrips after each season) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 513/513** (~139 s) |
| UI smoke test (153 checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 153/153** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.24.0 work (match engine deepening 2)

| Test | Command | Result |
|---|---|---|
| Core tests (497 checks: off-ball/role changes plus robust red-card/injury scenarios) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 497/497** (~132 s) |
| UI smoke test (153 checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 153/153** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.23.0 work (match engine deepening 1)

| Test | Command | Result |
|---|---|---|
| Core tests (483 checks: adds pass-completion/corner/foul/penalty-share/xG calibration guards and xG distance monotonicity; refreshed scripted red-card/injury seeds) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 483/483** (~107 s) |
| UI smoke test (153 checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 153/153** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.22.0 work (engine correctness pass)

| Test | Command | Result |
|---|---|---|
| Core tests (473 checks: adds tempo/width effectiveness, ball-aware offside, opponent injury recovery, training attribute validity, compact-save id-gap roundtrip) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 473/473** (~97 s) |
| UI smoke test (153 checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 153/153** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.21.0 work (national cup)

| Test | Command | Result |
|---|---|---|
| Core tests (457 checks: adds cup bracket/winner, cup week without league advance, prize, knockout, shootout, next_match, save/load, old-save seeding, rollover) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 457/457** (~83 s) |
| UI smoke test (153 checks: adds the cup panel on the table tab; final-round cup interference removed) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 153/153** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.20.0 work (mobile narrow-layout pass)

| Test | Command | Result |
|---|---|---|
| Core tests (438 checks) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 438/438** (~81 s) |
| UI smoke test (152 checks: adds breakpoint mapping, sidebar collapse/NAV/restore, phone squad columns and the settings persistence checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 152/152** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.19.0 work (procedural audio)

| Test | Command | Result |
|---|---|---|
| Core tests (438 checks: adds sound synthesis format/audibility/determinism, loop flags, audio-volume clamping) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 438/438** (~80 s) |
| UI smoke test (145 checks: adds match audio setup and volume mute/restore from settings) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 145/145** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.18.0 work (colour modes / accessibility)

| Test | Command | Result |
|---|---|---|
| Core tests (421 checks: adds colour-mode roundtrip/clamping, palette contrast and colour-blind invariants) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 421/421** (~81 s) |
| UI smoke test (142 checks: adds colour-blind/high-contrast application, persistence and restore from the settings screen) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 142/142** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.17.0 work (set-piece variety)

| Test | Command | Result |
|---|---|---|
| Core tests (416 checks: adds short corners, indirect free kicks and penalty rebound/gather invariants; refreshed red-card scenario seed) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 416/416** (~81 s) |
| UI smoke test (137 checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 137/137** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.16.0 work (commentary variety)

| Test | Command | Result |
|---|---|---|
| Core tests (407 checks: adds commentary determinism, player naming, phrasing variety, goal score line, all kinds, fallback) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 407/407** (~73 s) |
| UI smoke test (137 checks: adds the commentary ticker check in the live match) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 137/137** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.15.0 work (loans and free agents)

| Test | Command | Result |
|---|---|---|
| Core tests (401 checks: adds free-agent pool seeding/roundtrip, wage-only signing, no duplication, loan rules and save/load, contract-expiry policy, loan return at rollover) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 401/401** (~73 s) |
| UI smoke test (136 checks: adds free-agent signing outside the window, LOAN with squad/profile status, loan blocked outside the window, loan persistence and return) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 136/136** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.14.0 work (goal replay)

| Test | Command | Result |
|---|---|---|
| Core tests (372 checks) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 372/372** (~71 s) |
| UI smoke test (121 checks: adds replay button availability and replay start) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 121/121** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.13.0 work (accessibility, persistent settings)

| Test | Command | Result |
|---|---|---|
| Core tests (372 checks: previous areas plus settings defaults/roundtrip/clamping) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 372/372** (~71 s) |
| UI smoke test (119 checks) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 119/119** |
| Local rendered visual check | `xvfb-run ... res://tests/_shot.gd` | PASS: 27 screenshots incl. the accessibility panel |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.12.0 work (promotion/relegation)

| Test | Command | Result |
|---|---|---|
| Core tests (369 checks: previous areas plus promotion/relegation swaps, sizes, union across a real rollover, user league follows the club) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 369/369** (~72 s) |
| UI smoke test (119 checks: full career flow incl. next season) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 119/119** |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.11.0 work (set pieces, weather, in-match injuries)

| Test | Command | Result |
|---|---|---|
| Core tests (360 checks: previous areas plus set-piece invariants, weather determinism/effects, injury minutes/half-time replacement/recovery) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 360/360** (~70 s) |
| UI smoke test (119 checks: full career flow incl. interactive half time) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 119/119** |
| Local rendered visual check | `xvfb-run -a -s "-screen 0 1280x800x24" godot --path godot --rendering-driver opengl3 --script res://tests/_shot.gd` | PASS: 27 screenshots incl. weather overlay |
| 3D match visual check | `... --script res://tests/_shot_match.gd` | PASS: 5 shots |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.10.0 work (interactive half-time management, red-card carry-over)

| Test | Command | Result |
|---|---|---|
| Core tests (321 checks: previous areas plus half-time talks/effects, split-match equivalence, formation/tactics changes, career begin/finish, red-card carry-over) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 321/321** (~48 s) |
| UI smoke test (119 checks: previous flow plus half-time halt at 45, panel, talk, formation, tactics, GK rule, GK-for-GK + undo, outfield sub, second half) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 119/119** |
| Local rendered visual check | `xvfb-run -a -s "-screen 0 1280x800x24" godot --path godot --rendering-driver opengl3 --script res://tests/_shot.gd` | PASS: 26 screenshots incl. half time, half-time plan, second half |
| 3D match visual check | `... --script res://tests/_shot_match.gd` | PASS: 5 shots incl. 3D half time |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-23 - v0.9.0 work (boardroom, facilities, player talks)

| Test | Command | Result |
|---|---|---|
| Core tests (266 checks: RNG, world gen, real world, match engine, positional match, match depth, league sim, career, saves, season rollover, tactics, transfers, windows/negotiation/scouting/youth, media/press/board expectations, boardroom funding/facilities/effects, player talks/promises/transfer requests, AI manager, training, finances, bye weeks) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 266/266** (~32 s) |
| UI smoke test (97 checks: boot, new career, dashboard, squad, player, player talk, boardroom (funds request, cooldown, facility upgrade), tactics, transfers, youth, media, training, finances, phone apps, social, table, 2D/3D match, camera, ratings, MOTM, skip, autosave, load, next season) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 97/97** |
| Local rendered visual check | `xvfb-run -a -s "-screen 0 1280x800x24" godot --path godot --rendering-driver opengl3 --script res://tests/_shot.gd` | PASS: 23 screenshots incl. boardroom, funding approval, player talk |
| Godot APK build (CI) | GitHub Actions `build-apk` | Runs on push/tag; latest published release v0.5.0 |
| Godot APK install/launch on device | - | PENDING (user action) |

## 2026-12-22 - v0.5.0 (2D broadcast, phone, training, finances)

| Test | Command | Result |
|---|---|---|
| Core tests (205 checks at v0.8.0; now 266) | `godot --headless --path godot --script res://tests/run_tests.gd` | **PASS 205/205** (~31 s) |
| UI smoke test (85 checks at v0.8.0; now 97) | `godot --headless --path godot --script res://tests/test_ui.gd` | **PASS 85/85** |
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
