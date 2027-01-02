# Ultimate Football Universe Mobile

A football management + **2.5D match** game for Android, built with **Godot 4.8 + GDScript**.

- **Engine:** Godot 4.8, GL Compatibility renderer (OpenGL ES 3)
- **Platform:** Android (arm64-v8a, minSdk 24, targetSdk 36), package `com.ufu.universe`
- **Build:** GitHub Actions (`.github/workflows/android-build.yml`) -> debug APK artifact; tag `v*` publishes a GitHub Release with the APK + SHA256SUMS
- **Legacy:** the earlier Kotlin/Compose prototype is preserved at tag `kotlin-prototype-checkpoint` (see `app/`)

## Download

See **Releases** on GitHub: https://github.com/deepunn/ultimate-football-universe/releases

Install the APK on an Android device (allow "install unknown apps" for your browser/file manager).

## Screenshots (rendered from the current build)

| Main menu | New career | Career dashboard |
|---|---|---|
| ![Menu](docs/screenshots/01_menu.png) | ![New career](docs/screenshots/02_new_career.png) | ![Dashboard](docs/screenshots/03_dashboard.png) |

| Squad | Player profile | League table |
|---|---|---|
| ![Squad](docs/screenshots/04_squad.png) | ![Player](docs/screenshots/05_player.png) | ![Table](docs/screenshots/06_table.png) |

| Live match | Match end | Tactics |
|---|---|---|
| ![Match live](docs/screenshots/07_match_live.png) | ![Match end](docs/screenshots/08_match_end.png) | ![Tactics](docs/screenshots/09_tactics.png) |

| Transfers | Training | Finances |
|---|---|---|
| ![Transfers](docs/screenshots/10_transfers.png) | ![Training](docs/screenshots/11_training.png) | ![Finances](docs/screenshots/12_finances.png) |

| Phone | Phone social | Settings |
|---|---|---|
| ![Phone](docs/screenshots/13_phone.png) | ![Phone social](docs/screenshots/14_phone_social.png) | ![Settings](docs/screenshots/15_settings.png) |

| Match ratings | Transfer bid | Youth academy |
|---|---|---|
| ![Match ratings](docs/screenshots/16_match_ratings.png) | ![Transfer bid](docs/screenshots/17_transfer_bid.png) | ![Youth](docs/screenshots/18_youth.png) |

| Media & Press | Media done | Boardroom |
|---|---|---|
| ![Media](docs/screenshots/19_media.png) | ![Media done](docs/screenshots/20_media_done.png) | ![Boardroom](docs/screenshots/21_boardroom.png) |

| Boardroom funds | Player talk | Half time |
|---|---|---|
| ![Boardroom funds](docs/screenshots/22_boardroom_funds.png) | ![Player talk](docs/screenshots/23_player_talk.png) | ![Half time](docs/screenshots/24_halftime.png) |

| Half-time plan | Match ratings | Weather |
|---|---|---|
| ![Half-time plan](docs/screenshots/25_halftime_plan.png) | ![Second half](docs/screenshots/26_second_half.png) | ![Weather](docs/screenshots/27_weather.png) |

## What works today (v1.3)

