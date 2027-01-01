# UFU v1.3 Missing Features / Gaps (Initial)

Date: 2026-12-30
Basis: direct code inspection, CI evidence, existing repo docs (`PROJECT_STATUS.md`, `CURRENT_TASK.md`, `FEATURE_COMPLETION_MATRIX.md`), recent commits. This is an initial evidence-based list, not a complete v1.3-spec closure audit.

## Confirmed gaps/blockers

### MF-001 - Season rollover regression (P0)
- Requested/expected: full season transition works for long careers and core tests.
- Current status: BROKEN on pushed commit 14a8dc9; fixed locally pending tests.
- Missing/broken: normal `start_next_season()` path removed during fast-forward refactor.
- Files: `godot/scripts/core/career.gd`
- Acceptance: core tests pass; season advance/archive/loans/cups/continental/board/press reset all behave as before.
- Test: `res://tests/run_tests.gd`, targeted season-rollover tests.

### MF-002 - UI smoke season rollover compatibility (P0/P1)
- Requested/expected: UI smoke passes with expanded DB.
- Current status: broken by signature mismatch and rollover cost.
- Missing/broken: `app.start_next_season()` didn't accept fast-forward args; rollover expensive on 110K players.
- Files: `godot/scripts/ui/app.gd`, `godot/scripts/core/career.gd`, `godot/tests/test_ui.gd`
- Acceptance: `res://tests/test_ui.gd` exits 0 in headless.
- Test: UI smoke.

### MF-003 - Full v1.3 prompt/spec traceability
- Requested/expected: all previously requested v1.3 features mapped.
- Current status: PARTIALLY_IMPLEMENTED (documentation gap).
- Missing: a line-by-line matrix mapping prior v1.3 prompts to code/tests.
- Files/docs needed: this file expanded + `FEATURE_COMPLETION_MATRIX.md` reconciliation.
- Acceptance: every prior v1.3 item has status/evidence.

### MF-004 - Real device Android verification
- Requested/expected: Android-tested behavior.
- Current status: BLOCKED/UNVERIFIED.
- Missing: install/launch/logcat/perf evidence on physical device.
- Acceptance: device test log/report with APK version.

### MF-005 - Visual reference audit with real screenshots/videos
- Requested/expected: FM/WLF real screen/video inspection.
- Current status: MISSING evidence.
- Missing: actual reference captures/links reviewed and mapped.
- Acceptance: evidence-backed `VISUAL_REFERENCE_AUDIT.md`.

## Areas needing deeper verification (not marked missing without proof)
- Match engine edge cases (ET/penalties integrated but needs full regression confirmation)
- Transfer/finance/contract realism and AI behavior
- National team scheduling/conflicts
- Youth/academy progression over multiple seasons
- Board/press/fan/stadium integration completeness
- UI/UX polish and missing screens per v1.3 spec
- Long career (10+ seasons) stability on expanded DB
- Save/load compatibility across versioned fields

## Next audit step
Expand this list by diffing previous v1.3 prompt requirements and `FEATURE_COMPLETION_MATRIX.md` against code/tests after P0 tests are green.
