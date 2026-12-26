# MATCH ENGINE ARCHITECTURE

Current as of the 2026-12-26 working batch (Godot 4.8, GDScript). Describes the real code paths in `godot/scripts/sim/positional_match.gd`, `godot/scripts/core/career.gd`, `godot/scripts/ui/match_screen.gd` and `godot/scripts/ui/match_2d.gd`.

## Layers

```
Career (career.gd)
  ├── begin_match() / replay_first_half() / start_second_half() / replay_second_half() / finalize_match()
  ├── PositionalMatch (user match, 22 agents, deterministic)
  └── statistical engine (AI fixtures via matchday completion)

MatchScreen (match_screen.gd)
  ├── builds HUD, own-XI strip, action sheet, tactics modal, HT panel, FT panel
  ├── calls app wrappers → Career live API
  └── owns Match2D view (2.5D broadcast renderer) or legacy 3D toggle

Match2D (match_2d.gd)
  ├── samples recorded timeline at the current match minute
  ├── applies events when the real-time clock reaches their minute
  ├── procedural 2.5D player rendering / actions / camera
  └── emits event_applied, halted, finished
```

## Simulation model (`positional_match.gd`)

- **Tick model:** `DT = 1.0` simulated second per tick, `TICKS = 5400`, `HALF_TICKS = 2700`. Each half is exactly 45:00 of simulated time. Pitch is 105 × 68 m (`HALF_L = 52.5`, `HALF_W = 34.0`), goal 7.32 m wide × 2.44 m high, ball radius 0.11 m.
- **Agents:** 22 players (11 per side) with positions, velocities, stamina, attributes, roles/formations from `ClubData.FORMATION_SLOTS`; role-specific behaviour for GK, defenders, midfielders, forwards; team tactics (mentality, pressing, tempo, width, passing risk) affect decisions and movement via `tactic_factors`.
- **Possession engine:** pass selection (`_best_pass`), lane openness, pressure, third-man runs, dribble targets, off-ball drift/runs, marking, tackling, interceptions, fouls, cards, injuries, substitutions, penalties, corners (short/long), free kicks (direct/indirect), walls, offside line/check, GK distribution (short/long/counter), shots with xG estimation, GK saves linked to real `save` events, goal-line resolution, restarts/kick-offs.
- **AI management:** `InMatchAI.pre_match` builds lineups/instructions/planned subs; `InMatchAI.halftime` adapts to score/minutes/man advantage/squad fitness; `_run_review` triggers AI tactical reviews at `REVIEW_MINUTES = [10, 20, 30, 40, 50, 60, 70, 80, 86]` (and at kickoff), with plan history.
- **Weather:** deterministic per match, passed through plans (`weather`), modifies engine and is rendered in Match2D/HUD.
- **Halves and symmetry:** first half runs home vs away, second half runs away vs home (roles swapped), then `merge_halves` normalises side labels, scores, stats, ratings, plan history, stamina and the recorded timeline back to the original home/away order.
- **Ratings / analytics:** per-player actions (passes, shots, goals, tackles, saves, xG, xA, minutes, cards, assists) produce ratings and MOTM; team stats include possession, shots, on target, xG, PPDA counters, interceptions, fouls, cards, corners, pass counts, saves. `apply_match_stats` / `apply_world_result` persist match stats to the world once, on finalisation.

### Events

Engine event types emitted by `_add_event`: `pass`, `goal`, `miss`, `save`, `penalty`, `corner`, `freekick`, `offside`, `yellow`, `red`, `injury`, `sub`, `talk`. The merge step inserts a `half` marker at minute 45 with text `Half time H-A`; half-time substitutions are inserted at minute 46. Events carry minute, type, team (`home`/`away`), player id, optional assist/out id, pitch/broadcast coordinates and extra presentation fields (e.g. `pass_to_id`, `pass_x/z/ex/ez`, `third_man`, shot `xg`).

### Recorded timeline

- Player frames every `RECORD_EVERY = 5` ticks: 22 players × 2 floats (`x`, `z`) per frame.
- Ball frames every tick: 3 floats (`x`, `y` height, `z`).
- Per-player `stamina` map is exported for both halves and merged.
- Timeline is runtime-only and stripped from saves.

### Stoppage time / limits

- **Stoppage time (45+/90+) is simulated.** After regulation 45:00, the engine computes deterministic added minutes from match events and simulates extra ticks; `added_time_1/added_time_2` are stored in the result and the HUD shows `45+X'` / `90+X'`. Halftime pause waits for first-half stoppage to complete.
- **Cup extra time / penalty shootout for knockout ties is not yet modeled in the positional engine** (statistical cup flow handles draws separately).
- The second half starts at display minute 46 (events at 46, including HT subs) after the 45' half marker.
- No 3D skeletal/physics animation: Match2D plays the recorded 2D timeline and adds procedural presentation actions on top.

## Live match lifecycle (`career.gd`)

