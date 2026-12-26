# UI / UX AUDIT

Audit date: 2026-12-26. Scope: entire Godot UI after the match/UI redesign batch, with emphasis on the live match experience. Method: code inspection of `match_screen.gd`, `match_2d.gd`, `ui.gd`, `career_screen.gd`, `app.gd`, `i18n.gd`, `responsive.gd`; headless UI smoke suite `godot/tests/test_ui.gd` (216 passed, 0 failed locally); no physical-device or emulator visual inspection was possible (local Android export fails under PRoot; no device attached). Findings marked "verified by test" are state/structure checks, not visual sign-off.

## 1. Executive summary

The match screen has been redesigned around an FM Touch-style layout: a top-right broadcast scoreboard with adjacent `CHANGE TACTICS` / `SHOUT AT PLAYERS` touchline buttons, a bottom own-XI strip that opens a per-player action sheet (call out / substitute), a live tactics modal, a pause-aware half-time panel, and a full-time summary panel that commits the round at full time. Live interventions are real: they re-simulate the current half deterministically and refresh the 2.5D view in place. The 2.5D view now runs a real 90-minute clock at 1x with speed/pause/skip/replay, six camera modes, pinch/wheel zoom, event toasts and key-chance/goal overlays, plus per-player procedural looks and action animations.

What is still not "complete/premium":
- No device visual QA of the redesigned layout; narrow-phone crowding on the 11-chip bottom strip and the wide names (172 px min width each) in the top-right scoreboard is likely and unverified.
- Half-time panel descriptive copy is still hard-coded English; ratings panel and a few HUD labels are English-only.
- Only 13 real player portraits exist (licensed); the rest of the database uses placeholder treatment. Real crests are not bundled (procedural crests only).
- Database is 124 countries / 166 leagues / 2,517 clubs, not the 158 / 298 / 4,393 target.
- 2.5D player art is procedural vector-style, not a studio-quality sprite/animation system; touchline UX is functional, not yet tuned through playtesting.

## 2. Live match screen

