# UFU NIGHT LOG

## Iteration 1 - positional match engine

- Files: `scripts/sim/positional_match.gd` (new), `scripts/core/career.gd`, `scripts/ui/app.gd`, `scripts/ui/match_3d.gd`.
- Implemented an agent-based match simulation and connected the 3D view to its recorded timeline.
- Bugs found and fixed: ball tunneling on fast passes (substep checks), frozen ball when out of bounds (bounds check removed by mistake), kickoff loop producing unrealistic scorelines, one-sided numerical bias (fixed by exchanging team roles at half time), non-shot goals (keeper now gathers slow balls).
- Tests: positional determinism, timeline shape, plausible goal averages.
- Checkpoint: v0.4.0 release.

## Iteration 2 - 2D broadcast presentation

- Files: `scripts/ui/match_2d.gd` (new), `scripts/ui/match_screen.gd` (rewritten).
- Top-down pitch drawn from the timeline, player figures, five cameras, competition palette scoreboard, goal banner, 2D/3D toggle.
- Fixed: pitch zoom, shirt-number centring, away kit contrast, double "GOAL!" text.
- Tests: 2D default, camera cycling, 3D toggle (4 new UI checks).
- Checkpoint: pending v0.5.0.

## Iteration 3 - career systems

- Files: `scripts/core/training.gd` (new), `scripts/core/career.gd`, `scripts/ui/career_screen.gd`, `scripts/ui/phone_screen.gd` (new), `scripts/ui/settings_screen.gd` (new), `scripts/ui/menu_screen.gd`, `scripts/ui/app.gd`, `scripts/ui/match_screen.gd`.
- Training, finances, phone apps, settings/credits, menu expansion, save persistence of the new state.
- Bugs found and fixed: unsupported emoji glyphs in the phone icons; player attr key for natural fitness.
- Tests: 127 core + 60 UI.
- Checkpoint: pending v0.5.0.

## Iteration 4 - match depth (v0.6.0 work)

- Files: `scripts/sim/positional_match.gd`, `scripts/sim/in_match_ai.gd` (new), `scripts/core/career.gd`, `scripts/ui/match_screen.gd`, `scripts/ui/match_2d.gd`, `scripts/ui/career_screen.gd`, tests.
- Added per-player action tracking merged across both halves, match ratings (3.0-10.0), MOTM (winner-preferred within 0.2), a ratings panel with chips and substitutions on the match screen, half-time and in-match substitutions with minutes tracking, second-half fatigue, and AI half-time tactics/formation responses plus assistant auto-subs toggle.
- Bugs found and fixed: appearances and fitness drain were applied in both half simulations (double counted) - moved to a single post-merge step; ratings panel opened hidden because a new Control defaults to visible; first-half substitutions were not reflected in the half-time lineup (added end-of-half lineups); MOTM could come from a losing side by a wide margin (now prefers the winner within 0.2).
- Tests: core 127 -> 145, UI 60 -> 66; visual QA of the ratings panel and full-time screen.
- Checkpoint: commit on main, version bumped to 0.6.0 (unreleased).
