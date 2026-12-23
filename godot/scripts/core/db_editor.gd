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
			var fields = entries[id]
			if typeof(fields) != TYPE_DICTIONARY or fields.is_empty():
				continue
			out[sec][str(id)] = fields.duplicate(true)
	return out


static func _world_has(world, section: String, id: String) -> bool:
	match section:
		"players":
			return world.players.has(id)
		"clubs", "stadiums", "kits":
			return world.clubs.has(id)
		"leagues":
			return world.leagues.has(id)
	return false


static func _clean_color(value: String) -> String:
	var v := value.strip_edges().lstrip("#").to_upper()
	if v.length() != 6:
		return ""
	for ch in v:
		if not "0123456789ABCDEF".contains(ch):
			return ""
	return v


static func validate_field(world, section: String, id: String, field: String, value) -> String:
	## Returns an error message, or "" when the value is valid.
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
			if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT and not (typeof(value) == TYPE_STRING and str(value).is_valid_int()):
				return "%s must be a number." % field
			var n := int(value)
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
			for key in value.keys():
				if not PlayerData.ATTR_INDEX.has(str(key)):
					return "Unknown attribute '%s'." % key
				var av := int(value[key])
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
	match section:
		"players":
			var p = world.players[id]
			if field == "attrs":
				for key in value.keys():
					p.set_attr(str(key), int(value[key]))
				p.overall = p.compute_overall()
				world.invalidate_strength(str(p.club_id))
			elif field == "age":
				p.age = int(value)
			else:
				p.set(field, str(value))
		"clubs":
			var c = world.clubs[id]
			if field == "reputation":
				c.reputation = int(value)
				world.invalidate_strength(id)
			else:
				c.set(field, str(value))
		"leagues":
			world.leagues[id].set(field, str(value))
		"stadiums":
			var c = world.clubs[id]
			if field == "stadium_capacity":
				c.stadium_capacity = int(value)
			else:
				c.stadium_name = str(value)
		"kits":
			var c = world.clubs[id]
			if field == "home":
				c.primary_color = _clean_color(str(value))
			else:
				c.secondary_color = _clean_color(str(value))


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
	if not overrides[section].has(id):
		overrides[section][id] = {}
	overrides[section][id][field] = value
	_apply_field(world, section, id, field, value)
	return {"ok": true, "error": ""}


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
	if typeof(originals) == TYPE_DICTIONARY and not originals.has(section):
		originals[section] = {}
	if typeof(originals) == TYPE_DICTIONARY:
		if not originals[section].has(id):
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
			for id in originals[sec].keys():
				for field in originals[sec][id].keys():
					if _world_has(world, str(sec), str(id)):
						_apply_field(world, str(sec), str(id), str(field), originals[sec][id][field])
						restored += 1
	originals.clear()
	return restored


static func revert_all(world, overrides, originals) -> int:
	## Restores every original value and clears the override layer.
	var restored := restore_all(world, originals)
	if typeof(overrides) == TYPE_DICTIONARY:
		for sec in SECTIONS:
			overrides[sec] = {}
	return restored


static func count(overrides) -> int:
	var d := normalize(overrides)
	var n := 0
	for sec in SECTIONS:
		for id in d[sec].keys():
			n += d[sec][id].size()
	return n


# ------------------------------------------------------------------ JSON I/O

static func export_json(overrides) -> String:
	return JSON.stringify(normalize(overrides), "  ")


static func import_json(text: String) -> Dictionary:
	## Parses and validates an override JSON document. Returns
	## {ok, overrides, errors}; overrides is only set when ok.
	var j := JSON.new()
	var parse_err := j.parse(text)
	if parse_err != OK:
		return {"ok": false, "overrides": {}, "errors": ["Invalid JSON: %s (line %d)." % [j.get_error_message(), j.get_error_line()]]}
	var parsed = j.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "overrides": {}, "errors": ["Not a valid JSON object."]}
	var d := normalize(parsed)
	if int(parsed.get("version", VERSION)) > VERSION:
		return {"ok": false, "overrides": {}, "errors": ["Unsupported override version %d." % int(parsed.get("version", 0))]}
	return {"ok": true, "overrides": d, "errors": []}


static func export_file(path: String, overrides) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Cannot write %s." % path}
	f.store_string(export_json(overrides))
	f.close()
	return {"ok": true, "error": ""}


static func import_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "overrides": {}, "errors": ["File not found: %s" % path]}
	var text := FileAccess.get_file_as_string(path)
	return import_json(text)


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
	match section:
		"players":
			for pid in world.players.keys():
				var p = world.players[pid]
				if q == "" or str(pid).to_lower().contains(q) or p.full_name().to_lower().contains(q):
					out.append(str(pid))
					if out.size() >= limit:
						break
		"clubs", "stadiums", "kits":
			for cid in world.clubs.keys():
				var c = world.clubs[cid]
				if q == "" or str(cid).to_lower().contains(q) or str(c.name).to_lower().contains(q):
					out.append(str(cid))
					if out.size() >= limit:
						break
		"leagues":
			for lid in world.league_order:
				var lg = world.leagues[lid]
				if q == "" or str(lid).to_lower().contains(q) or str(lg.name).to_lower().contains(q):
					out.append(str(lid))
	return out


static func display_name(world, section: String, id: String) -> String:
	match section:
		"players":
			if world.players.has(id):
				return world.players[id].full_name()
		"clubs", "stadiums", "kits":
			if world.clubs.has(id):
				return str(world.clubs[id].name)
		"leagues":
			if world.leagues.has(id):
				return str(world.leagues[id].name)
	return id
