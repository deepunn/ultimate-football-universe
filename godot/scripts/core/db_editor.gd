extends RefCounted
## In-game database editor: an override layer on top of the shipped database.
## The shipped world (res://data/world_real.json) is never written; edits live
## in a JSON-compatible dictionary that is applied to the in-memory world and
## persisted with the career (and can be exported/imported as a JSON file).
##
## Schema (version 1):
##   {
##     "version": 1,
##     "players":  {player_id:  {field: value}},   # first_name, last_name, position, age, country, foot, attrs {key: 1-99}
##     "clubs":    {club_id:    {field: value}},   # name, short_name, city, reputation
##     "leagues":  {league_id:  {field: value}},   # name
##     "stadiums": {club_id:    {field: value}},   # stadium_name, stadium_capacity
##     "kits":     {club_id:    {"home": "RRGGBB", "away": "RRGGBB"}},
##   }

const PlayerData = preload("res://scripts/data/player.gd")

const VERSION := 1
const SECTIONS := ["players", "clubs", "leagues", "stadiums", "kits"]
const EXPORT_PATH := "user://database_overrides.json"

const FIELDS := {
	"players": {
		"first_name": {"type": "text"}, "last_name": {"type": "text"},
		"position": {"type": "enum", "values": PlayerData.POSITIONS},
		"age": {"type": "int", "min": 15, "max": 45},
		"country": {"type": "text"}, "foot": {"type": "enum", "values": ["Left", "Right"]},
		"attrs": {"type": "attrs"},
	},
	"clubs": {
		"name": {"type": "text"}, "short_name": {"type": "text"}, "city": {"type": "text"},
		"reputation": {"type": "int", "min": 1, "max": 100},
	},
	"leagues": {
		"name": {"type": "text"},
	},
	"stadiums": {
		"stadium_name": {"type": "text"}, "stadium_capacity": {"type": "int", "min": 1000, "max": 250000},
	},
	"kits": {
		"home": {"type": "color"}, "away": {"type": "color"},
	},
}


static func empty_overrides() -> Dictionary:
	var d := {"version": VERSION}
	for sec in SECTIONS:
		d[sec] = {}
	return d


static func _world_dict(world, prop: String) -> Dictionary:
	if world == null:
		return {}
	var v = null
	if typeof(world) == TYPE_DICTIONARY:
		v = world.get(prop)
	elif typeof(world) == TYPE_OBJECT:
		v = world.get(prop)
	if typeof(v) == TYPE_DICTIONARY:
		return v
	return {}


static func _entity(world, section: String, id: String):
	if world == null:
		return null
	var sid := str(id)
	match section:
		"players":
			return _world_dict(world, "players").get(sid)
		"clubs", "stadiums", "kits":
			return _world_dict(world, "clubs").get(sid)
		"leagues":
			return _world_dict(world, "leagues").get(sid)
	return null


static func normalize(overrides) -> Dictionary:
	## Returns a well-formed copy of an arbitrary override dictionary.
	var out := empty_overrides()
	if typeof(overrides) != TYPE_DICTIONARY:
		return out
	var d: Dictionary = overrides
	for sec in SECTIONS:
		var entries = d.get(sec, {})
		if typeof(entries) != TYPE_DICTIONARY:
			continue
		for id in entries.keys():
			var sid := str(id).strip_edges()
			if sid == "":
				continue
			var fields = entries[id]
			if typeof(fields) != TYPE_DICTIONARY or fields.is_empty():
				continue
			var clean: Dictionary = {}
			for field in fields.keys():
				var key := str(field).strip_edges()
				if key == "":
					continue
				clean[key] = fields[field]
			if not clean.is_empty():
				out[sec][sid] = clean.duplicate(true)
	return out


static func _world_has(world, section: String, id: String) -> bool:
	if world == null:
		return false
	var sid := str(id).strip_edges()
	if sid == "":
		return false
	match section:
		"players":
			return _world_dict(world, "players").has(sid)
		"clubs", "stadiums", "kits":
			return _world_dict(world, "clubs").has(sid)
		"leagues":
			return _world_dict(world, "leagues").has(sid)
	return false


