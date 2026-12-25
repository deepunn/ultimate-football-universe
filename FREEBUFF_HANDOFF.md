# FREEBUFF HANDOFF — UFU (after v1.2.0)

Date: 2026-12-25
Repo: https://github.com/deepunn/ultimate-football-universe (branch `main`)
Base at takeover: commit `19a7fb51f7ce7fe9245e89f46b3079215eb2a298` (v1.1.0)

## 1. Working environment (Freebuff / Termux)

- Repo is cloned at: `/data/data/com.termux/files/home/ultimate-football-universe`
- Godot 4.8 Linux arm64 is at `~/godot/Godot_v4.8-stable_linux.arm64` and must be started through `grun` (Termux glibc-runner):
  - Core tests: `cd godot && GODOT_SILENCE_ROOT_WARNING=1 timeout 1800 grun ~/godot/Godot_v4.8-stable_linux.arm64 --headless --path . --script res://tests/run_tests.gd`
  - Single suite: add `UFU_TEST_FILTER=<name>` (e.g. `youth_competitions`).
  - UI tests: `cd godot && GODOT_SILENCE_ROOT_WARNING=1 timeout 900 grun ~/godot/Godot_v4.8-stable_linux.arm64 --headless --path . --script res://tests/test_ui.gd`
- Do NOT run core and UI tests in parallel (both use `user://saves`).
- Backup bundle of v1.1.0: `~/backups/ufu-v1.1.0-20261225-1933.bundle`
- Android APK is built by GitHub Actions on push to `main` / tag `v*`; local export is not available in Termux.
- `xvfb`/rendering screenshots are not available in this Termux shell (headless only).

## 2. What Freebuff changed in v1.2.0 (data integrity and real-systems batch)

All items below are covered by new core tests (`finance_and_save_integrity`, `match_analytics`, `youth_competitions`).

### Finance ledger
- Sponsorship income was credited twice (once in `Boardroom.apply_sponsorship_income`, once through the weekly ledger net). Now it is credited once, through the ledger.
- Matchday gate income now applies to home matches only.
- New `Career.weekly_finance_breakdown()` (sponsor base, broadcast, home gate, sponsorship deals, wages, staff wages, stadium upkeep, debt interest) is used by both `_weekly_finances` and the Finances UI, so the screen and the ledger agree.
- Debt borrow/repay reject non-positive amounts.
- Stadium expansion now has a real construction period (4 weeks per started 5000 seats): cost is paid when ordered, seats open when construction finishes (`Boardroom.advance_stadium_projects`, `career.stadium_projects`, saved with old-save defaults).
- Ledger rows carry the breakdown.

### Compact real-world save integrity
- `world.gd` compact save (v2) now also stores: negotiated `wage`/`value` (only when different from the derived default), contract/market fields (`release_clause`, `agent_fee_percent`, `transfer_listed`, `transfer_listed_price`, `contract_extension_fee`, bonus fields, installment fields), extra `season_stats` keys (international duty `intl_duty_until`/`intl_country`, legacy relations) and club `stadium_capacity`.
- Loading no longer overwrites stored wages/values with `recompute_value()`.
- Older compact saves still load: missing fields fall back to derived wages, default contract fields, static stadium capacity.

### Match analytics (from real simulation data)
- Event `team` is text (`"home"`/`"away"`); analytics no longer cast it to an int (that mixed up events between sides).
- Pass events now store the real receiver id (`pass_to_id`), the receiver slot index (`pass_to` was `int("P00001")` = 0 before), and presentation-coordinate pass targets (`pass_ex`/`pass_ez`).
- Shot maps and weakness zones use actual `x`/`z` coordinates (they read non-existent `bx`/`bz` before).
- Passing networks resolve receiver ids (with a half-aware slot fallback for older events) and use pitch coordinates.
- Per-player heatmaps resolve real player ids through the match lineups (they tried `int("P00001")` before).
- PPDA counters are now really recorded in the positional engine (opponent own-half passes, pressing actions in opponent half: tackles, interceptions, fouls) and exposed as `ppda` in team summaries/weaknesses.
- xA is real: per-player `xa`/`xg` are in `player_ratings`, team xA uses the engine stat and is rounded to 2 decimals (was rounding to `10^0.02`).
- Written match report uses the same team summary (xA, accuracy, PPDA).
- UI analytics screen reads the same `x`/`z` keys.

