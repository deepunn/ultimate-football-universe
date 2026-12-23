# OPEN FOOTBALL RESEARCH

Status: **COMPLETE (first full pass) - 2026-12-23.** Both reference projects were cloned and
inspected at source level (module trees, architecture specs, engine code, calibration, test
strategy), not judged from their READMEs. The prioritised integration plan is
`UFU_INTEGRATION_ROADMAP.md`.

## Scope and method

- `ZOXEXIVO/open-football` (Rust) - shallow clone of `master`, inspected: workspace layout, `AGENTS.md`,
  `openspec/specs/**` (the project's own requirement specs), match-engine module tree, calibration
  table, representative source files (pass evaluator, xG/shot taxonomy, teamplay coach), and the
  test strategy (test counts by search).
- `openfootmanager/openfootmanager` (Tauri + React + Rust) - shallow clone of the default branch,
  inspected: `VISION.md`, `docs/GAME_SYSTEMS.md`, `docs/MATCH_SIMULATION.md`,
  `docs/SAVE_SYSTEM_DESIGN.md`, crate layout (`engine`, `domain`, `db`, `ofm_core`), engine test
  files and the shot-rate calibration test.
- Neither project is mixed with the other: they are reported separately and compared to UFU
  independently. No UI or visual design is taken from either.

## licences (must be respected)

- **open-football: Apache License 2.0.** Code may be reused with copyright/licence/NOTICE
  preservation (Section 4). Ideas and algorithms are not restricted by it. Any borrowed code must be
  recorded in `ATTRIBUTION.md` before it lands.
- **openfootmanager: GNU GPLv3.** UFU is not GPLv3, so **no code from this project may be copied into
  UFU**. Only non-copyrightable ideas, architecture concepts and football-domain knowledge can be
  learned from it. This is recorded here so a later agent does not accidentally copy a snippet.

## Project 1 - open-football (ZOXEXIVO)

### What it is

A pure-Rust football *world simulator* (not a manager game): a self-running football ecosystem with
clubs, leagues, transfers, national teams and an agent-based match engine, served through a web
front end and a wasm replay viewer. Workspace version 1.9.540, edition 2024. Roughly 2,247 files,
1,837 Rust files; the core crate alone is ~720k lines of Rust across the domains below.

### Architecture

- Cargo workspace: `shared`, `core` (the simulation), `database`, `web` (server/UI), and
  `match/builder` + a wasm-only `match` replay viewer. One shared crate between server and viewer so
  rendering and simulation agree.
- Domain modules with a strict layout convention enforced by tests: an aggregate at the module root
  or `model/`, `tick/` for the ordered daily processing, `result/` for result state and application,
  `builder.rs`/`context.rs` as siblings. No `misc`, `helpers`, `systems`, `common` or `process`
  directories.
- The simulation kernel is `SystemId`, `Cadence`, `TickCalendar`, `SystemMeta`, `SystemOutcome`,
  `SystemReport`, `SystemSchedule`: every scope schedules its systems through the same kernel.
- A **daily phase pipeline** executes a fixed, non-reorderable sequence: prologue, matchday,
  periodic passes, world settlement, epilogue, honours, then the date advances by one day.
- Documentation is spec-driven (`openspec/specs/**`): every module has Purpose + Requirements +
  Scenarios ("WHEN ... THEN ..."), which are the source of truth for behaviour.
- Build discipline: clippy denied at workspace level, a 100-line function cap, a ban on
  module-level free functions enforced by a build-script scanner.

### Match engine

- Fully agent-based: 22 players with per-role state machines. Goalkeepers have their own states
  (catching, diving, punching, distributing, coming out, one-on-one, preparing for save,
  split-step...), defenders (marking, jockeying, containing, tackling, covering, holding line,
  overlapping, pressing, pushing up, tracking back...), midfielders and forwards each have their
  own state sets. The ball is a first-class object with flight (roll/aerial/ballistics), contests
  (aerial duel, block, interception, pass block, save, tackle, ownership), restarts and offside.
- The team layer (`teamplay`) is a coach per side: a `CoachCard` (personality/temperament), a
  `GamePlan`, a `Stance` derived from the situation, and plans for attack/defence/block/shape/
  wide play/duties. Chemistry and tactical familiarity modify execution.
- Player decisions: pass evaluation scores each candidate pass by distance, angle, pressure,
  receiver positioning, passer/receiver ability, tactical value and *interception risk*; shots are
  classified into a shot-type taxonomy (open play, header, volley, one-v-one, cutback, rebound,
  penalty, direct free kick) with type-specific xG multipliers and dead-ball conversion bands.
- Set pieces are modelled (corner routines, free-kick bands with wall sizes, penalties with
  keeper commitment), plus a referee profile (strictness, leniency, advantage), psychology
  (confidence/nerves seeded at kickoff from occasion and step-up), and GK ratings as goals
  prevented above expectation.
- **Acceptance bands** (`calibration.rs`) are the most valuable single artefact: every realism line
  has a real-football band, e.g. goals/match 2.3-3.4, shots 18-32, shots-on-target 28-42%,
  save% 62-76%, pass completion 75-88%, crosses 22-45/match, fouls 18-32, yellows 2.5-5.5,
  reds 0.08-0.28, offsides 2-6, corners 7-13, penalties 0.18-0.35, own goals 0.04-0.16,
  set-piece goal share 20-36%, ball-in-play 52-62 min.

### Management and world systems

- **Player development**: one place defines attribute change - maturity families at fractional
  age, per-attribute ceilings from potential/blueprint, "banked football" (matches played and how
  well they fit the player), age decline, and a record of every change by source. Ceilings gate
  growth but never cut an attribute. Match-only shares are fitted against the shipped database.
- **Academy/youth**: eligibility-driven graduation (age floor + readiness, no quality cut-off),
  capacity-bounded annual intake, emergency call-ups, and the same ceilings as first-team players.
- **Staff and coaching**: the manager's standing plan for the squad - a first choice and ordered
  backups per shirt of the formation, a planned share of the season's football per role, and a
  ledger of football owed vs played that selection, renewals and loan releases all read.
- **Transfers**: per-country window calendars with pre-window negotiation; market affinity
  (nationality corridors, shop-window, diaspora, import capacity, political route blocks);
  asking prices from market value adjusted by listing/request/ seller distress; sporting value
  judged against the player actually displaced; wage ceilings from reputation, wage mandate and
  owner subsidy; bidding wars with a minimum raise and seller willingness saturating at 3 rivals;
  deadline premium only for critical needs; fixed negotiation phases (approach, fee rounds,
  personal terms, medical) with expiry; seller "readiness to replace" judgments; weekly listing
  decay 5% to a 60% floor; loan valuation comparisons for buy options.
- **Scouting**: a gate decides what a club may watch (level/wage/market, not country reputation),
  a breakout score (position-weighted output discounted by league reputation), watchlists ranked
  by *improvement over the incumbent*, and assignments that need a sporting reason to continue.
- **Board**: pressure gauges fed by supporter/media/dressing-room/financial events, scaled by
  ownership sensitivity; board mandates, targets, forced sale of a named player with a price and
  deadline, severance and board sale.
- **Finance/economy**: continuous revenue functions (broadcast pool, matchday from capacity and
  utilisation, commercial from reputation), debt standings (solvent, leveraged, owner-funded,
  emergency, administration) each with concrete interventions (spending block, wage ceiling,
  points deduction, embargo); country economic factors derived from reputation with bounded
  monthly drift; an annual transfer-price level driven by spend/income, bounded ±10%/year.
- **Regulations**: nationality-based foreign-player limits only where the real rule counts
  passports (Turkey 14, etc.), homegrown 8 in England, opt-in salary cap, continental FFP
  deficit ceilings that respond to economic health.
- **National teams**: senior and U21 call-up policies (position balance, three keeper places,
  age caps for U21), match-day rotation by freshness and experimentation in low-stakes games,
  per-match caps/goals/reputation updates, Elo for countries, tournament cycles with qualifying,
  World Cup assembly from continental qualifiers, knockout ties without away-goals, penalties.
- **Media**: coverage intensity that trends toward saturation (90% previous / 10% ceiling),
  weekly transfer-rumour stories.
- **Player mind**: goals ("wants") carried with strength/urgency/progress through a status ladder;
  leave-direction and stay-direction wants compete and weaken each other gradually each week.

### Testing and quality strategy

- Tests live beside the code and in dedicated integration harnesses (`src/tests/census`,
  `development`, `journey`, `loans`). Search finds ~7,300 `#[test]` functions, ~1,918 of them in the
  match engine, with 78 test modules under `engine/tests` (keeper laws, defender laws, offside
  trap, counter-press, fatigue calibration, realism bands...).
- The seeded realism batch test fails when any calibration line leaves its band; the `dev_match`
  harness prints the report.
- Performance is measured with a dependency-free process clock (CPU time and cycles, parallel
  histogram).

## Project 2 - openfootmanager (openfootmanager)

### What it is

A desktop football manager game: Tauri shell + React/TypeScript front end + Rust backend, GPLv3.
Aims at an offline, moddable, community-authored world, with a data package format (`.ofm`), an
in-game world editor, i18n (11 locales) and screen-reader/keyboard accessibility as requirements.

### Architecture

- Frontend `src/` (React pages/components/store/services, 737 TS + 657 TSX files) over a Tauri
  backend in `src-tauri/` with crates: `engine` (match simulation, decoupled from the domain via
  mirror types), `domain` (football data model), `db` (SQLite persistence), `ofm_core` (career,
  world, transfers, training, national teams, finances, messages, news, board), plus `ofm-cli`,
  `season-harness`, `sim-bench` and `mcp-*` developer tools.
- **Save system**: one SQLite database per save with a versioned migration chain and a save index;
  stable and nightly channels keep separate folders; a first-launch copy offer moves only saves a
  build can actually open (read-only snapshot, no writes to the source folder). This is a mature
  answer to "your saves survive upgrading".
- Turn processing is a daily `process_day()` pipeline: matchday (all fixtures via the live engine
  with AI managers on both touchlines) or training, then pre-match messages, then the clock.

### Match simulation

- Two engines: a **live** engine (minute-by-minute, accepts commands - subs, formation, tactics,
  half-time talks - and depletes condition per minute) and an **instant** engine used only by
  benchmarking/lab tools. A third, much cheaper **dormant scoreline model** covers competitions
  outside the active scope.
- The model is action-based over **5 pitch zones** (home box, home defence, midfield, away defence,
  away box) with 1-3 actions per minute, zone progression on success, and a possession contest
  after each minute's actions. Far simpler than UFU's positional engine or open-football's, but
  fast: a match in ~2 ms in the instant engine.
- Shot resolution: an accuracy check calibrated to the Premier League's 45-50% shots-on-target
  (excluding blocks) and a conversion check calibrated so the shipped world lands at ~2.9 goals a
  game; both clamped and modified by shooter/keeper ratings.
- Fouls, cards, penalties and injuries per action with calibrated rates against CIES data
  (yellows 3.39-5.27, reds 0.12-0.27 per match), plus second-yellow sendings-off.
- Out-of-position players carry a familiarity factor (1.0 natural, 0.967 "can play", 0.90 out of
  position) applied at duels and line strength; a short-handed side loses line strength (empty
  slot) and defensive cover `1 / (1 + 0.7 × men missing)` calibrated against the red-card
  literature (Ridder et al. 1994, Cerveny et al. 2018).
- Knockout ties play extra time and shootouts. AI managers make subs and tactical changes during
  unwatched matches too.

### Management systems

- **Training**: focus (physical/technical/tactical/defending/attacking/recovery), intensity
  (multiplier vs condition cost), schedule (intense/balanced/light), age factors, coaching
  multipliers, probabilistic attribute gains, condition recovery by stamina/physio, and an
  automatic taper near the next fixture plus full recovery work in two-match weeks - the plan is
  not rewritten, only today's session is scaled.
- **Staff, youth intake, squad floor, transfers and contracts, finances, national teams, board
  expectations, news/inbox, world generation, modding packages** are separate documented systems.
- Testing: thousands of Rust tests in engine/ofm_core (~4,288 test attributes found), vitest for
  the frontend, wdio e2e UI specs, season harness and sim-bench for balance.

## Comparison with UFU

UFU already owns a working game, save compatibility, a positional agent engine and all the
management surfaces. The honest comparison:

| Area | open-football | openfootmanager | UFU today |
|---|---|---|---|
| Match model | agent-based, full state machines | 5-zone action model | positional agent engine, lighter state sets |
| Calibration | explicit real-football bands | per-mechanism cited calibration tests | measured, but no permanent bands; pass completion ~44% |
| Tactics | coach plans, stances, chemistry | phase tactics + AI manager | 5 sliders wired in, no individual instructions |
| Player mind | goals/wants competition | traits, talks, morale | personality, morale, talks, promises |
| Development | maturity families, ceilings, banked football | simpler age/intensity factors | attributes via training focus, youth academy |
| Staff | coaching plan with football-owed ledger | staff system | facilities only, no staff entities |
| Transfers | deep market, valuation, negotiation | workflows + contracts | windows, bids, counters, loans, free agents |
| Scouting | gate + breakout + watchlist ranking | scouting support | 3 assignments, reports |
| Board | pressure gauges, mandates, forced sale | board expectations/judgement | confidence, funding, facilities |
| Finance | debt standings + interventions | finances system | weekly ledger, budgets |
| National teams | senior + U21, Elo, World Cup | national team module | none |
| Saves | (Rust data model) | SQLite per save + migrations | gzip+checksum JSON, old-save defaults |
| Licence | Apache-2.0 | GPLv3 (no code reuse) | own |

## Categorised findings

Categories: **(1) adaptable** (can be taken into UFU nearly as-is - concept fits GDScript and the
existing architecture), **(2) reimplement for UFU** (the idea is right but the shape must be
built for UFU's engine/state), **(3) idea/algorithm reference only**, **(4) not suitable**.

### (1) Adaptable

- **Calibration bands as permanent regression targets** (open-football `calibration.rs`): real
  ranges for pass completion, shots, on-target, save%, fouls, cards, offsides, corners, penalties,
  own goals, set-piece share, ball-in-play. UFU's measurement harness can assert them.
- **Short-handed match handling** (open-football short-handed spec; openfootmanager cover
  factor): a side below 11 re-anchors shape, keeps one shape across half-time, and its defensive
  strength scales down by men missing. This directly fixes UFU's documented under-11 out-of-bounds
  fragility and makes red cards realistic.
- **Penalty keeper commitment share** (2-10% central) and **one-shot-one-adjudication** for saves.
- **Listing price decay** (5%/week to a 60% floor, re-anchoring), **minimum raise in a bidding war**
  (4%), **deadline premium only for critical needs**, **negotiation phases with an overall expiry**.
- **Per-country transfer window calendars** with negotiation allowed before the window opens and
  registration only inside it.
- **Board pressure gauges** fed by discrete events and scaled by ownership sensitivity, plus a
  forced-sale demand that names a player and a price.
- **Nationality-based foreign-player limits only where the real rule counts passports** and a
  homegrown minimum; opt-in salary cap; FFP deficit ceilings.
- **Senior/U21 national-team call-up policy**: position balance, three keeper places, U21 age cap,
  freshness/experimentation rotation, caps only for the senior side.
- **Country Elo** and tournament cycles.
- **Media coverage intensity** trending to saturation; weekly transfer rumours.
- **Squad role plan with a football-owed ledger** - it can replace UFU's ad-hoc playing-time
  promise tracking with one reading used by selection, renewals and loans.
- **Academy graduation on eligibility/readiness with no quality cut-off**, and capacity-bounded intake.
- **Training taper near matches and recovery in congested weeks** (openfootmanager).
- **Age/intensity/coaching multipliers for training gains** if UFU ever wants finer training.

### (2) Reimplement for UFU

- **Possession invariant + duties by possession side** (open-football teamplay spec): exactly one
  side holds possession at every tick, marking/pressing duties only for the defending side.
- **Three-phase engagement for defenders** (closing -> containing -> challenging) and arrival
  quality affecting tackle success vs foul risk.
- **The closer's position across the carrier's delivery line** (goal-side, leaning by grass and
  relative pace).
- **Coordinated offside-trap step-up** with a failure mode (late man plays the attacker onside).
- **Kickoff psychology seeding** (nerves from step-up and occasion, damped by temperament) with
  bounded continuous modifiers and in-match confidence events.
- **GK shot adjudication once, outcome-driven next action, height as well as width**, and
  distribution choices (short/long/counter/fast clearances).
- **Shot-type taxonomy with per-type xG multipliers** (header ~0.55, volley 0.75, one-on-one 1.2,
  cutback 1.25, rebound >1) and dead-ball conversion bands.
- **Pass evaluation with explicit interception risk** and block-pricing through the same contest
  the engine rolls.
- **Coach game-plan/stance model** driven by score, minute, man count and squad fit, with
  review points and plan changes (UFU has half-time AI only).
- **Development: maturity families, per-attribute ceilings, banked football** and the "ceiling
  gates, never cuts" rule.
- **Transfer value judged against the displaced player**, wage ceilings from headroom, seller
  readiness-to-replace, and interest that survives windows.
- **Scouting gate + watchlist ranked by improvement over the incumbent + breakout score**.
- **Debt standings with named interventions** instead of unbounded compounding.
- **Country economic factors and an annual transfer-price level** from spend/income.

### (3) Idea / algorithm reference only

- open-football's state-machine decomposition per role (states named after football actions).
- The daily phase pipeline and `SystemSchedule` kernel as a documentation/ordering discipline.
- Spec-driven development (requirements + scenarios) as a project practice.
- openfootmanager's SQLite-per-save + migration chain as a model for save reliability (UFU keeps
  its own format; the migration discipline is the idea).
- openfootmanager's stable/nightly channel separation and save-copy discipline (idea only).
- openfootmanager's mod package format and world editor as product ideas (UFU already has its own
  editor/mod manager).
- Sim-bench/season-harness style balance measurement.

### (4) Not suitable

- openfootmanager's 5-zone action model as a replacement for UFU's positional engine (UFU's is
  deeper; the zone model is a speed trade-off UFU does not need for its own match).
- Tauri/React/wasm/web stacks, the wasm replay viewer, the web server, the Rust workspace layout.
- SQLite saves for UFU (its gzip+checksum format is working, tested and Android-friendly).
- Any GPLv3 code from openfootmanager.
- Their UI/visual design (explicitly out of bounds).
- full-database world model replacement - UFU keeps its world and identity.

## Constraints carried into the roadmap

- Keep Godot 4.8/GDScript runtime, Android APK, 2D/3D presentation and UFU's save compatibility.
- No runtime Python; no training inside the game.
- Every borrowed idea gets a UFU-shaped implementation and a real test; Apache-2.0 attribution is
  recorded in `ATTRIBUTION.md` if any code is ever ported verbatim (none is planned).
- Prototype and measure (paired matches, performance report) before keeping a change.