static func _clean_color(value: String) -> String:
	var v := str(value).strip_edges()
	if v.begins_with("#"):
		v = v.substr(1)
	v = v.to_upper()
	if v.length() != 6:
		return ""
	for ch in v:
		if not "0123456789ABCDEF".contains(ch):
			return ""
	return v


static func _canon_value(section: String, field: String, value):
	## Canonicalizes a value for storage so override JSON stays clean and typed.
	var spec: Dictionary = FIELDS.get(section, {}).get(field, {})
	match str(spec.get("type", "")):
		"text":
			return str(value).strip_edges()
		"int":
			return int(value)
		"enum":
			return str(value).strip_edges()
		"color":
			return _clean_color(str(value))
		"attrs":
			var out := {}
			if typeof(value) == TYPE_DICTIONARY:
				for key in value.keys():
					var k := str(key).strip_edges()
					if PlayerData.ATTR_INDEX.has(k):
						out[k] = clampi(int(value[key]), 1, 99)
			return out
	return value


static func _section_label_singular(section: String) -> String:
	match section:
		"players":
			return "player"
		"clubs":
			return "club"
		"leagues":
			return "league"
		"stadiums":
			return "stadium"
		"kits":
			return "kit"
	return section.trim_suffix("s")


static func _parse_int_value(value) -> Dictionary:
	## Parses an integer-like value. Returns {ok, value, error}.
	if typeof(value) == TYPE_BOOL:
		return {"ok": false, "value": 0, "error": "must be a whole number"}
	if typeof(value) == TYPE_INT:
		return {"ok": true, "value": int(value), "error": ""}
	if typeof(value) == TYPE_FLOAT:
		var f := float(value)
		if not is_finite(f) or f != floor(f):
			return {"ok": false, "value": 0, "error": "must be a whole number"}
		return {"ok": true, "value": int(f), "error": ""}
	if typeof(value) == TYPE_STRING or typeof(value) == TYPE_STRING_NAME:
		var s := str(value).strip_edges()
		if s == "" or not s.is_valid_int():
			return {"ok": false, "value": 0, "error": "must be a whole number"}
		return {"ok": true, "value": int(s), "error": ""}
	return {"ok": false, "value": 0, "error": "must be a whole number"}


static func validate_field(world, section: String, id: String, field: String, value) -> String:
	## Returns an error message, or "" when the value is valid.
	if world == null:
		return "No world is loaded."
	var sec := str(section)
	var sid := str(id).strip_edges()
	var key := str(field).strip_edges()
	if not SECTIONS.has(sec):
		return "Unknown section '%s'." % sec
	if sid == "":
		return "Please choose a %s to edit." % _section_label_singular(sec)
	if not _world_has(world, sec, sid):
		return "Could not find %s '%s' in the loaded database." % [_section_label_singular(sec), sid]
	var spec: Dictionary = FIELDS[sec].get(key, {})
	if spec.is_empty():
		return "Unknown field '%s' for %s." % [key, section_label(sec).to_lower()]
	var label := field_label(key)
	match str(spec["type"]):
		"text":
			if typeof(value) != TYPE_STRING and typeof(value) != TYPE_STRING_NAME:
				return "%s must be text." % label
			var t := str(value).strip_edges()
			if t.is_empty():
				return "%s cannot be empty." % label
			if t.length() > 60:
				return "%s is too long (max 60 characters)." % label
		"int":
			var parsed := _parse_int_value(value)
			if not bool(parsed.get("ok", false)):
				return "%s %s." % [label, str(parsed.get("error", "must be a whole number"))]
			var n := int(parsed.get("value", 0))
			if n < int(spec["min"]) or n > int(spec["max"]):
				return "%s must be between %d and %d." % [label, int(spec["min"]), int(spec["max"])]
		"enum":
			var sv := str(value).strip_edges()
			var values: Array = spec.get("values", [])
			if not values.has(sv):
				return "%s must be one of: %s." % [label, ", ".join(values)]
		"color":
			if _clean_color(str(value)) == "":
				return "%s must be a 6-digit hex color (for example, FFCC00)." % label
		"attrs":
			if typeof(value) != TYPE_DICTIONARY:
				return "Attributes must be a dictionary of attribute values."
			if value.is_empty():
				return "Select at least one attribute to edit."
			for attr_key in value.keys():
				var attr_name := str(attr_key).strip_edges()
				if not PlayerData.ATTR_INDEX.has(attr_name):
					return "Unknown attribute '%s'." % attr_name
				var parsed_attr := _parse_int_value(value[attr_key])
				if not bool(parsed_attr.get("ok", false)):
					return "%s %s (1-99)." % [field_label(attr_name), str(parsed_attr.get("error", "must be a whole number"))]
				var av := int(parsed_attr.get("value", 0))
				if av < 1 or av > 99:
					return "%s must be between 1 and 99." % field_label(attr_name)
	return ""


