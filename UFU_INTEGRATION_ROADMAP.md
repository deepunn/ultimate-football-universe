# UFU INTEGRATION ROADMAP

How the open-source research (`OPEN_FOOTBALL_RESEARCH.md`) is folded into UFU's plan.
Every item keeps UFU's Godot/GDScript runtime, Android target, saves and identity; no code is
copied from the GPLv3 project. Each item is shippable on its own and needs real tests before it
counts as done.

Ordering principle: engine realism first (the user's 10/10 bar and the measurement harness already
exist), then management depth that feeds the engine (staff, transfers, youth, analytics), then the
living world, then presentation last. The video-learning AI sits after the core roadmap.

## Phase A - Match engine to the measured bar (highest value, use the existing harness)

A1. **Calibration bands in the harness.**
    Source: open-football `calibration.rs` bands (goals 2.3-3.4, shots 18-32, on-target 28-42%,
    save% 62-76%, pass completion 75-88%, fouls 18-32, yellows 2.5-5.5, reds 0.08-0.28, offsides
    2-6, corners 7-13, penalties 0.18-0.35).
    UFU: extend `tests/_measure_tactics.gd` (or a sibling `tests/_measure_match.gd`) to print every
    line and assert the ones UFU can hit; record the current numbers.
    Tests: core regression asserting each band UFU claims, with the exact band documented.
    Known starting points: pass completion ~44%, on-target ~26%, penalties above real.

A2. **Passing realism.**
    Sources: open-football pass evaluator (interception risk priced through the same contest that
    is rolled, block risk from positions), openfootmanager's calibration approach.
    UFU: raise pass completion into a plausible band by fixing the causes (receiver reach, lane
    clearance vs real pickup, pressure error), never by fudging the stat counter.
    Tests: paired matches pin completion range, interception rate and that pressure lowers
    completion.

A3. **Short-handed robustness and realistic red cards.**
    Sources: open-football short-handed shape spec; openfootmanager cover factor calibrated to
    red-card literature.
    UFU: guarantee 11 or handle fewer safely (fix the documented out-of-bounds in 22-slot loops),
    re-anchor shape by remaining count, scale defensive cover by men missing, keep it across half
    time. Tests: red card at various minutes (10 men for a long spell), no crash, scoring rates
    shift the documented way.

A4. **Possession invariant and duties.**
    Source: open-football teamplay possession spec.
    UFU: one authority for "who has the ball", marking/pressing duties only for the defending
    side, possession retained while a pass travels. Tests: invariant sampled every tick; a
    backward pass stays in possession; only one side claims it.

A5. **Defensive engagement phases.**
    Source: open-football containing/challenging spec.
    UFU: closing -> containing -> challenging; a set defender wins more and fouls less than one
    arriving at speed; carrier can beat a back-off defender with pace. Tests: paired scenarios on
    tackle wins and fouls.

A6. **Offside trap coordination.**
    Source: open-football offside-trap spec.
    UFU: back line can step up together before a through ball; a late defender plays the runner
    onside; line organisation/anticipation decides. Tests: trap success vs failure seeded.

A7. **Psychology at kickoff and in match.**
    Source: open-football psychology spec.
    UFU: seed confidence/nerves from self-belief, morale, step-up and occasion, damped by
    temperament; continuous bounded modifiers; error/save/goal events move confidence for the
    rest of the match. Tests: reserve keeper vs usual level; big save lifts; bounds never swing.

A8. **Goalkeeper adjudication and distribution.**
    Source: open-football keeper spec.
    UFU: exactly one adjudication per shot, outcome drives the next state, height counts as well
    as width, penalty side commitment with a small central share, short/long/counter release
    choices. Tests: no double-save latch; central share band over a seeded batch; short release is
    short.

A9. **Shot taxonomy and xG multipliers.**
    Source: open-football shot-type taxonomy.
    UFU: classify shots and apply per-type multipliers (header, volley, one-on-one, cutback,
    rebound, penalty, direct FK) so xG separates types at equal geometry. Tests: header < foot at
    equal distance; cutback > open play; xG-vs-goals calibration stays in band.

A10. **Coach stance and adaptive AI.**
     Source: open-football `MatchCoach` (stance from situation, plan changes at review points).
     UFU: replace half-time-only adaptation with periodic review (score, minute, man count, squad
     fit) and record the plan history. Tests: a trailing side raises commitment; a leading side
     late protects; decisions are deterministic.

A11. **Individual instructions.**
     Source: open-football role/duty plans; the known UFU gap "no individual instructions".
     UFU: per-player role/duty instructions (marking, press triggers, width, shot preference)
     that measurably change that player's behaviour. Tests: instruction changes that player's
     action mix in paired matches.
     Status: DONE in v0.90.0 - `scripts/core/instructions.gd` (11 bounded instructions), engine
     integration for shape/shot/pass/chase/tackle/marking/stamina, Tactics-tab cycle UI, career
     persistence with old-save defaults and pruning, and behavioural proofs for every family
     (shot counts, chase membership, shape y, lateral x, mark distance) plus determinism and
     save roundtrip. Remaining: AI managers choosing instructions.

