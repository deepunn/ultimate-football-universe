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

const DEFAULT_KIND := "clear"


static func _field(obj, key: String, default = null):
	if obj == null:
		return default
	if typeof(obj) == TYPE_DICTIONARY:
		return obj.get(key, default)
	if obj is Object:
		var v = obj.get(key)
		return default if v == null else v
	return default


static func _to_int(value, default: int = 0) -> int:
	if typeof(value) == TYPE_INT:
		return int(value)
	if typeof(value) == TYPE_FLOAT:
		return int(value)
	if typeof(value) == TYPE_STRING:
		var s := str(value).strip_edges()
		if s.is_valid_int():
			return int(s)
	return default


static func for_match(world, home_club, day: int, month: int, year: int) -> Dictionary:
	## Same seed + city + date always gives the same weather.
	var safe_day: int = clampi(_to_int(day, 1), 1, 31)
	var safe_month: int = clampi(_to_int(month, 1), 1, 12)
	var safe_year: int = _to_int(year, 0)
	var city: String = str(_field(home_club, "city", "")).strip_edges()
	var seed_value: int = _to_int(_field(world, "seed_value", 0), 0)

	# Small deterministic climate bias from the city name: -2 (milder) .. +2 (colder/wetter).
	var climate: int = int(abs(city.hash()) % 5) - 2
	var r = Rng.new(seed_value * 131 + safe_day * 17 + safe_month * 977 + safe_year * 31 + city.hash())
	var roll: int = r.range_i(0, 99)
	var winter: bool = safe_month == 12 or safe_month <= 2
	var shoulder_cold: bool = safe_month == 3 or safe_month == 11
	var summer: bool = safe_month >= 6 and safe_month <= 8
	var warm_season: bool = safe_month >= 5 and safe_month <= 9

	var snow_chance: int = 0
	if winter:
		snow_chance = 10 + climate * 2
	elif shoulder_cold:
		snow_chance = maxi(0, climate - 1)
	var rain_chance: int = 12 + (2 if winter or shoulder_cold else 0) + maxi(0, climate)
	var heavy_rain_chance: int = 5 + (2 if summer else 0) + maxi(0, climate / 2)
	var windy_chance: int = 7
	var fog_chance: int = 5 + (2 if winter or shoulder_cold else 0)
	var hot_chance: int = 8 if warm_season else 0

	var id := "clear"
	var cursor: int = 0
	cursor += snow_chance
	if roll < cursor:
		id = "snow"
	else:
		cursor += rain_chance
		if roll < cursor:
			id = "rain"
		else:
			cursor += heavy_rain_chance
			if roll < cursor:
				id = "heavy_rain"
			else:
				cursor += windy_chance
				if roll < cursor:
					id = "windy"
				else:
					cursor += fog_chance
					if roll < cursor:
						id = "fog"
					else:
						cursor += hot_chance
						if roll < cursor:
							id = "hot"
						elif roll < cursor + 22:
							id = "cloudy"
						else:
							id = "clear"

	var base_temp: int = int(MONTH_TEMP[safe_month - 1]) - climate
	var temp: int = base_temp + r.range_i(-4, 4)
	# Keep conditions physically plausible.
	if id == "snow":
		temp = mini(temp, 2)
	elif id == "hot":
		temp = maxi(temp, 28)
	elif id == "heavy_rain":
		temp = clampi(temp, -2, 30)
	temp = clampi(temp, -12, 42)

	var wind_kmh: int = r.range_i(3, 14)
	if id == "windy":
		wind_kmh = r.range_i(35, 65)
	elif id == "heavy_rain":
		wind_kmh = maxi(r.range_i(10, 28), 18)
	elif id == "snow":
		wind_kmh = maxi(wind_kmh, r.range_i(8, 24))
	elif id == "clear" and summer:
		wind_kmh = r.range_i(2, 12)
	wind_kmh = clampi(wind_kmh, 0, 90)

	var kind: Dictionary = KINDS.get(id, KINDS[DEFAULT_KIND])
	if not KINDS.has(id):
		id = DEFAULT_KIND
	var dir: int = r.range_i(0, 359)
	var wind_ms: float = float(wind_kmh) / 3.6
	return {
		"id": id,
		"label": str(kind.get("label", "Clear")),
		"desc": str(kind.get("desc", "")),
		"temp_c": temp,
		"wind_kmh": wind_kmh,
		"wind_dir_deg": dir,
		"rain": float(kind.get("rain", 0.0)),
		"snow": float(kind.get("snow", 0.0)),
		"fog": float(kind.get("fog", 0.0)),
		"pass_error": float(kind.get("pass_error", 1.0)),
		"control": float(kind.get("control", 1.0)),
		"stamina": float(kind.get("stamina", 1.0)),
		"shot_spread": float(kind.get("shot_spread", 1.0)),
		"wind_x": cos(deg_to_rad(float(dir))) * wind_ms,
		"wind_z": sin(deg_to_rad(float(dir))) * wind_ms,
	}


static func label(weather: Dictionary) -> String:
	if weather == null or not (weather is Dictionary) or weather.is_empty():
		return ""
	var name: String = str(weather.get("label", "Clear")).strip_edges()
	if name == "":
		name = "Clear"
	var temp: int = int(weather.get("temp_c", 15))
	return "%s %d°C" % [name, temp]