static func validate(world, overrides) -> Array:
	## Returns every error in an override layer (empty when all entries valid).
	var errors: Array = []
	if typeof(overrides) != TYPE_DICTIONARY:
		if overrides != null:
			errors.append("Override data must be a dictionary.")
		return errors
	if world == null:
		if count(overrides) > 0:
			errors.append("No world is loaded; overrides cannot be validated.")
		return errors
	var d := normalize(overrides)
	for sec in SECTIONS:
		for id in d[sec].keys():
			for field in d[sec][id].keys():
				var err := validate_field(world, sec, str(id), str(field), d[sec][id][field])
				if err != "":
					errors.append(err)
	return errors


static func _apply_field(world, section: String, id: String, field: String, value) -> void:
	var sid := str(id).strip_edges()
	var key := str(field).strip_edges()
	if world == null or sid == "" or key == "" or not _world_has(world, section, sid):
		return
	var v = _canon_value(section, key, value)
	match section:
		"players":
			var p = _entity(world, "players", sid)
			if p == null:
				return
			if key == "attrs":
				if typeof(v) != TYPE_DICTIONARY:
					return
				for attr_key in v.keys():
					var k := str(attr_key)
					if PlayerData.ATTR_INDEX.has(k) and p.has_method("set_attr"):
						p.set_attr(k, clampi(int(v[k]), 1, 99))
				if p.has_method("compute_overall"):
					p.overall = p.compute_overall()
				if typeof(world) == TYPE_OBJECT and world.has_method("invalidate_strength"):
					world.invalidate_strength(str(p.get("club_id")))
				elif typeof(world) == TYPE_DICTIONARY:
					# Dictionary worlds have no strength cache to invalidate.
					pass
			elif key == "age":
				p.age = clampi(int(v), 15, 45)
			elif key == "position":
				var pos := str(v)
				if PlayerData.POSITIONS.has(pos):
					p.position = pos
			elif key == "foot":
				var foot := str(v)
				if foot == "Left" or foot == "Right":
					p.foot = foot
			else:
				p.set(key, str(v))
		"clubs":
			var c = _entity(world, "clubs", sid)
			if c == null:
				return
			if key == "reputation":
				c.reputation = clampi(int(v), 1, 100)
				if typeof(world) == TYPE_OBJECT and world.has_method("invalidate_strength"):
					world.invalidate_strength(sid)
			else:
				c.set(key, str(v))
		"leagues":
			var l = _entity(world, "leagues", sid)
			if l == null:
				return
			l.set(key, str(v))
		"stadiums":
			var c = _entity(world, "clubs", sid)
			if c == null:
				return
			if key == "stadium_capacity":
				c.stadium_capacity = clampi(int(v), 1000, 250000)
			else:
				c.stadium_name = str(v)
		"kits":
			var c = _entity(world, "clubs", sid)
			if c == null:
				return
			var col := _clean_color(str(v))
			if col == "":
				return
			if key == "home":
				c.primary_color = col
			else:
				c.secondary_color = col


static func apply(world, overrides) -> int:
	## Applies every valid override to the world; returns how many fields were
	## applied. Invalid entries are skipped (validation reports them in the UI).
	return apply_tracked(world, overrides, {})


