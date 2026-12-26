# PERFORMANCE REPORT

Measured locally on the development environment (Debian 13 PRoot, Godot 4.8 arm64 headless). Earlier tablet numbers are retained below where noted; CI hardware is faster than the local device. Figures are real measurements from the commands described, not projections. The redesigned match UI has not yet been profiled on a physical Android device.

## Current database (124 countries / 166 leagues / 2,517 clubs / 62,915 players)

Measured 2026-12-26 with a local probe (`WorldGenerator.generate_real`, `Career.create_with_world`, compact save round-trip; probe script was temporary and not committed). JSON file is 3.1 MB compact.

| Operation | Time | Notes |
|---|---:|---|
| Build playable real world (`generate_real`) | ~7,324 ms | Includes fixtures for all 166 leagues and derived attributes/contracts for 62,915 squad players |
| Create career from world | included above | Probe created a user career at Turkish club; runtime `world.players` reported 62,936 (includes generated free agents added on career creation) |
| Save slot (serialize + gzip + SHA-256 write) | ~1,282 ms | Compact save size 2,534,586 bytes (~2.4 MB) |
| Load slot + rebuild career (`Career.from_dict`) | ~4,083 ms | Re-reads shipped DB and decodes compact columns; 6 continental confederations resolved |
| Shipped DB JSON parse | not re-timed separately this run | 3.1 MB; earlier 1.17 MB world parsed in ~110 ms |

Previous baseline (39 countries / 53 leagues / 920 clubs / 23,753 players, target tablet): world build ~2.1-2.6 s, save ~100-220 ms at ~0.99 MB, load/rebuild ~1.25-1.6 s, one matchday ~1.1 s, preseason ~1.9 s. Current data is ~3x larger, so slower build/load times above are expected; optimising world load is a known bottleneck.

## Match simulation

- Statistical engine (AI fixtures): ~2.4 ms per match for real squads, deterministic for a seed (earlier tablet measurement).
- Positional engine (user match): 5,400 one-second ticks (2,700 per half), 22 agents, ball physics, recorded timeline (~44 floats/frame players every 5 ticks + 3 floats/tick ball, ~250 KB in memory). Earlier local measurement ~1.4 s per match; live re-simulations replay one half (~0.7 s estimated, not separately timed in this run).
- Live intervention flow: `apply_live_changes` / `start_second_half` / `finalize_match` re-simulate only the current half from an RNG snapshot; world stats and matchday completion run once at finalisation.

## Presentation

- 2.5D match view: immediate-mode `Control._draw` of perspective pitch, cached textures (grass/crowd/glow/vignette), 22 procedurally drawn players with ~12-segment ellipse fallbacks (small radii use `draw_circle`), ball + trail + overlays. No per-frame UI rebuilds; MatchScreen updates labels only when values change and refreshes own-XI energy once per match minute.
- 1x speed is a real 90-minute clock (`REAL_MATCH_SECONDS = 5400`); 4x completes in ~22.5 real minutes, reduced-motion skips camera key zoom/confetti.
- 2.5D is the default; legacy 3D toggle remains available. No device frame-time measurement yet for the new `_draw` path.

## Memory / rendering

- GL Compatibility renderer, MSAA off; target is 720p-class Mali GPUs.
- Synthesised audio pack is 46 MB on disk (WAV); textures 15 MB; portraits 4.9 MB (13 files); flags 0.5 MB; fonts 0.86 MB; DB JSON 3.1 MB.
- Runtime UI avoids keeping hidden old screens: MatchScreen frees/rebuilds its overlay panels as needed and the app replaces the main screen; match timeline stays in memory during the match only (stripped from saves).

## Known bottlenecks / risks

- `generate_real` (~7.3 s), save (~1.3 s) and load (~4.1 s) are CPU-bound in GDScript and now noticeably slower with the expanded database; loading screens cover new-career/load paths, but per-save/load feel needs device measurement and possible optimisation (lazy league init, column decode caching).
- Live re-simulation of a half triggers a fresh timeline decode/replay setup in Match2D; `refresh_result` avoids replaying already-shown minutes but still rebuilds events/score from the merged payload. Profile on device if interventions feel slow.
- Per-frame vector drawing of 22 detailed figures plus overlays in `_draw` is the main rendering risk on lower-end Mali GPUs; cache static pitch into a draw layer or throttle if needed.
- Full 90-minute real-time match at 1x is intentionally long; 2x/4x and Skip exist for players who want faster progression. AI matches remain statistical and fast.

## Unverified

No physical Android device is attached and local Android export fails under PRoot, so GPU frame times, touch pinch-zoom feel and APK memory use of the redesigned match UI are **unverified**. CI builds the APK; device measurements remain pending.
