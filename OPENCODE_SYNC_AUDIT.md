# OPENCODE SYNC AUDIT

Date: 2026-12-25
Repo: https://github.com/deepunn/ultimate-football-universe.git
Branch: main

## Local / remote state at audit time

- Original local HEAD before this sync work: `19a7fb5` (v1.1.0, already on main).
- Remote `origin/main` at sync time: `ae66714` (docs: v1.2.0 test results / release notes), parent `f199b3e` (v1.2.0 gameplay/data fixes by Freebuff).
- Local working tree had in-progress visual/gameplay work on top of `19a7fb5` (not committed before sync): 2.5D/press-room/menu fixes and v1.1.0 asset/code work already committed locally as `19a7fb5` was present; no unrelated user changes were found.

## What Freebuff added on remote (preserved)

`f199b3e v1.2.0`:
- Finance ledger fix (sponsorship double-credit), home-only matchday gate income, shared `Career.weekly_finance_breakdown()`.
- Compact save integrity: negotiated wages, market values, contracts, transfer/market fields, extra season stats, international duty, stadium capacity, youth competition info; old-save compatibility kept.
- Real match analytics: home/away identification, pass receiver/coordinates, shot maps, weakness maps, passing networks, player heatmaps, PPDA/xA/xG, match reports/UI.
- Youth competitions: club-specific youth squads, playable 11-player squads with trialists, real ClubData objects, deterministic weekly matches, persistent U21 standings/results/stats/development/UI.

`ae66714` docs-only: records v1.2.0 test results (967 core + 177 UI) and release notes.

## Synchronization decision

- Did NOT reset/clean/overwrite.
- Created backup branch `backup/local-2d5d-dd5b748` from local commit before rebase.
- Rebased local patch commit on top of `origin/main` (clean rebase, no conflicts).
- Resulting HEAD: `aad12ab` (`v1.1.1: 2.5D match view, press-room cleanup, menu polish`) on top of `ae66714`.

## Local patch preserved on top of v1.2.0

- Press conference: removed fake drawn face/body person cards; replaced with broadcast speaker badges + podium panel (no face placeholders).
- Match view: real 3D renderer removed from UI path; both modes use 2.5D broadcast Match2D view (internal mode names kept for save/test compatibility).
- 2D match: subtle depth scaling for player figures.
- Menu: hero backdrop gradient banding fixed (vertex-coloured quads), menu screenshot refreshed.

## Verification

- Before rebase (local 19a7fb5-based tree): 906 core + 177 UI tests passed.
- After rebase onto v1.2.0: core/UI tests rerun required (core run started after rebase). Results recorded in CURRENT_TASK/TEST_STATUS when complete.
- Android local export still blocked by known PRoot/headless Godot segfault; CI workflow is the build path.

## Notes / risks

- Remote v1.2.0 and local visual patch touched different areas; no textual conflicts. Binary screenshot `docs/screenshots/01_menu.png` was taken from the local patch (banding-fixed menu).
- `godot/tests/_debug_red.gd`, `godot/tests/_debug_stats.gd`, `opencode.jsonc` remain untracked local files (not committed).
- GitHub token was provided by user for push only; not stored in repo.