static func apply_tracked(world, overrides, originals) -> int:
	## Like apply, but records each field's pre-edit value in originals so the
	## whole layer can be reverted later (used by JSON import).
	if world == null:
		return 0
	var d := normalize(overrides)
	var applied := 0
	for sec in SECTIONS:
		for id in d[sec].keys():
			for field in d[sec][id].keys():
				var sid := str(id)
				var key := str(field)
				if validate_field(world, sec, sid, key, d[sec][id][field]) != "":
					continue
				if typeof(originals) == TYPE_DICTIONARY:
					if not originals.has(sec) or typeof(originals[sec]) != TYPE_DICTIONARY:
						originals[sec] = {}
					if not originals[sec].has(sid) or typeof(originals[sec][sid]) != TYPE_DICTIONARY:
						originals[sec][sid] = {}
					if not originals[sec][sid].has(key):
						originals[sec][sid][key] = current_value(world, sec, sid, key)
				_apply_field(world, sec, sid, key, d[sec][id][field])
				applied += 1
	return applied


static func current_value(world, section: String, id: String, field: String):
	## The field's current value in the world (used by the editor form).
	var sid := str(id).strip_edges()
	var key := str(field).strip_edges()
	if not _world_has(world, section, sid):
		return null
	match section:
		"players":
			var p = _entity(world, "players", sid)
			if p == null:
				return null
			if key == "attrs":
				var attrs := {}
				for attr_key in PlayerData.ATTR_KEYS:
					if typeof(p) == TYPE_OBJECT and p.has_method("attr"):
						attrs[attr_key] = int(p.attr(attr_key))
					elif typeof(p) == TYPE_DICTIONARY:
						var attrs_dict = p.get("attrs", {})
						if typeof(attrs_dict) == TYPE_DICTIONARY and attrs_dict.has(attr_key):
							attrs[attr_key] = int(attrs_dict.get(attr_key, 50))
						else:
							attrs[attr_key] = int(p.get(attr_key, 50))
					elif typeof(p) == TYPE_OBJECT and attr_key in p:
						attrs[attr_key] = int(p.get(attr_key))
					else:
						attrs[attr_key] = 50
				return attrs
			return p.get(key)
		"clubs":
			var c = _entity(world, "clubs", sid)
			return null if c == null else c.get(key)
		"leagues":
			var l = _entity(world, "leagues", sid)
			return null if l == null else l.get(key)
		"stadiums":
			var c = _entity(world, "clubs", sid)
			return null if c == null else c.get(key)
		"kits":
			var c = _entity(world, "clubs", sid)
			if c == null:
				return null
			return c.primary_color if key == "home" else c.secondary_color
	return null


static func set_field(world, overrides, section: String, id: String, field: String, value) -> Dictionary:
	## Validates and stores one edit in the override layer and applies it.
	## Returns {ok, error, value?}.
	var sec := str(section)
	var sid := str(id).strip_edges()
	var key := str(field).strip_edges()
	var err := validate_field(world, sec, sid, key, value)
	if err != "":
		return {"ok": false, "error": err}
	if typeof(overrides) != TYPE_DICTIONARY:
		return {"ok": false, "error": "The override layer is not available."}
	if not overrides.has(sec) or typeof(overrides[sec]) != TYPE_DICTIONARY:
		overrides[sec] = {}
	if not overrides[sec].has(sid) or typeof(overrides[sec][sid]) != TYPE_DICTIONARY:
		overrides[sec][sid] = {}
	var canon = _canon_value(sec, key, value)
	overrides[sec][sid][key] = canon
	_apply_field(world, sec, sid, key, canon)
	return {"ok": true, "error": "", "value": canon}


static func clear_field(overrides, section: String, id: String, field: String) -> bool:
	if typeof(overrides) != TYPE_DICTIONARY:
		return false
	var sec := str(section)
	var sid := str(id).strip_edges()
	var key := str(field).strip_edges()
	var entries = overrides.get(sec, {})
	if typeof(entries) != TYPE_DICTIONARY or not entries.has(sid):
		return false
	var fields = entries[sid]
	if typeof(fields) != TYPE_DICTIONARY or not fields.has(key):
		return false
	fields.erase(key)
	if fields.is_empty():
		entries.erase(sid)
	# Keep section key as a dictionary for stability.
	if not overrides.has(sec) or typeof(overrides[sec]) != TYPE_DICTIONARY:
		overrides[sec] = {}
	return true


