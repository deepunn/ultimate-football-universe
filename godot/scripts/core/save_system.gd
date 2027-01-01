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
const MIN_SLOT := 1
const MAX_SLOT := 99


static var _slots_saved_this_session: Array = []


static func _ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)


static func _valid_slot(slot: int) -> bool:
	return slot >= MIN_SLOT and slot <= MAX_SLOT


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.sav" % [SAVE_DIR, slot]


static func backup_path(slot: int) -> String:
	return "%s/slot_%d.bak.sav" % [SAVE_DIR, slot]


static func _legacy_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]


static func _tmp_path(slot: int) -> String:
	return "%s/slot_%d.tmp.sav" % [SAVE_DIR, slot]


static func _safe_remove(path: String) -> void:
	if path != "" and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


static func _sha256_hex(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	if ctx.start(HashingContext.HASH_SHA256) != OK:
		return ""
	ctx.update(bytes)
	return ctx.finish().hex_encode()


static func save_slot(slot: int, data: Dictionary, meta: Dictionary = {}) -> bool:
	if not _valid_slot(slot):
		return false
	if typeof(data) != TYPE_DICTIONARY or data.is_empty():
		return false
	_ensure_dir()
	var safe_meta: Dictionary = meta.duplicate(true) if typeof(meta) == TYPE_DICTIONARY else {}
	var payload_bytes := var_to_bytes(data)
	if payload_bytes.is_empty():
		return false
	var checksum := _sha256_hex(payload_bytes)
	if checksum == "":
		return false
	var header := {
		"version": VERSION,
		"format": FORMAT,
		"checksum": checksum,
		"meta": safe_meta,
		"saved_at": Time.get_datetime_string_from_system(),
	}
	var path := slot_path(slot)
	var tmp := _tmp_path(slot)
	var bak := backup_path(slot)
	# Write to a temp file first so a crash/power loss cannot corrupt the main save.
	_safe_remove(tmp)
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_GZIP)
	if f == null:
		return false
	f.store_var(header, false)
	f.store_buffer(payload_bytes)
	f.close()
	# Verify the temp file is readable before promoting it.
	var written := _read_v2(tmp)
	if written.is_empty():
		_safe_remove(tmp)
		return false
	if FileAccess.file_exists(path):
		_safe_remove(bak)
		# Copy the exact main file bytes to the backup so header and payload
		# stay in sync (checksum verifies on restore).
		var f_in := FileAccess.open(path, FileAccess.READ)
		if f_in != null:
			var file_data := f_in.get_buffer(f_in.get_length())
			f_in.close()
			var f_out := FileAccess.open(bak, FileAccess.WRITE)
			if f_out != null:
				f_out.store_buffer(file_data)
				f_out.close()
	_safe_remove(path)
	var f_out := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_GZIP)
	if f_out != null:
		f_out.store_var(header, false)
		f_out.store_buffer(payload_bytes)
		f_out.close()
		_slots_saved_this_session.append(slot)
		return true
	return false


static func _read_v2(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_GZIP)
	if f == null:
		return {}
	var header = f.get_var(false)
	if typeof(header) != TYPE_DICTIONARY:
		f.close()
		return {}
	if str(header.get("format", "")) != FORMAT:
		f.close()
		return {}
	var remaining := maxi(0, f.get_length() - f.get_position())
	var payload_bytes := f.get_buffer(remaining) if remaining > 0 else PackedByteArray()
	f.close()
	if payload_bytes.is_empty():
		return {}
	var expected_checksum := str(header.get("checksum", ""))
	if expected_checksum == "" or _sha256_hex(payload_bytes) != expected_checksum:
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
	if raw.is_empty():
		return {}
	var nl := raw.find("\n")
	if nl <= 0:
		return {}
	var header_line := raw.substr(0, nl).strip_edges()
	var payload := raw.substr(nl + 1)
	if header_line.is_empty() or payload.is_empty():
		return {}
	var header = JSON.parse_string(header_line)
	if typeof(header) != TYPE_DICTIONARY:
		return {}
	var expected_checksum := str(header.get("checksum", ""))
	if expected_checksum == "" or expected_checksum != payload.sha256_text():
		return {}
	var data = JSON.parse_string(payload)
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return {"header": header, "data": data}


static func _read_file(path: String) -> Dictionary:
	## Returns {"header": Dictionary, "data": Dictionary} or {} if invalid.
	if path == "" or not FileAccess.file_exists(path):
		return {}
	if path.ends_with(".sav") or path.ends_with(".bak.sav"):
		var v2 := _read_v2(path)
		if not v2.is_empty():
			return v2
		# Defensive fallback: accept legacy payloads that were saved with a .sav name.
		return _read_legacy(path)
	return _read_legacy(path)


static func _candidate_paths(slot: int) -> Array:
	if not _valid_slot(slot):
		return []
	var legacy := _legacy_path(slot)
	return [slot_path(slot), backup_path(slot), legacy, legacy.replace(".json", ".bak.json")]


static func load_slot(slot: int) -> Dictionary:
	## Returns the saved data dictionary, or {} when missing/corrupt.
	## Falls back to the backup file when the main file fails its checksum.
	if not _valid_slot(slot):
		return {}
	for path in _candidate_paths(slot):
		var r := _read_file(path)
		if not r.is_empty() and typeof(r.get("data", null)) == TYPE_DICTIONARY:
			return r["data"]
	return {}


static func read_meta(slot: int) -> Dictionary:
	if not _valid_slot(slot):
		return {}
	for path in _candidate_paths(slot):
		var r := _read_file(path)
		if not r.is_empty():
			var header: Dictionary = r.get("header", {})
			var meta_val = header.get("meta", {})
			var meta: Dictionary = meta_val.duplicate(true) if typeof(meta_val) == TYPE_DICTIONARY else {}
			meta["saved_at"] = str(header.get("saved_at", meta.get("saved_at", "")))
			return meta
	return {}


static func list_slots(max_slots: int = 8) -> Array:
	## Returns an array of slot descriptors: {slot, exists, meta...}.
	## A slot is considered existing when any readable candidate (main, backup,
	## or legacy) is available; meta comes from the first readable candidate.
	var out: Array = []
	var limit := clampi(max_slots, 0, MAX_SLOT)
	for slot in range(MIN_SLOT, limit + 1):
		var meta := read_meta(slot)
		var exists := not meta.is_empty()
		# Also treat a present-but-unreadable candidate as existing so callers can
		# surface a corrupt slot, while still preferring readable meta.
		if not exists:
			for path in _candidate_paths(slot):
				if FileAccess.file_exists(path):
					exists = true
					break
		out.append({"slot": slot, "exists": exists, "meta": meta})
	return out


static func delete_slot(slot: int) -> void:
	if not _valid_slot(slot):
		return
	for path in _candidate_paths(slot):
		_safe_remove(path)
	_safe_remove(_tmp_path(slot))
