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
const MAX_SAVE_BYTES := 16 * 1024 * 1024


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


static func _file_size(path: String) -> int:
	if path == "" or not FileAccess.file_exists(path):
		return -1
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return -1
	var size := int(f.get_length())
	f.close()
	return size


static func _safe_remove(path: String) -> void:
	if path != "" and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


static func _replace_file_safely(tmp: String, dest: String) -> bool:
	## Moves tmp into dest without deleting dest until tmp is secured in place.
	## Returns true when dest exists after the operation.
	if tmp == "" or dest == "":
		return false
	if not FileAccess.file_exists(tmp):
		return FileAccess.file_exists(dest)
	var old := dest + ".old"
	# Self-heal: if a previous crash left only the recovery file behind, restore it first.
	if not FileAccess.file_exists(dest) and FileAccess.file_exists(old):
		var heal_err := DirAccess.rename_absolute(old, dest)
		if heal_err != OK:
			DirAccess.copy_absolute(old, dest)
		if FileAccess.file_exists(dest):
			_safe_remove(old)
	var rename_err := DirAccess.rename_absolute(tmp, dest)
	if rename_err == OK:
		_safe_remove(old)
		return true
	# rename-over-existing can fail on some platforms; swap via a recovery file.
	_safe_remove(old)
	if FileAccess.file_exists(dest):
		var move_old_err := DirAccess.rename_absolute(dest, old)
		if move_old_err == OK:
			var move_new_err := DirAccess.rename_absolute(tmp, dest)
			if move_new_err == OK:
				_safe_remove(old)
				return true
			# Restore previous dest so we never leave it missing.
			if FileAccess.file_exists(old) and not FileAccess.file_exists(dest):
				var restore_err := DirAccess.rename_absolute(old, dest)
				if restore_err != OK:
					DirAccess.copy_absolute(old, dest)
			# Only discard the recovery file once dest is back; never delete the only remaining copy.
			if FileAccess.file_exists(dest):
				_safe_remove(old)
				# Dest restored; avoid risky overwrite-copy after a failed swap.
				return false
			elif FileAccess.file_exists(old):
				# Last resort: leave recovery file in place rather than losing it.
				return false
		# If we couldn't move dest aside, fall back to copy without deleting dest first.
	var copy_err := DirAccess.copy_absolute(tmp, dest)
	if copy_err == OK:
		_safe_remove(tmp)
		_safe_remove(old)
		return FileAccess.file_exists(dest)
	return false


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
	if payload_bytes.is_empty() or payload_bytes.size() > MAX_SAVE_BYTES:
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
	var bak_tmp := bak + ".tmp"
	# Write to a temp file first so a crash/power loss cannot corrupt the main save.
	_safe_remove(tmp)
	_safe_remove(bak_tmp)
	_safe_remove(path + ".restore.tmp")
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_GZIP)
	if f == null:
		_safe_remove(tmp)
		return false
	f.store_var(header, false)
	f.store_buffer(payload_bytes)
	f.flush()
	f.close()
	# Verify the temp file is readable before promoting it.
	var written := _read_v2(tmp)
	if written.is_empty():
		_safe_remove(tmp)
		return false
	# Rotate backup from the last known-good main file before replacing it.
	# Never overwrite an existing good backup with a corrupt/unreadable main.
	if FileAccess.file_exists(path):
		var main_valid := not _read_file(path).is_empty()
		if main_valid:
			var bak_copy_err := DirAccess.copy_absolute(path, bak_tmp)
			if bak_copy_err == OK and not _read_file(bak_tmp).is_empty():
				var bak_promoted := _replace_file_safely(bak_tmp, bak)
				_safe_remove(bak_tmp)
				if not bak_promoted:
					# Backup rotation failed; keep going rather than blocking the save.
					pass
			else:
				_safe_remove(bak_tmp)
		# else: main is corrupt/unreadable; preserve any existing good backup.
	# Promote the verified temp file without deleting main until replacement is secured.
	var promoted := _replace_file_safely(tmp, path)
	_safe_remove(tmp)
	if promoted and not _read_file(path).is_empty():
		# Always keep a current backup copy so a later main corruption can fall back.
		var bak_sync_err := DirAccess.copy_absolute(path, bak_tmp)
		if bak_sync_err == OK and not _read_file(bak_tmp).is_empty():
			_replace_file_safely(bak_tmp, bak)
		_safe_remove(bak_tmp)
		return true
	# Promotion failed or produced an unreadable main: restore a known-good backup only when main is missing/corrupt.
	var main_now_valid := FileAccess.file_exists(path) and not _read_file(path).is_empty()
	if not main_now_valid and FileAccess.file_exists(bak) and not _read_file(bak).is_empty():
		var restore_tmp := path + ".restore.tmp"
		_safe_remove(restore_tmp)
		var restore_copy_err := DirAccess.copy_absolute(bak, restore_tmp)
		if restore_copy_err == OK and not _read_file(restore_tmp).is_empty():
			var restored := _replace_file_safely(restore_tmp, path)
			_safe_remove(restore_tmp)
			if not restored or _read_file(path).is_empty():
				# Best-effort direct copy if safe replace couldn't place it.
				if not FileAccess.file_exists(path):
					DirAccess.copy_absolute(bak, path)
		else:
			_safe_remove(restore_tmp)
	# The new save did not land; report failure (an older valid main may still be intact).
	return false


