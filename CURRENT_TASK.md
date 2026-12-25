# CURRENT TASK

**Task:** v1.1.0 batch - living match, living world, living stadium (in working tree, pending final commit/push).

**Committed baseline:** v1.0.0 (`cec1ef3`, main pushed) - 768 core + 173 UI.

**Completed in this batch (all in the working tree):**
- Match engine & opponent AI: live AI tactic adaptation (`AiManager.adapt_tactics_in_match`), situational urgency (chasing/leading/man down), stamina-driven fatigue in decisions/shooting/crossing/passing/press, coordinated numbers-based pressing, persistent goal-side marking cache, deterministic rng in AI manager dismissals, points-per-game satisfaction.
- Transfer realism: bonus packages (signing/loyalty/appearance/goal), signing-bonus bridging, fee installments paid at rollovers, player exchanges, AI bidding wars, deterministic rng, compact-save fields with old-save defaults.
- Player realism (`player_realism.gd`): confidence (20-90), leadership (1-99, captain = top leader), sparse symmetric relationships, squad chemistry, post-match updates, weekly dynamics; wired into match head state, career weekly loop, compact saves, UI (CONF column, captain markers, profile bars) and 2D/3D armbands.
- Audio: original 14-cue stereo WAV pack (46 MB) generated procedurally by `tools/gen_audio.py`, runtime loader `audio_library.gd` with loops/aliases/synth fallback, match layers (ambience, chant, rain, one-shots), looping menu theme, UI click/hover.
- Typography & UI: bundled OFL Barlow + Barlow Condensed fonts with licenses; display/black/semibold type scale across UI.
- Graphics: procedural texture studio (grass albedo+normal, crowd stands, glow, vignette, grain, beam), rebuilt 2D match presentation (textured pitch, crowd, floodlights, confetti, trail, kit patterns, detailed players), rebuilt 3D stadium (textured striped pitch, tilted crowd slabs, two-tier stands, roofs/LED fascia, corner pylons/floodlights, grading/glow/fog, closer camera, hero camera), night-stadium menu key art + backdrop, procedural club crests, app icons.
- Packaging: version 1.1.0 / versionCode 110; `include_filter` includes raw `assets/*`; launcher icons wired.

**Remaining for this batch:**
- Final core + UI suite run on this tree (results below).
- Commit + push to `main`; attempt Android export and record APK size/SHA256; refresh `docs/screenshots/`.

**Tests:** core 906 passed, 0 failed; UI 177 passed, 0 failed.

**Version:** v1.1.0 (versionCode 110).

**Rules:**
- Both test suites must be green before committing.
- Old saves must keep loading; never claim tests without running them.
