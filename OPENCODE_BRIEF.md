# OPENCODE BRIEF — UFU (from Freebuff, v1.2.0)

You are continuing Ultimate Football Universe (UFU), a Godot 4.8 GDScript Android football manager.
Read `FREEBUFF_HANDOFF.md` first. It says exactly where Freebuff stopped, what was fixed and tested, and what is still open.

## Non-negotiable rules

1. Use the existing repository, branch, git history, saves, database and architecture. Do NOT create a new game, reset, or rewrite working systems.
2. Android only (Godot GL Compatibility, arm64-v8a). No Windows/PC targets.
3. Keep the save format old-save safe. Never lose player wages, contract fields, stats, stadium capacity, youth league, or international duty state.
4. Before every commit: run the core suite, then the UI suite, sequentially, and report the real counts. Never claim tests you did not run. Bump version/versionCode for each release batch; update `CURRENT_TASK.md`, `PROJECT_STATUS.md`, `UFU_FEATURE_MATRIX.md`, `KNOWN_ISSUES.md`.
5. Continue autonomously until the user stops you: fix bugs, finish integrations, run tests, then go to the next item. Do not stop after one feature or one phase.

## Hard visual-quality rule (user's biggest complaint about OpenCode)

The user explicitly said: **do not make silly, ugly graphics, models and menus.**
Do not ship any of the following as final:

- Players built from cubes, boxes, capsules or simple geometric shapes; models that do not look human.
- Stadiums made from a few shapes; random gradients/glows; identical card layouts on every screen; empty panels; menus that are only a background image with buttons on top; random button placement; low-quality placeholder models; robotic animation.
- Any screen that was not checked with a real screenshot and looked at (layout, typography, touch targets, different resolutions).

Quality gate for every screen and asset:

- Take a real screenshot and inspect it visually before calling it done.
- Follow one art direction: premium sports broadcast look, strong typography (bundled Barlow/Barlow Condensed), consistent palette, clear hierarchy, readable on phone and tablet.
- Use real assets where they matter: GLB/glTF models, PBR textures, skeletal or well-made animation, licensed audio. Procedural generation is allowed only when it reaches professional quality.
- Do not reduce visual quality to shrink the APK. Size is not capped (400 MB target, no hard maximum). Do not add useless files.
- Match presentation must be 2.5D (perspective camera, free camera with zoom/angles, real player and ball motion driven by the simulation timeline). Never show an event visually that did not happen in the simulation.
- When adding assets, check licences (`ATTRIBUTION.md`) and Android performance (FPS, RAM, draw calls, texture memory, heat, touch).

## Current state (v1.2.0)

- Core tests: 906 baseline + 61 new = 967 expected (run to confirm). UI: 177 baseline expected.
- Fixed and tested: finance double-sponsorship, home-only matchday, unified finance breakdown, debt input validation, real stadium construction delay, compact-save preservation of wages/contracts/extra stats/stadium capacity, match analytics (team side bug, real receiver ids, shot/pass coordinates, player heatmaps, PPDA, xA, report), youth competitions (per-club squads, playable eleven, real ClubData dummy, deterministic matches, saved U21 table/results, UI panel).
- Known open items: national-team fixes listed in `FREEBUFF_HANDOFF.md` section 4, remaining audit risks, and the full visual/UI + 2.5D match overhaul.

## Priority order

1. Finish the national-team integrity fixes (country name/code resolution, call-up return, ClubData national team, separate international stats, then tournaments/qualifiers/UI).
2. Continue auditing and fixing the known risk list in the user's master prompt (transfers, training/injuries, continental qualification, mod manager, DB editor, world simulation, AI).
3. Visual and UX overhaul of every screen, one at a time, with screenshot review.
4. Real asset production and 2.5D match presentation.
5. Performance, stability, Android checks, then release.

Do not stop to ask for permission for each small step. Make sensible decisions, test, commit, push to `main`, and publish a new version (tag `vX.Y.Z`) when a batch is green.
