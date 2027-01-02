# CURRENT TASK

**Task:** Ship UFU v1.3 properly, implement the remaining v2.0-plan features ("kalan özellikleride ekle"), and provide reports in Turkish ("raporları türkçeyle ver").

**Latest pushed baseline:** `4d8917e` on `main` (v1.3 stabilization commits); working tree is **dirty** with uncommitted v1.3 + v2 remaining-feature changes.

## Completed this session
- Six new v1.3 core modules integrated and wired (casino, partner clubs, fans/tifo, stadium commercial, special events, manager career) — UI: phone apps `casino`/`manager`, career `Club & Fans` (`commercial`) tab, Kasane Teto tribune Easter egg.
- v2.0 remaining-feature batch implemented with safe save defaults + career integration + UI panels + new tests:
  - inbox filters/categorization (`inbox.gd`)
  - club history / rivalries / derbies / records (`club_history.gd`)
  - medical centre / workload / rehab (`medical.gd`)
  - stats history / comparisons / leaders (`stats_history.gd`)
  - club management / chairman / board / TD / transfer approval & veto / sale instructions (`club_management.gd`)
- Tests added: 79 new core checks (inbox 20, club_history 16, medical 15, stats_history 5, club_management 23) + UI checks for new panels.
- Full core suite: 1207 passed / 0 failed (EXIT:0). Two initial failures in the new test code were fixed and re-run green. UI smoke previously 223/0; re-run in progress for the new UI checks.

## In progress / next
- Confirm clean full-core result (1207/0) and final UI smoke count.
- Update remaining stale docs (FEATURE_COMPLETION_MATRIX release row, README counts done: core 1207).
- Review diff, remove temp artifacts, commit/push all verified changes to `main`.
- Verify GitHub Actions green (core, UI, APK versionCode=130 / versionName=1.3).
- Refresh `v1.3` tag/release to the verified commit; verify APK/assets.
- Deliver final report in Turkish (done: `docs/UFU_TURKCE_GELISTIRME_RAPORU.md`).

## Blocked
- Physical Android device/emulator verification unavailable: no `adb`, no device; CI builds the debug APK only.
- `v1.3` tag points to `de3ac93`; existing GitHub release APK is stale (versionCode 126 / versionName 1.2.6) and must be refreshed after verified fixes and green CI.

## Test results (verified)
- Core: 1207 passed, 0 failed (full suite, EXIT:0).
- UI smoke: 223 passed, 0 failed (verified earlier; new UI checks added, re-running).
