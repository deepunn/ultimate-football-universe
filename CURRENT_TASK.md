# CURRENT TASK

**Task:** v0.20.0 - phone-width responsive layout pass. 438 core + 152 UI tests pass on main (unreleased).

**Completed this iteration:**
- `scripts/ui/responsive.gd`: pure breakpoints (phone <640, compact <900, wide) and layout decisions (sidebar width, content/page margins), unit-tested through the UI suite.
- Career shell: narrower sidebar with a NAV toggle on phones (collapsible), adaptive content margins; squad table drops secondary columns (number, age, value, morale) on narrow widths.
- Main menu and settings screen stack their two columns vertically on narrow widths with smaller page margins and title sizes.
- Found and fixed: conditionally created labels that were never added to the tree leaked at exit; they are now only created when shown (no more RID leak warnings).
- Tests: 438 core + 152 UI. Docs updated.

**Next (agent):**
- Live in-play substitutions/instructions; cup/continental competitions; database editor/mods; skeletal animation.

**Next (user):**
- Install the latest APK on the tablet and verify the narrow layout with real touch input; authorize the big release when the remaining systems are complete.
