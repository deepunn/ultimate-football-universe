# PROJECT STATUS

- **Phase:** 2 - Playable core loop (Godot 4.8 vertical slice: world, career, match engine, 3D match, saves)
- **Date:** 2026-12-22
- **Engine:** Godot 4.8 + GDScript (final decision, see ADR-004)
- **Version:** 0.2.0 (versionCode 2)
- **Remote:** https://github.com/deepunn/ultimate-football-universe (public)

## Milestones

- [x] Environment probed (Android 16 tablet, MT6789 Mali GPU, GLES 3.2, Debian 13 PRoot)
- [x] Kotlin prototype built (first APK) - preserved as legacy at tag `kotlin-prototype-checkpoint`
- [x] Godot 4.8 stable verified running locally (official Linux arm64 build)
- [x] Godot editor verified NOT runnable under PRoot (real blocker, ADR-004)
- [x] GDScript execution verified locally (`--headless --script`)
- [x] GitHub repository connected (token auth, push verified)
- [x] **GitHub Actions pipeline verified: Godot APK built, signed, arm64-verified** (run 51114341990, 51115108658)
- [x] Core data layer: deterministic RNG, players (attributes, positions, value, wage, contracts), clubs (formations, tactics, best XI), leagues (fixtures, table), world
- [x] World generator: 6 countries, 12 leagues, 192 clubs, 4,608 players, full double round-robin fixtures (~0.6 s)
- [x] Deterministic match engine: team ratings, tactics modifiers, xG, chances, goals, scorers, assists, cards, possession/passing stats, player stats and fitness
- [x] League simulation: round simulation, standings, season rollover (aging, growth/decline, contracts, new fixtures)
- [x] Career layer: manager, club, calendar, news feed, board/fan confidence, personal bank, season archive
- [x] Save system: 8 JSON slots under `user://saves`, SHA-256 checksum, automatic backup + fallback, metadata, corruption detection
- [x] UI: main menu, new career (country/league/club picker), career shell (dashboard, squad, player profile, tactics, transfers, league table), match screen
- [x] Tactics screen: 4 formations + projected XI + 5 instruction sliders wired to match engine multipliers and pass accuracy
- [x] Transfer market v1: buy/sell players with asking price, budget, wage-budget and squad-size rules; persisted in saves
- [x] Local rendered visual verification (Xvfb + OpenGL3) of all 10 screens including live 3D match and full-time stats
- [x] CI run 51119239059 (c83c24e) success: tests ran before export; APK 0.2.0 verified with stable debug keystore (CN=UFU Debug)
- [x] 3D match presentation: pitch, lines, goals, 22 animated players, ball, event timeline (goals/saves/cards), scoreboard, skip, stats
- [x] Automated tests: 82 core checks + 42 UI flow checks, all headless (run in CI before export)
- [x] CI: tests -> export -> verify -> artifact; stable debug keystore; tag-triggered GitHub Release job
- [ ] Godot APK installed and launched on device (user action pending)
- [ ] Training, finances, media, editor, audio, expanded world (see FEATURE_COMPLETION_MATRIX.md)

## Honest scope statement

The original master prompt describes a studio-scale football life sim (158 countries, 298 leagues, 4,393 clubs, realistic 3D match, life simulation, media, in-game phone, editor...). That is NOT what exists yet. What exists is a verified, tested vertical slice: fictional 6-country world, career mode, deterministic simulation, stylized 3D match, saves. Progress continues in verified increments, each checkpointed in git.
