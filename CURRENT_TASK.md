# CURRENT TASK

**Task:** v1.3 release preparation - data expansion, match engine ET/penalties, CI fixes

**Latest pushed baseline:** `9d2b883` on `main` (data expansion complete)

**Completed:**
- Season rollover test guard fix (40→80) for cup/continental weeks ✓
- Extra time + penalty shootout for cup knockout positional matches ✓
  - positional_match.gd: simulate()/finish_match() accept extra_time flag; ET halves (15 min each) + penalty shootout (5 kicks + sudden death)
  - career.gd: cup ties go to ET/pens when level after 90'
  - cup.gd: _from_user_result reuses ET/pen result instead of re-rolling
- UI palette fix: AppSettings.palette() aligned with UITheme constants ✓
  - Fixed 3 pre-existing UI test failures (colour-blind, high-contrast, default palette)
- Data expansion: 159 countries, 275 leagues, 5,390 clubs, 110,196 players ✓
  - tools/leagues_extended.json: +118 leagues across 25 new countries
  - tools/build_realdata.py: +24 country codes
  - godot/data/world_real.json: rebuilt

**Test results:**
- Core: 1042 passed, 0 failed (796756 ms)
- UI: 217 passed, 0 failed

**Not done:**
- CI build-apk: was failing due to UI palette test failures (now fixed); next CI run should pass
- Physical Android device test (blocked/no device)
- Full 298-league coverage (23 small leagues skipped, <8 teams on Wikipedia)
- Remaining v1.3 features: 2.5D match presentation polish, additional UI screens
