# PROJECT STATUS

- **Phase:** 30 - Confederation architecture for continental competitions (per-confederation competition sets, no cross-confederation entries, adaptive field sizes, shared calendar) on top of the continental quality pass, mod manager, database editor, continental club competitions, the long-career integration test, match engine deepening 2, the engine correctness pass, national cup, phone-width layout, procedural audio, colour modes, set-piece variety, commentary variety, loans/free agents, goal replays, promotion/relegation, weather, in-match injuries, interactive half-time management, red-card carry-over, boardroom/facilities/player talks, media/press conferences, transfer windows/scouting/youth, match depth, 2D broadcast presentation, smartphone, training and finances
- **Date:** 2026-12-23
- **Engine:** Godot 4.8 + GDScript (final decision, see ADR-004)
- **Version:** 0.30.0 (versionCode 30, unreleased)
- **Remote:** https://github.com/deepunn/ultimate-football-universe (public)

## Milestones

- [x] Environment probed (Android 16 tablet, MT6789 Mali GPU, GLES 3.2, Debian 13 PRoot)
- [x] Kotlin prototype built (first APK) - preserved as legacy at tag `kotlin-prototype-checkpoint`
- [x] Godot 4.8 stable verified running locally (official Linux arm64 build)
- [x] Godot editor verified NOT runnable under PRoot (real blocker, ADR-004)
- [x] GDScript execution verified locally (`--headless --script`)
- [x] GitHub repository connected (token auth, push verified)
- [x] GitHub Actions pipeline verified: Godot APK built, signed, arm64-verified
- [x] v0.2.0 vertical slice: fictional world, career loop, match engine, 3D match, saves, tactics, transfers, 82+42 tests, published GitHub Release
- [x] Real football world database collected from Wikipedia (39 countries, 53 leagues, 920 clubs, 23,753 players) with a reproducible Python pipeline in `tools/`
- [x] Playable real world in engine (`WorldGenerator.generate_real`): real names, squads, ages, stadiums, cities, kit colours; deterministic attributes/values/finances
- [x] Compact binary saves for the real world (~1 MB instead of ~26 MB), gzip + SHA-256 + backup fallback, legacy saves still load
- [x] AI managers: formation/tactics selection, in-match adaptation, AI-to-AI transfer windows, academy intake, weekly refresh
- [x] 3D match presentation rebuilt: stadium bowl, crowd, floodlights, ad boards, goal nets, player figures with limbs, ball shadow, broadcast camera, goal celebrations
- [x] Real world wired into new career, menu, dashboard and save/load flow
- [x] In-game phone with working apps (messages, news, bank, calendar, contacts, social, table, settings)
- [x] Weekly training system with focus areas, development, fitness, injuries and reports
- [x] Club and personal finances with a weekly ledger and history
- [x] Settings/credits screen and expanded main menu
- [x] Player match ratings, man of the match, ratings panel, substitutions and in-match AI management (formations/tactics/subs at half time and during the half)
- [x] Transfer windows, negotiated bids (counter offers, wage demands), scouting reports and a youth academy with promote/release and weekly development
- [x] Pre-match press conferences with real effects on morale/fans/board/reputation, board season expectations with on-track status and an end-of-season objective review
- [x] Boardroom: funding requests with board-confidence approval, club facility upgrades (training, youth, medical, stadium) with real simulation effects, boardroom log
- [x] Player conversations: praise/encourage/warn/playing-time promise/transfer-request talks with relationship scores, weekly promise tracking, transfer requests and news
- [x] Interactive half time in the live 2D/3D match: team talks with previews, substitutions (GK rule, max 5, undo), formation and mentality/pressing/passing-risk changes
- [x] Red-card carry-over fix: sent-off players stay off in the second half and cannot be substituted
- [x] Real set pieces: corner routines with box arrangement, free kicks with a dedicated taker and wall, penalty events with shot/xG
- [x] Deterministic weather (8 conditions) with real match modifiers, HUD conditions and a 2D rain/snow/fog overlay
- [x] In-match injuries with recovery days, half-time AI replacement and INJURED rows for the manager
- [x] Promotion/relegation between divisions at every season rollover, with the manager's league following the club
- [x] Persistent settings and accessibility: UI/text scale, reduced motion, applied at boot
- [x] Slow-motion goal replay in the 2D and 3D match views with score-aware goal commentary
- [x] Loans: take a player from another club until the end of the season (no fee, borrowing club covers the wage, squad/wage/parent-club rules), LOAN button + status in the squad/profile, loan state saved on the career and returned automatically at the season rollover
- [x] Free agents: career-level pool of unattached players fed by contract expiry at rollover and generated players, wage-only signings (no window needed), AI clubs sign from the pool too, pool persists in saves with old-save defaults
- [x] Varied broadcast commentary (shared deterministic module) in the 2D and 3D match views
- [x] Set-piece variety: short corners, indirect free-kick lay-offs and penalty rebounds (plus event markers), with the scripted red-card test seed refreshed
- [x] Colour modes: default, colour-blind safe (blue/orange) and high-contrast palettes applied at runtime from the persisted setting
- [x] Procedural audio: synthesised whistle/kick/cheer effects and looping crowd ambience during matches, with a persisted volume setting
- [x] Phone-width layout pass: responsive breakpoints, collapsible career sidebar, adaptive margins, stacked menu/settings columns and reduced squad columns
- [x] National cup competition for the user's country: knockout rounds interleaved with the league, played user ties, penalty shootouts, prize money and cup history
- [x] Engine correctness pass: tempo/width effective in the positional engine, ball-aware offside, opponent-club injury recovery, consistent training attributes, compact-save id-gap safety
- [x] Match-engine deepening pass 1: passing model and receiver behaviour, open-man decisions, corners from parries/deflections, foul/penalty balance, xG calibration, interceptions stat
- [x] Match-engine deepening pass 2: off-ball drift into space, role-weighted shot decisions, self-healing scenario tests
- [x] Long-career integration test: two full seasons keep the world consistent, archive cups, bound the free-agent pool, return loans and roundtrip saves
- [x] Automated tests: 513 core checks + 153 UI flow checks, all headless (run in CI before export)
- [x] Positional match simulation: 22 agents, ball physics, passing/shooting/tackling/fouls/cards/penalties/offside/GK, tactics influence, stamina; halves with swapped roles for symmetry
- [x] 3D match driven by the simulation timeline (player positions and ball path), not a scripted animation
- [x] Match loading screen; timeline stripped from saves
- [x] Professional 2D broadcast match view (default) with player figures, numbers, run cycles, five camera modes; 3D kept as a toggle
- [ ] Godot APK installed and launched on device (user action pending)
- [ ] Live in-play management, cup competitions, editor, skeletal animation (see FEATURE_COMPLETION_MATRIX.md)

## Honest scope statement

The original master prompt describes a studio-scale football life sim (158 countries, 298 leagues, 4,393 clubs, realistic 3D match, life simulation, media, in-game phone, editor...). The project now has a real-world database with 39 countries / 53 leagues / 920 clubs / 23,753 players, a working career loop, AI managers, a deterministic match engine, compact saves, a stadium-level 3D presentation, a 2D broadcast view, transfer/loan/free-agent/scouting/youth/media/boardroom/player-talk systems and a working phone. It is still not that full studio product: live in-play management, more set-piece variety, cup competitions, editor, audio, colour-blind accessibility and the remaining depth are tracked honestly in `FEATURE_COMPLETION_MATRIX.md` and `UFU_FEATURE_MATRIX.md`.
