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
	var dir := DirAccess.open(root)
	if dir == null:
		return mods
	var seen_ids := {}
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "" and mods.size() < MAX_MODS:
		if dir.current_is_dir() and not entry.begins_with("."):
			var mod := _read_mod(root.path_join(entry))
			if not mod.is_empty():
				if seen_ids.has(str(mod["id"])):
					mod["errors"].append("Duplicate mod id '%s'." % str(mod["id"]))
				seen_ids[str(mod["id"])] = true
				mods.append(mod)
		entry = dir.get_next()
	dir.list_dir_end()
	mods.sort_custom(func(a, b): return str(a["id"]) < str(b["id"]))
	return mods


static func _read_mod(path: String) -> Dictionary:
	var manifest_path := path.path_join(MANIFEST)
	if not FileAccess.file_exists(manifest_path):
		return {}  # not a mod folder
	var mod := {"id": path.get_file(), "name": path.get_file(), "version": "1.0.0",
		"author": "", "description": "", "game_version": "", "path": path,
		"manifest": {}, "errors": []}
	var f := FileAccess.open(manifest_path, FileAccess.READ)
	if f == null:
		mod["errors"].append("Cannot read mod.json.")
		return mod
	var text := f.get_as_text()
	f.close()
	var j := JSON.new()
	var err := j.parse(text)
	if err != OK:
		mod["errors"].append("mod.json is not valid JSON (%s)." % j.get_error_message())
		return mod
	if typeof(j.data) != TYPE_DICTIONARY:
		mod["errors"].append("mod.json must contain an object.")
		return mod
	var d: Dictionary = j.data
	mod["manifest"] = d
	if str(d.get("id", "")).strip_edges() != "":
		mod["id"] = str(d["id"]).strip_edges()
	if str(d.get("name", "")).strip_edges() != "":
		mod["name"] = str(d["name"]).strip_edges()
	mod["version"] = str(d.get("version", "1.0.0"))
	mod["author"] = str(d.get("author", ""))
	mod["description"] = str(d.get("description", ""))
	mod["game_version"] = str(d.get("game_version", ""))
	mod["errors"].append_array(manifest_errors(mod))
	return mod


static func manifest_errors(mod: Dictionary) -> Array:
	## Validates one scanned mod's manifest.
	var errors: Array = []
	var id := str(mod.get("id", "")).strip_edges()
	var manifest: Dictionary = mod.get("manifest", {})
	if str(manifest.get("id", "")).strip_edges() == "":
		errors.append("Manifest has no id.")
	if str(manifest.get("name", "")).strip_edges() == "":
		errors.append("Manifest has no name.")
	if id == "":
		errors.append("Manifest has no usable id.")
	elif id != id.to_lower() or id.contains(" "):
		errors.append("Mod id '%s' must be a lowercase slug (no spaces)." % id)
	elif not _is_valid_mod_id(id):
		errors.append("Mod id '%s' contains unsupported characters (use a-z, 0-9, _ or -)." % id)

	var overrides = manifest.get("overrides", {})
	if typeof(overrides) != TYPE_DICTIONARY:
		errors.append("overrides must be an object.")
	else:
		for sec in overrides.keys():
			var sk := str(sec)
			if not DbEditor.SECTIONS.has(sk):
				errors.append("Unknown override section '%s'." % sk)
				continue
			if typeof(overrides[sec]) != TYPE_DICTIONARY:
				errors.append("Override section '%s' must be an object." % sk)
				continue
			for eid in overrides[sec].keys():
				if str(eid).strip_edges() == "":
					errors.append("Override section '%s' contains an empty id." % sk)
					break
				if typeof(overrides[sec][eid]) != TYPE_DICTIONARY:
					errors.append("Override %s/%s must be an object." % [sk, str(eid)])
					break

	var logos = manifest.get("logos", {})
	if typeof(logos) != TYPE_DICTIONARY:
		errors.append("logos must be an object of club id -> image path.")
	else:
		for cid in logos.keys():
			var club_id := str(cid).strip_edges()
			if club_id == "":
				errors.append("Logo entry has an empty club id.")
				continue
			var rel := str(logos[cid]).strip_edges()
			if rel == "":
				errors.append("Logo for %s is missing a path." % club_id)
				continue
			if rel.begins_with("/") or rel.begins_with("\\") or rel.contains(".."):
				errors.append("Logo for %s has an unsafe path: %s" % [club_id, rel])
				continue
			var full := str(mod.get("path", "")).path_join(rel)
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


# ------------------------------------------------------------ enable/disable

