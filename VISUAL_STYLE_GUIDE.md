# VISUAL STYLE GUIDE

Design language for Ultimate Football Universe (Godot 4.8 / GDScript, GL Compatibility, Android-first). This guide describes the implemented style in the working tree as of 2026-12-26; it is not a claim that every screen has been visually inspected on a physical Android device (see `TEST_REPORT.md`).

## 1. Design principles

1. **Broadcast-first, data-dense but readable.** Dark, low-glare surfaces; gold used for emphasis and primary actions, not decoration.
2. **Purposeful chrome.** No random gradients or filler cards. Panels exist to group a real decision or a live match value, and each control is wired to simulation logic.
3. **Pitch stays visible.** During a live match, overlays are anchored to edges (scoreboard/top-right buttons, compact own-XI strip at the bottom, modal sheets only while paused). Nothing permanent covers the playing surface.
4. **Touch-first hit targets.** Primary buttons ≥ 36-46 px tall, compact HUD buttons have explicit minimum widths, dangerous/primary actions are colour-accented.
5. **Motion is information.** Reduced-motion mode disables non-essential camera/flash/particle effects; fades and slide-ins are short and directional.
6. **Honest assets.** Real photographs only when licensed and attributed; no AI-generated faces; no real club crests; procedural figures are stylised.

## 2. Palette and themes

Defined in `godot/scripts/ui/ui.gd`, persisted via `AppSettings.palette(mode)` (default / colour-blind safe / high contrast):

| Token | Default | Use |
|---|---|---|
| `BG` | `#0E1116` | App background |
| `SURFACE` | `#161A21` | Panels, cards |
| `SURFACE2` | `#1F242D` | Nested panels, inputs |
| `SURFACE3` | `#2A303C` | Elevated controls |
| `GOLD` | `#D4AF37` | Primary accent, headers, key values |
| `GREEN` / `GREEN_LIGHT` | `#2E7D32` / `#43A047` | Positive states, confirmations |
| `RED` | `#E53935` | Errors, red cards, destructive/urgent states |
| `TEXT` | `#E8EAED` | Primary text |
| `MUTED` | `#9AA3B2` | Secondary labels, metadata |
| `OUTLINE` | `#3A4150` | Borders, separators |

Match HUD adds translucent dark panels (`rgba(4-10, 6-12, 9-16, 0.72-0.95)`) with a thin top highlight and a 4-5 px colour bar for the event/team accent. Club colours are derived from club data, darkened when too light, and away colours are swapped/differentiated when too close to home (colour-distance check).

## 3. Typography

- **Barlow** (Regular/Medium/SemiBold/Bold) for body text and controls. Loaded from raw TTF so it works in exported builds without the editor import cache.
- **Barlow Condensed** (Medium/SemiBold/Bold/ExtraBold) for headers, scores, labels over data (`UI.bold_font()`).
- Sizes: screen titles 22-28, section labels 11-14 uppercase with letter spacing via bold condensed, body 13-15, micro labels 9-11, match clock/score 20-32. Shirt numbers scale with player size.
- Uppercase is reserved for short labels/buttons (e.g. `CHANGE TACTICS`, `SHOUT AT PLAYERS`, `HALF TIME`); sentences stay sentence-case.
- Truncation: compact chip names clip/ellipsis; wrapped labels used for descriptions.

## 4. Layout and spacing

- Base spacing unit 4 px; common gaps 6/8/10/14/18/22; panels use 10-18 px padding and 10-14 px radius.
- Responsive breakpoints and phone-width stacking live in `responsive.gd`; career sidebar collapses on narrow screens; menus/settings stack columns; squad tables drop secondary columns.
- Bottom sheets/modals (`_sheet`, `_tactics_modal`) are full-rect dark scrims with a centred card; the match clock freezes while they are open and resumes on close/apply. Half-time and full-time panels are full-screen scrim panels because the match is intentionally paused.
- Safe areas: HUD anchors respect margins; the top scoreboard/touchline row and bottom XI strip are inset from screen edges.

## 5. Match presentation (2.5D)

Implemented in `godot/scripts/ui/match_2d.gd`.

