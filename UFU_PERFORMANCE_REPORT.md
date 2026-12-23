# UFU PERFORMANCE REPORT

Consolidated performance reference. Detailed measurements live in `PERFORMANCE_REPORT.md`; this file adds the v0.9.0 checks and mobile notes.

Measured locally on the target tablet (Android, MT6789, Debian 13 PRoot, Godot 4.8 arm64, headless). CI hardware is faster. No on-device profiling has been done yet.

## Real-world career (39 countries / 53 leagues / 920 clubs / 23,753 players)

| Operation | Time | Notes |
|---|---|---|
| Parse shipped database JSON (once) | ~110 ms | 1.17 MB JSON |
| Build playable world (`generate_real`) | ~2.1-2.6 s | includes fixtures for all 53 leagues |
| Load career save (read + decompress) | ~40-60 ms | ~0.99 MB file |
| Rebuild career from save (`Career.from_dict`) | ~1.25-1.6 s | re-reads database and decodes columns |
| Save (serialize + gzip write) | ~100-220 ms | compact column format |
| Save file size | ~0.99 MB | vs ~26 MB plain JSON |
| One matchday (53 leagues simulated) | ~1.1 s | user match + ~450 AI matches |
| Preseason (AI tactics + 40 AI transfers + squad repair) | ~1.9 s | once per season |

## Match simulation

- Statistical engine (AI fixtures): ~2.4 ms per match for real squads; 60-match average 2.38 goals/match.
- Positional engine (user match): ~1.4 s per match locally (5,400 ticks, 22 agents, ball physics, timeline ~250 KB in memory); average ~2.8 goals and ~22 shots per match.
- One full matchday in the real world: ~2.5 s locally (positional user match + ~450 statistical AI matches + league updates), covered by a loading screen.

## v0.9.0 additions (boardroom, facilities, talks)

- Boardroom actions are O(1) dictionary/budget updates; no measurable frame cost.
- Weekly squad care (`Talks.weekly` + `Boardroom.medical_weekly`) iterates the user's squad (~25 players) and promise/request maps once per match week - negligible compared to the ~450 AI matches.
- Facility multipliers are plain float parameters passed into existing training/youth/finance calculations; no extra passes over the world.
- Save size impact: facilities dict, board log (max 20 entries), player relations/talks (max 6 entries per player), promises and transfer requests - a few KB at most in the career JSON section; the compact real-world player/club columns are unchanged.

## Test suite timing

- Core tests: 266 checks in ~32 s (dominated by world generation and full-season simulations).
- UI tests: 97 checks in ~40 s (real scene tree, real match simulation, save/load).
- Screenshot harness: 23 shots in ~1 min under Xvfb/OpenGL3.

## Presentation

- 2D match view: pure 2D drawing of pitch, 22 figures and ball - far cheaper than the 3D scene and the default mobile view.
- 3D match view: one MultiMesh crowd draw call, ~300 small meshes for stadium details, 22 procedural player figures; GL Compatibility renderer, MSAA off.

## Known bottlenecks / next steps

- Building and loading the full world is CPU-bound (~2 s each) because every player object is instantiated in GDScript; loading screens cover the user-visible paths.
- Weekly simulation is dominated by the 450+ AI matches; a result-only fast path for AI leagues is the next optimization if device profiling shows a problem.
- On-device profiling (Mali GPU 2D `_draw()` cost, touch latency, memory) is still pending the user installing the APK.

## v0.10.0 checks

- The interactive match costs the same as the one-call simulation: it is the same two-half positional match, split at 45' (`start_match`) and resumed with the user plan (`finish_match`); no extra simulation pass. `play_next_match(true)` equivalence is covered by tests.
- Core suite: 321 checks in ~48 s (includes the deterministic seed-18 red-card scenario, ~13 s of that run). UI suite: 119 checks. These are correctness suites, not performance regression tests; the world/matchday/save numbers above were not re-measured this iteration.
- Screenshot harness: 26 shots (2D) and 5 shots (3D) rendered under Xvfb; a few minutes total.

## v0.11.0 checks

- Set pieces, weather and injuries add no extra simulation pass: they are computed inside the existing two-half positional match. Weather consumes no RNG draws (it is derived from seed + city + date), so determinism is unchanged; injuries consume draws like any other in-match event.
- Core suite: 360 checks in ~70 s (the two injury scenarios add two full matches). UI suite: 119 checks. Screenshot harness: 27 shots (2D) + 5 (3D).
- World/matchday/save timings were not re-measured this iteration; the extra per-tick work is a handful of dictionary lookups and a wind vector add.

## v0.12.0 checks

- Promotion/relegation runs once per season rollover: finishing any lower divisions that still had rounds left costs a few hundred fast statistical matches (sub-second to ~1 s for the real world) and happens only at season end. No per-match cost.
- Core suite: 369 checks in ~72 s. UI suite: 119 checks.

## v0.13.0 checks

- Settings persistence is a small ConfigFile read at boot and a write when a setting changes; no per-frame cost.
- `content_scale_factor` scales the final canvas, so UI layout logic is unchanged; the default 100% keeps the existing rendering cost.
- Core suite: 372 checks in ~71 s. UI suite: 119 checks.

