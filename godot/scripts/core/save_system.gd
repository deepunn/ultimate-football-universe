extends RefCounted
## Save system: slot files under user://saves, checksum verification,
## backup rotation, metadata and corruption detection.

const SAVE_DIR := "user://saves"
const VERSION := 1


static func _ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]


static func backup_path(slot: int) -> String:
	return "%s/slot_%d.bak.json" % [SAVE_DIR, slot]


static func save_slot(slot: int, data: Dictionary, meta: Dictionary = {}) -> bool:
	_ensure_dir()
	var payload := JSON.stringify(data)
	var header := {"version": VERSION, "checksum": payload.sha256_text(), "meta": meta, "saved_at": Time.get_datetime_string_from_system()}
	var path := slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, backup_path(slot))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_line(JSON.stringify(header))
	f.store_string(payload)
	f.close()
	return true


static func _read_file(path: String) -> Dictionary:
	## Returns {"header": Dictionary, "data": Dictionary} or {} if invalid.
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var raw := f.get_as_text()
	f.close()
	var nl := raw.find("\n")
	if nl <= 0:
		return {}
	var header_line := raw.substr(0, nl)
	var payload := raw.substr(nl + 1)
	var header = JSON.parse_string(header_line)
	if typeof(header) != TYPE_DICTIONARY:
		return {}
	if str(header.get("checksum", "")) != payload.sha256_text():
		return {}
	var data = JSON.parse_string(payload)
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return {"header": header, "data": data}


static func load_slot(slot: int) -> Dictionary:
	## Returns the saved data dictionary, or {} when missing/corrupt.
	## Falls back to the backup file when the main file fails its checksum.
	var main := _read_file(slot_path(slot))
	if not main.is_empty():
		return main["data"]
	var bak := _read_file(backup_path(slot))
	if not bak.is_empty():
		return bak["data"]
	return {}


static func read_meta(slot: int) -> Dictionary:
	for path in [slot_path(slot), backup_path(slot)]:
		var r := _read_file(path)
		if not r.is_empty():
			var meta: Dictionary = r["header"].get("meta", {})
			meta["saved_at"] = r["header"].get("saved_at", "")
			return meta
	return {}


static func list_slots(max_slots: int = 8) -> Array:
	## Returns an array of slot descriptors: {slot, exists, meta...}.
	var out: Array = []
	for slot in range(1, max_slots + 1):
		var meta := read_meta(slot)
		out.append({"slot": slot, "exists": not meta.is_empty(), "meta": meta})
	return out


static func delete_slot(slot: int) -> void:
	for path in [slot_path(slot), backup_path(slot)]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