- **Real football world database:** 159 countries, 275 leagues, 5,390 clubs and 110,196 players with real club names, squads, stadiums, cities, kit colours and player names/ages (sourced from Wikipedia 2026-27 season pages, see `ATTRIBUTION.md`). Attributes, form, finances and market values are derived deterministically from the career seed, so every save stays internally consistent.
- **New career:** manager name, country, league and club selection with club profile (stadium, capacity, reputation, budget, star player), built from the real database.
- **Career shell:** dashboard (next fixture, league position, squad, budgets, board/fan confidence, manager record, news feed), squad list, player profiles (attribute groups, season/career stats), league table.
- **Tactics:** 4 formations with projected best XI; mentality / pressing / tempo / width / passing risk sliders plus 11 individual player instructions (attack, defend, press, hold, shoot, pass, wide, inside, tight, zonal, balanced) that directly change match engine behaviour.
- **Tactical roles:** 27 playable roles (Advanced Forward, Poacher, Deep-Lying Forward, Pressing Forward, Target Forward, Winger, Inside Forward, Inverted Winger, Wide Playmaker, Deep-Lying Playmaker, Advanced Playmaker, Roaming Playmaker, Ball-Winning Midfielder, Anchor, Box-to-Box Midfielder, Mezzala, Segundo Volante, Carrilero, Central Defender, Ball-Playing Defender, No-Nonsense Defender, Libero, Full-Back, Wing-Back, Inverted Wing-Back, Traditional Goalkeeper, Sweeper Keeper) — each shifts positioning, shoot/pass/press/tackle/stamina tendencies, not just a label.
- **AI managers:** AI clubs re-plan formation and instructions from squad quality, reputation gap and home advantage; they adapt tactics live in-match (chasing, protecting a lead, man down, fatigue, manager quality); stable per-club manager personalities (possession, counter-attack, high press, low block, direct, wing play, narrow, pragmatic, flexible) bias tactics; AI satisfaction blends points-per-game and board confidence with seeded dismissals; they trade in transfer windows (including bidding wars), repair short squads with academy players and rotate youth in.
- **Transfer market:** buy players from any club (asking price with key-player / potential / age premiums; budget, wage-budget and squad-size rules; bonus packages with signing/loyalty/appearance/goal bonuses, fee installments paid over future windows, and validated player exchanges) and sell your own players to AI clubs. Take players on loan until the end of the season (no fee, wage covered, returned at the rollover) and sign free agents for wage only from a persistent pool fed by contract expiries. AI clubs also trade with each other, fight bidding wars for listed targets and sign free agents every few weeks and at the start of each season.
- **Match engine (your match):** a positional simulation - 22 player agents with roles, stamina and attributes; a physical ball with velocity, height, bounce and friction; passing with attribute-based error, shooting, dribbling, tackling, fouls, cards, penalties, offside, goalkeeper saves and distribution. It produces the score, events, stats, xG and the recorded player/ball positions that the 2.5D view plays back. Average ~2.8 goals per match.
- **Match engine (rest of the world):** the fast deterministic statistical model resolves every AI-vs-AI fixture so a 275-league matchday stays cheap.
- **2.5D match presentation:** the live match is played in a broadcast-style 2.5D view drawn from the positional simulation timeline: a textured pitch with mowing stripes and wear, a full stadium bowl with tiled crowd strips, LED ribbon, ad boards and floodlight glow, detailed player sprites (kit patterns, numbers, limbs, hair, boots, captain armband), a ball with height, shadow and trail, goal confetti, six camera modes (broadcast, full pitch, tactical, ball, free with drag, important) and a slow-motion replay of the last goal. Positions are not scripted: they are sampled from the positional simulation's timeline, and the ball follows its simulated trajectory. Match speed, pause, skip and touchline controls (tactics, shout, subs) are all available during the match.
- **Set pieces and match conditions:** corner routines with attackers/defenders arranged in the box (or played short), direct free kicks with a dedicated taker and a real wall, indirect free-kick lay-offs, penalty events with rebounds, and deterministic weather from the date and home city (rain, snow, wind, fog, heat) that changes passing error, ball control, stamina, shooting and ball drift. The view draws the rain/snow/fog and the HUD shows the conditions.
- **In-match injuries:** players can be injured in tackles or fouls, leave the pitch immediately, keep the minutes they played, receive a recovery time (days), and are replaced by the AI/assistant at half time or flagged as INJURED for you to substitute.
- **Interactive half time:** the live 2.5D match pauses at 45' with first-half score, stats and player ratings. Pick one of five team talks (with previews), make up to five substitutions (GK-for-GK only, undo), switch formation or change mentality/pressing/passing risk, then start the second half. Sent-off players cannot continue or be substituted.
- **League simulation:** every league plays a double round-robin sized to its club count, all leagues advance each matchday, standings, season rollover with aging, growth/decline, contract countdown and new fixtures. Multi-division countries have real promotion and relegation (bottom three of a division swap with the top three below); the manager's league follows their club.
- **National cup:** a knockout cup for every club of your country runs alongside the league, one round every four league rounds. Your ties are played as normal matches (the league waits that week), AI ties are simulated, draws are settled on penalties, winners earn prize money, and the winner is archived each season.
- **Continental competitions:** every confederation (Europe, South America, North America, Asia, Africa, Oceania) runs its own competitions alongside the league every other round - UEFA's Champions/Europa/Conference Leagues plus the Libertadores, CONCACAF, AFC and CAF competitions. Every top-division champion qualifies, remaining places follow the league tables in order, and the national cup winner enters their confederation's second competition. Country coefficients earn each country its share of the places, and only licensed clubs enter. Each competition has a group stage (groups of four, home and away) and a knockout bracket with two-legged ties, aggregate scores, an optional away-goals rule, a single-match final and penalties when ties stay level; your matches are played normally, AI ties are simulated, and prize money, a season archive and a continental panel on the Table tab track it all.
- **Database editor:** an Editor tab lets you change players, clubs, leagues, stadiums and kits in-game. Edits are a validated override layer on top of the shipped database (which is never modified), can be reverted field by field or entirely, survive saves, and import/export as JSON.
- **Mods:** drop mod folders with a `mod.json` manifest into `user://mods` (database/kit/league overrides and club logos), then enable them from the Editor tab. Manifests are validated, conflicting fields between mods are reported, enabling/disabling takes effect on the next apply and a backup lets you roll back a bad mod set. Mods never modify the shipped database or your save data.
- **In-game smartphone:** Messages (threads from real season news), News, Bank (personal balance and transactions), Calendar (next fixtures), Contacts (board, agent, journalist, supporters), Social (post with consequences, follower count, club feed), League table, Settings (match view, save management), Casino (sports betting on the next fixture, slots, blackjack from the personal bank with a daily stake limit) and Manager Career (contract, renewal, offers, resign, goals, connections, history).
- **Training:** eight weekly focus areas that develop attributes, drain or restore fitness, risk injuries and move morale - applied every match week with a report.
- **Finances:** weekly club income (sponsors, broadcast, matchday) and expenses (wages, stadium, commercial operating costs, debt interest), a club ledger, personal salary and living costs with transaction history.
- **Club & Fans:** a dedicated career tab for supporter groups (moods, influence, satisfaction, tifo displays and protests), stadium commercial management (ticket pricing with demand, VIP/hospitality, club shop, advertising hoardings, opt-in memberships) and partner clubs (youth, loan and commercial agreements with real weekly/squad/scouting effects).
- **Special events & manager career:** deterministic weekly club and career events (board backing, player disputes, fan events, young breakthroughs), season awards, and a manager career layer with contracts, renewals, job offers, resignation, connections, goals and history.
- **Personal life:** manager personal bank balance and salary separate from club money; rent or buy a home with recurring weekly cost; date, start relationships, marry and have children with player-chosen names; family events integrate with the career calendar.
- **Audio:** an original 14-cue 44.1 kHz stereo sound pack (46 MB) - stadium ambience and chants, rain loop, goal/boo crowds, whistles, kick/net/post impacts, victory sting, a looping menu theme and UI click/hover sounds - loaded at runtime with a synth fallback, plus a persisted volume setting.
- **Typography & branding:** bundled OFL Barlow / Barlow Condensed fonts, a night-stadium render as main-menu key art, procedural club crests in the career top bar and fixture cards, and generated app icons.
- **Main menu and settings:** continue/load/new career, settings and credits screen with match presentation choice, UI & text scale, reduced-motion mode, colour mode (default / colour-blind safe / high contrast), sound volume, save management (list/delete) and full attribution. Settings persist between sessions.
- **Match depth:** player match ratings computed from simulated actions (goals, assists, passes, tackles, saves, cards, minutes, result), a man of the match, a post-match ratings panel, substitutions (half-time and in-match) and in-match AI management: the opponent changes formation and mentality at half time when chasing or protecting a result and makes substitutions; your assistant can do the same (toggle in Tactics) with second-half fatigue carried over.
- **Transfers, scouting & youth:** transfer windows (January, July, August), negotiated bids with fee/wage offers and counter-offers, a scouting department (send a scout for two match weeks; reports give ability and potential ranges with confidence based on scout quality) and a youth academy (seasonal intake, weekly development, promote or release prospects).
- **Media & boardroom:** pre-match press conferences (three deterministic questions on the upcoming opponent, your key player and the season target) whose answers move squad morale, fan confidence, board confidence and manager reputation; board season expectations derived from club stature with an on-track indicator, plus an end-of-season board review.
- **Boardroom & facilities:** request extra transfer or wage budget from the board (approved in full, half or rejected based on board confidence, one request every three rounds), and upgrade four club facilities (Training Ground, Youth Academy, Medical Centre, Stadium) up to level 3 with real effects on weekly development, injury recovery and matchday income.
- **Player conversations & dressing room:** talk to any squad player once a week - praise, encourage, demand more, promise playing time (tracked over the next four rounds) or clear the air over a transfer request. Players have confidence (20-90) and leadership (1-99) carried between matches - your captain is the top leader and wears the armband - plus dressing-room relationships, squad chemistry and weekly mentoring dynamics that feed into match nerves.
- **Saves:** 8 slots in `user://saves`, gzip-compressed binary format with SHA-256 checksum, automatic backup and fallback on corruption; the real-world career is stored compactly (~1 MB) and the shipped database is re-read on load; legacy JSON saves still load. Autosave after every match.

