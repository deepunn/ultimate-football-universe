extends RefCounted
## Persistent app settings (UI scale, reduced motion, default match view,
## colour mode). Stored as a small ConfigFile in user:// so choices survive
## restarts. The palette definitions live here (pure data) so the UI and the
## tests share one source of truth.

const PATH := "user://settings.cfg"
const COLOR_MODES := ["default", "colourblind", "high_contrast"]
const MATCH_VIEWS := ["2d", "2.5d"]
const LANGUAGES := ["en", "tr"]

const MIN_TEXT_SCALE := 0.9
const MAX_TEXT_SCALE := 1.5
const MIN_AUDIO_VOLUME := 0.0
const MAX_AUDIO_VOLUME := 1.0


static func defaults() -> Dictionary:
	return {
		"default_match_view": "2d",
		"text_scale": 1.0,
		"reduced_motion": false,
		"color_mode": "default",
		"audio_volume": 0.7,
		"language": "en",
	}


static func _sanitize_match_view(value: Variant, fallback: String = "2d") -> String:
	var view := str(value)
	return view if MATCH_VIEWS.has(view) else fallback


static func _sanitize_color_mode(value: Variant, fallback: String = "default") -> String:
	var mode := str(value)
	return mode if COLOR_MODES.has(mode) else fallback


static func _sanitize_language(value: Variant, fallback: String = "en") -> String:
	var lang := str(value).strip_edges().to_lower()
	return lang if LANGUAGES.has(lang) else fallback


static func _sanitize_text_scale(value: Variant, fallback: float = 1.0) -> float:
	var n: float = fallback
	match typeof(value):
		TYPE_INT, TYPE_FLOAT:
			n = float(value)
		TYPE_STRING:
			var s := str(value).strip_edges()
			if s.is_valid_float():
				n = float(s)
		_:
			n = fallback
	if not is_finite(n):
		n = fallback
	return clampf(n, MIN_TEXT_SCALE, MAX_TEXT_SCALE)


static func _sanitize_audio_volume(value: Variant, fallback: float = 0.7) -> float:
	var n: float = fallback
	match typeof(value):
		TYPE_INT, TYPE_FLOAT:
			n = float(value)
		TYPE_STRING:
			var s := str(value).strip_edges()
			if s.is_valid_float():
				n = float(s)
		_:
			n = fallback
	if not is_finite(n):
		n = fallback
	return clampf(n, MIN_AUDIO_VOLUME, MAX_AUDIO_VOLUME)


static func _sanitize_reduced_motion(value: Variant, fallback: bool = false) -> bool:
	match typeof(value):
		TYPE_BOOL:
			return bool(value)
		TYPE_INT, TYPE_FLOAT:
			return int(value) != 0
		TYPE_STRING:
			var s := str(value).strip_edges().to_lower()
			if s in ["1", "true", "yes", "on"]:
				return true
			if s in ["0", "false", "no", "off", ""]:
				return false
			return fallback
		_:
			return fallback


static func sanitize(settings: Dictionary) -> Dictionary:
	## Returns a fully-populated settings dictionary with safe values.
	## Unknown keys are ignored; missing/invalid values fall back to defaults.
	var base := defaults()
	var src: Dictionary = settings if typeof(settings) == TYPE_DICTIONARY else {}
	var out := defaults()
	out["default_match_view"] = _sanitize_match_view(src.get("default_match_view", base["default_match_view"]), str(base["default_match_view"]))
	out["text_scale"] = _sanitize_text_scale(src.get("text_scale", base["text_scale"]), float(base["text_scale"]))
	out["reduced_motion"] = _sanitize_reduced_motion(src.get("reduced_motion", base["reduced_motion"]), bool(base["reduced_motion"]))
	out["color_mode"] = _sanitize_color_mode(src.get("color_mode", base["color_mode"]), str(base["color_mode"]))
	out["audio_volume"] = _sanitize_audio_volume(src.get("audio_volume", base["audio_volume"]), float(base["audio_volume"]))
	out["language"] = _sanitize_language(src.get("language", base["language"]), str(base["language"]))
	return out


static func palette(mode: String) -> Dictionary:
	## Colour tokens for a colour mode. "colourblind" uses the Okabe-Ito
	## blue/orange pair instead of green/red; "high_contrast" maximises the
	## difference between text and backgrounds.
	var safe_mode := _sanitize_color_mode(mode)
	match safe_mode:
		"colourblind":
			return {
				"bg": Color("0E1116"), "surface": Color("161A21"), "surface2": Color("1F242D"), "surface3": Color("2A303C"),
				"gold": Color("E6C34A"), "green": Color("0072B2"), "green_light": Color("56B4E9"),
				"text": Color("E8EAED"), "muted": Color("A7B0BE"), "red": Color("D55E00"), "outline": Color("3A4150"),
			}
		"high_contrast":
			return {
				"bg": Color("000000"), "surface": Color("0A0A0A"), "surface2": Color("141414"), "surface3": Color("1F1F1F"),
				"gold": Color("FFD84D"), "green": Color("00E676"), "green_light": Color("69F0AE"),
				"text": Color("FFFFFF"), "muted": Color("C9D1DB"), "red": Color("FF5252"), "outline": Color("8A93A3"),
			}
		_:
			return {
				"bg": Color("0C1015"), "surface": Color("151A22"), "surface2": Color("1D232D"), "surface3": Color("27303B"),
				"gold": Color("D4AF37"), "green": Color("2E7D32"), "green_light": Color("43A047"),
				"text": Color("E8EAED"), "muted": Color("98A2B1"), "red": Color("E05A57"), "outline": Color("343C48"),
			}


static func load_settings(path: String = PATH) -> Dictionary:
	var out := defaults()
	var cfg := ConfigFile.new()
	var target_path := path if str(path).strip_edges() != "" else PATH
	if cfg.load(target_path) != OK:
		return out

	var raw := {
		"default_match_view": cfg.get_value("ui", "default_match_view", out["default_match_view"]),
		"text_scale": cfg.get_value("ui", "text_scale", out["text_scale"]),
		"reduced_motion": cfg.get_value("access", "reduced_motion", out["reduced_motion"]),
		"color_mode": cfg.get_value("access", "color_mode", out["color_mode"]),
		"audio_volume": cfg.get_value("audio", "volume", out["audio_volume"]),
		"language": cfg.get_value("ui", "language", out["language"]),
	}
	return sanitize(raw)


static func save_settings(settings: Dictionary, path: String = PATH) -> bool:
	var safe := sanitize(settings if typeof(settings) == TYPE_DICTIONARY else {})
	var cfg := ConfigFile.new()
	var target_path := path if str(path).strip_edges() != "" else PATH
	cfg.set_value("ui", "default_match_view", safe["default_match_view"])
	cfg.set_value("ui", "text_scale", safe["text_scale"])
	cfg.set_value("access", "reduced_motion", safe["reduced_motion"])
	cfg.set_value("access", "color_mode", safe["color_mode"])
	cfg.set_value("audio", "volume", safe["audio_volume"])
	cfg.set_value("ui", "language", safe["language"])
	var err := cfg.save(target_path)
	return err == OK
