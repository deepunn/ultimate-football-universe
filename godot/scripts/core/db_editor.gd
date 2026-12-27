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
				var key := str(field)
				if key == "":
					continue
				clean[key] = fields[field]
			if not clean.is_empty():
				out[sec][sid] = clean.duplicate(true)
	return out


static func _world_has(world, section: String, id: String) -> bool:
	if world == null:
		return false
	match section:
		"players":
			return typeof(world.players) == TYPE_DICTIONARY and world.players.has(id)
		"clubs", "stadiums", "kits":
			return typeof(world.clubs) == TYPE_DICTIONARY and world.clubs.has(id)
		"leagues":
			return typeof(world.leagues) == TYPE_DICTIONARY and world.leagues.has(id)
	return false


static func _clean_color(value: String) -> String:
	var v := value.strip_edges()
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
			return str(value)
		"color":
			return _clean_color(str(value))
		"attrs":
			var out := {}
			if typeof(value) == TYPE_DICTIONARY:
				for key in value.keys():
					var k := str(key)
					if PlayerData.ATTR_INDEX.has(k):
						out[k] = clampi(int(value[key]), 1, 99)
			return out
	return value


static func validate_field(world, section: String, id: String, field: String, value) -> String:
	## Returns an error message, or "" when the value is valid.
	if world == null:
		return "No world loaded."
	if not SECTIONS.has(section):
		return "Unknown section '%s'." % section
	if not _world_has(world, section, id):
		return "Unknown %s id '%s'." % [section.trim_suffix("s"), id]
	var spec: Dictionary = FIELDS[section].get(field, {})
	if spec.is_empty():
		return "Unknown field '%s' for %s." % [field, section]
	match str(spec["type"]):
		"text":
			if typeof(value) != TYPE_STRING and typeof(value) != TYPE_STRING_NAME:
				return "%s must be text." % field
			var t := str(value).strip_edges()
			if t.is_empty():
				return "%s cannot be empty." % field
			if t.length() > 60:
				return "%s is too long (max 60)." % field
		"int":
			var n := 0
			if typeof(value) == TYPE_INT:
				n = int(value)
			elif typeof(value) == TYPE_FLOAT:
				var f := float(value)
				if not is_finite(f) or f != floor(f):
					return "%s must be a whole number." % field
				n = int(f)
			elif typeof(value) == TYPE_STRING or typeof(value) == TYPE_STRING_NAME:
				var s := str(value).strip_edges()
				if not s.is_valid_int():
					return "%s must be a number." % field
				n = int(s)
			else:
				return "%s must be a number." % field
			if n < int(spec["min"]) or n > int(spec["max"]):
				return "%s must be between %d and %d." % [field, int(spec["min"]), int(spec["max"])]
		"enum":
			if not spec["values"].has(str(value)):
				return "%s must be one of %s." % [field, ", ".join(spec["values"])]
		"color":
			if _clean_color(str(value)) == "":
				return "%s must be a 6-digit hex colour." % field
		"attrs":
			if typeof(value) != TYPE_DICTIONARY:
				return "attrs must be a dictionary of attribute values."
			if value.is_empty():
				return "attrs cannot be empty."
			for key in value.keys():
				if not PlayerData.ATTR_INDEX.has(str(key)):
					return "Unknown attribute '%s'." % key
				var raw = value[key]
				var av := 0
				if typeof(raw) == TYPE_INT:
					av = int(raw)
				elif typeof(raw) == TYPE_FLOAT:
					var af := float(raw)
					if not is_finite(af) or af != floor(af):
						return "Attribute %s must be a whole number." % key
					av = int(af)
				elif (typeof(raw) == TYPE_STRING or typeof(raw) == TYPE_STRING_NAME) and str(raw).strip_edges().is_valid_int():
					av = int(str(raw).strip_edges())
				else:
					return "Attribute %s must be a number." % key
				if av < 1 or av > 99:
					return "Attribute %s must be between 1 and 99." % key
	return ""