### Pitch and backdrop
- Perspective-projected 105 × 68 m pitch with striped grass polygons, touchlines, centre circle, boxes, goals, corner arcs; procedural grass/crowd/glow/vignette textures cached once (`_load_textures`).
- Team/crowd atmosphere via vignette, subtle ball trail, weather overlay (rain/snow/fog driven by match weather), goal confetti.

### Players (Taso-card-inspired)
- Each player gets a deterministic look from a hash of player id (`_make_look`): one of 6 skin tones, 8 hair styles (`short`, `buzz`, `curly`, `long`, `afro`, `ponytail`, `bald`), 7 hair colours (bald uses skin shade), body build factor 0.88-1.12, height factor 0.94-1.08, facial hair variant 0-4, boot colour from 6 options, GK gloves. Looks stay stable across matches and differ between squad members; fallback look only for missing ids.
- 2.5D depth cues: figures lower on screen (nearer camera) scale up (0.86-1.14), ground shadows are two-lobe ellipses that shrink with jump height/celebration, draw order sorts by pitch `y` so nearer players overlap farther ones, possession ring under the ball carrier, captain armband for highest-leadership player per side, shirt number with dark outline when figures are large enough.
- Team kits: club primary/secondary colours, kit pattern from club id (stripes/sash/plain), GK alternate kit, collar/sleeve/shorts/sock details, rim shadow, glossy shoulder highlight.

### Animation and actions
- Locomotion: two-segment legs and arms (thigh/shorts, sock, boot with highlight; sleeve, forearm, hand/glove), run cycle driven by speed + phase, slower walk pose when speed is low, facing direction smoothed toward movement/ball, header jump lift, turn detection on sharp direction change, ball-carrier change triggers control/intercept.
- Event/context actions (`_start_action`, durations in constants): pass (kick leg + arm shape), shot (bigger leg swing, body lean), dive (dedicated horizontal GK dive pose with trailing legs and two gloves), header (jump + arms), tackle (slide/lunge), intercept (reach), control (cushion touch), turn, walk (subs), celebrate (arms up, small bounce, confetti), frustration (hands on head, sad mouth/brows, e.g. miss/injury/offside), defender tackle triggered when opponent closes on the carrier. All action poses derive from `_action_time/_action_total` so they are frame-rate independent and respect `reduced_motion` for camera/flash effects.
- Facial expression: eyes with catchlight, brows tilt on frustration/tackle, mouth changes for celebrate/frustrated/neutral, beard variants, ear/cheek/neck shading; hair rendered behind and in front of the head for long/afro/ponytail styles with ponytail sway.
- Every visible figure is drawn procedurally; no bitmap faces/AI images are used in match view.

### Ball and overlays
- Ball follows recorded 3D trajectory (`x`, height `y`, `z`) with shadow, height offset, trail when fast/airborne.
- Goal: full-screen dim + large `GOAL!` gold text with scorer pill, confetti burst, celebration state, important-play camera timer. Key-chance/event toasts (SAVE, OFF TARGET with `KEY CHANCE` for xG ≥ 0.22, OFFSIDE, YELLOW/RED CARD, INJURY, SUBSTITUTION, PENALTY) appear below the top safe area with accent bar and fade; goals use the dedicated flash instead of a duplicate toast.
- Ticker text uses shared broadcast commentary (`commentary.gd`).

### Cameras
- Modes (cycle order preserved for compatibility): `broadcast` (ball-follow + key-moment zoom), `full` (whole pitch), `tactical` (slightly tighter), `ball` (close follow), `free` (manual drag/pan), `important` (auto key-play camera). Broadcast auto-zooms/tracks on important events; zoom clamped and camera center clamped so pitch edges never leave the viewport.
- User zoom: mouse wheel or two-finger pinch scales 0.65-2.4x (`get_zoom`), preserved across modes.

## 6. Match UI layout (`match_screen.gd`)

