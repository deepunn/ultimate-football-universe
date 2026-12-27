extends RefCounted
## Individual player instructions: one instruction per player on top of the
## team instructions. Each entry is a small set of factors the positional
## engine reads where the behaviour happens (movement target, chasing, shot vs
## pass choice, tackle eagerness, marking tightness, stamina cost), so an
## instruction changes that player's real behaviour instead of acting as a label.
##
## The factors are deliberately bounded: an instruction tilts a player's
## decisions, but it never overrides attributes, pressure, or the match situation.

const DEFAULT := "balanced"

## id -> factors (see above) plus a human label and a one-line description.
##   y       extra forward (+) or backward (-) metres in the shape target
##   x       lateral multiplier for the shape target (wide > 1, inside < 1)
##   shoot   multiplier on the shot decision
##   pass    multiplier on the pass decision
##   chase   1 = always join the chase for the ball, -1 = only when closest
##   tackle  multiplier on the tackle attempt rate
##   mark    how tightly a defender sticks to their marked opponent (0-1)
##   stamina multiplier on stamina drain
const CATALOG := {
	"balanced": {"label": "Balanced", "desc": "No special instruction.", "y": 0.0, "x": 1.0, "shoot": 1.0, "pass": 1.0, "chase": 0, "tackle": 1.0, "mark": 0.55, "stamina": 1.0},
	"attack": {"label": "Attack", "desc": "Push higher and look for the shot.", "y": 7.0, "x": 1.0, "shoot": 1.25, "pass": 1.0, "chase": 0, "tackle": 0.90, "mark": 0.45, "stamina": 1.05},
	"defend": {"label": "Defend", "desc": "Drop deeper and challenge more.", "y": -7.0, "x": 0.90, "shoot": 0.80, "pass": 1.0, "chase": 0, "tackle": 1.15, "mark": 0.65, "stamina": 0.95},
	"press": {"label": "Press", "desc": "Always close down the ball and duel harder.", "y": 2.0, "x": 1.0, "shoot": 1.0, "pass": 0.95, "chase": 1, "tackle": 1.25, "mark": 0.60, "stamina": 1.25},
	"hold": {"label": "Hold position", "desc": "Stay in shape: chase only when closest.", "y": -2.0, "x": 0.95, "shoot": 0.95, "pass": 1.0, "chase": -1, "tackle": 0.85, "mark": 0.60, "stamina": 0.85},
	"shoot": {"label": "Shoot on sight", "desc": "Take the shot instead of the extra pass.", "y": 3.0, "x": 1.0, "shoot": 1.6, "pass": 0.90, "chase": 0, "tackle": 1.0, "mark": 0.50, "stamina": 1.0},
	"pass": {"label": "Look for the pass", "desc": "Prefer the pass over the shot.", "y": 0.0, "x": 1.0, "shoot": 0.55, "pass": 1.15, "chase": 0, "tackle": 1.0, "mark": 0.55, "stamina": 1.0},
	"wide": {"label": "Stay wide", "desc": "Hug the touchline when attacking.", "y": 0.0, "x": 1.35, "shoot": 1.0, "pass": 1.0, "chase": 0, "tackle": 1.0, "mark": 0.55, "stamina": 1.0},
	"inside": {"label": "Cut inside", "desc": "Come infield into the pockets.", "y": 2.0, "x": 0.55, "shoot": 1.10, "pass": 1.0, "chase": 0, "tackle": 1.0, "mark": 0.55, "stamina": 1.0},
	"tight": {"label": "Tight marking", "desc": "Stick closely to your assigned opponent and contest more duels.", "y": -2.0, "x": 1.0, "shoot": 1.0, "pass": 1.0, "chase": 0, "tackle": 1.10, "mark": 0.85, "stamina": 1.05},
	"zonal": {"label": "Zonal marking", "desc": "Hold your zone and hand opponents off instead of following one player.", "y": 0.0, "x": 1.0, "shoot": 1.0, "pass": 1.0, "chase": 0, "tackle": 0.95, "mark": 0.30, "stamina": 0.95},
}

## Cycle order used by the UI: the default first, then by family.
const ORDER := ["balanced", "attack", "defend", "press", "hold", "shoot", "pass", "wide", "inside", "tight", "zonal"]


static func normalize(id) -> String:
	## Returns a valid instruction id, falling back to DEFAULT for null/unknown values.
	if id == null:
		return DEFAULT
	var key: String = str(id).strip_edges().to_lower()
	if CATALOG.has(key):
		return key
	return DEFAULT


static func valid(id) -> bool:
	## Accepts only known instruction ids (case-insensitive, trimmed).
	if id == null:
		return false
	var key: String = str(id).strip_edges().to_lower()
	return CATALOG.has(key)


static func factors(id) -> Dictionary:
	## Factors for an instruction; an unknown id (old save, sold player)
	## behaves as balanced. Returns a copy so callers cannot mutate the catalog.
	var key: String = normalize(id)
	var src: Dictionary = CATALOG.get(key, CATALOG[DEFAULT])
	return src.duplicate(true)


static func label(id) -> String:
	var key: String = normalize(id)
	var src: Dictionary = CATALOG.get(key, CATALOG[DEFAULT])
	return str(src.get("label", CATALOG[DEFAULT]["label"]))


static func desc(id) -> String:
	var key: String = normalize(id)
	var src: Dictionary = CATALOG.get(key, CATALOG[DEFAULT])
	return str(src.get("desc", ""))


static func next(id) -> String:
	## Next instruction in the cycle (wraps around).
	var key: String = normalize(id)
	var idx: int = ORDER.find(key)
	if idx < 0:
		return ORDER[0]
	return ORDER[(idx + 1) % ORDER.size()]


static func sanitize_map(raw, allowed_player_ids: Array = []) -> Dictionary:
	## Filters a player->instruction map to valid ids/players. Useful for save
	## loading and AI plans without changing existing caller behavior.
	var out := {}
	if raw == null or not (raw is Dictionary):
		return out
	var allow := {}
	var allowed: Array = allowed_player_ids if allowed_player_ids is Array else []
	for pid in allowed:
		var allowed_id: String = str(pid).strip_edges()
		if allowed_id != "":
			allow[allowed_id] = true
	var restrict: bool = not allow.is_empty()
	for pid in raw.keys():
		var sid: String = str(pid).strip_edges()
		if sid == "":
			continue
		if restrict and not allow.has(sid):
			continue
		var iid: String = normalize(raw[pid])
		if iid == DEFAULT:
			continue
		out[sid] = iid
	return out
