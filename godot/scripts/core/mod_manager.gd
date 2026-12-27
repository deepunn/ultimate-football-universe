extends RefCounted
## Mod manager: scans a mods folder, validates manifests, enables/disables
## mods and applies their overrides (kits, logos, leagues, database entries)
## on top of the shipped database at load.
##
## Layout: <root>/<mod folder>/mod.json plus any assets (e.g. logos/kit.png).
## Manifest:
##   {
##     "id": "my_mod",              # required, lowercase slug, unique
##     "name": "My Mod",            # required
##     "version": "1.0.0",          # optional
##     "author": "...",             # optional
##     "description": "...",        # optional
##     "game_version": "0.28.0",    # optional compatibility hint
##     "overrides": {               # same schema as the database editor layer
##       "players": {...}, "clubs": {...}, "leagues": {...}, "stadiums": {...}, "kits": {...}
##     },
##     "logos": {"TR_L1_C01": "logos/galatasaray.png"}   # optional club logo images
##   }
##
## Enabled mods are stored in <root>/mods.cfg (app-level, not part of a save).

const DbEditor = preload("res://scripts/core/db_editor.gd")

const DEFAULT_ROOT := "user://mods"
const MANIFEST := "mod.json"
const CONFIG := "mods.cfg"
const BACKUP := "user://mods_backup.json"
const MAX_MODS := 64


static func scan(root: String = DEFAULT_ROOT) -> Array:
	## Returns every mod folder with its manifest and validation errors:
	## [{id, name, version, author, description, path, manifest, errors}].
	var mods: Array = []
	var target_root := root if str(root).strip_edges() != "" else DEFAULT_ROOT
	var dir := DirAccess.open(target_root)
	if dir == null:
		return mods
	var seen_ids := {}
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "" and mods.size() < MAX_MODS:
		if dir.current_is_dir() and not entry.begins_with("."):
			var mod := _read_mod(target_root.path_join(entry))
			if not mod.is_empty():
				var mod_id := str(mod.get("id", "")).strip_edges()
				if mod_id == "":
					mod["id"] = entry.strip_edges()
					mod_id = str(mod["id"])
					mod["errors"].append("Mod folder '%s' produced an empty id." % entry)
				if seen_ids.has(mod_id):
					mod["errors"].append("Duplicate mod id '%s' (folder '%s' conflicts with another mod)." % [mod_id, entry])
				seen_ids[mod_id] = true
				mods.append(mod)
		entry = dir.get_next()
	dir.list_dir_end()
	mods.sort_custom(func(a, b): return str(a.get("id", "")) < str(b.get("id", "")))
	return mods


static func _read_mod(path: String) -> Dictionary:
	var manifest_path := path.path_join(MANIFEST)
	if not FileAccess.file_exists(manifest_path):
		return {}  # not a mod folder
	var mod := {
		"id": path.get_file().strip_edges(),
		"name": path.get_file().strip_edges(),
		"version": "1.0.0",
		"author": "",
		"description": "",
		"game_version": "",
		"path": path,
		"manifest": {},
		"errors": [],
	}
	var f := FileAccess.open(manifest_path, FileAccess.READ)
	if f == null:
		mod["errors"].append("Cannot read mod.json at %s." % manifest_path)
		return mod
	var text := f.get_as_text()
	f.close()
	var j := JSON.new()
	var err := j.parse(text)
	if err != OK:
		var parse_msg := j.get_error_message()
		if parse_msg.strip_edges() == "":
			parse_msg = "parse error %d" % err
		mod["errors"].append("mod.json is not valid JSON: %s (line %d)." % [parse_msg, j.get_error_line()])
		return mod
	if typeof(j.data) != TYPE_DICTIONARY:
		mod["errors"].append("mod.json must contain a JSON object at the top level.")
		return mod
	var d: Dictionary = j.data
	mod["manifest"] = d
	if d.has("id") and typeof(d["id"]) == TYPE_STRING and str(d["id"]).strip_edges() != "":
		mod["id"] = str(d["id"]).strip_edges()
	if d.has("name") and typeof(d["name"]) == TYPE_STRING and str(d["name"]).strip_edges() != "":
		mod["name"] = str(d["name"]).strip_edges()
	if d.has("version"):
		if typeof(d["version"]) not in [TYPE_STRING, TYPE_INT, TYPE_FLOAT]:
			mod["errors"].append("Manifest field 'version' must be a string or number.")
		else:
			mod["version"] = str(d["version"]).strip_edges()
	if d.has("author"):
		if typeof(d["author"]) != TYPE_STRING:
			mod["errors"].append("Manifest field 'author' must be a string.")
		else:
			mod["author"] = str(d["author"]).strip_edges()
	if d.has("description"):
		if typeof(d["description"]) != TYPE_STRING:
			mod["errors"].append("Manifest field 'description' must be a string.")
		else:
			mod["description"] = str(d["description"]).strip_edges()
	if d.has("game_version"):
		if typeof(d["game_version"]) not in [TYPE_STRING, TYPE_INT, TYPE_FLOAT]:
			mod["errors"].append("Manifest field 'game_version' must be a string or number.")
		else:
			mod["game_version"] = str(d["game_version"]).strip_edges()
	mod["errors"].append_array(manifest_errors(mod))
	return mod