`begin_match()` prepares the fixture (league or cup, user side, AI plans, weather), snapshots RNG state (`rng_state0`), simulates the first half via `PositionalMatch.start_match`, and stores a pending session. It returns an interactive first-half payload: `r1.duplicate(true)` plus `interactive = true`, current user lineup/bench, ratings, mini stats, goal flags, `auto_subs`, `user_side`, and a `halftime` block (lineup, bench, subs used/max, ratings, sent off, injured, stamina, score). The first-half payload includes events/goals already for the whole first half; Match2D/MatchScreen filter visible events and lineups by the current live minute.

Live API (also exposed through `app.gd` wrappers):

| Career method | Purpose |
|---|---|
| `replay_first_half(change = {})` | Appends a first-half change, resets RNG to `rng_state0`, re-simulates the first half deterministically with all accumulated changes, returns refreshed interactive payload. |
| `apply_live_changes(changes: Array)` | Appends one or more changes to the current half bucket and re-simulates that half once (first half → `replay_first_half`, second half → `replay_second_half`). Returns refreshed payload/result. |
| `start_second_half(ht_plan = {})` | Stores the half-time plan (talk, HT subs, formation/tactics), marks `second_started`, replays second half from `rng_state_ht` with `defer_world = true`, returns the merged full result **without** applying world/matchday yet. |
| `replay_second_half(change = {})` | Appends a second-half change (minute clamped 46-90), resets RNG to `rng_state_ht`, re-simulates the second half + merge, returns full result; still does not commit the matchday. |
| `finalize_match()` | Commits the pending match once: restores RNG from `rng_state_after_second`, calls `PositionalMatch.apply_world_result`, runs `_complete_matchday` (rest of league/cup fixtures, finances, training, calendar advance), clears pending session. |
| `finish_match(ht_plan = {})` | Backward-compatible wrapper: finalises directly if second half already started, otherwise starts second half then finalises. Used by older tests/helpers. |

Change plan translation (`_append_live_plan`): `{kind:"sub", minute, out, in}` → plan `subs`; `{kind:"tactics", minute, tactics:{...}}`, `{kind:"formation", minute, formation}`, `{kind:"talk", minute, team_talk}` → `live_changes`. Minutes are clamped to 0-44 in the first half and 46-90 in the second half. In `run_half`, pending subs are executed at the first tick where `_minute >= pending minute`; live changes are applied the same way. `_execute_sub` rejects unknown/duplicate/already-off players, sent-off players, injured players and illegal GK replacements; AI auto-subs can also appear as `sub` events for the user's side.

Determinism: first-half replays restart from `rng_state0`; second-half replays restart from `rng_state_ht` (captured after the initial first half). Because the first half is deterministic for fixed changes, the second half's start state is stable; `rng_state_after_second` is saved for `finalize_match` so the rest of the matchday continues from the final simulation.

World + matchday commit happens only in `finalize_match` / `finish_match`. `app.finish_match()` is the UI exit path (autosave + return to career); MatchScreen calls `app.finalize_match()` once when the match reaches full time and shows the FT summary, so the round is already advanced before Continue.

## Presentation sync (`match_2d.gd`)

- **Real-time clock:** `REAL_MATCH_SECONDS = 5400.0`, `_speed = 90.0 / 5400.0` minutes per real second at 1x. Speed multiplier supports pause/resume and 0.5x / 1x / 2x / 4x via MatchScreen (`set_speed`). `skip()` applies all remaining events immediately (halting at the interactive half-time pause first if not yet reached); replay of the last goal temporarily rewinds the presentation clock only, not the result.
- **Event sync:** each frame advances `_minute` and applies every event whose minute ≤ clock (`event_applied` signal), updates score/flash/action/toast/camera. `refresh_result(result, keep_minute=true)` is used after live re-simulations: cancels replay, rebuilds events/timeline/lineups/score/event cursor for the current cutoff (handling HT subs at minute 46 when the result has a half marker and cutoff ≥ 45), refreshes player looks, keeps the clock/action state, and continues without teleporting or replaying already-shown minutes.
- **Second-half resume:** `resume_with(full_result)` snaps the clock to ≥45, loads events ≤45 as seen with HT subs applied, marks events at 46 pending, clears replay/celebration state, unpauses and sets ticker to "Second half".
- **Presentation only:** goal flash/confetti, key-chance/event toast pills, per-event player action (pass/shot/header/dive/tackle/intercept/control/turn), celebration/frustration poses, possession ring, shot on/off, no result mutation.
- **Cameras:** modes `broadcast`, `full`, `tactical`, `ball`, `free`, `important` (order kept with `broadcast` then `full` first for existing toggles). Broadcast follows the ball with automatic key-moment zoom, important mode follows the ball with stronger zoom during key events, free mode drags/pans, ball mode close-follows, user zoom via mouse wheel / pinch (`get_zoom`) clamps 0.65-2.4; camera center is clamped so the pitch does not leave the viewport.
- **Stoppage time:** as above, no added time is shown or simulated.
