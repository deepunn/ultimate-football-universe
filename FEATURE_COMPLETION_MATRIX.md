# FEATURE COMPLETION MATRIX

Levels: 0 Not started, 1 Designed, 2 Basic implementation, 3 Functional, 4 Integrated, 5 Tested and polished, 6 Production-ready.

| Feature | Level | Notes |
|---|---|---|
| Project infrastructure / git | 4 | Docs, repo, checkpointed commits, token auth outside the repo |
| Godot project foundation | 4 | 4.8 runs locally; local headless + xvfb OpenGL3 rendering verified; editor blocked by PRoot (remote CI) |
| Remote CI APK pipeline | 4 | GitHub Actions: tests, import, export, aapt/apksigner verification, artifact; stable debug keystore |
| GitHub Release pipeline | 4 | Tag `v*` publishes APK + SHA256SUMS; v0.2.0 release verified; v0.3.0 in progress |
| Android app shell | 3 | APK built, signed, arm64 verified; on-device launch still pending user action |
| Design system | 4 | Dark/gold UFU theme, reusable components, verified in screenshots |
| App navigation shell | 4 | Menu -> new career -> career shell (dashboard/squad/player/table/tactics/transfers) -> match -> back |
| New career flow | 5 | Manager name, country, league, club picker with real club profile; loading screen for world build; tested |
| Save system | 5 | 8 slots, gzip binary v2 + SHA-256, backup fallback, legacy JSON loads, compact real-world format with presence bitmap (id gaps after releases are safe), roundtrip tested |
| World database | 5 | 39 countries, 53 leagues, 920 clubs, 23,753 players, real names/squads/stadiums/colours; reproducible pipeline; deterministic |
| Player simulation | 4 | 35 compact attributes, positional weights/roles, overall/potential, value/wage/contracts, growth/decline, fitness/morale/form |
| Club management | 5 | Formation, tactics, budgets, board/fan confidence; tactics, training, finances, youth academy, scouting and boardroom screens; funding requests and facility upgrades with real effects |
| AI managers | 3 | Formation/tactics from squad + reputation + home edge, in-match adaptation, AI-to-AI transfers, academy repair, weekly refresh; unit tested, integrated in career |
| Tactics | 5 | 4 formations with projected best XI + 5 sliders wired to attack/defense/chance multipliers and pass accuracy (statistical) and to decision rate, stamina, shape, pressing, mentality, passing risk, shooting and crossing (positional); tempo no longer inverts shot volume; UI tested + screenshot verified |
| Match engine (simulation) | 5 | Positional agent simulation for the user match (22 players, ball physics with rolling friction, duels, fouls, penalties, offside, GK saves with height, injuries, kickoff psychology, emergency cover) + fast statistical engine for AI fixtures; calibration harness holds all nine real-football lines in band; deterministic and tested |
| Weather & match conditions | 5 | Deterministic 8-condition weather from seed + city + date with real modifiers (passing, control, stamina, shooting, wind drift), HUD label and 2D overlay; tested |
| Set pieces | 5 | Corner routine with box positioning and short-corner option, direct free kicks with taker and wall, indirect free-kick lay-offs, penalty events with xG and rebounds; event data marks each variant | Balance and rebound AI could be tuned further |
| League simulation | 5 | Double round-robin sized per league, standings, all 53 leagues advance, season rollover with aging/development, promotion/relegation between divisions (career league follows the club); tested |
| Cup competitions | 5 | National knockout cup for the user's country (all divisions, byes, cup weeks interleaved with the league, user ties played, AI ties simulated, penalty shootouts, prize money, board effects, history) plus per-confederation continental competitions (UEFA three, others two, OFC one; adaptive 8/16/32-club fields, group stage with head-to-head tiebreakers, two-legged knockouts with aggregate, optional away goals and a single-match final, qualification from league positions, country slots driven by coefficients, licensing and the cup winner, prize money, history, saves with old-save defaults + migration, Table-tab panel); tested core + UI | Other countries' national cups not implemented; extra time not simulated yet; no preliminary rounds yet |
| Player ratings & MOTM | 5 | Ratings from real simulated actions, MOTM, post-match panel, persisted in last match |
| Substitutions & in-match AI | 5 | Half-time and in-match subs, fatigue carry-over, AI formation/mentality response, assistant auto-subs toggle; interactive half-time panel in the live 2D/3D match (team talks, subs with GK rule/undo, formation + tactics), red-card carry-over, injury replacement |
| Match visualization 2D | 5 | Broadcast top-down view drawn from the simulation timeline: full markings, player figures with kits/numbers/run cycles, possession ring, ball height/shadow, 5 camera modes, varied commentary ticker; visually verified |
| Match visualization 3D | 5 | Stadium bowl + crowd + floodlights + ad boards + nets + player figures with limbs + ball shadow + broadcast camera + celebrations + shared commentary ticker; driven by the real simulation timeline; animation is procedural, not skeletal |
| Career / manager life | 4 | Calendar, news, record/reputation, personal bank and salary, social posts with consequences, followers, press conferences, board expectations and end-of-season review, boardroom funding/facilities, player conversations with relationships and promises |
| Media & social | 4 | Pre-match press conferences (3 questions x 3 answers, deterministic, real effects on morale/fans/board/reputation), press history, phone news feed, social posts; no pundit layer yet |
| Boardroom & facilities | 5 | Funding requests (transfer/wage) with confidence-based approval and cooldown, 4 facilities x 3 levels with real effects on training, youth, medical recovery and matchday income, boardroom log; tested + screenshot verified |
| Player conversations | 5 | Praise/encourage/warn/playing-time promise/transfer-request talks, relationship score, one per week, history, weekly promise tracking, broken promises and unhappiness trigger transfer requests; tested + screenshot verified |
| Transfers & scouting | 5 | User market with transfer windows (Jan/Jul/Aug), negotiated bids with fee + wage sliders and counter offers, loans until season end (no fee, wage covered, parent-club rules, auto-return at rollover), free-agent pool with wage-only signings and AI signings, scouting assignments and reports (ability/potential ranges with confidence), budget/wage/squad rules, persistence; tested + screenshot verified |
| Youth development | 5 | User youth academy tab: seasonal intake, weekly attribute development (youth facility multiplier), promote to senior squad (wage/squad checks), release; persists in both fictional and compact real saves; tested + screenshot verified |
| Economy | 4 | Weekly income/expenses applied, club ledger, personal salary/living costs, finances screen, stadium facility matchday bonus; tested |
| In-game phone | 4 | 8 working apps reading real career data; functional, tested |
| Database editor / mods | 5 | Database Editor tab: validated editing of players/clubs/leagues/stadiums/kits as a career-level override layer with tracked originals, single-field/full revert and JSON import/export (`db_editor.gd`); mod manager scans `user://mods` manifests, validates them, enables/disables (persisted), detects conflicts, backs up/restores and applies overrides + club logos at load (`mod_manager.gd`); user edits win over mods; re-applied on load so the shipped database is never modified; tested core + UI | No in-app mod browser/installer, no manual load-order control, no image picker in the editor |
| Training | 5 | 8 focus areas, attribute development, fitness/injury/morale effects, weekly report, training-ground facility multiplier; focus attributes validated against the player model; UI + tests |
| Audio | 4 | Procedural 16-bit PCM synthesis (`audio_synth.gd`): whistle, kick, goal roar and looping crowd ambience played by the match screen; volume setting persisted; tested in core and UI | No music or recorded samples; headless tests verify the data, not the sound on device |
| Mobile layout | 4 | Responsive breakpoints (`responsive.gd`), collapsible career sidebar with NAV toggle, adaptive margins, stacked menu/settings columns, reduced squad columns on narrow widths; tested headlessly by forcing widths | Safe areas and real touch scrolling still need on-device verification |
| Settings screen | 5 | Match presentation default, UI/text scale, reduced motion, colour mode (default/colour-blind/high-contrast), sound volume, save management, credits/attribution; persisted in user://settings.cfg; functional |
| Main menu | 4 | Continue/new/load/settings; every entry has a working destination |
| Staff & coaching | 4 | Five specialist roles (coach, GK coach, fitness, scout, physio) with one real effect each wired into training, youth, fitness, scouting and recovery; deterministic pool, wages, contracts, Staff tab; tested core + UI | No staff personalities, negotiation depth or assistant influence on match decisions yet |
| National teams | 0 | Not started; player nationality data exists; roadmap phase 4 |
| Match analytics | 2 | Match stats, xG, ratings and MOTM exist; xA/PPDA/heatmaps/passing networks are roadmap phase 3 |
| Player personalities & relationships | 2 | Personality traits, morale, talks and transfer requests; dressing-room relationships are roadmap phase 4 |
| Dynamic world events | 0 | Not started; news/press/social are the current media layer; roadmap phase 4 |
| Windows support / cross-platform saves | 0 | Not started; save format is platform-independent by design (gzip + JSON/checksum) but only Linux/Android were exercised |
| Documentation | 5 | Status, decisions, tests, builds, releases, attribution, performance kept current |