static func manifest_errors(mod: Dictionary) -> Array:
	## Validates one scanned mod's manifest.
	var errors: Array = []
	if typeof(mod) != TYPE_DICTIONARY:
		return ["Mod entry must be an object."]

	var id := str(mod.get("id", "")).strip_edges()
	var manifest_raw = mod.get("manifest", {})
	if typeof(manifest_raw) != TYPE_DICTIONARY:
		return ["Manifest must be a JSON object."]
	var manifest: Dictionary = manifest_raw

	var manifest_id_raw = manifest.get("id", null)
	if not manifest.has("id"):
		errors.append("Manifest must include a string 'id'.")
	elif typeof(manifest_id_raw) != TYPE_STRING:
		errors.append("Manifest field 'id' must be a string.")
	elif str(manifest_id_raw).strip_edges() == "":
		errors.append("Manifest field 'id' cannot be empty.")

	var manifest_name_raw = manifest.get("name", null)
	if not manifest.has("name"):
		errors.append("Manifest must include a string 'name'.")
	elif typeof(manifest_name_raw) != TYPE_STRING:
		errors.append("Manifest field 'name' must be a string.")
	elif str(manifest_name_raw).strip_edges() == "":
		errors.append("Manifest field 'name' cannot be empty.")

	if id == "":
		errors.append("Mod has no usable id (derived from folder name or manifest).")
	elif id != id.to_lower() or id.contains(" "):
		errors.append("Mod id '%s' must be a lowercase slug with no spaces." % id)
	elif not _is_valid_mod_id(id):
		errors.append("Mod id '%s' contains unsupported characters (allowed: a-z, 0-9, '_' or '-')." % id)
	elif id.length() > 64:
		errors.append("Mod id '%s' is too long (max 64 characters)." % id)

	if manifest.has("overrides"):
		var overrides = manifest.get("overrides")
		if typeof(overrides) != TYPE_DICTIONARY:
			errors.append("Manifest field 'overrides' must be an object.")
		else:
			for sec in overrides.keys():
				var sk := str(sec).strip_edges()
				if sk == "":
					errors.append("Overrides contains an empty section name.")
					continue
				if not DbEditor.SECTIONS.has(sk):
					var allowed := ""
					for i in range(DbEditor.SECTIONS.size()):
						if i > 0:
							allowed += ", "
						allowed += str(DbEditor.SECTIONS[i])
					errors.append("Unknown override section '%s' (allowed: %s)." % [sk, allowed])
					continue
				if typeof(overrides[sec]) != TYPE_DICTIONARY:
					errors.append("Override section '%s' must be an object mapping ids to fields." % sk)
					continue
				for eid in overrides[sec].keys():
					var entry_id := str(eid).strip_edges()
					if entry_id == "":
						errors.append("Override section '%s' contains an empty entry id." % sk)
						continue
					if typeof(overrides[sec][eid]) != TYPE_DICTIONARY:
						errors.append("Override %s/%s must be an object of field -> value." % [sk, entry_id])
						continue
					for field in overrides[sec][eid].keys():
						if str(field).strip_edges() == "":
							errors.append("Override %s/%s contains an empty field name." % [sk, entry_id])
							break

	if manifest.has("logos"):
		var logos = manifest.get("logos")
		if typeof(logos) != TYPE_DICTIONARY:
			errors.append("Manifest field 'logos' must be an object mapping club id -> image path.")
		else:
			var mod_path := str(mod.get("path", "")).strip_edges()
			for cid in logos.keys():
				var club_id := str(cid).strip_edges()
				if club_id == "":
					errors.append("Logo entry has an empty club id.")
					continue
				var logo_val = logos[cid]
				if typeof(logo_val) != TYPE_STRING:
					errors.append("Logo for %s must be a string path." % club_id)
					continue
				var rel := str(logo_val).strip_edges()
				if rel == "":
					errors.append("Logo for %s is missing a path." % club_id)
					continue
				if not _is_safe_relative_path(rel):
					errors.append("Logo for %s has an unsafe or unsupported path: %s" % [club_id, rel])
					continue
				if mod_path == "":
					errors.append("Logo for %s cannot be resolved because the mod path is missing." % club_id)
					continue
				var full := mod_path.path_join(rel)
				if not FileAccess.file_exists(full):
					errors.append("Logo for %s not found: %s" % [club_id, rel])
	return errors


