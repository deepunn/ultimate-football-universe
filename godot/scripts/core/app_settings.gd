extends RefCounted
## Persistent app settings (UI scale, reduced motion, default match view,
## colour mode). Stored as a small ConfigFile in user:// so choices survive
## restarts. The palette definitions live here (pure data) so the UI and the
## tests share one source of truth.

const PATH := "user://settings.cfg"
const COLOR_MODES := ["default", "colourblind", "high_contrast"]


static func defaults() -> Dictionary:
	return {"default_match_view": "2d", "text_scale": 1.0, "reduced_motion": false, "color_mode": "default", "audio_volume": 0.7, "language": "en"}


static func palette(mode: String) -> Dictionary:
	## Colour tokens for a colour mode. "colourblind" uses the Okabe-Ito
	## blue/orange pair instead of green/red; "high_contrast" maximises the
	## difference between text and backgrounds.
	match mode:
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
				"bg": Color("0E1116"), "surface": Color("161A21"), "surface2": Color("1F242D"), "surface3": Color("2A303C"),
				"gold": Color("D4AF37"), "green": Color("2E7D32"), "green_light": Color("43A047"),
				"text": Color("E8EAED"), "muted": Color("9AA3B2"), "red": Color("E53935"), "outline": Color("3A4150"),
			}


static func load_settings(path: String = PATH) -> Dictionary:
	var cfg := ConfigFile.new()
	var out := defaults()
	if cfg.load(path) == OK:
		out["default_match_view"] = str(cfg.get_value("ui", "default_match_view", out["default_match_view"]))
		if str(out["default_match_view"]) not in ["2d", "2.5d"]:
			out["default_match_view"] = "2d"
		else:
			out["default_match_view"] = "2d"
		out["text_scale"] = clampf(float(cfg.get_value("ui", "text_scale", out["text_scale"])), 0.9, 1.5)
		out["reduced_motion"] = bool(cfg.get_value("access", "reduced_motion", out["reduced_motion"]))
		var mode: String = str(cfg.get_value("access", "color_mode", out["color_mode"]))
		out["color_mode"] = mode if COLOR_MODES.has(mode) else "default"
		out["audio_volume"] = clampf(float(cfg.get_value("audio", "volume", out["audio_volume"])), 0.0, 1.0)
		var lang: String = str(cfg.get_value("ui", "language", out.get("language", "en")))
		out["language"] = "tr" if lang == "tr" else "en"
	return out


static func save_settings(settings: Dictionary, path: String = PATH) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("ui", "default_match_view", str(settings.get("default_match_view", "2d")))
	cfg.set_value("ui", "text_scale", clampf(float(settings.get("text_scale", 1.0)), 0.9, 1.5))
	cfg.set_value("access", "reduced_motion", bool(settings.get("reduced_motion", false)))
	var mode: String = str(settings.get("color_mode", "default"))
	cfg.set_value("access", "color_mode", mode if COLOR_MODES.has(mode) else "default")
	cfg.set_value("audio", "volume", clampf(float(settings.get("audio_volume", 0.7)), 0.0, 1.0))
	var lang: String = str(settings.get("language", "en"))
	cfg.set_value("ui", "language", "tr" if lang == "tr" else "en")
	cfg.save(path)