- **Top-left:** competition + weather label, `CAM · <mode>` button and `2D/3D` view toggle. (3D is the legacy compatibility view; 2D/2.5D is default.)
- **Top-right:** compact broadcast scoreboard with crests, home/away names, score, clock and live status (`LIVE`/`HT`/`FT`), plus two adjacent touchline buttons directly below/next to it: `CHANGE TACTICS` and `SHOUT AT PLAYERS` (FM Touch-style). Buttons hide and disable appropriately at half-time/full-time or when live interventions are unavailable. A short notice pill confirms applied changes.
- **Bottom:** compact own-XI strip with 11 player chips: shirt number, short name, position, live rating and energy bar. Tapping a chip opens the player action sheet (clock freezes while open). Chip/pill labels are localized (EN/TR) where applicable.
- **Player action sheet:** modes `actions` (Call Out / Substitute, energy, rating, short hint), `talk` (4 TeamTalk shouts, applies a real `talk` live change), `sub` (validated bench list; GK rule, max 5 subs, sent-off/injured/already-subbed checks, clear rejection notice).
- **Tactics modal:** formation cycler (`ClubData.FORMATION_SLOTS`) and five levers (`mentality`, `pressing`, `tempo`, `width`, `passing_risk`) with steppers; Apply sends formation/tactics live changes; Cancel/close leaves state untouched.
- **Transport:** pause/play, speed cycle 0.5x/1x/2x/4x, replay last goal (when available), camera, 2D/3D, skip (jumps to next half-time break or full time and applies events). Hides/disables sensibly at break/full time.
- **Half-time panel:** score, first-half stats summary, red-card/injury notices, 4 team-talk options with effect preview (localized options/effects), formation + mentality/pressing/passing risk, substitution builder with undo and GK validation, enable/disable of Start Second Half.
- **Full-time panel:** score with WIN/DRAW/LOSS badge, manager assessment, next match, key events list, match stats comparison, top performers, ratings button; Continue finalises if needed, autosaves and returns to career. Full-time is the commit point for the round (`app.finalize_match()`).
- **Ratings panel:** sortable-style list of both sides' player ratings, goals/assists/minutes, MOTM badge.

## 7. Motion and feedback

- Match speed clock is real-time at 1x (90 minutes in 90 minutes); speed control scales presentation only.
- Camera smoothing uses delta-based lerps (follow rate 3.0 normally, 4.6 in important/ball modes; zoom rate 2.6).
- UI transitions/sheets use short fades; reduced-motion setting disables goal flash, camera key zoom and confetti and shortens pulse effects where checked.
- Audio feedback: click/hover UI cues, whistle/kick/net/post/crowd cues from the original 14-cue pack; ambience/chant/rain layers follow match state.

## 8. Accessibility and localization

- Settings: UI/text scale, reduced motion, colour-blind-safe and high-contrast palettes, sound volume/mute; persisted in `AppSettings`, applied at boot. Colour modes restyle the global `UI` palette.
- Localization: EN/TR toggle in settings (`I18N.lang`), `I18N.t(key)` for keys, `I18N.tr2(en, tr)` helper (must not be named `tr` - collides with `Object.tr`). Match HUD, touchline buttons, own-XI strip, player action sheet, tactics modal, live notices, full-time panel and TeamTalk options/effects are localized. The half-time panel still contains hard-coded English sentences for its descriptive copy (see `UI_UX_AUDIT.md`); this is a known gap, not claimed complete.
- Icons/labels combine colour + text (energy bars have % tooltips, badges have words).

## 9. Asset rules

- Country flags: Flagcdn PNGs (124, one per country code).
- Portraits: Wikimedia Commons CC BY / CC BY-SA only, per-file attribution in `docs/commons_photo_attribution.tsv`; never mix with AI-generated faces.
- Club crests: procedural `ClubCrest` from colours/name, never official logos.
- Fonts: Barlow / Barlow Condensed OFL 1.1.
- Audio: original procedural synthesis only.
- Textures: original procedural or in-project art only.

## 10. Known visual gaps / next polish

- No physical-device visual QA of the redesigned match UI yet; headless UI tests cover structure and state, not pixel quality (local Android export/device unavailable - see `TEST_REPORT.md`).
- Half-time panel descriptive copy is English-only; legacy ratings panel header labels are English-only.
- 2.5D figures are stylised vector-like shapes, not skeletal sprites; animations are procedural pose blends, adequate for mobile broadcast view but below a studio animation system.
- No added-time visuals (stoppage time not simulated).
- Match screenshots in `docs/screenshots/` predate the latest redesign and should be recaptured on device.
