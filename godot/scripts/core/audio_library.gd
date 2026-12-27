extends RefCounted
## Runtime audio asset bank. Loads the bundled 44.1 kHz stereo procedural WAV
## pack directly from res://assets/audio/ (no editor import cache needed) and
## falls back to the original in-code AudioSynth generator if an asset is
## missing, so the game always makes sound.

const AudioSynth = preload("res://scripts/core/audio_synth.gd")

const DIR := "res://assets/audio/"
const DEFAULT_BUS := "Master"
const FILES := {
	"ambience": "stadium_ambience.wav",
	"chant": "crowd_chant.wav",
	"goal": "crowd_goal.wav",
	"goal_home": "crowd_goal_home.wav",
	"boo": "crowd_boo.wav",
	"tension": "crowd_tension.wav",
	"miss": "crowd_miss.wav",
	"rain": "rain_loop.wav",
	"theme": "menu_theme.wav",
	"whistle": "whistle_short.wav",
	"whistle_long": "whistle_long.wav",
	"match_start": "match_start.wav",
	"kick": "ball_kick.wav",
	"net": "net_swish.wav",
	"post": "post_hit.wav",
	"save": "save.wav",
	"card": "card_whistle.wav",
	"substitution": "substitution.wav",
	"halftime_sting": "halftime_sting.wav",
	"victory": "victory_sting.wav",
	"notification": "notification.wav",
	"click": "ui_click.wav",
	"hover": "ui_hover.wav",
	"back": "ui_back.wav",
}
const LOOPS := ["ambience", "chant", "rain", "theme", "tension"]
const LEGACY := {
	"ambience": "crowd", "chant": "chant", "goal": "cheer", "goal_home": "goal_home", "boo": "boo",
	"tension": "tension", "miss": "miss", "rain": "rain", "theme": "theme",
	"whistle": "whistle", "whistle_long": "whistle_long", "match_start": "match_start",
	"kick": "kick", "net": "net", "post": "post", "save": "save",
	"card": "card", "substitution": "substitution", "halftime_sting": "halftime_sting",
	"victory": "victory", "notification": "notification", "click": "click", "hover": "hover", "back": "back",
}
const ALIASES := {
	"crowd": "ambience", "cheer": "goal", "whistle_short": "whistle",
	"full_time": "whistle_long", "half_time": "halftime_sting", "foul": "whistle",
	"ball_kick": "kick", "swish": "net", "menu": "theme", "music": "theme",
	"goal_away": "goal", "keeper_save": "save", "yellow_card": "card", "red_card": "card",
	"sub": "substitution", "ui_back": "back", "start": "match_start", "stadium": "ambience",
	"ref_whistle": "whistle", "end_whistle": "whistle_long", "woodwork": "post",
}

static var _cache := {}
static var _missing_logged := {}


static func canonical(kind: String) -> String:
	var k := str(kind).strip_edges().to_lower()
	if k == "":
		return ""
	return str(ALIASES.get(k, k))


static func has_asset(kind: String) -> bool:
	var k := canonical(kind)
	if k == "" or not FILES.has(k):
		return false
	var path := _path_for(k)
	return path != "" and FileAccess.file_exists(path)


static func stream(kind: String) -> AudioStream:
	## Returns a cached AudioStreamWAV/AudioStream for the requested cue.
	## Never throws; falls back to procedural synth when an asset is missing or invalid.
	var k := canonical(kind)
	if k == "":
		return _synth_fallback("click")
	if _cache.has(k):
		var cached = _cache[k]
		if cached is AudioStream and is_instance_valid(cached):
			return cached
		_cache.erase(k)
	var st: AudioStream = _load_asset(k)
	if st == null:
		st = _synth_fallback(k)
	if st != null:
		_cache[k] = st
	return st


static func is_loaded(kind: String) -> bool:
	var k := canonical(kind)
	return k != "" and _cache.has(k) and _cache[k] is AudioStream and is_instance_valid(_cache[k])


static func clear_cache() -> void:
	## Clears cached streams so the next request reloads from disk/synth.
	_cache.clear()
	_missing_logged.clear()