static func validate(world, overrides) -> Array:
	## Returns every error in an override layer (empty when all entries valid).
	var errors: Array = []
	var d := normalize(overrides)
	for sec in SECTIONS:
		for id in d[sec].keys():
			for field in d[sec][id].keys():
				var err := validate_field(world, sec, str(id), str(field), d[sec][id][field])
				if err != "":
					errors.append(err)
	return errors


static func _apply_field(world, section: String, id: String, field: String, value) -> void:
	if world == null or not _world_has(world, section, id):
		return
	var v = _canon_value(section, field, value)
	match section:
		"players":
			var p = world.players.get(id)
			if p == null:
				return
			if field == "attrs":
				if typeof(v) != TYPE_DICTIONARY:
					return
				for key in v.keys():
					var k := str(key)
					if PlayerData.ATTR_INDEX.has(k):
						p.set_attr(k, clampi(int(v[key]), 1, 99))
				p.overall = p.compute_overall()
				world.invalidate_strength(str(p.club_id))
			elif field == "age":
				p.age = int(v)
			elif field == "position":
				var pos := str(v)
				if PlayerData.POSITIONS.has(pos):
					p.position = pos
			elif field == "foot":
				var foot := str(v)
				if foot == "Left" or foot == "Right":
					p.foot = foot
			else:
				p.set(field, str(v))
		"clubs":
			var c = world.clubs.get(id)
			if c == null:
				return
			if field == "reputation":
				c.reputation = clampi(int(v), 1, 100)
				world.invalidate_strength(id)
			else:
				c.set(field, str(v))
		"leagues":
			var l = world.leagues.get(id)
			if l == null:
				return
			l.set(field, str(v))
		"stadiums":
			var c = world.clubs.get(id)
			if c == null:
				return
			if field == "stadium_capacity":
				c.stadium_capacity = maxi(1000, int(v))
			else:
				c.stadium_name = str(v)
		"kits":
			var c = world.clubs.get(id)
			if c == null:
				return
			var col := _clean_color(str(v))
			if col == "":
				return
			if field == "home":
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
				if validate_field(world, sec, str(id), str(field), d[sec][id][field]) != "":
					continue
				if typeof(originals) == TYPE_DICTIONARY:
					if not originals.has(sec):
						originals[sec] = {}
					if not originals[sec].has(id):
						originals[sec][id] = {}
					if not originals[sec][id].has(field):
						originals[sec][id][field] = current_value(world, sec, str(id), str(field))
				_apply_field(world, sec, str(id), str(field), d[sec][id][field])
				applied += 1
	return applied


static func current_value(world, section: String, id: String, field: String):
	## The field's current value in the world (used by the editor form).
	if not _world_has(world, section, id):
		return null
	match section:
		"players":
			var p = world.players[id]
			if field == "attrs":
				var attrs := {}
				for key in PlayerData.ATTR_KEYS:
					attrs[key] = int(p.attr(key))
				return attrs
			return p.get(field)
		"clubs":
			return world.clubs[id].get(field)
		"leagues":
			return world.leagues[id].get(field)
		"stadiums":
			return world.clubs[id].get(field)
		"kits":
			var c = world.clubs[id]
			return c.primary_color if field == "home" else c.secondary_color
	return null


static func set_field(world, overrides, section: String, id: String, field: String, value) -> Dictionary:
	## Validates and stores one edit in the override layer and applies it.
	## Returns {ok, error}.
	var err := validate_field(world, section, id, field, value)
	if err != "":
		return {"ok": false, "error": err}
	if typeof(overrides) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Override layer is not a dictionary."}
	if not overrides.has(section) or typeof(overrides[section]) != TYPE_DICTIONARY:
		overrides[section] = {}
	if not overrides[section].has(id) or typeof(overrides[section][id]) != TYPE_DICTIONARY:
		overrides[section][id] = {}
	var canon = _canon_value(section, field, value)
	overrides[section][id][field] = canon
	_apply_field(world, section, id, field, canon)
	return {"ok": true, "error": "", "value": canon}


