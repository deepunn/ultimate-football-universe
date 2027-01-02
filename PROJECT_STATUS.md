# PROJECT STATUS

- **Phase:** v1.3 shipped; v2.0 remaining-feature batch implemented (inbox filters, club history/rivalries, medical workload/rehab, stats history, club management/chairman/TD). Final verification in progress.
- **Date:** 2027-01-02
- **Engine:** Godot 4.8 + GDScript (final decision, see ADR-004)
- **Version:** 1.3 (target versionCode 130 / versionName 1.3)
- **Remote:** https://github.com/deepunn/ultimate-football-universe (public)
- **Latest commit:** `4d8917e` on `main` (dirty working tree with v1.3 + v2 remaining-feature changes, uncommitted)
- **Working tree:** dirty — modified workflow, README/matrix/KNOWN_ISSUES/tracker/missing-features, export presets, career.gd, loans.gd, scouting.gd, in_match_ai.gd, positional_match.gd, career_screen.gd, match_2d.gd, menu_screen.gd, phone_screen.gd, settings_screen.gd, run_tests.gd, test_ui.gd; 9 new untracked core modules (casino, fans, manager_career, partner_clubs, special_events, stadium_commercial [v1.3] + club_history, club_management, inbox, medical, stats_history [v2 remaining]).

## v1.3 systems (shipped, standalone modules on career fields, safe old-save defaults)
casino/betting, partner clubs, supporters/tifo, stadium commercial, special events/awards, manager career (contracts/offers/resign/history). UI: phone apps `casino`/`manager`, career `Club & Fans` (`commercial`) tab, Fenerbahçe Kasane Teto tribune Easter egg.

## v2.0 remaining features implemented this session (bounded, honest levels)
- **Inbox filters:** news categorization (board/transfers/match/media/staff/academy/club), search, priority, action-required flags, summary counts. Pure helpers; reused by phone Messages.
- **Club history / rivalries:** seeded rival clubs, derby detection, result recording (biggest win / heaviest loss margins), season archive, champions, legends, records. State on `career.club_history`.
- **Medical centre:** injury diagnosis, rehab plans (normal/physio/specialist), injury log, workload tracking, injury-risk report, recovery reports. State on `career.medical_state`. Weekly rehab hooks into `_weekly_squad_care`.
- **Stats history:** per-season archive, records (best finish, titles, highest points, top scorer), season comparison (deltas), squad leaders. State on `career.stats_history`.
- **Club management:** chairman & board members, TD shortlist/interview/appointment/dismissal, board transfer approval/veto, sale instructions, season review with dismissal-on-failure at very low confidence, chairman-change hook. State on `career.club_management`.
- UI read-only panels for medical, club history, stats history, club management on the career `Club & Fans` tab.

## Integration (career.gd)
- `_init_backroom()` ensures ClubHistory, Medical, StatsHistory, ClubManagement (plus existing v1.3 modules).
- `_weekly_squad_care()` runs Medical.weekly_rehab + Medical.weekly_workload.
- `start_next_season()` archives season via ClubHistory.archive_season + StatsHistory.archive_season, and runs ClubManagement.on_season_rollover (review/dismissal/chairman change).
- `to_dict()`/`from_dict()` serialize club_management, club_history, medical_state, stats_history with safe defaults for older saves.
- No existing weekly RNG sequences changed (fans/events keep dedicated RNGs).

## Test results (verified)
- **Core:** 1207 passed, 0 failed (full run `1454351 ms`, EXIT:0). Includes 79 new checks across inbox_filters (20), club_history (16), medical_workload (15), stats_history (5), club_management (23). Two initial failures in the new test code were fixed and re-run green.
- **UI smoke:** 223 passed, 0 failed (previously verified). New UI checks added for medical/club-history/stats-history/club-management; re-run in progress to confirm the final count (`/tmp/ui_smoke_final.txt`).

## Honest limits / not done
- Physical Android device verification unavailable: no adb/device; CI builds the debug APK; device QA must be reported separately.
- Full UI redesign, 3D (not used — 2.5D/2D only), deep FM-level systems (full TD interviews, national-team UI/tournaments, full scouting pyramid, health rehab plans beyond basic, full stats visualization UI) remain partial.
- 23 small leagues (<8 teams) skipped vs 298-league target; no fabricated data.
- Some UI copy remains English-only; full TR localization not complete across all career screens.

## Milestones
- [x] Godot 4.8 / GDScript vertical slice, CI Android build, saves, real-world DB pipeline, career loop, AI managers, match simulation, 2D/2.5D match view.
- [x] v1.3 systems (casino, partner clubs, fans/tifo, stadium commercial, special events, manager career) + UI wiring.
- [x] v2.0 remaining-feature batch (inbox, club history, medical, stats history, club management) + core + UI integration + tests.
- [ ] Physical Android device install/launch/smoke test (blocked/unavailable here).
- [ ] Full 298-league coverage (275 leagues; 23 small leagues skipped).
- [ ] Refresh v1.3 tag/release (APK versionCode=130 / versionName=1.3) after green CI.
- [ ] Replace docs/ photos and refresh README screenshot section (separate follow-up request).
