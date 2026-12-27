# ROADMAP

Status as of 2026-12-26. Latest pushed baseline on `main`: `18028b2` (`Test and document stoppage-time support`). Local working tree has **uncommitted stoppage/polish work** and agent work is in progress; this roadmap reflects honest current state, not a claimed release. No release is authorised or cut.

## North star

A complete, premium Android football management game: real playable world football, live touchline management, a readable broadcast-style 2.5D match, deep career systems, and honest data/assets where every league, club, flag and photo has a verifiable source and licence.

## Current baseline (measured, not aspirational)

| Area | Current state | Target / gap |
|---|---|---|
| Real-world database | 124 countries, 166 leagues, 2,517 clubs, 62,915 players (57,889 real, 5,026 generated fillers; 2,221 clubs with real squads) | 158 countries, 298 leagues, 4,393 clubs → gap 34 countries / 132 leagues / 1,876 clubs |
| Match engine | 22-agent positional engine, deterministic stoppage/added time (45+/90+), live re-simulation from RNG snapshots, set pieces, weather, injuries, cards, AI tactics | Extra time and shootouts in positional knockout flow, more realism passes |
| Live match UI | Top-right scoreboard + touchline buttons, bottom own-XI strip, call-out/sub sheet, live tactics modal, HT and FT panels | Device visual QA, narrow-phone responsive layout, HT/ratings TR localization |
| 2.5D view | Real 90-minute clock, timeline sync, per-player procedural looks, 13+ action poses, 6 cameras, pinch/wheel zoom, key-chance/goal overlays | Animation/animation variety polish, device frame-time profiling, skeletal-quality upgrade if feasible |
| Assets | 124 Flagcdn flags (1:1 with DB countries), 13 Wikimedia Commons CC BY/SA portraits, OFL Barlow fonts, 14 procedural audio cues, procedural textures/crests | More licensed portraits/crests with verified records; never mix AI faces; recapture screenshots |
| Tests | Core **1041/0** + UI **217/0** last verified locally (2026-12-26, before/around latest local changes; see `TEST_REPORT.md`); CI runs both headless before APK build | Re-run after uncommitted polish settles; CI green after push; device/emulator QA; physical-device verification |
| Build | CI Android workflow builds/signs debug APK | Local export crashes under PRoot (blocker); no local APK in this batch |

## Near-term (next autonomous batches)

### 1. Verification and release hygiene
- Stabilise/review local uncommitted stoppage/polish work; keep docs honest; do not mix debug scratch files (`_debug_*.gd`, `opencode.jsonc`) into commits.
- Re-run core+UI tests when code changes settle, then push green batch and confirm GitHub Actions Android build succeeds on CI.
- Physical-device test plan (install, launch, new career, live match at 1x/4x, pinch zoom, touchline buttons, HT/FT flow, save/load) — **requires user device/action; currently unavailable**.
- Recapture match UI screenshots after device/emulator run; update docs.

### 2. Match UX polish
- Responsive match HUD: compact top-right scoreboard/button layout for narrow landscape phones; horizontal-scroll or wrap own-XI chips for legibility; verify touch targets.
- Complete Turkish localization for half-time and ratings panels; add TR UI regression assertions.
- Verify text scale/reduced motion/colour modes against new overlays on device.
- Profile `Match2D._draw` on target Mali GPU; cache static pitch layers or throttle redraws if needed.

### 3. Match engine depth
- Stoppage/added time baseline exists; remaining: extra time/penalties for knockout cup ties in positional flow (stat cup resolves draws by pens but no ET play).
- Further AI/tactics/ball-physics realism with deterministic tests; keep timeline↔presentation sync and live re-simulation intact.
- TeamTalk/live-change coverage in both halves; edge cases for injuries/sent-off players and auto-subs.

### 4. Real data expansion (no fabrication)
- Expand from 124/166/2,517 toward 158/298/4,393 using the Python pipeline (`tools/build_realdata.py`, caches in `/tmp/realdata/`), with unique country codes/league/club IDs, valid `COUNTRY_CONF` entries, ≥8 teams per league and playable squads.
- Refresh `tools/leagues_extended.json` when the candidate pool grows; re-run DB probes and count assertions.
- Only enshrine leagues/clubs with genuinely usable structure/names from the source; document remaining gaps.

### 5. Licensed assets
- Import more player portraits only from Wikimedia Commons CC BY / CC BY-SA / CC0 / PD via `tools/import_commons_photos.py`, recording each in `docs/commons_photo_attribution.tsv`; keep real photos separate from stylised 2.5D art and never use AI faces.
- Real club crests only with verifiable licence/permission records; otherwise keep procedural crests. Flags remain 1:1 with DB countries.

### 6. Career systems and remaining master-directive items
- National teams, continental competition depth, transfers/training/injuries/board/media quality passes (see `FEATURE_COMPLETION_MATRIX.md` for the honest live checklist; verify each before claiming).
- Preserve old-save compatibility and compact save format; add tests for every new persisted field.

## Release gates (not yet met)

1. Core + UI headless suites green.
2. CI Android build + signing green on pushed commit.
3. Physical-device smoke test passed and recorded (currently unverified).
4. Docs (`PROJECT_STATUS.md`, `TEST_REPORT.md`, `CHANGELOG.md`, `ATTRIBUTION.md`, `ASSET_CATALOG.md`) updated with exact counts and honest gaps.
5. Explicit owner authorisation before any version bump/tag/release. No release without that authorisation.