static func _config(root: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(root.path_join(CONFIG))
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
		ids.erase(clean_id)
		if on:
			ids.append(clean_id)
	var cfg := _config(root)
	cfg.set_value("mods", "enabled", ids)
	DirAccess.make_dir_recursive_absolute(root)
	cfg.save(root.path_join(CONFIG))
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
	for raw in enabled:
		enabled_set[str(raw).strip_edges()] = true
	for mod in mods:
		if typeof(mod) != TYPE_DICTIONARY:
			continue
		var id := str(mod.get("id", "")).strip_edges()
		if id == "" or not enabled_set.has(id):
			continue
		var mod_errors: Array = mod.get("errors", [])
		if not mod_errors.is_empty():
			skipped.append({"id": id, "reason": str(mod_errors[0])})
			continue
		applied.append(id)
		var layer := _mod_overrides(mod)
		for sec in DbEditor.SECTIONS:
			for eid in layer[sec].keys():
				for field in layer[sec][eid].keys():
					if not merged[sec].has(eid):
						merged[sec][eid] = {}
					merged[sec][eid][field] = layer[sec][eid][field]
					var key := "%s/%s/%s" % [sec, eid, field]
					if not claimed.has(key):
						claimed[key] = []
					claimed[key].append({"mod": id, "value": layer[sec][eid][field]})
		var mod_logos = mod.get("manifest", {}).get("logos", {})
		if typeof(mod_logos) == TYPE_DICTIONARY:
			for cid in mod_logos.keys():
				var club_id := str(cid).strip_edges()
				var rel := str(mod_logos[cid]).strip_edges()
				if club_id == "" or rel == "" or rel.begins_with("/") or rel.begins_with("\\") or rel.contains(".."):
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
	for mod in mods:
		if typeof(mod) == TYPE_DICTIONARY:
			known[str(mod.get("id", "")).strip_edges()] = true
	for raw in enabled:
		var id := str(raw).strip_edges()
		if id != "" and not known.has(id):
			skipped.append({"id": id, "reason": "Mod not found."})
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


static func backup(career, root: String = DEFAULT_ROOT) -> Dictionary:
	## Stores the current override state before mods are applied, so a bad mod
	## set can be rolled back.
	if career == null:
		return {"ok": false, "error": "No career loaded.", "path": BACKUP}
	var payload := {
		"version": 1,
		"enabled": enabled_ids(root),
		"overrides": career.database_overrides if typeof(career.database_overrides) == TYPE_DICTIONARY else DbEditor.empty_overrides(),
		"originals": career.database_originals if typeof(career.database_originals) == TYPE_DICTIONARY else {},
		"mod_overrides": career.mod_overrides if typeof(career.mod_overrides) == TYPE_DICTIONARY else DbEditor.empty_overrides(),
		"logos": career.mod_logos if typeof(career.mod_logos) == TYPE_DICTIONARY else {},
	}
	var f := FileAccess.open(BACKUP, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Cannot write %s." % BACKUP, "path": BACKUP}
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	return {"ok": true, "error": "", "path": BACKUP}


static func restore_backup(career) -> Dictionary:
	## Restores the last backed-up override state (the world is reset to the
	## shipped values first, then the saved layers are re-applied).
	if career == null or career.world == null:
		return {"ok": false, "error": "No career/world loaded."}
	if not FileAccess.file_exists(BACKUP):
		return {"ok": false, "error": "No backup found at %s." % BACKUP}
	var f := FileAccess.open(BACKUP, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "Cannot read backup %s." % BACKUP}
	var text := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Backup file is corrupt."}
	var d: Dictionary = j.data
	DbEditor.revert_all(career.world, career.database_overrides, career.database_originals)
	career.database_overrides = DbEditor.normalize(d.get("overrides", {}))
	career.database_originals = {}
	var mod_layer: Dictionary = DbEditor.normalize(d.get("mod_overrides", {}))
	var merged: Dictionary = merged_with_user_layer(mod_layer, career.database_overrides)
	var applied: int = DbEditor.apply_tracked(career.world, merged, career.database_originals)
	career.mod_overrides = mod_layer
	var logos = d.get("logos", {})
	career.mod_logos = logos.duplicate() if typeof(logos) == TYPE_DICTIONARY else {}
	return {"ok": true, "error": "", "applied": applied, "path": BACKUP}


static func apply_to_career(career, root: String = DEFAULT_ROOT, do_backup: bool = true) -> Dictionary:
	## Applies every enabled mod on top of the career's world (after the
	## editor layer, which wins on conflicts). Returns
	## {applied, conflicts, mods, logos, backup, skipped}.
	if career == null or career.world == null:
		return {"applied": 0, "conflicts": [], "mods": [], "logos": {}, "backup": {"ok": false, "error": "No career/world."}, "skipped": []}
	var mods := scan(root)
	var enabled := enabled_ids(root)
	var merged_mods: Dictionary = merge_enabled(mods, enabled)
	var backup_res: Dictionary = {"ok": false, "error": "Backup skipped."}
	if do_backup and (not merged_mods["applied_mods"].is_empty() or not merged_mods["conflicts"].is_empty()):
		backup_res = backup(career, root)
	# Rebuild the applied layer from scratch: everything back to the shipped
	# values first, then mods (user edits win), so disabling a mod really
	# removes its changes.
	DbEditor.restore_all(career.world, career.database_originals)
	var merged: Dictionary = merged_with_user_layer(merged_mods["overrides"], career.database_overrides)
	var applied: int = DbEditor.apply_tracked(career.world, merged, career.database_originals)
	career.mod_overrides = merged_mods["overrides"]
	career.mod_logos = merged_mods["logos"]
	return {
		"applied": applied,
		"conflicts": merged_mods["conflicts"],
		"mods": merged_mods["applied_mods"],
		"logos": merged_mods["logos"],
		"backup": backup_res,
		"skipped": merged_mods.get("skipped", []),
	}


static func summary(result: Dictionary) -> String:
	## One-line status for the UI/news.
	var mods: Array = result.get("mods", [])
	var skipped: Array = result.get("skipped", [])
	var conflicts: Array = result.get("conflicts", [])
	if mods.is_empty() and skipped.is_empty():
		return "No mods enabled."
	if mods.is_empty():
		return "No mods applied (%d skipped)." % skipped.size()
	var text := "%d mod(s) applied, %d field(s), %d conflict(s)." % [mods.size(), int(result.get("applied", 0)), conflicts.size()]
	if not skipped.is_empty():
		text += " %d skipped." % skipped.size()
	return text