## v0.14.0 checks

- Goal replay only rewinds the existing recorded timeline at 45% speed for ~1 match minute; no extra simulation and no effect on the result. Core suite 372 checks, UI suite 121 checks.

## v0.15.0 checks

- Loans/free agents add no per-match cost: the pool and loan maps are career-level dictionaries; AI free-agent signings run only in the every-four-rounds market block and preseason (bounded by `max_deals` and a pool of at most 48 players). Contract expiry is one pass over the world at rollover (920 clubs / ~24k players in the real world), alongside the existing aging pass.
- Save impact: `loans` (max 5 entries) and `free_agent_ids` (at most 48 ids) - a few hundred bytes; the compact real-world player columns already carry free agents as unattached players.
- Core suite: 401 checks in ~73 s. UI suite: 136 checks. World/matchday/save timings were not re-measured this iteration.

## v0.16.0 checks

- Commentary is a pure string function per event (one hash and a template pick); no per-tick cost, no RNG draws, and both match views already process events one by one during playback.
- Core suite: 407 checks in ~73 s. UI suite: 137 checks.

## v0.17.0 checks

- Set-piece variants add no extra simulation pass: a short corner is one ordinary pass instead of a cross, an indirect free kick is one lay-off pass, and a penalty rebound simply leaves the existing ball physics running for a few ticks. The only cost is a few extra RNG draws on set pieces.
- Core suite: 416 checks in ~81 s (four extra positional matches for the variety statistics). UI suite: 137 checks.

## v0.18.0 checks

- Colour modes are a handful of static colour assignments plus rebuilding the settings screen; no per-frame cost and no effect on layout logic or the simulation.
- Core suite: 421 checks in ~81 s. UI suite: 142 checks.

## v0.19.0 checks

- Audio is synthesised once per sound and cached (static cache in `audio_synth.gd`); the crowd loop is ~132 KB of PCM generated on first use, short effects are a few KB. Playback is two `AudioStreamPlayer`s on the match screen, so the per-frame cost is nil.
- Core suite: 438 checks in ~80 s. UI suite: 145 checks. Actual sound quality on the device cannot be verified headlessly.

## v0.20.0 checks

- Responsive layout is computed once per screen build (breakpoints and a few container choices) and re-applied only when the layout is forced; no per-frame cost. The narrow squad rows render fewer controls, so phone width is cheaper, not heavier.
- Core suite: 438 checks in ~81 s. UI suite: 152 checks (adds breakpoint, sidebar collapse/restore, squad-column and settings persistence checks).

## v0.21.0 checks

- Cup rounds run every four league rounds: one round of the user's country cup costs at most ~35 statistical matches (~0.1 s) plus the user's positional match; cup weeks skip the league world round, so the total simulation work per week is unchanged. Rollover resolves any remaining cup rounds in well under a second.
- Core suite: 457 checks in ~83 s (adds cup bracket, prize, knockout, shootout, persistence and rollover checks). UI suite: 153 checks.

## v0.22.0 checks

- Tempo/width add one small dictionary per player per tick (cached per side) and no extra passes over the world; the weekly injury recovery is one extra integer op per player per round. The presence bitmap adds ~3 KB raw (well under 1 KB gzipped) to a real save.
- Measured match-engine averages over 20 positional matches with the quality-pass sample: ~2.7 goals, ~23 shots, ~9 fouls, ~0.75 penalties, ~2 corners; the statistical engine gives ~2.8 goals, ~19 shots, ~22 fouls, ~9.6 corners. Corner and foul frequency in the positional engine are the next tuning targets.
- Core suite: 473 checks in ~97 s (adds two positional half-matches for the tempo comparison). UI suite: 153 checks.

## v0.23.0 checks

- Same simulation cost: the passing changes are arithmetic on existing decisions (one crowding loop in `_best_pass`, one reach bonus), corners reuse the existing routine, and no extra match passes were added to the game. Core suite grows by two positional matches for the quality guards.
- After this pass, over 20 positional matches: ~3 goals, ~27 shots, ~8 corners, ~17 fouls, ~0.45 penalties, xG ~2.5, pass completion ~44%. The statistical engine stays at ~2.8 goals, ~19 shots, ~22 fouls, ~9.6 corners.
- Core suite: 483 checks in ~107 s. UI suite: 153 checks.

## v0.24.0 checks

- Off-ball drift and the role shot weighting are a few extra vector operations in the existing per-tick movement/decision code; no extra passes over the world and no extra match simulations in the game.
- The core suite is ~132 s because the injury scenario now searches seeds at runtime (a handful of first-half simulations) instead of relying on a pinned seed.
- Core suite: 497 checks. UI suite: 153 checks.

## v0.25.0 checks

- Long-career integration (two complete seasons in a fictional TR world, ~66 league matchdays plus cup weeks) runs in about 5 s inside the core suite and covers world consistency, cup history, the free-agent pool bound, loan return and a save/load roundtrip after each season.
- Core suite: 513 checks in ~137 s. UI suite: 153 checks.
