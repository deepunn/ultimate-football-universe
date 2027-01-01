# UFU v1.3 Source Code Audit

Date: 2026-12-30
Scope: evidence-based audit of current `main` workspace (`/root/projeler/ilk-proje`) plus local uncommitted P0 fixes.
Method: direct source inspection, test/CI command inspection, live GitHub Actions status via API. Not a claim of exhaustive runtime verification.

## Status legend
- COMPLETE_AND_VERIFIED
- IMPLEMENTED_BUT_UNVERIFIED
- PARTIALLY_IMPLEMENTED
- IMPLEMENTED_BUT_NOT_INTEGRATED
- BROKEN
- MISSING
- DOCUMENTATION_ONLY

## Key evidence
- Core tests command: `godot --headless --path godot --script res://tests/run_tests.gd`
- UI smoke command: `godot --headless --path godot --script res://tests/test_ui.gd`
- CI: `.github/workflows/android-build.yml` (core tests -> UI smoke -> APK export).
- Latest CI run 52791050192 (14a8dc96) failed at core tests.
- Local P0 fixes uncommitted: `godot/scripts/core/career.gd`, `godot/scripts/ui/app.gd`.

## System audit (initial)

| Area | Status | Evidence (files) | Notes |
|---|---|---|---|
| Project architecture / entry | IMPLEMENTED_BUT_UNVERIFIED | `godot/project.godot`, `godot/scripts/ui/app.gd`, `godot/scripts/ui/ui.gd` | App/screen flow exists; full architecture doc still needed. |
| Career start/flow | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/career.gd`, `godot/scripts/ui/new_career_screen.gd` | New career flow exists; end-to-end device UX not verified. |
| Season simulation / rollover | BROKEN (CI) -> FIXED LOCALLY PENDING VERIFICATION | `godot/scripts/core/career.gd`, `godot/scripts/sim/league_sim.gd` | 14a8dc9 removed normal rollover path; restored locally. Core tests pending. |
| Promotion/relegation | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/sim/league_sim.gd` (`promote_relegate`) | Logic present; blocked by rollover regression verification. |
| Loans return at rollover | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/loans.gd` (`return_all`), `career.gd` | Present in normal path; UI test asserts return. |
| Cup system | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/cup.gd`, `career.gd` | Rollover wired; ET/penalty support added previously (6c6fc2e). |
| Continental system | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/continental.gd`, `career.gd` | Rollover wired; prompt reports invalid-index symptom area (unreproduced this pass). |
| Transfer system | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/transfers.gd`, `career.gd` | Installments/market flows exist; performance-sensitive on 110K players. |
| Free agents | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/free_agents.gd`, `career.gd` | Pool exists; full scan expensive on expanded DB. |
| Contracts | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/contracts.gd` | Not fully audited this pass. |
| Finance | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/finance.gd` | Not fully audited this pass. |
| Youth/academy | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/youth_academy.gd`, `career.gd` | Intake/rollover present. |
| Staff | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/staff.gd`, `career.gd` | Staff rollover/pool present. |
| Board/media | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/boardroom.gd`, `godot/scripts/core/media.gd` | Objective/review present; news integration in rollover. |
| Match simulation (data) | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/sim/match_sim.gd`, `godot/scripts/sim/positional_match.gd` | ET/penalties implemented; full validation pending tests. |
| Match presentation UI | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/ui/match_screen.gd`, `match_2d.gd`, `match_3d.gd` | 2D/2.5D screens exist; device perf unverified. |
| Tactics | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/instructions.gd`, UI tactics flows | Needs integration verification. |
| Training/player development | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/training.gd`, `player_realism.gd` | Not fully audited. |
| National teams | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/national_teams.gd` | Not fully audited. |
| Scouting/stats | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/scouting.gd`, `match_analytics.gd` | Not fully audited. |
| Save/load | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/save_system.gd` (prior fixes noted) | Prior checksum/backup/list_slots fixes reported; needs re-verification after rollover fix. |
| Settings/audio | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/app_settings.gd`, `audio_library.gd`, `audio_synth.gd`, UI settings | UI smoke covers settings; not rerun after latest fix. |
| Mod/DB editor | IMPLEMENTED_BUT_UNVERIFIED | `godot/scripts/core/mod_manager.gd`, `db_editor.gd` | UI smoke covers mod toggle; not rerun after latest fix. |
| UI screens coverage | PARTIALLY_IMPLEMENTED / UNVERIFIED | `godot/scripts/ui/*.gd` | Screens exist (career/dashboard/new career/match/settings/menu/phone etc.); completeness vs v1.3 spec not fully mapped. |
| CI/Android export | PARTIALLY_IMPLEMENTED | `.github/workflows/android-build.yml` | Workflow exists; currently red due to test failure. |
| Visual FM/WLF parity | PARTIALLY_IMPLEMENTED | UI scripts | No real screenshot/video comparison evidence (see visual audit). |

## Confirmed defects this pass
1. **BROKEN:** normal `start_next_season()` path removed in 14a8dc9 (P0). Fixed locally, tests pending.
2. **BROKEN:** `app.start_next_season()` arg signature mismatch with UI test/career API (P0). Fixed locally, tests pending.
3. **RISK:** expanded DB makes full-rollover operations expensive; fast-forward test path must remain minimal but normal path must remain correct.

## Not audited deeply enough to claim complete
Player AI decisions, club AI, finance formulas, national team calendar edge cases, full UI navigation map, long-career 10+ season runtime, device performance, and v1.3 prompt-by-prompt feature checklist.