## Phase B - Management depth (each feeds the engine or the world)

B1. **Staff and coaching.** Staff entities with attributes, contracts, hiring/firing; effects on
    training, youth, scouting, medical and match prep; a squad role plan with planned shares and a
    football-owed ledger that selection and promises read. Tests: hire/fire, effects measured,
    ledger balances, save roundtrip.

B2. **Transfer market realism.** Per-country window calendars (negotiate before opening, register
    only inside), listing decay with re-anchoring, minimum raise and bidding war, deadline premium
    for critical needs, fixed negotiation phases with expiry, seller readiness to replace, value
    judged against the displaced player, wage ceilings from headroom. Tests: each rule unit +
    career integration.

B3. **Scouting depth.** A gate for who may be watched, a breakout score, watchlists ranked by
    improvement over the incumbent, assignment continuation rules, shortlist/watchlist UI.
    Tests: gate denies/permits, ranking order, report range shrinks with confidence.

B4. **Board and ownership.** Ownership archetypes with sensitivity, pressure gauges from
    supporter/media/dressing-room/financial events, mandates and targets, a forced-sale demand
    naming a player and price. Tests: event -> gauge -> confidence direction; forced sale
    resolution; save roundtrip.

B5. **Regulations and finance depth.** Foreign-player limits where real, homegrown minimum,
    opt-in salary cap, FFP; debt standings with named interventions (embargo, points deduction,
    administration); sponsorships and broadcasting; stadium expansion. Tests: rule enforcement,
    debt transitions, no unbounded compounding, save roundtrip.

B6. **Advanced youth (U19/U21).** Age-group squads with their own fixtures, youth scouting,
    development plans, mentoring, loan monitoring, promotion paths. Tests: fixtures by age
    eligibility, promotion rules, save roundtrip.

B7. **National teams.** Senior and U21 squads, call-ups (position balance, three keepers, age cap),
    Elo, competitions (continental + World Cup), caps/goals/reputation, manager career hook.
    Tests: selection policy, caps only on the correct level, Elo updates, tournament progression,
    save roundtrip.

B8. **Player development depth.** Maturity families, per-attribute ceilings, banked football,
    match-only shares fitted to the data, "ceilings gate, never cut". Tests: starter vs never-played
    gap, no cuts above ceiling, a transfer cannot reset an advantage.

B9. **Match analytics from real sim data.** xA, PPDA, heatmaps, passing networks, opponent
    weakness reports, written match reports, season aggregates - all computed from recorded
    simulation data. Tests: deterministic aggregates, report text, UI panel.

B10. **Media and supporters.** Coverage intensity, transfer rumours, dynamic press reacting to
     form/transfers, supporter expectations and protest/celebration events, derby specials.
     Tests: intensity bounds, rumour generation seeded, press effects.

## Phase C - Living world

C1. **Player mind and relationships.** Goals/wants with strength and a gradual leave-vs-stay
    competition, dressing-room hierarchy, player-to-player relationships, confidence/pressure
    with development and career effects. Tests: competition is gradual, wants resolve, save
    roundtrip.

C2. **Dynamic ecosystem.** AI manager careers (recruitment, dismissal, moves between clubs and
    countries), ownership events, rivalries/derbies, referee profiles, future-star generation.
    Tests: manager market deterministic, no duplicate appointments, rivalry effects.

## Phase D - Presentation (last, per the user)

D1. Live in-play management (mid-half) without breaking two-half determinism.
D2. Skeletal animation if the pipeline allows; otherwise documented procedural upgrades.
D3. Final presentation overhaul (2D/3D, broadcast overlays, tactical visualisations, press with
    people and a random journalist, responsive layouts) with Android/Windows performance kept.

## Long-term track - self-learning football AI

After the core roadmap: `UFU_VIDEO_LEARNING_RESEARCH.md` and `UFU_SELF_LEARNING_AI_ROADMAP.md`
(video/tracking knowledge extraction, outside-runtime training, strict safe integration pipeline,
rollback always possible). It never replaces the match engine and never runs training in the game.

## Test strategy for every integration

- Unit: the rule in isolation.
- Paired-match regression: identical seeds, one input changed, the measured direction asserted.
- Career integration: the system in a real season, save roundtrip, old save loads with defaults.
- UI: the screen shows the state (where the feature has UI).
- Performance: compare before/after using `UFU_PERFORMANCE_REPORT.md` numbers when the change
  touches simulation cost.