static func edit(world, overrides, originals, section: String, id: String, field: String, value) -> Dictionary:
	## set_field plus original-value tracking so the edit can be reverted later.
	## originals mirrors the override schema (original value per touched field).
	var sec := str(section)
	var sid := str(id).strip_edges()
	var key := str(field).strip_edges()
	var err := validate_field(world, sec, sid, key, value)
	if err != "":
		return {"ok": false, "error": err}
	if typeof(overrides) != TYPE_DICTIONARY:
		return {"ok": false, "error": "The override layer is not available."}
	if typeof(originals) == TYPE_DICTIONARY:
		if not originals.has(sec) or typeof(originals[sec]) != TYPE_DICTIONARY:
			originals[sec] = {}
		if not originals[sec].has(sid) or typeof(originals[sec][sid]) != TYPE_DICTIONARY:
			originals[sec][sid] = {}
		if not originals[sec][sid].has(key):
			originals[sec][sid][key] = current_value(world, sec, sid, key)
	if not overrides.has(sec) or typeof(overrides[sec]) != TYPE_DICTIONARY:
		overrides[sec] = {}
	if not overrides[sec].has(sid) or typeof(overrides[sec][sid]) != TYPE_DICTIONARY:
		overrides[sec][sid] = {}
	var canon = _canon_value(sec, key, value)
	overrides[sec][sid][key] = canon
	_apply_field(world, sec, sid, key, canon)
	return {"ok": true, "error": "", "value": canon}


static func revert(world, overrides, originals, section: String, id: String, field: String) -> bool:
	## Removes one override and restores the pre-edit value in the world.
	var sec := str(section)
	var sid := str(id).strip_edges()
	var key := str(field).strip_edges()
	if typeof(overrides) != TYPE_DICTIONARY:
		return false
	var entries = overrides.get(sec, {})
	if typeof(entries) != TYPE_DICTIONARY or not entries.has(sid):
		return false
	var fields = entries[sid]
	if typeof(fields) != TYPE_DICTIONARY or not fields.has(key):
		return false
	if typeof(originals) != TYPE_DICTIONARY:
		return false
	var original_sections = originals.get(sec, {})
	if typeof(original_sections) != TYPE_DICTIONARY:
		return false
	var original_fields = original_sections.get(sid, {})
	if typeof(original_fields) != TYPE_DICTIONARY or not original_fields.has(key):
		return false

	var original_value = original_fields[key]
	_apply_field(world, sec, sid, key, original_value)
	fields.erase(key)
	if fields.is_empty():
		entries.erase(sid)
	original_fields.erase(key)
	if original_fields.is_empty():
		original_sections.erase(sid)
	if original_sections.is_empty():
		originals.erase(sec)
	return true


static func restore_all(world, originals) -> int:
	## Restores every tracked original value into the world and clears the
	## tracking (the override layer itself is left alone).
	var restored := 0
	if typeof(originals) != TYPE_DICTIONARY:
		return 0
	for sec in originals.keys():
		var sec_name := str(sec)
		var by_id = originals[sec]
		if typeof(by_id) != TYPE_DICTIONARY:
			continue
		for id in by_id.keys():
			var sid := str(id)
			var fields = by_id[id]
			if typeof(fields) != TYPE_DICTIONARY:
				continue
			for field in fields.keys():
				var key := str(field)
				if _world_has(world, sec_name, sid):
					_apply_field(world, sec_name, sid, key, fields[field])
					restored += 1
	originals.clear()
	return restored


static func revert_all(world, overrides, originals) -> int:
	## Restores every original value and clears the override layer.
	var restored := restore_all(world, originals)
	if typeof(overrides) == TYPE_DICTIONARY:
		for sec in SECTIONS:
			overrides[sec] = {}
		overrides["version"] = VERSION
	return restored


static func count(overrides) -> int:
	var d := normalize(overrides)
	var n := 0
	for sec in SECTIONS:
		for id in d[sec].keys():
			var fields = d[sec][id]
			if typeof(fields) == TYPE_DICTIONARY:
				n += fields.size()
	return n


static func section_counts(overrides) -> Dictionary:
	## Per-section field counts for UI summaries.
	var d := normalize(overrides)
	var out := {}
	for sec in SECTIONS:
		var n := 0
		for id in d[sec].keys():
			var fields = d[sec][id]
			if typeof(fields) == TYPE_DICTIONARY:
				n += fields.size()
		out[sec] = n
	return out


