extends RefCounted
## Deterministic match weather from the calendar date and the home club's city.
##
## The result is a plain dictionary (JSON-safe) so it can travel inside match
## plans and be stored in `last_match` saves. The engine reads the numeric
## modifiers (pass_error, control, stamina, shot_spread, wind_x/z); the UI
## reads id/label/temp/rain/snow/fog for the HUD and the 2D overlay.

const Rng = preload("res://scripts/core/rng.gd")

const MONTH_TEMP := [7, 8, 11, 15, 20, 25, 28, 28, 24, 18, 12, 8]

const KINDS := {
	"clear": {"label": "Clear", "desc": "Dry pitch, perfect conditions.", "rain": 0.0, "snow": 0.0, "fog": 0.0, "pass_error": 1.0, "control": 1.0, "stamina": 1.0, "shot_spread": 1.0},
	"cloudy": {"label": "Cloudy", "desc": "Overcast but dry.", "rain": 0.0, "snow": 0.0, "fog": 0.0, "pass_error": 1.0, "control": 1.0, "stamina": 1.0, "shot_spread": 1.0},
	"rain": {"label": "Rain", "desc": "Slick pitch, harder first touch.", "rain": 0.5, "snow": 0.0, "fog": 0.0, "pass_error": 1.10, "control": 0.96, "stamina": 1.0, "shot_spread": 1.04},
	"heavy_rain": {"label": "Heavy rain", "desc": "Waterlogged surface, error-prone passing.", "rain": 1.0, "snow": 0.0, "fog": 0.1, "pass_error": 1.22, "control": 0.90, "stamina": 1.05, "shot_spread": 1.12},
	"snow": {"label": "Snow", "desc": "Cold and slippery, low control.", "rain": 0.0, "snow": 1.0, "fog": 0.2, "pass_error": 1.25, "control": 0.88, "stamina": 1.10, "shot_spread": 1.10},
	"windy": {"label": "Windy", "desc": "The ball drifts in the air.", "rain": 0.0, "snow": 0.0, "fog": 0.0, "pass_error": 1.06, "control": 0.97, "stamina": 1.0, "shot_spread": 1.10},
	"fog": {"label": "Fog", "desc": "Poor visibility for long balls.", "rain": 0.0, "snow": 0.0, "fog": 1.0, "pass_error": 1.08, "control": 0.95, "stamina": 1.0, "shot_spread": 1.06},
	"hot": {"label": "Hot", "desc": "Heat drains stamina faster.", "rain": 0.0, "snow": 0.0, "fog": 0.0, "pass_error": 1.0, "control": 0.97, "stamina": 1.25, "shot_spread": 1.0},
}


static func for_match(world, home_club, day: int, month: int, year: int) -> Dictionary:
	## Same seed + city + date always gives the same weather.
	var city: String = str(home_club.city) if home_club != null else ""
	var r = Rng.new(int(world.seed_value) * 131 + day * 17 + month * 977 + year * 31 + city.hash())
	var roll: int = r.range_i(0, 99)
	var winter: bool = month == 12 or month <= 2
	var id := "clear"
	if winter and roll < 16:
		id = "snow"
	elif roll < 12:
		id = "rain"
	elif roll < 17:
		id = "heavy_rain"
	elif roll < 24:
		id = "windy"
	elif roll < 29:
		id = "fog"
	elif roll < 37 and month >= 5 and month <= 9:
		id = "hot"
	elif roll < 58:
		id = "cloudy"
	var base_temp: int = int(MONTH_TEMP[clampi(month - 1, 0, 11)])
	var temp: int = base_temp + r.range_i(-4, 4)
	var wind_kmh: int = r.range_i(3, 14) if id != "windy" else r.range_i(35, 65)
	if id == "heavy_rain":
		wind_kmh = maxi(wind_kmh, 18)
	var d: Dictionary = KINDS[id]
	var dir: int = r.range_i(0, 359)
	var wind_ms: float = float(wind_kmh) / 3.6
	return {
		"id": id, "label": str(d["label"]), "desc": str(d["desc"]),
		"temp_c": temp, "wind_kmh": wind_kmh,
		"rain": float(d["rain"]), "snow": float(d["snow"]), "fog": float(d["fog"]),
		"pass_error": float(d["pass_error"]), "control": float(d["control"]),
		"stamina": float(d["stamina"]), "shot_spread": float(d["shot_spread"]),
		"wind_x": cos(deg_to_rad(float(dir))) * wind_ms,
		"wind_z": sin(deg_to_rad(float(dir))) * wind_ms,
	}


static func label(weather: Dictionary) -> String:
	if weather.is_empty():
		return ""
	return "%s %d°C" % [str(weather.get("label", "Clear")), int(weather.get("temp_c", 15))]
