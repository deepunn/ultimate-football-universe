# CURRENT TASK

**Task:** Stoppage-time + 2.5D match flow bugfix/polish pass (local verified, **uncommitted**). Agent work in progress on the working tree; docs are being kept honest/synced.

**Latest pushed baseline:** `18028b2` on `main`.
**Local verified tests (2026-12-26, before/around latest local changes):** core **1041 passed, 0 failed** (`tests/run_tests.gd`); UI **217 passed, 0 failed** (`tests/test_ui.gd`). Not re-run by this docs-only pass.

**Completed locally (uncommitted):**
- Stoppage time simulation: deterministic added minutes after each half (`added_time_1/2`), extra ticks simulated, 45+/90+ clock support.
- 2.5D/timeline fix: display-minute to timeline-tick mapping (`_minute_to_tick`) so stoppage frames/events play correctly (not frozen/compressed to wrong ticks).
- First-half/HT/2nd-half flow: halftime pause respects stoppage end; second-half resume starts cleanly; HT subs not re-applied; refresh/live re-sim keeps pause point consistent.
- Match screen: 45+X/90+X display, float-minute score/event handling, pause->HT->start-second-half no longer starts stuck at 0x speed.
- Engine ordering: float event sort, half marker placed after stoppage before HT talk/subs.
- Docs touched: `MATCH_ENGINE_ARCHITECTURE.md`, `PC_HANDOFF.md` (stoppage status).

**Not claimed done (honest):**
- Real-device Android test/export not run (skipped by request / no device in this environment). CI must confirm APK build.
- Cup knockout extra time / penalties not simulated in positional flow (stat cup resolves draws by pens, but no extra-time play).
- Real-data target 158/298/4393 not reached (no fabricated data; current 124/166/2517).
- Full Turkish localization and visual QA still incomplete.

**Next safe step:** commit green batch when allowed, push `main`, confirm CI; then cup ET/penalties UX/logic and real-data expansion.
