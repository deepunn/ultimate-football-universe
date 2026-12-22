# PERFORMANCE REPORT

Measured locally on the target tablet (Android, MT6789, Debian 13 PRoot, Godot 4.8 arm64, headless runs).
Numbers are from `tests/_bench4.gd`-style runs; CI hardware is faster.

## Real-world career (39 countries / 53 leagues / 920 clubs / 23,753 players)

| Operation | Time | Notes |
|---|---|---|
| Parse shipped database JSON (once) | ~110 ms | 1.17 MB JSON |
| Build playable world (`generate_real`) | ~2.1-2.6 s | includes fixtures for all 53 leagues |
| Load career save (read + decompress) | ~40-60 ms | ~0.99 MB file |
| Rebuild career from save (`Career.from_dict`) | ~1.25-1.6 s | re-reads the shipped database and decodes columns |
| Save (serialize + gzip write) | ~100-220 ms | compact column format |
| Save file size | ~0.99 MB | vs ~26 MB with plain JSON |
| One matchday (53 leagues simulated) | ~1.1 s | user match + ~450 AI matches |
| Preseason (AI tactics + 40 AI transfers + squad repair) | ~1.9 s | once per season |

## Match simulation

- Statistical engine (AI fixtures): ~2.4 ms per match for real squads, deterministic for a seed; 60-match average 2.38 goals/match.
- Positional engine (user match): ~1.4 s per match locally (5,400 ticks, 22 agents, ball physics, recorded timeline ~250 KB in memory). Average ~2.8 goals and ~22 shots per match.
- One full matchday in the real world: ~2.5 s locally (positional user match + ~450 statistical AI matches + league updates). A loading screen covers it.

## Presentation

- 2D match view: pure 2D drawing of the pitch, 22 player figures and the ball - far cheaper than the 3D scene and designed as the default mobile view.
- 3D match view remains available and unchanged in cost.

## Memory / rendering

- 3D match scene: one MultiMesh crowd draw call, ~300 small meshes for stadium details and 22 player figures; no skeletal animation yet.
- GL Compatibility renderer, MSAA off; intended for 720p-class rendering on Mali GPUs.

## Known bottlenecks

- Building and loading the full world is CPU-bound (~2 s each) because every player object is instantiated in GDScript. A loading screen covers the new-career path; loading a save happens on the menu action.
- Weekly simulation is dominated by the 450+ AI matches. If it becomes a problem on slower devices, a fast result-only path for AI leagues is the next optimization.
