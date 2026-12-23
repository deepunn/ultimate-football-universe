extends RefCounted
## Breakpoints and layout decisions for the phone-width pass. Pure functions
## so every decision is testable headlessly.

const PHONE := 640
const COMPACT := 900


static func mode_for(width: float) -> String:
	## "phone" (<640), "compact" (640-899) or "wide" (900+).
	if width < float(PHONE):
		return "phone"
	if width < float(COMPACT):
		return "compact"
	return "wide"


static func is_narrow(width: float) -> bool:
	return width < float(COMPACT)


static func sidebar_width(width: float) -> int:
	match mode_for(width):
		"phone":
			return 200
		"compact":
			return 190
		_:
			return 230


static func content_margin(width: float) -> int:
	return 10 if is_narrow(width) else 20


static func page_margin(width: float) -> int:
	return 16 if is_narrow(width) else 48
