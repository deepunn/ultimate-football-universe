# CURRENT TASK

**Task:** v0.17.0 - set-piece variety. 416 core + 137 UI tests pass on main (unreleased).

**Completed this iteration:**
- Short corners: the taker can play it short to a teammate who comes to the ball instead of crossing into the box.
- Indirect free kicks: free kicks in the attacking half can be laid off to a better-placed teammate instead of being shot or crossed.
- Penalty rebounds: a saved penalty now either rebounds into open play (loose ball, keeper credited with the save) or is gathered by the keeper.
- Event data marks each variant (`short`, `indirect`, `penalty`, `rebound`); `_add_event` gained an optional extra-fields argument.
- Found and fixed: the scripted red-card scenario's fixed seed no longer produced a sending-off after the new RNG draws; searched and updated to seed 47 (fresh world per candidate).
- Tests: 416 core + 137 UI. Docs updated.

**Next (agent):**
- Live in-play substitutions/instructions.
- Cup/continental competitions, dynamic events, database editor/mods, audio, colour-blind palette, mobile narrow-layout pass, skeletal animation.

**Next (user):**
- Install the latest APK on the tablet when convenient and verify on-device launch; authorize the big release when the remaining systems are complete.