static func summary(overrides) -> String:
	## Compact human-readable summary for UI.
	var total := 0
	var parts: Array = []
	var counts := section_counts(overrides)
	for sec in SECTIONS:
		var n := int(counts.get(sec, 0))
		total += n
		if n > 0:
			parts.append("%s: %d" % [section_label(sec), n])
	if total == 0:
		return "No database edits."
	var suffix := "edit" if total == 1 else "edits"
	return "%d database %s (%s)." % [total, suffix, ", ".join(parts)]


# ------------------------------------------------------------------ JSON I/O

static func export_json(overrides) -> String:
	return JSON.stringify(normalize(overrides), "  ")


static func import_json(text: String) -> Dictionary:
	## Parses and validates an override JSON document. Returns
	## {ok, overrides, errors, warnings}; overrides is only set when ok.
	var src := str(text).strip_edges()
	if src == "":
		return {"ok": false, "overrides": {}, "errors": ["The override file is empty."], "warnings": []}
	var j := JSON.new()
	var parse_err := j.parse(src)
	if parse_err != OK:
		return {"ok": false, "overrides": {}, "errors": ["Invalid JSON: %s (line %d)." % [j.get_error_message(), j.get_error_line()]], "warnings": []}
	var parsed = j.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "overrides": {}, "errors": ["Override data must be a JSON object."], "warnings": []}
	if int(parsed.get("version", VERSION)) > VERSION:
		return {"ok": false, "overrides": {}, "errors": ["Unsupported override file version %d (max supported: %d)." % [int(parsed.get("version", 0)), VERSION]], "warnings": []}
	var warnings: Array = []
	for key in parsed.keys():
		var k := str(key)
		if k != "version" and not SECTIONS.has(k):
			warnings.append("Unknown section '%s' was ignored." % k)
	for sec in SECTIONS:
		if not parsed.has(sec):
			continue
		if typeof(parsed[sec]) != TYPE_DICTIONARY:
			warnings.append("Section '%s' was ignored because it is not an object." % sec)
			continue
		for id in parsed[sec].keys():
			if typeof(parsed[sec][id]) != TYPE_DICTIONARY:
				warnings.append("Entry '%s/%s' was ignored because it is not an object." % [sec, str(id)])
				continue
			for field in parsed[sec][id].keys():
				var fname := str(field).strip_edges()
				if fname == "":
					warnings.append("Entry '%s/%s' contains an empty field name (ignored)." % [sec, str(id)])
				elif not FIELDS.get(sec, {}).has(fname):
					warnings.append("Unknown field '%s' in %s/%s will fail validation and be skipped." % [fname, sec, str(id)])
	var d := normalize(parsed)
	return {"ok": true, "overrides": d, "errors": [], "warnings": warnings}


static func export_file(path: String, overrides) -> Dictionary:
	var target := str(path).strip_edges()
	if target == "":
		target = EXPORT_PATH
	var dir_path := target.get_base_dir()
	if dir_path != "" and not DirAccess.dir_exists_absolute(dir_path):
		var mk_err := DirAccess.make_dir_recursive_absolute(dir_path)
		if mk_err != OK:
			return {"ok": false, "error": "Cannot create folder for %s." % target, "path": target}
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Cannot write override file: %s." % target, "path": target}
	f.store_string(export_json(overrides))
	f.close()
	return {"ok": true, "error": "", "path": target}


static func import_file(path: String) -> Dictionary:
	## Reads and parses an override JSON file. Returns same shape as import_json.
	var target := str(path).strip_edges()
	if target == "":
		target = EXPORT_PATH
	if not FileAccess.file_exists(target):
		return {"ok": false, "overrides": {}, "errors": ["Override file not found: %s." % target], "warnings": [], "path": target}
	var f := FileAccess.open(target, FileAccess.READ)
	if f == null:
		return {"ok": false, "overrides": {}, "errors": ["Cannot read override file: %s." % target], "warnings": [], "path": target}
	var text := f.get_as_text()
	f.close()
	var result: Dictionary = import_json(text)
	result["path"] = target
	return result


# ------------------------------------------------------------------ helpers