static func clear_field(overrides, section: String, id: String, field: String) -> bool:
	if typeof(overrides) != TYPE_DICTIONARY:
		return false
	var entries: Dictionary = overrides.get(section, {})
	if not entries.has(id):
		return false
	var fields: Dictionary = entries[id]
	if not fields.has(field):
		return false
	fields.erase(field)
	if fields.is_empty():
		entries.erase(id)
	return true


static func edit(world, overrides, originals, section: String, id: String, field: String, value) -> Dictionary:
	## set_field plus original-value tracking so the edit can be reverted later.
	## originals mirrors the override schema (original value per touched field).
	var err := validate_field(world, section, id, field, value)
	if err != "":
		return {"ok": false, "error": err}
	if typeof(originals) == TYPE_DICTIONARY:
		if not originals.has(section) or typeof(originals[section]) != TYPE_DICTIONARY:
			originals[section] = {}
		if not originals[section].has(id) or typeof(originals[section][id]) != TYPE_DICTIONARY:
			originals[section][id] = {}
		if not originals[section][id].has(field):
			originals[section][id][field] = current_value(world, section, id, field)
	return set_field(world, overrides, section, id, field, value)


static func revert(world, overrides, originals, section: String, id: String, field: String) -> bool:
	## Removes one override and restores the pre-edit value in the world.
	if not clear_field(overrides, section, id, field):
		return false
	if typeof(originals) == TYPE_DICTIONARY and originals.has(section) and originals[section].has(id) and originals[section][id].has(field):
		_apply_field(world, section, id, field, originals[section][id][field])
		originals[section][id].erase(field)
		if originals[section][id].is_empty():
			originals[section].erase(id)
	return true


static func restore_all(world, originals) -> int:
	## Restores every tracked original value into the world and clears the
	## tracking (the override layer itself is left alone).
	var restored := 0
	if typeof(originals) == TYPE_DICTIONARY:
		for sec in originals.keys():
			var by_id = originals[sec]
			if typeof(by_id) != TYPE_DICTIONARY:
				continue
			for id in by_id.keys():
				var fields = by_id[id]
				if typeof(fields) != TYPE_DICTIONARY:
					continue
				for field in fields.keys():
					if _world_has(world, str(sec), str(id)):
						_apply_field(world, str(sec), str(id), str(field), fields[field])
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
			n += d[sec][id].size()
	return n


static func section_counts(overrides) -> Dictionary:
	## Per-section field counts for UI summaries.
	var d := normalize(overrides)
	var out := {}
	for sec in SECTIONS:
		var n := 0
		for id in d[sec].keys():
			n += d[sec][id].size()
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
			parts.append("%s:%d" % [sec, n])
	if total == 0:
		return "No database overrides."
	return "%d override(s) (%s)" % [total, ", ".join(parts)]


# ------------------------------------------------------------------ JSON I/O

static func export_json(overrides) -> String:
	return JSON.stringify(normalize(overrides), "  ")


static func import_json(text: String) -> Dictionary:
	## Parses and validates an override JSON document. Returns
	## {ok, overrides, errors, warnings}; overrides is only set when ok.
	var src := str(text).strip_edges()
	if src == "":
		return {"ok": false, "overrides": {}, "errors": ["Override file is empty."], "warnings": []}
	var j := JSON.new()
	var parse_err := j.parse(src)
	if parse_err != OK:
		return {"ok": false, "overrides": {}, "errors": ["Invalid JSON: %s (line %d)." % [j.get_error_message(), j.get_error_line()]], "warnings": []}
	var parsed = j.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "overrides": {}, "errors": ["Not a valid JSON object."], "warnings": []}
	if int(parsed.get("version", VERSION)) > VERSION:
		return {"ok": false, "overrides": {}, "errors": ["Unsupported override version %d." % int(parsed.get("version", 0))], "warnings": []}
	var warnings: Array = []
	for key in parsed.keys():
		var k := str(key)
		if k != "version" and not SECTIONS.has(k):
			warnings.append("Unknown section '%s' was ignored." % k)
	var d := normalize(parsed)
	return {"ok": true, "overrides": d, "errors": [], "warnings": warnings}


