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


static func _normalize_path(path: Variant) -> String:
	var raw := str(path).strip_edges() if path != null else ""
	return raw if raw != "" else PATH


static func _sanitize_match_view(value: Variant, fallback: String = "2d") -> String:
	var view := str(value).strip_edges().to_lower()
	# Migration aliases from older/looser callers.
	if view in ["2d", "2_d", "flat"]:
		view = "2d"
	elif view in ["2.5d", "2_5d", "25d", "iso", "isometric"]:
		view = "2.5d"
	var safe_fallback := str(fallback).strip_edges().to_lower()
	if not MATCH_VIEWS.has(safe_fallback):
		safe_fallback = "2d"
	return view if MATCH_VIEWS.has(view) else safe_fallback


static func _sanitize_color_mode(value: Variant, fallback: String = "default") -> String:
	var mode := str(value).strip_edges().to_lower()
	# Migration aliases (spelling/legacy names).
	match mode:
		"", "default", "normal", "standard":
			mode = "default"
		"colourblind", "colorblind", "colour_blind", "color_blind", "cb":
			mode = "colourblind"
		"high_contrast", "high-contrast", "highcontrast", "high contrast", "hc":
			mode = "high_contrast"
		_:
			pass
	var safe_fallback := str(fallback).strip_edges().to_lower()
	if not COLOR_MODES.has(safe_fallback):
		safe_fallback = "default"
	return mode if COLOR_MODES.has(mode) else safe_fallback


static func _sanitize_language(value: Variant, fallback: String = "en") -> String:
	var lang := str(value).strip_edges().to_lower().replace("-", "_")
	# Accept regional codes like "en_US" / "tr_TR" by using the base language.
	if lang.find("_") != -1:
		lang = lang.split("_")[0]
	# Migration/common aliases.
	match lang:
		"english":
			lang = "en"
		"turkish", "tr":
			lang = "tr"
		_:
			pass
	var safe_fallback := str(fallback).strip_edges().to_lower()
	if safe_fallback.find("_") != -1:
		safe_fallback = safe_fallback.split("_")[0]
	if not LANGUAGES.has(safe_fallback):
		safe_fallback = "en"
	return lang if LANGUAGES.has(lang) else safe_fallback


static func _sanitize_text_scale(value: Variant, fallback: float = 1.0) -> float:
	var n: float = _to_finite_float(value, fallback)
	var safe_fallback := _to_finite_float(fallback, 1.0)
	safe_fallback = clampf(safe_fallback, MIN_TEXT_SCALE, MAX_TEXT_SCALE)
	if not is_finite(n):
		n = safe_fallback
	return clampf(n, MIN_TEXT_SCALE, MAX_TEXT_SCALE)


static func _sanitize_audio_volume(value: Variant, fallback: float = 0.7) -> float:
	var n: float = _to_finite_float(value, fallback)
	var safe_fallback := _to_finite_float(fallback, 0.7)
	safe_fallback = clampf(safe_fallback, MIN_AUDIO_VOLUME, MAX_AUDIO_VOLUME)
	if not is_finite(n):
		n = safe_fallback
	return clampf(n, MIN_AUDIO_VOLUME, MAX_AUDIO_VOLUME)


static func _to_finite_float(value: Variant, fallback: float) -> float:
	var n: float = fallback
	match typeof(value):
		TYPE_INT, TYPE_FLOAT:
			n = float(value)
		TYPE_STRING:
			var s := str(value).strip_edges().replace(",", ".")
			if s.is_valid_float():
				n = float(s)
		_:
			n = fallback
	if not is_finite(n):
		return fallback
	return n