static func _is_valid_mod_id(id: String) -> bool:
	for i in range(id.length()):
		var ch := id.unicode_at(i)
		var is_a_z := ch >= 97 and ch <= 122
		var is_0_9 := ch >= 48 and ch <= 57
		var is_ok := is_a_z or is_0_9 or ch == 95 or ch == 45
		if not is_ok:
			return false
	return true


static func _is_safe_relative_path(path: String) -> bool:
	## Rejects absolute paths, parent traversal, drive letters and odd separators.
	var p := path.strip_edges()
	if p == "":
		return false
	if p.begins_with("/") or p.begins_with("\\"):
		return false
	if p.contains(":"):
		return false
	# Normalize separators for segment checks.
	var normalized := p.replace("\\", "/")
	for seg in normalized.split("/"):
		if seg == "" or seg == "." or seg == "..":
			return false
	return true


# ------------------------------------------------------------ enable/disable

static func _config(root: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	var target_root := root if str(root).strip_edges() != "" else DEFAULT_ROOT
	var path := target_root.path_join(CONFIG)
	if FileAccess.file_exists(path):
		var err := cfg.load(path)
		if err != OK:
			push_warning("ModManager: failed to load mods config %s (error %d)." % [path, err])
	return cfg


static func enabled_ids(root: String = DEFAULT_ROOT) -> Array:
	var cfg := _config(root)
	var ids = cfg.get_value("mods", "enabled", [])
	var out: Array = []
	var seen := {}
	if typeof(ids) != TYPE_ARRAY and typeof(ids) != TYPE_PACKED_STRING_ARRAY:
		return out
	for raw in ids:
		var id := str(raw).strip_edges()
		if id == "" or seen.has(id):
			continue
		seen[id] = true
		out.append(id)
	return out


static func set_enabled(id: String, on: bool, root: String = DEFAULT_ROOT) -> Array:
	## Enables/disables one mod and persists the list. Returns the new list.
	var clean_id := str(id).strip_edges()
	var ids := enabled_ids(root)
	if clean_id != "":
		while ids.has(clean_id):
			ids.erase(clean_id)
		if on:
			ids.append(clean_id)
	var cfg := _config(root)
	cfg.set_value("mods", "enabled", ids)
	var target_root := root if str(root).strip_edges() != "" else DEFAULT_ROOT
	DirAccess.make_dir_recursive_absolute(target_root)
	var save_err := cfg.save(target_root.path_join(CONFIG))
	if save_err != OK:
		push_warning("ModManager: failed to save mods config to %s (error %d)." % [target_root.path_join(CONFIG), save_err])
	return ids


static func is_enabled(id: String, root: String = DEFAULT_ROOT) -> bool:
	return enabled_ids(root).has(str(id).strip_edges())


# -------------------------------------------------------------- merge/apply

static func _mod_overrides(mod: Dictionary) -> Dictionary:
	return DbEditor.normalize(mod.get("manifest", {}).get("overrides", {}))


static func merge_enabled(mods: Array, enabled: Array) -> Dictionary:
	## Merges the override layers of every enabled mod (in id order, later mods
	## win) and reports conflicts where two enabled mods set the same field to
	## different values. Logos are collected per club.
	var merged: Dictionary = DbEditor.empty_overrides()
	var claimed := {}   # "section/id/field" -> [{mod, value}]
	var logos := {}
	var applied: Array = []
	var skipped: Array = []
	var enabled_set := {}
	var safe_mods: Array = mods if typeof(mods) == TYPE_ARRAY else []
	var safe_enabled: Array = enabled if typeof(enabled) == TYPE_ARRAY else []
	for raw in safe_enabled:
		var enabled_id := str(raw).strip_edges()
		if enabled_id != "":
			enabled_set[enabled_id] = true
	for mod in safe_mods:
		if typeof(mod) != TYPE_DICTIONARY:
			continue
		var id := str(mod.get("id", "")).strip_edges()
		if id == "" or not enabled_set.has(id):
			continue
		var mod_errors_raw = mod.get("errors", [])
		var mod_errors: Array = mod_errors_raw if typeof(mod_errors_raw) == TYPE_ARRAY else []
		if not mod_errors.is_empty():
			skipped.append({"id": id, "reason": str(mod_errors[0])})
			continue
		applied.append(id)
		var layer := _mod_overrides(mod)
		for sec in DbEditor.SECTIONS:
			if typeof(layer.get(sec, null)) != TYPE_DICTIONARY:
				continue
			for eid in layer[sec].keys():
				var entry_id := str(eid).strip_edges()
				if entry_id == "" or typeof(layer[sec][eid]) != TYPE_DICTIONARY:
					continue
				if not merged[sec].has(entry_id):
					merged[sec][entry_id] = {}
				for field in layer[sec][eid].keys():
					var field_name := str(field).strip_edges()
					if field_name == "":
						continue
					merged[sec][entry_id][field_name] = layer[sec][eid][field]
					var key := "%s/%s/%s" % [sec, entry_id, field_name]
					if not claimed.has(key):
						claimed[key] = []
					claimed[key].append({"mod": id, "value": layer[sec][eid][field]})
		var manifest_raw = mod.get("manifest", {})
		var mod_logos = manifest_raw.get("logos", {}) if typeof(manifest_raw) == TYPE_DICTIONARY else {}
		if typeof(mod_logos) == TYPE_DICTIONARY:
			for cid in mod_logos.keys():
				var club_id := str(cid).strip_edges()
				if club_id == "":
					continue
				var logo_val = mod_logos[cid]
				if typeof(logo_val) != TYPE_STRING:
					continue
				var rel := str(logo_val).strip_edges()
				if not _is_safe_relative_path(rel):
					continue
				var full := str(mod.get("path", "")).path_join(rel)
				if FileAccess.file_exists(full):
					logos[club_id] = full
	var conflicts: Array = []
	for key in claimed.keys():
		var entries: Array = claimed[key]
		if entries.size() < 2:
			continue
		var first = entries[0]["value"]
		var differs := false
		for e in entries:
			if typeof(e["value"]) != typeof(first) or e["value"] != first:
				differs = true
				break
		if differs:
			var parts: PackedStringArray = str(key).split("/")
			var mod_ids: Array = []
			for e in entries:
				mod_ids.append(str(e["mod"]))
			conflicts.append({
				"section": parts[0] if parts.size() > 0 else "",
				"id": parts[1] if parts.size() > 1 else "",
				"field": parts[2] if parts.size() > 2 else "",
				"mods": mod_ids,
				"winner": mod_ids[mod_ids.size() - 1],
			})
	# Report enabled ids that were not found at all.
	var known := {}
	for mod in safe_mods:
		if typeof(mod) == TYPE_DICTIONARY:
			var known_id := str(mod.get("id", "")).strip_edges()
			if known_id != "":
				known[known_id] = true
	for id in enabled_set.keys():
		if not known.has(id):
			skipped.append({"id": str(id), "reason": "Mod not found (missing folder or manifest)."})
	return {"overrides": merged, "conflicts": conflicts, "logos": logos, "applied_mods": applied, "skipped": skipped}


static func merged_with_user_layer(mod_layer: Dictionary, user_layer: Dictionary) -> Dictionary:
	## Mods apply first; the user's own editor edits win on the same field.
	var out: Dictionary = DbEditor.normalize(mod_layer)
	var user := DbEditor.normalize(user_layer)
	for sec in DbEditor.SECTIONS:
		for id in user[sec].keys():
			if not out[sec].has(id):
				out[sec][id] = {}
			for field in user[sec][id].keys():
				out[sec][id][field] = user[sec][id][field]
	return out


static func _backup_path(root: String = DEFAULT_ROOT) -> String:
	var target_root := root if str(root).strip_edges() != "" else DEFAULT_ROOT
	return target_root.path_join("mods_backup.json")


static func backup(career, root: String = DEFAULT_ROOT) -> Dictionary:
	## Stores the current override state before mods are applied, so a bad mod
	## set can be rolled back.
	if career == null:
		return {"ok": false, "error": "No career loaded.", "path": _backup_path(root)}
	var target_root := root if str(root).strip_edges() != "" else DEFAULT_ROOT
	var path := _backup_path(target_root)
	if not DirAccess.dir_exists_absolute(target_root):
		var mk_err := DirAccess.make_dir_recursive_absolute(target_root)
		if mk_err != OK:
			return {"ok": false, "error": "Cannot create mods folder for backup: %s." % target_root, "path": path}
	var payload := {
		"version": 1,
		"enabled": enabled_ids(target_root),
		"overrides": career.database_overrides if typeof(career.database_overrides) == TYPE_DICTIONARY else DbEditor.empty_overrides(),
		"originals": career.database_originals if typeof(career.database_originals) == TYPE_DICTIONARY else {},
		"mod_overrides": career.mod_overrides if typeof(career.mod_overrides) == TYPE_DICTIONARY else DbEditor.empty_overrides(),
		"logos": career.mod_logos if typeof(career.mod_logos) == TYPE_DICTIONARY else {},
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Cannot write backup file: %s." % path, "path": path}
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	return {"ok": true, "error": "", "path": path}


static func restore_backup(career, root: String = DEFAULT_ROOT) -> Dictionary:
	## Restores the last backed-up override state (the world is reset to the
	## shipped values first, then the saved layers are re-applied).
	if career == null or career.world == null:
		return {"ok": false, "error": "No career/world loaded."}
	var path := _backup_path(root)
	if not FileAccess.file_exists(path) and FileAccess.file_exists(BACKUP):
		path = BACKUP
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "No backup found. Checked %s and %s." % [_backup_path(root), BACKUP]}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "Cannot read backup file: %s." % path}
	var text := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Backup file is corrupt or has an invalid format: %s." % path}
	var d: Dictionary = j.data
	var current_overrides = career.database_overrides if typeof(career.database_overrides) == TYPE_DICTIONARY else DbEditor.empty_overrides()
	var current_originals = career.database_originals if typeof(career.database_originals) == TYPE_DICTIONARY else {}
	DbEditor.revert_all(career.world, current_overrides, current_originals)
	var overrides_raw = d.get("overrides", {})
	career.database_overrides = DbEditor.normalize(overrides_raw if typeof(overrides_raw) == TYPE_DICTIONARY else {})
	career.database_originals = {}
	var mod_layer_raw = d.get("mod_overrides", {})
	var mod_layer: Dictionary = DbEditor.normalize(mod_layer_raw if typeof(mod_layer_raw) == TYPE_DICTIONARY else {})
	var merged: Dictionary = merged_with_user_layer(mod_layer, career.database_overrides)
	var applied: int = DbEditor.apply_tracked(career.world, merged, career.database_originals)
	career.mod_overrides = mod_layer
	var logos = d.get("logos", {})
	career.mod_logos = logos.duplicate() if typeof(logos) == TYPE_DICTIONARY else {}
	return {"ok": true, "error": "", "applied": applied, "path": path}


