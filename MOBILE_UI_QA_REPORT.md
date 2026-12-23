# Mobile UI QA Report

Status: **not device-verified**. PRoot here cannot install or launch APKs (`pm install` is unavailable), so this report only covers what can be verified off-device. Do not treat it as on-device QA.

## Verified off-device

- The project exports an arm64 debug APK through GitHub Actions (last published: v0.5.0, 28.1 MB, SHA-256 `60be537e...`; see `APK_RELEASE_HISTORY.md`).
- UI layout is built with anchors/containers (no absolute positioning except overlays) and was visually checked at 1280x800 (desktop window).
- Interactive controls: buttons use 38–54 px heights, above the 36 px minimum typically needed for touch; small buttons are 36–38 px tall.
- The 9-item sidebar fits 800 px with 42 px buttons and 6 px spacing; `x` rows in tables are responsive `HBoxContainer` layouts.

## Risks / unverified on real hardware

- Phone landscape/portrait widths below 1000 px are untested. Tables (squad, transfers, youth) have fixed-width numeric columns plus an expanding name column; on narrow screens the name column may clip severely.
- The sidebar is fixed at 230 px; on a 6–7" phone in landscape it consumes a large share of width. A collapsible nav or bottom bar may be needed on phones.
- Touch scrolling, font legibility and safe-area insets (notches, gesture bars) are unverified.
- Godot Android export uses the current preset; orientation and immersive settings are set in the export preset and have not been reviewed on-device.
- Performance of the positional match and 2D `_draw()` on mid-range tablets (Mali GPU) is unverified for the 2D view; 3D view was previously flagged as needing device checks.

## Recommended next steps

1. Install the CI APK on the tablet; capture landscape and portrait screenshots of Menu, New Career, Dashboard, Squad, Transfers, Match 2D and Media.
2. Add a narrow-layout pass: collapsible sidebar below ~1100 px width, horizontal scroll or fewer columns in tables.
3. Confirm touch targets and safe-area padding with the device's real reported size.
