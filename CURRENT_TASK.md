# CURRENT TASK

**Task:** v0.90.0 batch - individual player instructions (roadmap A11) on top of the v0.80.0 backroom staff batch.

**Done in this batch (both suites green: 754 core + 173 UI):**
- `scripts/core/instructions.gd`: eleven bounded individual instructions (balanced, attack, defend, press, hold, shoot, pass, wide, inside, tight, zonal), each a factor set (shape y/x, shot/pass weights, chase membership, tackle attempt, marking weight, stamina cost).
- Positional engine integration (`positional_match.gd`): instructions travel in the match plan for both halves and substitutes; shape duty shifts target position and lateral width, press/hold change the chase set (`_chase_set`), shoot/pass tilt decisions, tackle scales duel attempts, tight/zonal set marking distance, stamina scales drain. Defaults are exactly neutral (calibration unchanged).
- Career: `Career.instructions` persisted in saves with empty defaults for old saves, stale/unknown entries pruned on load, `instruction_plan()` feeds only real club players; Tactics tab has an INDIVIDUAL INSTRUCTIONS panel with a cycle button per starting-XI player.
- 45 new core checks and 2 new UI checks (behavioural proofs for every instruction family, determinism, save roundtrip, UI cycling).
- Docs updated: `ARCHITECTURE_DECISIONS.md` (ADR-037), `UFU_PROGRESS.md`, `NEXT_ACTIONS.md`, `UFU_INTEGRATION_ROADMAP.md`, feature matrices; version fields consistent (0.90.0 / versionCode 90).

**Exact state to continue from:**
- Commit and push the v0.90.0 batch (both suites verified green on this tree: 754 core, 173 UI).
- Then continue `UFU_INTEGRATION_ROADMAP.md` / `NEXT_ACTIONS.md` without small commits: next large batch may be v0.95.x or directly the next major batch; keep coarse cadence (large coherent batches only).
- Roadmap priorities next: remaining engine depth (AI managers choosing instructions, GK distribution, more off-ball runs, adaptive opponent AI), then management systems (transfer market realism, scouting depth, board/ownership, regulations/finance, advanced youth U19/U21, national teams, analytics, media/supporters), living world, save reliability, live in-play management. Presentation/visual overhaul stays last (people in phone/press conference with random journalist included there).
- Long-term video-learning AI docs exist (`UFU_VIDEO_LEARNING_RESEARCH.md`, `UFU_SELF_LEARNING_AI_ROADMAP.md`) and stay on the roadmap.
- Final step: only when all major systems are genuinely complete/tested, bump to 1.0.0 (versionCode 100), write release notes, and create the single big tag/GitHub Release.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release (already indicated: finish everything then one big v1.0.0 release).