static func apply_to_career(career, root: String = DEFAULT_ROOT, do_backup: bool = true) -> Dictionary:
	## Applies every enabled mod on top of the career's world (after the
	## editor layer, which wins on conflicts). Returns
	## {applied, conflicts, mods, logos, backup, skipped}.
	if career == null or career.world == null:
		return {"applied": 0, "conflicts": [], "mods": [], "logos": {}, "backup": {"ok": false, "error": "No career/world loaded."}, "skipped": []}
	var target_root := root if str(root).strip_edges() != "" else DEFAULT_ROOT
	var mods := scan(target_root)
	var enabled := enabled_ids(target_root)
	var merged_mods: Dictionary = merge_enabled(mods, enabled)
	var backup_res: Dictionary = {"ok": false, "error": "Backup skipped (no enabled mod changes to apply)."}
	if do_backup and (not merged_mods.get("applied_mods", []).is_empty() or not merged_mods.get("conflicts", []).is_empty()):
		backup_res = backup(career, target_root)
	# Rebuild the applied layer from scratch: everything back to the shipped
	# values first, then mods (user edits win), so disabling a mod really
	# removes its changes.
	var originals = career.database_originals if typeof(career.database_originals) == TYPE_DICTIONARY else {}
	career.database_originals = originals
	DbEditor.restore_all(career.world, career.database_originals)
	var user_overrides_raw = career.database_overrides if typeof(career.database_overrides) == TYPE_DICTIONARY else {}
	var user_overrides: Dictionary = DbEditor.normalize(user_overrides_raw)
	career.database_overrides = user_overrides
	var mod_layer_raw = merged_mods.get("overrides", DbEditor.empty_overrides())
	var mod_layer: Dictionary = DbEditor.normalize(mod_layer_raw if typeof(mod_layer_raw) == TYPE_DICTIONARY else {})
	var merged: Dictionary = merged_with_user_layer(mod_layer, user_overrides)
	var applied: int = DbEditor.apply_tracked(career.world, merged, career.database_originals)
	career.mod_overrides = mod_layer
	var logos = merged_mods.get("logos", {})
	career.mod_logos = logos.duplicate() if typeof(logos) == TYPE_DICTIONARY else {}
	return {
		"applied": applied,
		"conflicts": merged_mods.get("conflicts", []),
		"mods": merged_mods.get("applied_mods", []),
		"logos": career.mod_logos,
		"backup": backup_res,
		"skipped": merged_mods.get("skipped", []),
	}


