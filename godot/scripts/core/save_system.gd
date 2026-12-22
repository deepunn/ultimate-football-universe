extends RefCounted
## Save system: slot files under user://saves, checksum verification,
## backup rotation, metadata and corruption detection.
##
## Format v2: gzip-compressed binary var stream. A small header dictionary is
## followed by the career dictionary; the header holds a SHA-256 of the data
## bytes so corruption is detected before loading.
## Legacy v1 JSON saves (header line + JSON payload) are still readable.

const SAVE_DIR := "user://saves"
const VERSION := 2
const FORMAT := "ufu-bin-gz"


static func _ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.sav" % [SAVE_DIR, slot]


static func backup_path(slot: int) -> String:
	return "%s/slot_%d.bak.sav" % [SAVE_DIR, slot]


static func _legacy_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]


static func _sha256_hex(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


static func save_slot(slot: int, data: Dictionary, meta: Dictionary = {}) -> bool:
	_ensure_dir()
	var payload_bytes := var_to_bytes(data)
	var header := {
		"version": VERSION, "format": FORMAT, "checksum": _sha256_hex(payload_bytes),
		"meta": meta, "saved_at": Time.get_datetime_string_from_system(),
	}
	var path := slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, backup_path(slot))
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_GZIP)
	if f == null:
		return false
	f.store_var(header, false)
	f.store_buffer(payload_bytes)
	f.close()
	return true


static func _read_v2(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_GZIP)
	if f == null:
		return {}
	var header = f.get_var(false)
	if typeof(header) != TYPE_DICTIONARY or str(header.get("format", "")) != FORMAT:
		f.close()
		return {}
	var payload_bytes := f.get_buffer(f.get_length())
	f.close()
	if _sha256_hex(payload_bytes) != str(header.get("checksum", "")):
		return {}
	var data = bytes_to_var(payload_bytes)
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return {"header": header, "data": data}


static func _read_legacy(path: String) -> Dictionary:
	## v1 format: JSON header line + JSON payload line (uncompressed).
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


static func _read_file(path: String) -> Dictionary:
	## Returns {"header": Dictionary, "data": Dictionary} or {} if invalid.
	if not FileAccess.file_exists(path):
		return {}
	if path.ends_with(".sav"):
		return _read_v2(path)
	return _read_legacy(path)


static func _candidate_paths(slot: int) -> Array:
	return [slot_path(slot), backup_path(slot), _legacy_path(slot), _legacy_path(slot).replace(".json", ".bak.json")]


static func load_slot(slot: int) -> Dictionary:
	## Returns the saved data dictionary, or {} when missing/corrupt.
	## Falls back to the backup file when the main file fails its checksum.
	for path in _candidate_paths(slot):
		var r := _read_file(path)
		if not r.is_empty():
			return r["data"]
	return {}


static func read_meta(slot: int) -> Dictionary:
	for path in _candidate_paths(slot):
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
	for path in _candidate_paths(slot):
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