static func resolve_bus(bus: String = DEFAULT_BUS) -> String:
	## Returns a valid audio bus name, falling back to Master when missing.
	var wanted := str(bus).strip_edges()
	if wanted == "":
		wanted = DEFAULT_BUS
	# AudioServer is available in runtime/editor; guard for missing/unknown buses.
	var idx := AudioServer.get_bus_index(wanted)
	if idx >= 0:
		return AudioServer.get_bus_name(idx)
	var master_idx := AudioServer.get_bus_index(DEFAULT_BUS)
	if master_idx >= 0:
		return AudioServer.get_bus_name(master_idx)
	# Last-resort: keep requested name (or Master) so assignment is deterministic.
	return wanted if wanted != "" else DEFAULT_BUS


static func configure_player(player: AudioStreamPlayer, kind: String, volume_db: float = 0.0, bus: String = DEFAULT_BUS) -> bool:
	## Safely applies a stream/bus/volume to a player. Returns true when a stream was assigned.
	if player == null or not is_instance_valid(player):
		return false
	var st := stream(kind)
	player.stream = st
	player.bus = resolve_bus(bus)
	if not is_finite(volume_db):
		volume_db = 0.0
	player.volume_db = clampf(volume_db, -80.0, 24.0)
	return st != null


static func is_muted_linear(volume_linear: float, epsilon: float = 0.0001) -> bool:
	## True when a linear volume should be treated as silent/invalid.
	return (not is_finite(volume_linear)) or volume_linear <= maxf(epsilon, 0.0)


static func is_silent_db(volume_db: float, silence_db: float = -79.9) -> bool:
	## True when a dB value is effectively silent.
	return (not is_finite(volume_db)) or volume_db <= silence_db


static func bus_exists(bus: String) -> bool:
	var wanted := str(bus).strip_edges()
	if wanted == "":
		return false
	return AudioServer.get_bus_index(wanted) >= 0


static func volume_db_from_linear(volume_linear: float, silence_db: float = -80.0) -> float:
	## Converts a linear volume [0..1+] to dB with safe handling for zero/invalid values.
	if is_muted_linear(volume_linear):
		return silence_db
	return linear_to_db(maxf(volume_linear, 0.0001))


static func play_on(player: AudioStreamPlayer, kind: String, volume_db: float = 0.0, bus: String = DEFAULT_BUS, restart: bool = true) -> bool:
	## Configures and plays a cue on an existing player. Returns true when playback started.
	if not configure_player(player, kind, volume_db, bus):
		return false
	if player.stream == null:
		return false
	if restart and player.playing:
		player.stop()
	player.play()
	return player.playing or player.stream != null


static func _path_for(kind: String) -> String:
	if not FILES.has(kind):
		return ""
	var file_name := str(FILES[kind]).strip_edges()
	if file_name == "":
		return ""
	return DIR + file_name


static func _load_asset(kind: String) -> AudioStream:
	if not FILES.has(kind):
		return null
	var path := _path_for(kind)
	if path == "" or not FileAccess.file_exists(path):
		_log_missing_once(kind, "missing asset: %s" % path)
		return null
	var wav: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
	if wav == null:
		_log_missing_once(kind, "failed to load asset: %s" % path)
		return null
	# Guard against broken/empty decoded assets.
	if wav.get_length() <= 0.0 and wav.data.is_empty():
		_log_missing_once(kind, "empty asset: %s" % path)
		return null
	if LOOPS.has(kind):
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		var mix_rate := maxi(int(wav.mix_rate), 1)
		var loop_end := int(round(wav.get_length() * float(mix_rate)))
		if loop_end <= 0 and not wav.data.is_empty():
			# PCM16 stereo/mono fallback estimate when length metadata is unavailable.
			var channels := 2 if wav.stereo else 1
			var bytes_per_frame := maxi(channels * 2, 1)
			loop_end = int(wav.data.size() / bytes_per_frame)
		wav.loop_end = maxi(loop_end, 0)
	else:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav


static func _synth_fallback(kind: String) -> AudioStream:
	var synth_kind := str(LEGACY.get(kind, kind))
	if synth_kind == "":
		synth_kind = "click"
	if AudioSynth == null:
		return null
	var st: AudioStream = AudioSynth.stream_for(synth_kind, LOOPS.has(kind))
	if st == null and synth_kind != "click":
		# Last-resort: keep API callers from receiving a silent null for UI cues.
		st = AudioSynth.stream_for("click", false)
	if st == null:
		_log_missing_once(kind, "synth fallback unavailable for: %s" % synth_kind)
	return st


static func _log_missing_once(kind: String, message: String) -> void:
	var key := "%s|%s" % [kind, message]
	if _missing_logged.has(key):
		return
	_missing_logged[key] = true
	push_warning("AudioLibrary: %s" % message)