### Youth competitions (were effectively dead)
- `YouthCompetitions.youth_squad` now respects the club: user's club uses the user's academy, other clubs use their own under-21 players.
- Match squads are topped up to a playable eleven: user club from its under-21 seniors and, if still short, academy trialists that persist in `career.youth_ids`; opponents get temporary youth fillers that are removed after the match.
- `_dummy_club` is now a real `ClubData` object (a plain `Object.new()` cannot carry properties, so the engine/AI pre-match crashed before kickoff).
- Weekly youth matches are deterministic (shared weekly `rng`, no `Rng.new()` per chance roll), play a real positional match against a rotating league opponent, update a persistent U21 league table + results (`career.youth_league`, old-save default `{}`), record youth player appearances/goals/assists through `apply_match_stats`, and feed development (`apply_match_development` now checks the player's own side for clean sheets).
- Youth tab in the career screen shows the U21 league table and recent youth results.

### Version
- `godot/project.godot` and `godot/export_presets.cfg`: 1.2.0 / versionCode 120.

## 3. Tests

- Freebuff baseline (v1.1.0): core 906 passed, 0 failed.
- New in v1.2.0: finance_and_save_integrity (25), match_analytics (21), youth_competitions (15).
- v1.2.0 result (run on Termux headless, Godot 4.8): core **967 passed, 0 failed**; UI **177 passed, 0 failed**.
- Run the full core suite and UI suite before every push; report real numbers only.

## 4. Release

- Commit `f199b3e` on `main`, tag `v1.2.0`. Pushing the tag runs the Android CI build and the GitHub Release workflow.
- APK artifact: GitHub Actions job `build-apk` (debug-signed arm64); Release: `Ultimate Football Universe v1.2.0`.

## 5. Still open / next work (do NOT assume done)

From the known-risks audit (see `KNOWN_ISSUES.md`, `NEXT_ACTIONS.md`, `FEATURE_COMPLETION_MATRIX.md`):

1. **National teams (audited, not yet fixed in v1.2.0):**
   - `NationalTeams` compares `player.country` (country name, e.g. "Türkiye") against country codes ("TR") -> squads are empty. Resolve codes to names.
   - `call_up` erases the player from `club.player_ids`, but `return_from_duty` only scans `club.player_ids` -> called-up players never return. Restore by scanning world players/clubs (the duty marker in `season_stats` now persists in compact saves).
   - `_dummy_national_team` uses `Object.new()` -> international matches fail like the youth dummy club did. Replace with `ClubData`.
   - International matches currently call `apply_match_stats`, mixing national caps/goals into club stats. Add a `no_stats` session flag and track separate international stats (`intl_caps`, `intl_goals`).
   - No UI, no World Cup/qualifiers/tournaments yet.
2. **Other audit areas not yet verified in this batch:** transfers (loan fee/option, sell-on, AI wage checks), training/medical interactions with injuries, continental qualification edge cases, mod manager restore, DB editor value recompute, data-driven `world_real.json` counts (39/53/920/23,753).
3. **Visual/UI overhaul (main open user complaint about OpenCode):**
   - Main menu, career hub, press conference scene, player profiles, tactics, transfer hub, finances, news/social, pre/in/post-match, league/cup screens, settings.
   - 2.5D match presentation, free camera, stadiums, player models, animations, broadcast graphics.
   - The user explicitly asked that OpenCode stop producing primitive-looking placeholder visuals and low-quality procedural art. See `OPENCODE_BRIEF.md` for the rules to send to OpenCode.

## 6. Git rules

- Keep all existing code, saves, database and git history.
- Commit only green suites. Never commit tokens/credentials or untracked scratch files (`_preview_menu.png`, `godot/tests/_resize.gd` were left untracked).
- Pushing to `main` and publishing `v*` releases is authorized by the user.
