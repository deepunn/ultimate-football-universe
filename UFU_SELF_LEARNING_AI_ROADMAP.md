# UFU SELF-LEARNING AI ROADMAP

Status: long-term track, placed after the core roadmap (engine depth, management
systems, living world, presentation). Companion document:
`UFU_VIDEO_LEARNING_RESEARCH.md`.

## Principles (binding)

1. The match engine is never replaced by a learned model. Learned artefacts may only
   inform decisions inside the existing deterministic engine.
2. No training inside the game. Training and analysis happen outside UFU (PC /
   research environment, Python allowed there only).
3. Runtime stays Godot/GDScript on Android. Any shipped artefact must be small,
   deterministic to execute, and measured for size, latency, RAM and CPU.
4. Every change is A/B-tested with `tests/_measure_match.gd` / `_measure_tactics.gd`
   over identical seeds and keeps the calibration bands.
5. The previous model stays shipped until the new one is proven; rollback is always
   one config flag away.
6. Permitted data sources only (user-provided, licensed datasets, platform APIs
   within their terms). No redistribution of source material.

## Stages

### Stage 0 - Foundations (research)
- Complete the extraction research in `UFU_VIDEO_LEARNING_RESEARCH.md`.
- Decide the smallest useful artefact format (JSON decision table or coefficient set).
- Build the scenario generator on top of the deterministic engine (thousands of
  controlled states with labelled outcomes).
- Evaluation harness: decision-quality metrics, not just goals.
- Exit gate: a documented dataset/licence register and an artefact format review.

### Stage 1 - Tactical knowledge base (no learning)
- Encode validated football concepts (pressing triggers, line height, compactness,
  transition distances) as engine parameters and coach-AI rules.
- Each rule is measured with paired matches and pinned by regression tests.
- Exit gate: every rule has a measured direction and stays inside the bands.

### Stage 2 - Supervised models for evaluation
- Train small models offline to score situations (e.g. expected shot quality from
  state, pass option ranking) on validated extracts and engine-generated scenarios.
- Compare against the engine's current heuristics over the same seeds.
- Artefacts are offline-only first; nothing ships.
- Exit gate: the model beats the heuristic on a held-out scenario set.

### Stage 3 - Distilled decision tables in the coach AI
- Compress the model into a tiny lookup table (state buckets -> action scores).
- Integrate behind a config flag; A/B with paired matches; keep the old path.
- Add regression tests for the table's decisions and the engine bands.
- Exit gate: a measurable improvement (chance creation, defensive integrity) without
  band regressions; otherwise discard.

### Stage 4 - Learned off-ball and receiver scoring
- Same pattern for run/receiver selection: offline model -> distilled multipliers ->
  flagged integration -> measured.
- Exit gate: measurable movement/space improvement; determinism preserved.

### Stage 5 - Self-play tuning (engine-internal)
- Use the deterministic engine as the environment: parameter search or offline RL
  over the five tactical levers and coach thresholds, scored by calibration-aware
  rewards.
- Never ships raw search results: only reviewed, bounded parameter changes with the
  before/after measurement recorded.
- Exit gate: a documented improvement that survives the full regression suite.

### Stage 6 - Video-derived priors (research)
- Feed validated video extracts into Stage 2-4 as priors, with the same gates.
- Exit gate: the prior improves the held-out set more than engine-only training.

## Versioning, safety, rollback

- Every artefact carries a version, dataset hash, training config and evaluation
  report; they live in a `research/` area (not shipped in the APK).
- The game reads at most one reviewed version per artefact, behind a constant.
- Regression suites and calibration bands gate every integration.
- Rollback = revert the constant; the old code path stays.

## Metrics that must be tracked

- Model/table size, load time, per-decision cost.
- Scenario win rates: shots, xG, turnovers, pressing success, line integrity.
- Calibration lines from `_measure_match.gd`.
- Tactical lever response from `_measure_tactics.gd`.
- Long-career stability and save roundtrips after integration.

## Explicit non-goals

- A neural network running on-device.
- Replacing the positional engine with a learned policy.
- Training from copyrighted broadcast footage without permission.
- Shipping any real-player likeness or broadcast frame.
- Python at runtime.

## Where this sits in the plan

After Phase D of `UFU_INTEGRATION_ROADMAP.md` (presentation), and only if Stages 0-2
can be completed with licensed data. Until then the engine improves through measured
hand-written football logic - which is also how every rule in the engine exists today.
