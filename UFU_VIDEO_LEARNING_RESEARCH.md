# UFU VIDEO LEARNING RESEARCH

Status: long-term research track (after the core roadmap). This document evaluates
whether football knowledge can be extracted from video and used to improve UFU's
simulation, and under which constraints. It is a research evaluation, not an
implemented feature.

## Goal

Extract football knowledge from real matches, tactical analyses, movement and
coaching content, evaluate the ideas in simulation, and gradually improve UFU's match
intelligence - without ever training inside the game and without copying a source's
tactics wholesale.

## Existing UFU ground to build on (inspected first)

- `godot/scripts/sim/positional_match.gd` - the deterministic agent engine for the
  user's match: positions, stamina, passing/shooting/tackling, set pieces, keeper
  saves, weather, psychology state, per-player act recording.
- `godot/scripts/sim/in_match_ai.gd` - deterministic half-time/in-match management
  (substitutions, formation and five tactical levers).
- `godot/scripts/sim/ai_manager.gd` - pre-match tactics from reputation/squad, weekly
  market activity, academy repair.
- `godot/tests/_measure_match.gd` and `_measure_tactics.gd` - the measurement
  harnesses every learned idea must be judged against.
- `godot/tests/run_tests.gd` - the regression suite; determinism is a hard rule.

Anything learned from video must land as a small, fixed artefact consumed by these
deterministic systems, or not at all.

## 1. What can be extracted from video (computer vision layer)

All of this runs **outside** the game (PC / research environment, Python allowed
there only). The game never ships an inference stack for raw video.

| Signal | Method | Difficulty | Relevance to UFU |
|---|---|---|---|
| Player + ball detection per frame | object detectors (YOLO-class), tuned for small ball and occlusion | medium | foundation |
| Multi-object tracking | tracking-by-detection, re-identification, team classification by kit colour | medium-high | foundation |
| Camera calibration / homography | pitch-line detection, broadcast camera zoom/pan compensation | high | needed to turn pixels into metres |
| Player pose/limb | pose estimation | high | low value for UFU now (2D engine works on positions) |
| Pass/shot/dribble/tackle events | ball trajectory + actor proximity rules, optionally learned classifiers | high | high value: event labels |
| Off-ball runs and spacing | tracked positions minus ball, role clustering | medium | high value: run taxonomy |
| Team shape metrics | line height, compactness, width, pressing triggers (distance-to-ball of nearest N) | medium | high value: direct tactics vocabulary |
| Passing networks | pass event graph per phase | low once events exist | analytics feature |
| Transitions | possession-change windows, counter distances | medium | high value: UFU has no transition model yet |

Hard problems, stated honestly: camera cuts, replays, overlays, occlusion,
crowd noise, shadows, varied pitches/lighting, and datasets that differ in league,
era and quality. Broadcast footage is not a top-down sensor view - the homography
error alone can be several metres, which is fine for tactical aggregates but not
for exact player positions.

## 2. What can be learned from the extracts

Only after the extracts are validated:

- **Supervised models** - event classifiers (is this a cross?), run typology
  (underlap, overlap, third-man), pressing trigger classification. Labels come from
  validated extracts, not from raw pixels.
- **Imitation / behaviour cloning** - learn "what a good side does" as a policy over
  tactical decisions (line height, press or hold, switch or play through). This maps
  naturally onto UFU's five levers + coach decisions, not onto raw agent control.
- **Tactical pattern recognition** - cluster team shapes and pressing schemes into a
  small vocabulary (e.g. "mid block, compact centre, force wide"), each with measured
  performance in the source data.
- **Trajectory prediction** - predicting where a runner goes from current state. This
  could improve UFU's off-ball movement and the intended-receiver logic.
- **Offline RL / self-play** - only inside UFU's own deterministic simulator, using
  reward functions derived from football principles. Real video is a prior, never a
  live training environment.

What is **not** suitable: pixel-to-pixel ends learned from a handful of videos;
generative imitation of a specific club's style; anything requiring runtime GPU
inference on Android; anything that copies a source's proprietary tactical data.

## 3. Data and legal constraints

- Permitted sources only: user-provided videos, openly licensed datasets, and
  platform APIs used within their terms (e.g. YouTube API for metadata/embedding,
  never bulk downloading against the terms).
- Respect copyright: extracts are research artefacts, never shipped as assets, never
  redistributed, and no player likeness is reproduced in the game.
- Dataset licences are recorded with the dataset version; a dataset without a clear
  licence is not used.
- Public figures in public matches are analysed as aggregate football patterns, not
  for identifying individuals beyond the match context.
- UFU's shipped content stays procedural/own - no real broadcast frames, no logos.

## 4. What UFU can realistically absorb (honest suitability)

Rating: A = realistic and valuable now-ish; B = possible later with a fixed model
artefact; C = research-only, unlikely to ship.

- **A: Tactical vocabulary and shape metrics** as design knowledge for the engine's
  coach AI (stance, defensive line, pressing triggers) - no model needed, just
  validated concepts and numbers.
- **A: Event/aggregate statistics** (press intensity, line height, transition
  distances) to calibrate the existing engine bands.
- **B: A small learned decision table** for the coach AI (state -> plan change) trained
  offline and exported as a JSON lookup with < 1 KB of weights. Deterministic,
  testable, Android-friendly.
- **B: Receiver/off-ball run scoring** as a table of multipliers.
- **C: Learned continuous policies feeding individual agent decisions** - too opaque,
  too large, and would break the determinism/regression discipline.

The rule: a learned artefact must be small enough to review, deterministic to
execute, and A/B-testable against the current engine with the measurement harness.

## 5. Evaluation protocol

- Thousands of controlled scenarios (e.g. high press vs build-up, low block vs
  crossing) generated deterministically.
- Metrics: decision quality (was the chosen plan appropriate?), shots and xG created/
  conceded, turnovers, pressing success, defensive integrity (distance between
  lines), movement quality (space created), tactical fit and statistical closeness
  to real football bands.
- Never judge by goals alone - one lucky match is not evidence.
- Every learned artefact is compared with the previous model over the same seeds;
  the previous model stays available.

## 6. Mandatory safe pipeline

collect -> validate -> learn -> train -> simulation tests -> compare with previous
model -> performance/realism evaluation -> controlled version -> regression tests ->
safe integration. Rollback is always possible; the previous model stays shipped
until the new one is proven.

## 7. Infrastructure

- Dataset and model versioning (hashes, source, licence, extraction date).
- Validation against low-quality/repeated data before training.
- Trend tracking and error detection across model versions.
- Scenario generation from the deterministic engine, not from video.
- Reproducible training runs (recorded hyperparameters, seeds, environment).

## 8. Technical constraints

- Runtime stays Godot/GDScript on Android APK. Training/analysis happens outside.
- Measure model size, latency, RAM, CPU/GPU for any artefact considered for runtime.
- Python is only for external research/training; no runtime Python in the game.
- Never train inside the game.

## 9. Open questions

- Is there enough openly licensed broadcast data with usable calibration to learn
  anything beyond aggregate shape metrics?
- Can a tiny decision-table model capture a meaningful share of a coach's plan
  changes, or is the state space too rich?
- Do learned tactical priors survive the deterministic regression harness, or do
  they just add noise?
- What is the smallest evaluation set that can distinguish a real improvement from
  seed noise in the positional engine?

The answer to each is measured, not assumed - consistent with UFU's rule that
effects must be proven, not labelled.