static func summary(result: Dictionary) -> String:
	## One-line status for the UI/news.
	if typeof(result) != TYPE_DICTIONARY:
		return "No mod result."
	var mods_raw = result.get("mods", [])
	var skipped_raw = result.get("skipped", [])
	var conflicts_raw = result.get("conflicts", [])
	var mods: Array = mods_raw if typeof(mods_raw) == TYPE_ARRAY else []
	var skipped: Array = skipped_raw if typeof(skipped_raw) == TYPE_ARRAY else []
	var conflicts: Array = conflicts_raw if typeof(conflicts_raw) == TYPE_ARRAY else []
	if mods.is_empty() and skipped.is_empty():
		return "No mods enabled."
	if mods.is_empty():
		var skipped_label := "mod" if skipped.size() == 1 else "mods"
		return "No mods applied (%d %s skipped)." % [skipped.size(), skipped_label]
	var mod_label := "mod" if mods.size() == 1 else "mods"
	var field_count := int(result.get("applied", 0))
	var field_label := "field" if field_count == 1 else "fields"
	var conflict_label := "conflict" if conflicts.size() == 1 else "conflicts"
	var text := "%d %s applied, %d %s changed, %d %s." % [mods.size(), mod_label, field_count, field_label, conflicts.size(), conflict_label]
	if not skipped.is_empty():
		var skipped_label2 := "mod" if skipped.size() == 1 else "mods"
		text += " %d %s skipped." % [skipped.size(), skipped_label2]
	var backup = result.get("backup", {})
	if typeof(backup) == TYPE_DICTIONARY and backup.has("ok") and not bool(backup.get("ok", true)):
		var backup_error := str(backup.get("error", "")).strip_edges()
		if backup_error != "" and not backup_error.begins_with("Backup skipped"):
			text += " Backup warning: %s" % backup_error
	return text
