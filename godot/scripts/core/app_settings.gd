extends RefCounted
## Persistent app settings (UI scale, reduced motion, default match view).
## Stored as a small ConfigFile in user:// so choices survive restarts.

const PATH := "user://settings.cfg"


static func defaults() -> Dictionary:
	return {"default_match_view": "2d", "text_scale": 1.0, "reduced_motion": false}


static func load_settings(path: String = PATH) -> Dictionary:
	var cfg := ConfigFile.new()
	var out := defaults()
	if cfg.load(path) == OK:
		out["default_match_view"] = str(cfg.get_value("ui", "default_match_view", out["default_match_view"]))
		out["text_scale"] = clampf(float(cfg.get_value("ui", "text_scale", out["text_scale"])), 0.9, 1.5)
		out["reduced_motion"] = bool(cfg.get_value("access", "reduced_motion", out["reduced_motion"]))
	return out


static func save_settings(settings: Dictionary, path: String = PATH) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("ui", "default_match_view", str(settings.get("default_match_view", "2d")))
	cfg.set_value("ui", "text_scale", clampf(float(settings.get("text_scale", 1.0)), 0.9, 1.5))
	cfg.set_value("access", "reduced_motion", bool(settings.get("reduced_motion", false)))
	cfg.save(path)