Partially implemented / not yet complete (see `FEATURE_COMPLETION_MATRIX.md` for honest levels): national teams are basic (call-up/duty availability and a simulation helper; no national-team UI or tournaments), other countries' national cups, preliminary continental rounds, loan-to-buy/loan fees, full youth competition pyramid, skeletal animation, Windows verification, physical Android device verification and the full 298-league data target (currently 275 leagues; 23 small leagues skipped).

## Run and test locally (no editor needed)

```bash
# Core logic tests (1207 checks)
godot --headless --path godot --script res://tests/run_tests.gd

# UI flow smoke test (233 checks, headless)
godot --headless --path godot --script res://tests/test_ui.gd

# Rendered screenshots (needs Xvfb + OpenGL3; works under PRoot)
xvfb-run -a -s "-screen 0 1280x800x24" godot --path godot --rendering-driver opengl3 --resolution 1280x800 --script res://tests/_shot.gd

# Simulation laboratory (batch match analysis, JSON report)
UFU_LAB_MATCHES=1000 godot --headless --path godot --script res://tests/sim_lab.gd
```

The Godot editor cannot run in the tablet's PRoot environment (see ADR-004); APKs are built by CI.

## Documentation map

- `PROJECT_STATUS.md` - phase and progress
- `CURRENT_TASK.md` - what is being worked on right now
- `NEXT_ACTIONS.md` - ordered backlog
- `FEATURE_COMPLETION_MATRIX.md` / `UFU_FEATURE_MATRIX.md` - per-feature completion levels (0-6)
- `UFU_TEST_REPORT.md`, `UFU_PERFORMANCE_REPORT.md`, `UFU_RELEASE_CHECKLIST.md`, `UFU_ARCHITECTURE.md` - consolidated test, performance, release and architecture references
- `ARCHITECTURE_DECISIONS.md` - decision records
- `BUILD_STATUS.md` / `TEST_STATUS.md` / `APK_RELEASE_HISTORY.md` / `PERFORMANCE_REPORT.md` - verified build, test, release and performance results
- `KNOWN_ISSUES.md` - known problems and workarounds
- `ATTRIBUTION.md` - data sources and licenses
- `ENVIRONMENT_REPORT.md`, `MOBILE_ENVIRONMENT.md`, `DEVELOPMENT_ARCHITECTURE.md`, `SKILL_INVENTORY.md`, `RESEARCH_LOG.md` - background

## Ground rules

- No fabricated builds, tests, screenshots or features.
- Every feature in the matrix maps to real working code; levels are assigned from verified evidence only.
- The APK is the deliverable; menus without behavior do not count.
- No API keys, tokens or signing secrets in the source tree.
