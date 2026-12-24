# CURRENT TASK

**Task:** Match analytics + roadmap continuation, on top of v0.95.0 (`acfc138`).

**Committed baseline:** v0.95.0 (`acfc138`, main pushed) - engine depth + graphics presentation (760 core + 173 UI).

**Uncommitted working-tree changes (verified this session, NOT committed):**
- Match analytics (`godot/scripts/core/match_analytics.gd`): real-data heatmaps, passing networks, xG/xA shot maps, PPDA counters, opponent weakness zones, written match reports - all derived from simulation events/stats/timeline, nothing fabricated.
- Career integration: `get_match_analytics()` returns home/away team summaries, shot maps, passing networks, heatmaps, weaknesses, and report; stored in `last_match_analytics` and `to_dict()`/`from_dict()` for save roundtrip.
- Career UI: new "Match Analytics" tab showing team cards, match report, xG/xA/PPDA, passing network stats, shot map, opponent weaknesses, possession heatmaps.
- Match engine: pass events emitted on completion (passer/receiver, xG, third-man flag); goal/miss/save events carry xG.
- Tests: match analytics tests added to run_tests.gd.
- Docs: ADR, feature matrices, progress log updates.

**Latest verified test run (this worktree):** 760 core PASS / 0 FAIL; UI suite running (pending result).

**Exact state to continue from:**
- Commit this batch as v0.96.0 (versionCode 96), bumping version consistently.
- Then continue roadmap: transfer market realism (agents, release clauses, bonuses, installments, exchanges, loan-to-buy), advanced youth U19/U21, national teams, media/supporters, player personalities/living world, save reliability, live in-play management, skeletal animation, final presentation polish.
- Long-term: video-learning AI stays on roadmap (docs exist), no runtime Python, no training in game.
- Final: only when all major systems genuinely complete/tested, bump to 1.0.0 (versionCode 100), release notes, single big tag/GitHub Release.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