static func section_label(section: String) -> String:
	match section:
		"players":
			return "Players"
		"clubs":
			return "Clubs"
		"leagues":
			return "Leagues"
		"stadiums":
			return "Stadiums"
		"kits":
			return "Kits"
	return str(section).capitalize()


static func field_label(field: String) -> String:
	return str(field).replace("_", " ").capitalize()


static func _player_name(p) -> String:
	if p == null:
		return ""
	if typeof(p) == TYPE_OBJECT:
		if p.has_method("full_name"):
			var full_name := str(p.full_name()).strip_edges()
			if full_name != "":
				return full_name
		# PlayerData objects expose first_name/last_name; avoid Object.get() on
		# unknown properties because missing properties log errors in Godot 4.
		var first := str(p.first_name).strip_edges() if "first_name" in p else ""
		var last := str(p.last_name).strip_edges() if "last_name" in p else ""
		var composed := (first + " " + last).strip_edges()
		if composed != "":
			return composed
		return str(p.name).strip_edges() if "name" in p else ""
	if typeof(p) == TYPE_DICTIONARY:
		var named_d := str(p.get("name", "")).strip_edges()
		if named_d != "":
			return named_d
		var first_d := str(p.get("first_name", "")).strip_edges()
		var last_d := str(p.get("last_name", "")).strip_edges()
		return (first_d + " " + last_d).strip_edges()
	return ""


static func search(world, section: String, query: String, limit: int = 30) -> Array:
	## Ids matching a search query (id or display name), for the editor list.
	var q := str(query).strip_edges().to_lower()
	var out: Array = []
	var max_items := maxi(1, int(limit))
	if world == null:
		return out
	var sec := str(section)
	match sec:
		"players":
			var players := _world_dict(world, "players")
			for pid in players.keys():
				var p = players[pid]
				if p == null:
					continue
				var sid := str(pid)
				var name := _player_name(p)
				if name == "":
					name = sid
				if q == "" or sid.to_lower().contains(q) or name.to_lower().contains(q):
					out.append(sid)
					if out.size() >= max_items:
						break
		"clubs", "stadiums", "kits":
			var clubs := _world_dict(world, "clubs")
			for cid in clubs.keys():
				var c = clubs[cid]
				if c == null:
					continue
				var sid := str(cid)
				var name := str(c.get("name", sid)) if typeof(c) == TYPE_OBJECT or typeof(c) == TYPE_DICTIONARY else sid
				if q == "" or sid.to_lower().contains(q) or name.to_lower().contains(q):
					out.append(sid)
					if out.size() >= max_items:
						break
		"leagues":
			var leagues := _world_dict(world, "leagues")
			var league_ids: Array = []
			var order = world.get("league_order") if (typeof(world) == TYPE_OBJECT or typeof(world) == TYPE_DICTIONARY) else null
			if typeof(order) == TYPE_ARRAY and not order.is_empty():
				league_ids = order
			else:
				league_ids = leagues.keys()
			for lid in league_ids:
				if not leagues.has(str(lid)):
					continue
				var lg = leagues.get(str(lid))
				if lg == null:
					continue
				var sid := str(lid)
				var name := str(lg.get("name", sid)) if typeof(lg) == TYPE_OBJECT or typeof(lg) == TYPE_DICTIONARY else sid
				if q == "" or sid.to_lower().contains(q) or name.to_lower().contains(q):
					out.append(sid)
					if out.size() >= max_items:
						break
	return out


static func display_name(world, section: String, id: String) -> String:
	var sid := str(id).strip_edges()
	if world == null or sid == "":
		return str(id)
	var sec := str(section)
	match sec:
		"players":
			var p = _entity(world, "players", sid)
			var pname := _player_name(p)
			return pname if pname != "" else sid
		"clubs", "stadiums", "kits":
			var c = _entity(world, "clubs", sid)
			if c != null and (typeof(c) == TYPE_OBJECT or typeof(c) == TYPE_DICTIONARY):
				return str(c.get("name", sid))
		"leagues":
			var lg = _entity(world, "leagues", sid)
			if lg != null and (typeof(lg) == TYPE_OBJECT or typeof(lg) == TYPE_DICTIONARY):
				return str(lg.get("name", sid))
	return sid
