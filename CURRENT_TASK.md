# CURRENT TASK

**Task:** Transfer market realism batch (v0.97.0+), on top of v0.96.0 (`da1a938`).

**Committed baseline:** v0.96.0 (`da1a938`, main pushed) - club development & economy + match analytics (760 core + 173 UI).

**Uncommitted working-tree changes (verified this session, NOT committed):**
- Transfer market realism (`godot/scripts/core/transfers.gd`):
  - Release clauses: players can have a release clause; any club meeting the fee can sign immediately (selling club cannot block); agent commission charged on release-clause transfers
  - Agent fees: `agent_fee_percent` field on PlayerData; commission calculated on transfer fee
  - Contract extension: `extend_contract()` extends contract years with one-off fee, board confidence and wage budget checks
  - Transfer listing: `list_for_transfer()`/`unlist_transfer()` to mark players as transfer listed with asking price
  - AI release clause triggers: `apply_release_clauses()` runs during transfer windows for AI clubs
- PlayerData: new fields `release_clause`, `agent_fee_percent`, `transfer_listed`, `transfer_listed_price`, `contract_extension_fee`
- Tests: release clause trigger, agent commission, contract extension, transfer list/unlist added to run_tests.gd (8 new core checks)

**Latest verified test run (this worktree):** 768 core PASS / 0 FAIL; 173 UI PASS / 0 FAIL.

**Exact state to continue from:**
- Commit this batch as v0.97.0 (versionCode 97), bumping version consistently across project.godot/export_presets.cfg/menu_screen.gd/settings_screen.gd.
- Then continue roadmap: advanced youth U19/U21, national teams, media/supporters, player personalities/living world, save reliability, live in-play management, skeletal animation, final presentation polish.
- Long-term: video-learning AI stays on roadmap (docs exist), no runtime Python, no training in game.
- Final: only when all major systems genuinely complete/tested, bump to 1.0.0 (versionCode 100), release notes, single big tag/GitHub Release.

**Next (user):**
- Install the latest APK on the tablet when convenient; authorize the eventual v1.0.0 release.