static func export_file(path: String, overrides) -> Dictionary:
	var target := str(path).strip_edges()
	if target == "":
		target = EXPORT_PATH
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Cannot write %s." % target, "path": target}
	f.store_string(export_json(overrides))
	f.close()
	return {"ok": true, "error": "", "path": target}


static func import_file(path: String) -> Dictionary:
	## Reads and parses an override JSON file. Returns same shape as import_json.
	var target := str(path).strip_edges()
	if target == "":
		target = EXPORT_PATH
	if not FileAccess.file_exists(target):
		return {"ok": false, "overrides": {}, "errors": ["File not found: %s" % target], "warnings": [], "path": target}
	var f := FileAccess.open(target, FileAccess.READ)
	if f == null:
		return {"ok": false, "overrides": {}, "errors": ["Cannot read %s." % target], "warnings": [], "path": target}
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
	return section.capitalize()


static func field_label(field: String) -> String:
	return field.replace("_", " ").capitalize()


static func search(world, section: String, query: String, limit: int = 30) -> Array:
	## Ids matching a search query (id or display name), for the editor list.
	var q := query.strip_edges().to_lower()
	var out: Array = []
	var max_items := maxi(1, int(limit))
	if world == null:
		return out
	match section:
		"players":
			if typeof(world.players) != TYPE_DICTIONARY:
				return out
			for pid in world.players.keys():
				var p = world.players[pid]
				if p == null:
					continue
				var name: String = str(p.full_name()) if p.has_method("full_name") else str(pid)
				if q == "" or str(pid).to_lower().contains(q) or name.to_lower().contains(q):
					out.append(str(pid))
					if out.size() >= max_items:
						break
		"clubs", "stadiums", "kits":
			if typeof(world.clubs) != TYPE_DICTIONARY:
				return out
			for cid in world.clubs.keys():
				var c = world.clubs[cid]
				if c == null:
					continue
				var name := str(c.name)
				if q == "" or str(cid).to_lower().contains(q) or name.to_lower().contains(q):
					out.append(str(cid))
					if out.size() >= max_items:
						break
		"leagues":
			var league_ids: Array = []
			if typeof(world.league_order) == TYPE_ARRAY and not world.league_order.is_empty():
				league_ids = world.league_order
			elif typeof(world.leagues) == TYPE_DICTIONARY:
				league_ids = world.leagues.keys()
			for lid in league_ids:
				if typeof(world.leagues) != TYPE_DICTIONARY or not world.leagues.has(lid):
					continue
				var lg = world.leagues[lid]
				if lg == null:
					continue
				var name := str(lg.name)
				if q == "" or str(lid).to_lower().contains(q) or name.to_lower().contains(q):
					out.append(str(lid))
					if out.size() >= max_items:
						break
	return out


static func display_name(world, section: String, id: String) -> String:
	if world == null:
		return str(id)
	match section:
		"players":
			if typeof(world.players) == TYPE_DICTIONARY and world.players.has(id):
				var p = world.players[id]
				if p != null and p.has_method("full_name"):
					return str(p.full_name())
		"clubs", "stadiums", "kits":
			if typeof(world.clubs) == TYPE_DICTIONARY and world.clubs.has(id):
				var c = world.clubs[id]
				if c != null:
					return str(c.name)
		"leagues":
			if typeof(world.leagues) == TYPE_DICTIONARY and world.leagues.has(id):
				var lg = world.leagues[id]
				if lg != null:
					return str(lg.name)
	return str(id)