| Area | Status | Notes / evidence |
|---|---|---|
| Top-right scoreboard | Implemented | Crests, home/away names, score, clock + `LIVE`/`HT`/`FT`. Score recomputed from events at the live minute and refreshed on goal/live replay (`test_ui` checks scoreboard sync after second-half replay and at FT). |
| Adjacent tactics/shout buttons | Implemented, verified by test | `CHANGE TACTICS` (166 px min) and `SHOUT AT PLAYERS` (166 px min) in a column directly beside the scoreboard. Visible during live play; disabled at HT; hidden at FT. |
| Top-left competition/weather + CAM + 2.5D toggle | Implemented | Weather label appears when match weather exists. Camera button cycles modes; view toggle switches 2.5D/legacy 3D while preserving minute. |
| Bottom own-XI strip | Implemented, verified by test | 11 chips (#, short name, position, live rating, energy bar), tap opens sheet, refreshes after subs/sent-off, hides at FT. Strip builds once per change, energy bars update once per match minute (not every frame). |
| Player action sheet | Implemented, verified by test | Modes actions/talk/sub; opening freezes match clock via `set_speed(0)` and restores previous speed on close/apply; 4 TeamTalk shouts recorded as real `talk` events; live sub validated (GK rule, max 5, bench/out/sent-off/injured checks); rejection notice shown. |
| Tactics modal | Implemented, verified by test | Formation + 5 levers (mentality, pressing, tempo, width, passing risk); Apply sends formation/tactics live changes, re-simulates current half via Career, refreshes payload and resumes clock; Cancel/close unfreezes safely. |
| Transport controls | Implemented, verified by test | Pause/Play, speed 0.5x/1x/2x/4x, Replay last goal (follows `has_replay`), camera, 2.5D/3D, Skip; pause freezes clock, resume restores; Skip halts at HT if not yet reached, then finishes and finalises at FT. |
| Ticker / event text | Implemented | Shared broadcast commentary; localized kick-off text; event labels from Commentary. Goal banner + 2.5D goal flash/toast. |
| Half-time panel | Implemented, partially localized | Score, first-half stats, red-card/injury notices, 4 team-talk options + effect preview (localized via TeamTalk/I18N), formation/3 tactics, sub builder with undo and validation, Start Second Half. Descriptive sentences, section headers and buttons remain English-only. Panel pauses/hides skip and disables top-right live controls. |
| Full-time panel | Implemented, verified by test | Score, WIN/DRAW/LOSS badge, manager assessment, next match, key events, stats comparison, top performers, Ratings button; Continue finalises if not yet committed, autosaves, returns to career. Panel, labels and full-time live-update are localized. |
| Ratings panel | Implemented | Both teams' ratings, goals/assists/minutes, MOTM; header/close labels still English-only. |
| Live-change feedback | Implemented | Notice pill for applied changes / failures; refresh cannot desynchronise event cursor or replay shown events (`refresh_result(keep_minute=true)`). |
| Sheet/modal pause safety | Implemented in code | `_freeze_for_overlay` / `_unfreeze_overlay` preserve previous speed multiplier; `_on_match_halted` closes sheets/tactics and resets flags. Edge case: opening a sheet while manually paused keeps pause state (restores speed only if `_speed_mult > 0.01`); verified by code path, not device. |

### Match 2.5D presentation
- Real 90-minute clock at 1x (`_speed = 90/5400`), verified by UI test.
- Mouse wheel/pinch zoom changes `get_zoom`; camera modes include `broadcast`, `full`, `tactical`, `ball`, `free`, `important`; camera/zoom clamped to pitch.
- Deterministic per-player looks and 13+ action types implemented; no raster faces, no AI images.
- Goal flash, scorer pill, confetti, key-chance toasts, substitution toast with player names.
- Motion settings: reduced motion disables goal flash/confetti/pulse ring movement/key zoom. No device frame-rate measurement of the new draw path yet.

## 3. Other screens (spot audit)

| Screen | Observations | Recommendation |
|---|---|---|
| Main menu / new career | Hero backdrop banding fixed previously; 124 flags wired in country selector; licensed portrait infrastructure exists. | Recapture menu/new-career screenshots after final data; verify country list scrolling with 124 entries on phone. |
| Career hub | Sidebar nav collapses on narrow widths; dashboard, squad, tactics, transfers, media, analytics, table, training, staff, boardroom, finances, youth, editor tabs all covered by UI smoke tests. | Continue reducing long-list rebuilds where not paginated; measure open times on device. |
| Squad / Player profile | Portrait slot auto-uses licensed photo when present; 13 real photos; others placeholder. Player talk and training flows tested. | Add pagination/virtualization check for large squads; mark unlicensed portraits honestly in UI. |
| Set pieces / press room | Press-room fake face/body models removed; speaker badge/podium design. | Device visual check for text overflow in long questions. |
| Phone apps | Messages, news, bank, calendar, contacts, social, table, settings covered by tests. | Keep. |
| Settings | UI/text scale, reduced motion, colour modes, sound volume/mute persisted and tested. | Verify all new match overlays actually scale with text scale on device (some fixed heights may clip). |

## 4. Localization audit (EN / TR)

- `I18N.lang` toggle and `I18N.t(key)` keys added for match HUD, touchline buttons, live notices, own-XI strip/tooltip, action sheet, tactics modal, full-time panel, TeamTalk options/effects. `I18N.tr2(en, tr)` used where inline pairs were needed (helper must not be named `tr`; it collides with `Object.tr` and broke parsing previously).
- **Known gaps (honest):** `_refresh_halftime` descriptive copy, section headers, `UNDO SUB`, `MAKE SUB`, `START SECOND HALF`; ratings panel header/close; some `_build_overlay` camera button labels (`CAM · BROADCAST`, `2.5D CAM`); other career screens are mostly English. Do not claim full Turkish localization.

## 5. Accessibility audit

- Colour modes (default / colour-blind safe / high contrast) apply through `UI.apply_palette`; tests cover palette apply/persist/restore.
- Reduced motion is respected in Match2D key effects; should be spot-checked on device for all UI transitions.
- Touch targets: main HUD buttons 36-46 px tall; XI chips 44 px tall; stepper buttons 34 px; sheet action buttons 48 px. Top-right 166 px buttons × 2 in a column may be tight next to a 172×2 px name scoreboard on small landscape phones (total scoreboard ~430 px + buttons 166 px + margins ≈ 630 px); on 720p landscape (1280 px) fine, on 640-800 px width likely overlap/crop risk. Needs device/layout verification or a responsive collapse.
- Text sizing: 9-10 px labels in XI chips and scoreboard live label are small; readable on tablet, questionable on phone.

## 6. Performance / state hygiene

- `MatchScreen._process` updates text only when values change; score recomputed on minute change / goal dirty flag, not per event loop; own-XI energy updates once per match minute; live controls no longer refreshed every frame.
- Match2D caches textures and per-player looks; `_ellipse` falls back to `draw_circle` for sub-1.6 px radii (fixed headless polygon triangulation errors observed during testing).
- Teams: `_refresh_looks` only on setup/HT/live refresh/subs, not per frame.
- Potential per-frame cost: drawing 22 detailed procedural figures every frame in `_draw` (Godot immediate-mode `_draw`) — acceptable for 22 figures on mobile GPU in GL Compatibility per design, but not yet profiled on a physical Mali device.

## 7. Recommended next UX work (priority order)

1. Device/emulator visual QA of match landscape and portrait-phone layouts; capture new screenshots; fix top-right overlap and XI-strip legibility (e.g. horizontal scroll chips or two rows on narrow widths).
2. Finish TR localization for half-time panel and ratings panel; add a regression check that TR toggle changes key HT labels.
3. Add responsive breakpoints for the match HUD (compact scoreboard widths, hide secondary labels on narrow widths).
4. Profile Match2D `_draw` frame time on device; reduce redraw frequency or cache static pitch layer if needed.
5. Continue real-data/licensed-asset expansion with verified records only.
