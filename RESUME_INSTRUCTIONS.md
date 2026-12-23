# Resume Instructions

Read `UFU_PROGRESS.md`, `PROJECT_STATUS.md`, `CURRENT_TASK.md`, `NEXT_ACTIONS.md`, `UFU_NIGHT_LOG.md` and the latest entries in `AUTONOMOUS_WORKLOG.md` first.

## Environment
- Project: `/root/projeler/ilk-proje` (Godot project in `godot/`, docs at repo root).
- Godot 4.8 binary `godot` on PATH; always run with `GODOT_SILENCE_ROOT_WARNING=1`.
- Git remote `origin` is GitHub `deepunn/ultimate-football-universe`, branch `main`. Credentials are stored outside the repo at `/root/.config/ufu/git-credentials`; do not print or commit them.
- **Releases:** pushing to `main` is allowed; publishing a GitHub Release (tag) requires explicit user authorization.

## Commands
- Core tests: `cd /root/projeler/ilk-proje/godot && GODOT_SILENCE_ROOT_WARNING=1 timeout 1200 godot --headless --path . --script res://tests/run_tests.gd`
- UI tests: `cd /root/projeler/ilk-proje/godot && GODOT_SILENCE_ROOT_WARNING=1 timeout 900 godot --headless --path . --script res://tests/test_ui.gd`
- Screenshots: `cd /root/projeler/ilk-proje/godot && GODOT_SILENCE_ROOT_WARNING=1 timeout 900 xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --script res://tests/_shot.gd` (writes `/tmp/shots/*.png`; copy selected to `docs/screenshots/`).
- Parse check: `godot --headless --path . --check-only --script res://scripts/...`.

## Gotchas
- Do not run core and UI tests in parallel: both use `user://saves` and can race on slot files.
- GDScript type inference: pass `Array` (not a typed `Dictionary.keys()` result) where an `Array` parameter is expected; watch for duplicate local variable names in long functions (e.g. `rep`).
- In compact real-world saves, `club.player_ids` is rebuilt from each player's `club_id`; anything that must not enter a senior squad needs `club_id = ""`.
- Last test counts at checkpoint: 205 core, 85 UI. Last published release: v0.5.0; main is at v0.8.0 work (unreleased).
