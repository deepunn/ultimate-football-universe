# UFU FEATURE MATRIX (master prompt traceability)

This file maps the master development prompt's feature areas to what actually exists in the codebase, with evidence and honest gaps. Levels match `FEATURE_COMPLETION_MATRIX.md`: 0 Not started, 1 Designed, 2 Basic, 3 Functional, 4 Integrated, 5 Tested and polished, 6 Production-ready.

Last updated: 2026-12-23 (v0.18.0 work, unreleased).

| Master prompt area | Level | Implemented (evidence) | Gaps / next |
|---|---|---|---|
| Real football world | 5 | 39 countries, 53 leagues, 920 clubs, 23,753 players from Wikipedia pipeline (`tools/`), shipped `world_real.json`, deterministic attributes/finances, compact ~1 MB saves | Not the prompt's 158 countries / 298 leagues / 4,393 clubs; rosters are a point-in-time snapshot |
| Career / manager life | 4 | Manager profile, calendar, news, record/reputation, personal bank/salary, social posts, press conferences, board expectations + end-of-season review, boardroom funding/facilities, player conversations/relationships/promises/transfer requests | No manager job market/sacking flow, no staff hiring, no personal life events |
| Match engine | 5 | Positional agent simulation for user match (22 agents, ball physics, duels, fouls, cards, penalties, offside, GK, tactics, stamina, weather modifiers, in-match injuries); corner routines incl. short corners, direct/indirect free kicks with walls and lay-offs, penalty events with rebounds; statistical engine for AI fixtures; deterministic | No penalty box-second-ball specific AI; general set-piece balance still approximate |
| 2D match presentation | 5 | Default broadcast top-down view from the timeline: markings, 22 figures with kits/numbers/run cycles, possession ring, ball height/shadow, 5 cameras, scoreboard, varied commentary ticker, interactive half-time pause, rain/snow/fog overlay, slow-motion goal replay | No full broadcast replay suite |
| 3D match presentation | 5 | Stadium bowl, crowd MultiMesh, floodlights, ad boards, nets, procedural player figures, ball shadow, broadcast camera, celebrations, varied commentary ticker; driven by the real timeline | Procedural animation, not skeletal; device GPU performance unverified |
| In-match management | 5 | Interactive half time in the live 2D/3D match: first-half stats/ratings, 5 team talks with previews, substitutions (GK rule, max 5, undo), formation + mentality/pressing/passing-risk changes, red-card carry-over, injury handling (INJURED rows, AI/assistant replacement); fatigue carry-over, ratings/MOTM, AI half-time responses, assistant auto-subs toggle | No live in-play (mid-half) user subs or instructions yet; no mid-half injury prompt |
| Tactics | 4 | 4 formations, 5 sliders wired to engine multipliers and pass accuracy, projected best XI | No player instructions, set-piece takers, or opposition scouting report |
| Transfers | 5 | Transfer windows (Jan/Jul/Aug), negotiated bids with fee/wage sliders and counter offers, wage demands, budget/wage/squad rules, AI-to-AI windows, season loans until rollover (no fee, wage covered, parent-club rules, auto-return), free-agent pool with wage-only signings and AI signings, old-save defaults | No installments or sell-on clauses; no loan fee/option-to-buy negotiation |
| Scouting | 5 | 3 concurrent assignments, two-week reports with ability/potential ranges and confidence from scout quality | No shortlist/watchlist or opposition scouting |
| Youth academy | 5 | Seasonal intake, weekly development, promote/release, facility multiplier, compact real-save safety | No U21/U19 league matches or individual training plans |
| Training | 4 | 8 weekly focuses, attribute development, fitness/injury/morale effects, weekly report, training-ground facility multiplier | No per-player training or coaching staff |
| Boardroom & facilities | 5 | Funding requests (transfer/wage, confidence-based approval, cooldown), 4 facilities x 3 levels with real effects, boardroom log | No stadium expansion/capacity changes, no ticket pricing |
| Player conversations | 5 | Praise/encourage/warn/playing-time promise/resolve transfer request, relationship score, weekly limit, history, weekly promise tracking, transfer requests | No squad-wide team talks or dressing-room atmosphere meter |
| Media & social | 4 | Pre-match press conferences (3x3 deterministic, real effects), press history, phone news, social posts with consequences | No reactive media after transfers/form, no pundit/commentary layer |
| Economy & finances | 4 | Weekly club income/expenses, club ledger, personal salary/living costs, finances screen, stadium matchday bonus | No sponsorships negotiation, ticket pricing, or transfer installments |
| In-game phone | 4 | 8 working apps (messages, news, bank, calendar, contacts, social, table, settings) reading real career data | No email/media app, no interactive transfer offers on phone |
| World simulation | 5 | All 53 leagues play each matchday, standings, AI managers (tactics, adaptation, transfers, free-agent signings, academy repair), season rollover with aging/development/contracts and contract expiry into the free-agent pool, promotion/relegation between divisions (career league follows the club) | No cup competitions, no continental tournaments |
| Save system | 5 | 8 slots, gzip binary v2 + SHA-256, backup fallback, legacy JSON loads, compact real-world format, autosave after matches; new state persists with old-save defaults | No cloud sync (offline by design) |
| Database editor / mods | 0 | Not started | Planned: JSON world overrides + mod folder + in-game editor |
| Audio | 0 | Not started | Planned: SFX + crowd ambience + settings |
| UI / UX | 4 | Dark/gold design system, 10-tab career shell, responsive containers, 40-54 px touch targets, 27 verified screenshots at 1280x800 | Phone-width layout, collapsible sidebar, safe areas, touch scrolling unverified |
| Accessibility | 4 | Interface & text scale (90-130%), reduced motion (goal flash, weather animation, 3D celebrations), and three persisted colour modes: default, colour-blind safe (Okabe-Ito blue/orange) and high contrast; settings persist | No screen-reader support (not feasible in this stack); layout pass for phone widths still open |
| Performance | 4 | Measured world build ~2.1-2.6 s, matchday ~1.1 s, save ~1 MB / 0.1-0.2 s, positional match ~1.4 s; 2D default view | No on-device profiling; world build/load CPU-bound |
| Android delivery | 4 | CI builds signed arm64 debug APK, verified by aapt/apksigner; v0.5.0 published | On-device install/launch still needs the user; big release pending |

## Honest summary

The game is a working, tested football management game with a real-world database, a positional match simulation, 2D/3D match views, transfers/loans/free agents/scouting/youth/media/boardroom/player-talk systems and a working phone. It is not yet the full studio-scale product described in the master prompt: live in-play management, more set-piece variety, cup competitions, editor/mods, audio, colour-blind/high-contrast accessibility and phone-width UI polish remain on the backlog.
