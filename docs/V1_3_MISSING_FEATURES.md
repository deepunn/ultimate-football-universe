# UFU v1.3 Missing Features / Gaps (Updated)

Date: 2027-01-02
Basis: current working tree, code inspection, local test runs, and the v2.0 plan (`/root/.opencode/plan/v2_development_plan.md`). This is an honest gap list, not a claim that every item from the broad v2.0 plan is complete.

## Resolved / addressed in the v1.3 stabilization

### MF-001 - Season rollover regression (P0)
- Restored the normal `start_next_season()` rollover path in `godot/scripts/core/career.gd`; the fast-forward branch is retained only as a cheap test path.
- Normal rollover includes league advancement, promotion/relegation, contracts/free agents, cups/continental history, loans return, national duty cleanup, and the new v1.3 season rollovers.
- Verification: targeted and full core suites (see final test results in `PROJECT_STATUS.md` / `docs/FINAL_QA_REPORT.md`).

### MF-002 - UI smoke season rollover compatibility (P0/P1)
- `App.start_next_season()` accepts `(skip_preseason, fast_forward)` and forwards to the career; UI smoke uses the fast-forward test path to avoid simulating every remaining league round on the expanded database.
- Verification: UI smoke test result is recorded in `PROJECT_STATUS.md` / `docs/FINAL_QA_REPORT.md`.

### MF-003 - v1.3 feature fold-in traceability (partial)
- Added and integrated six standalone systems: casino/betting, partner clubs, supporters/tifo, stadium commercial, special events/awards, and manager career (contracts/offers/resign/history).
- Added UI access through phone apps (`casino`, `manager`) and the career `Club & Fans` tab (`commercial`), plus the Fenerbahçe Kasane Teto tribune Easter egg.
- Added core checks and UI smoke coverage; `FEATURE_COMPLETION_MATRIX.md` records per-system levels.
- This is a partial fold-in of the broad v2.0 scope, not 100% completion.

### MF-004 - Physical Android device verification (BLOCKED)
- No physical device/adb in this environment; install, launch, logcat, touch performance and real-device rendering remain unverified.
- CI builds and verifies the debug APK with `aapt`/`apksigner`; user-side install report is still required before claiming device readiness.

### MF-005 - Visual reference audit / refreshed screenshots (OPEN)
- No new real-device captures or FM/WLF reference video review in this pass.
- Replacing the repository docs photos and refreshing the README screenshot section remains a separate follow-up request.

## v2.0 plan areas still incomplete or partial

These are real gaps relative to the broad FM/WLF-inspired plan; the shipped v1.3 implements a bounded subset:

- **Full UI redesign:** no unified redesign of every screen; existing screens remain functional with targeted additions (Club & Fans tab, two phone apps).
- **Club management depth:** no technical-director candidates/interviews/contracts, board transfer approval/veto, sale instructions, board members, chairman changes, or automatic dismissal-on-failure flow. v1.3 uses explicit resign/job-offer APIs and conservative user dismissal logic.
- **Tactics/training depth:** existing formations, roles, instructions, sliders, focus training and development are present; opponent-analysis depth, specialist coaching assignments and broader individual training programmes are not complete.
- **Transfers & contracts:** offers, counter-offers, bonuses, installments, exchanges, loans, free agents, scouting, transfer windows and AI activity exist; loan-to-buy/loan fees, agents, sell-on clauses, contract extensions/terminations UI, and richer transfer history remain incomplete. Installment clearing still has an edge-case leak if the selling club cannot cover the remaining balance.
- **Partner clubs:** v1.3 adds youth/loan/commercial/scouting agreements, fees, renewals, termination, weekly commercial income, youth multiplier, key-player loan priority and scouting bonus; shared infrastructure and deeper inter-club relations are not implemented.
- **Stadium & commercial:** ticket pricing/demand, VIP, shop, advertising, opt-in memberships, operating costs and a commercial UI are added; core `Boardroom.stadium_expand()` exists with construction tracking, but it is not exposed in the commercial/boardroom UI and commercial capacity-renovation workflows are incomplete.
- **Fans & stands:** supporter groups, moods/influence, satisfaction, tifos, protests and result reactions are added; away-fan allocation UI, broader fan culture/chants systems and deeper board/player reactions are partial.
- **Media & press:** press conferences, board objectives, media review, rumours and social posts exist; post-match/transfer statements, player interviews, wider pundit layers and disciplinary consequences are partial.
- **Messages & inbox:** phone Messages with unread tracking exists; advanced inbox features (priority/category filters, search, action-required workflow across all sender types) are not complete.
- **Cups & international:** national cup and continental club competitions exist (including user extra time/penalties in cup ties); other countries' national cups and preliminary continental qualifying rounds are not implemented.
- **National teams:** basic squad/call-up/duty availability/reconciliation and a simulation helper exist; no national-team UI, tournaments, qualifiers or automatic call-up scheduler.
- **Scouting & youth:** scouting assignments/reports and youth academy intake/development/promotion/release exist; regional scouting specialisations, reserve teams, youth coaches/contracts/loans/tournaments and youth national teams are incomplete.
- **Health & injuries:** injuries, recovery days, fitness and medical-centre/facility effects exist; detailed injury types, treatment/rehab plans and workload reports are partial.
- **Stats & analysis:** match stats, xG, ratings, MOTM, xA, PPDA, heatmaps, passing networks and reports exist; full historical season/career comparison and richer visualisation UI are partial.
- **Manager life / special events / casino:** v1.3 adds manager contracts/offers/resign/history, deterministic systemic events/awards, and a personal-bank casino with 1X2 betting/slots/blackjack and daily limits; broader manager social/press relations, club crises/rivalries/legends history and live-service depth are partial.
- **Database target:** current shipped data has 159 countries / 275 leagues / 5,390 clubs / 110,196 players; 23 small leagues (<8 teams) are skipped versus the 298-league target.
- **Performance:** expanded database test/load times are long in this constrained local environment; Android memory/performance and simulation speed need on-device verification and further optimization.
- **Presentation:** 2.5D is the only match view (no 3D); player sprites remain procedural without skeletal animation, and art polish is below commercial match engines.

## Next honest audit step

- Run the full core suite and UI smoke test to completion, push verified changes, confirm CI green, republish the v1.3 release APK with `versionCode=130` / `versionName=1.3`, then perform the requested docs-photo replacement and README refresh.