static func _sanitize_reduced_motion(value: Variant, fallback: bool = false) -> bool:
	match typeof(value):
		TYPE_BOOL:
			return bool(value)
		TYPE_INT, TYPE_FLOAT:
			return int(value) != 0
		TYPE_STRING:
			var s := str(value).strip_edges().to_lower()
			if s in ["1", "true", "yes", "on", "enabled"]:
				return true
			if s in ["0", "false", "no", "off", "disabled", ""]:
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
	out["default_match_view"] = _sanitize_match_view(
		src.get("default_match_view", src.get("match_view", src.get("view_mode", base["default_match_view"]))),
		str(base["default_match_view"])
	)
	out["text_scale"] = _sanitize_text_scale(
		src.get("text_scale", src.get("ui_scale", base["text_scale"])),
		float(base["text_scale"])
	)
	out["reduced_motion"] = _sanitize_reduced_motion(
		src.get("reduced_motion", base["reduced_motion"]),
		bool(base["reduced_motion"])
	)
	out["color_mode"] = _sanitize_color_mode(
		src.get("color_mode", src.get("colour_mode", base["color_mode"])),
		str(base["color_mode"])
	)
	out["audio_volume"] = _sanitize_audio_volume(
		src.get("audio_volume", src.get("volume", base["audio_volume"])),
		float(base["audio_volume"])
	)
	out["language"] = _sanitize_language(
		src.get("language", src.get("lang", base["language"])),
		str(base["language"])
	)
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
				"panel": Color("161A21"), "gold": Color("E6C34A"), "gold_dark": Color("8F731E"), "gold_muted": Color("5B5235"),
				"text": Color("E8EAED"), "muted": Color("A7B0BE"), "text_muted": Color("A7B0BE"), "red": Color("D55E00"), "red_muted": Color("B45F0E"),
				"outline": Color("3A4150"), "primary": Color("0072B2"), "primary_hover": Color("0A84C0"), "primary_muted": Color("56B4E9"),
				"green": Color("0072B2"), "green_light": Color("56B4E9"),
			}
		"high_contrast":
			return {
				"bg": Color("000000"), "surface": Color("0A0A0A"), "surface2": Color("141414"), "surface3": Color("1F1F1F"),
				"panel": Color("0A0A0A"), "gold": Color("FFD84D"), "gold_dark": Color("B5A000"), "gold_muted": Color("6B6026"),
				"text": Color("FFFFFF"), "muted": Color("C9D1DB"), "text_muted": Color("C9D1DB"), "red": Color("FF5252"), "red_muted": Color("E04040"),
				"outline": Color("8A93A3"), "primary": Color("FFFFFF"), "primary_hover": Color("E6E6E6"), "primary_muted": Color("A0A0A0"),
				"green": Color("00E676"), "green_light": Color("69F0AE"),
			}
		_:
			return {
				"bg": Color("0C1015"), "surface": Color("151A22"), "surface2": Color("1D232D"), "surface3": Color("27303B"),
				"gold": Color("D4AF37"), "green": Color("2E7D32"), "green_light": Color("43A047"),
				"text": Color("E8EAED"), "muted": Color("98A2B1"), "red": Color("E05A57"), "outline": Color("343C48"),
			}


static func _cfg_get_first(cfg: ConfigFile, candidates: Array, fallback: Variant) -> Variant:
	for candidate in candidates:
		if typeof(candidate) != TYPE_DICTIONARY:
			continue
		var section := str(candidate.get("section", ""))
		var key := str(candidate.get("key", ""))
		if section == "" or key == "":
			continue
		if cfg.has_section_key(section, key):
			return cfg.get_value(section, key, fallback)
	return fallback


static func load_settings(path: String = PATH) -> Dictionary:
	var out := defaults()
	var cfg := ConfigFile.new()
	var target_path := _normalize_path(path)
	var err := cfg.load(target_path)
	if err != OK:
		# Missing/corrupt/unreadable config: fall back safely to defaults.
		return out

	var raw := {
		"default_match_view": _cfg_get_first(cfg, [
			{"section": "ui", "key": "default_match_view"},
			{"section": "ui", "key": "match_view"},
			{"section": "ui", "key": "view_mode"},
			{"section": "game", "key": "default_match_view"},
			{"section": "game", "key": "match_view"},
		], out["default_match_view"]),
		"text_scale": _cfg_get_first(cfg, [
			{"section": "ui", "key": "text_scale"},
			{"section": "ui", "key": "ui_scale"},
			{"section": "accessibility", "key": "text_scale"},
		], out["text_scale"]),
		"reduced_motion": _cfg_get_first(cfg, [
			{"section": "access", "key": "reduced_motion"},
			{"section": "ui", "key": "reduced_motion"},
			{"section": "accessibility", "key": "reduced_motion"},
		], out["reduced_motion"]),
		"color_mode": _cfg_get_first(cfg, [
			{"section": "access", "key": "color_mode"},
			{"section": "ui", "key": "color_mode"},
			{"section": "accessibility", "key": "color_mode"},
			{"section": "access", "key": "colour_mode"},
		], out["color_mode"]),
		"audio_volume": _cfg_get_first(cfg, [
			{"section": "audio", "key": "volume"},
			{"section": "audio", "key": "audio_volume"},
			{"section": "ui", "key": "audio_volume"},
		], out["audio_volume"]),
		"language": _cfg_get_first(cfg, [
			{"section": "ui", "key": "language"},
			{"section": "ui", "key": "lang"},
			{"section": "locale", "key": "language"},
		], out["language"]),
	}
	return sanitize(raw)


static func save_settings(settings: Dictionary, path: String = PATH) -> bool:
	var safe := sanitize(settings if typeof(settings) == TYPE_DICTIONARY else {})
	var cfg := ConfigFile.new()
	var target_path := _normalize_path(path)

	# Ensure parent directory exists for custom paths (migration/safety for new locations).
	var parent_dir := target_path.get_base_dir()
	if parent_dir != "":
		var abs_parent := ProjectSettings.globalize_path(parent_dir)
		if abs_parent != "" and not DirAccess.dir_exists_absolute(abs_parent):
			DirAccess.make_dir_recursive_absolute(abs_parent)

	cfg.set_value("ui", "default_match_view", safe["default_match_view"])
	cfg.set_value("ui", "text_scale", safe["text_scale"])
	cfg.set_value("access", "reduced_motion", safe["reduced_motion"])
	cfg.set_value("access", "color_mode", safe["color_mode"])
	cfg.set_value("audio", "volume", safe["audio_volume"])
	cfg.set_value("ui", "language", safe["language"])
	var err := cfg.save(target_path)
	return err == OK
