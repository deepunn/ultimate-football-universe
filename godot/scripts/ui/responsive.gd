extends RefCounted
## Responsive layout tokens for phone / tablet / desktop.
##
## Breakpoints and layout decisions used across UI screens. Pure static
## functions so every decision is testable headlessly. All values are in
## logical pixels (Godot viewport units).
##
## Modes (mode_for / layout_mode):
##   "phone"   width < PHONE        (< 640)
##   "compact" PHONE <= width < COMPACT (640-899, tablet-sized)
##   "wide"    width >= COMPACT     (>= 900, desktop)
##
## Backward compatibility:
##   - Existing function names and signatures are preserved.
##   - mode_for() keeps returning "phone" | "compact" | "wide".
##   - is_narrow() keeps meaning width < COMPACT (phone or tablet).

# Breakpoints.
const PHONE := 640
const COMPACT := 900
# Alias for readability when thinking in device classes; same value as COMPACT.
const TABLET_MAX := COMPACT

# Spacing tokens used by screens for consistent rhythm.
const GAP_XS := 4
const GAP_SM := 8
const GAP_MD := 12
const GAP_LG := 20
const GAP_XL := 32

# Recommended minimum interactive target heights (logical px).
# Touch screens need larger targets; desktop can be slightly tighter.
const TOUCH_TARGET_PHONE := 48
const TOUCH_TARGET_TABLET := 46
const TOUCH_TARGET_DESKTOP := 44
# Generic minimum recommended touch target (platform-agnostic baseline).
const TOUCH_TARGET_MIN := TOUCH_TARGET_PHONE


static func mode_for(width: float) -> String:
	## Canonical layout mode name for a viewport width.
	## Returns "phone", "compact" (tablet), or "wide" (desktop).
	if width < float(PHONE):
		return "phone"
	if width < float(COMPACT):
		return "compact"
	return "wide"


static func layout_mode(width: float) -> String:
	## Alias for mode_for(). Prefer this name in new code.
	return mode_for(width)


static func is_phone(width: float) -> bool:
	return width < float(PHONE)


static func is_tablet(width: float) -> bool:
	## True for the tablet/compact band (PHONE <= width < COMPACT).
	return width >= float(PHONE) and width < float(COMPACT)


static func is_compact(width: float) -> bool:
	## Alias for is_tablet(); matches the "compact" mode name.
	return is_tablet(width)


static func is_wide(width: float) -> bool:
	## True for desktop/wide layouts (>= COMPACT).
	return width >= float(COMPACT)


static func is_desktop(width: float) -> bool:
	## Alias for is_wide(). Prefer this name in new code.
	return is_wide(width)


static func is_narrow(width: float) -> bool:
	## True for phone or tablet layouts (< COMPACT). Kept for backward compat.
	return width < float(COMPACT)


static func sidebar_width(width: float) -> int:
	## Recommended navigation sidebar width. Monotonic by device class so the
	## sidebar stays usable on small phones but has room on larger screens.
	match mode_for(width):
		"phone":
			return 180
		"compact":
			return 210
		_:
			return 240


static func content_margin(width: float) -> int:
	## Horizontal margin inside content panes.
	match mode_for(width):
		"phone":
			return 8
		"compact":
			return 12
		_:
			return 20


static func page_margin(width: float) -> int:
	## Outer page margin for full-screen layouts.
	match mode_for(width):
		"phone":
			return 12
		"compact":
			return 24
		_:
			return 48


static func section_gap(width: float) -> int:
	## Vertical gap between major sections.
	return GAP_MD if is_narrow(width) else GAP_LG


static func touch_target(width: float) -> int:
	## Minimum recommended height for interactive controls (buttons, list rows).
	## Larger on touch-first widths to meet finger-target guidance.
	match mode_for(width):
		"phone":
			return TOUCH_TARGET_PHONE
		"compact":
			return TOUCH_TARGET_TABLET
		_:
			return TOUCH_TARGET_DESKTOP


static func button_min_height(width: float) -> int:
	## Backward-compat alias for touch_target().
	return touch_target(width)


# Max readable content widths (logical px). Clamp content columns on large
# screens so text/layout does not stretch edge-to-edge.
const CONTENT_MAX_PHONE := 640
const CONTENT_MAX_TABLET := 920
const CONTENT_MAX_DESKTOP := 1200


static func content_max_width(width: float) -> int:
	## Maximum recommended content column width for the given viewport width.
	match mode_for(width):
		"phone":
			return CONTENT_MAX_PHONE
		"compact":
			return CONTENT_MAX_TABLET
		_:
			return CONTENT_MAX_DESKTOP


static func clamped_content_width(width: float, margin: int = -1) -> int:
	## Available content width after horizontal margins, clamped to the
	## readable max for this device class. Pass margin < 0 to use
	## page_margin(width). Result is never negative.
	var m: int = margin if margin >= 0 else page_margin(width)
	var available: int = int(width) - (m * 2)
	return maxi(mini(available, content_max_width(width)), 0)


static func safe_area_margin(base_margin: int, safe_inset: float) -> int:
	## Returns a margin that respects a safe-area inset (e.g. notch / rounded
	## corner). Use max(base, inset) so content never sits under the inset.
	return maxi(base_margin, int(ceil(safe_inset)))


static func modal_margins(viewport_size: Vector2, min_margin: int = 16, max_margin: int = 64) -> Vector2i:
	## Recommended outer margins for a centered modal/popup panel.
	## Scales with the viewport (6% width, 8% height) then clamps each axis to
	## [min_margin, max_margin] so modals stay usable on small phones and keep
	## comfortable breathing room on large desktops.
	var mx: int = clampi(int(round(viewport_size.x * 0.06)), min_margin, max_margin)
	var my: int = clampi(int(round(viewport_size.y * 0.08)), min_margin, max_margin)
	return Vector2i(mx, my)