static func _read_v2(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var disk_size := _file_size(path)
	if disk_size <= 0 or disk_size > MAX_SAVE_BYTES:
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
	var version := int(header.get("version", VERSION))
	if version != VERSION:
		f.close()
		return {}
	var payload_bytes := PackedByteArray()
	while not f.eof_reached():
		var chunk := f.get_buffer(65536)
		if chunk.size() > 0:
			payload_bytes.append_array(chunk)
		if payload_bytes.size() > MAX_SAVE_BYTES:
			f.close()
			return {}
		if chunk.is_empty():
			break
	f.close()
	if payload_bytes.is_empty():
		return {}
	var expected_checksum := str(header.get("checksum", ""))
	if expected_checksum == "" or _sha256_hex(payload_bytes) != expected_checksum:
		return {}
	var data = bytes_to_var(payload_bytes)
	if typeof(data) != TYPE_DICTIONARY or (data as Dictionary).is_empty():
		return {}
	return {"header": header, "data": data}


static func _read_legacy(path: String) -> Dictionary:
	## v1 format: JSON header line + JSON payload line (uncompressed).
	if not FileAccess.file_exists(path):
		return {}
	var disk_size := _file_size(path)
	if disk_size <= 0 or disk_size > MAX_SAVE_BYTES:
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
	if typeof(data) != TYPE_DICTIONARY or (data as Dictionary).is_empty():
		return {}
	return {"header": header, "data": data}


static func _read_file(path: String) -> Dictionary:
	## Returns {"header": Dictionary, "data": Dictionary} or {} if invalid.
	if path == "" or not FileAccess.file_exists(path):
		return {}
	if path.ends_with(".sav"):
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
	# Include .old as last-resort recovery for interrupted swap/crash scenarios.
	return [slot_path(slot), backup_path(slot), legacy, legacy.replace(".json", ".bak.json"), slot_path(slot) + ".old"]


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
	var out: Array = []
	var limit := clampi(max_slots, 0, MAX_SLOT)
	for slot in range(MIN_SLOT, limit + 1):
		var meta := read_meta(slot)
		var exists := not meta.is_empty()
		if not exists:
			# Fall back to checking if any save/backup file exists for this slot.
			exists = FileAccess.file_exists(slot_path(slot)) or FileAccess.file_exists(backup_path(slot))
		out.append({"slot": slot, "exists": exists, "meta": meta})
	return out


static func delete_slot(slot: int) -> void:
	if not _valid_slot(slot):
		return
	for path in _candidate_paths(slot):
		_safe_remove(path)
	_safe_remove(_tmp_path(slot))
	_safe_remove(slot_path(slot) + ".old")
	_safe_remove(backup_path(slot) + ".tmp")
	_safe_remove(backup_path(slot) + ".old")
	_safe_remove(slot_path(slot) + ".restore.tmp")
