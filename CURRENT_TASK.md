# CURRENT TASK

**Task:** v0.16.0 - commentary variety. 407 core + 137 UI tests pass on main (unreleased).

**Completed this iteration:**
- Shared deterministic commentary module (`scripts/core/commentary.gd`) used by both the 2D and 3D match views: goals keep the running score, saves/misses/cards/offsides/corners/free kicks/penalties/injuries/substitutions/half time get varied phrasings chosen by a stable event hash, unknown events fall back to the engine text.
- Goal presentation state (replay, flash, celebration, scorer) stays in the views; only the text moved to the shared module.
- Tests: 407 core + 137 UI. Docs updated.

**Next (agent):**
- More set-piece choreography (short corners, indirect free kicks, penalty rebounds); live in-play substitutions/instructions.
- Cup/continental competitions, dynamic events, database editor/mods, audio, colour-blind palette, mobile narrow-layout pass, skeletal animation.

**Next (user):**
- Install the latest APK on the tablet when convenient and verify on-device launch; authorize the big release when the remaining systems are complete.
