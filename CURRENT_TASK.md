# CURRENT TASK

**Task:** v0.19.0 - procedural audio. 438 core + 145 UI tests pass on main (unreleased).

**Completed this iteration:**
- `scripts/core/audio_synth.gd`: asset-free 16-bit mono PCM synthesis (22,050 Hz) for a referee whistle, ball kick, goal roar and a looping crowd ambience, with a cached stream builder (`AudioStreamWAV`, loop flags).
- Match screen: crowd loop for the whole match, one-shot effects driven by the commentary flow (goal -> roar, save/miss/penalty/corner/free kick -> kick, half/full time -> whistle, kickoff whistle).
- Persisted sound volume (Off/25/50/75/100%) in the Settings accessibility panel, applied to the master bus at boot.
- Tests: 438 core + 145 UI. Docs updated (incl. ADR-024).

**Next (agent):**
- Live in-play substitutions/instructions; cup/continental competitions; database editor/mods; mobile narrow-layout pass; skeletal animation.

**Next (user):**
- Install the latest APK on the tablet and verify the (now audible) match experience on device; authorize the big release when the remaining systems are complete.
