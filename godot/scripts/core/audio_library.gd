extends RefCounted
## Runtime audio asset bank. Loads the bundled 44.1 kHz stereo procedural WAV
## pack directly from res://assets/audio/ (no editor import cache needed) and
## falls back to the original in-code AudioSynth generator if an asset is
## missing, so the game always makes sound.

const AudioSynth = preload("res://scripts/core/audio_synth.gd")

const DIR := "res://assets/audio/"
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
	"ambience": "crowd", "chant": "crowd", "goal": "cheer", "goal_home": "cheer", "boo": "crowd",
	"tension": "crowd", "miss": "crowd", "rain": "crowd", "theme": "crowd",
	"whistle": "whistle", "whistle_long": "whistle", "match_start": "whistle",
	"kick": "kick", "net": "kick", "post": "kick", "save": "kick",
	"card": "whistle", "substitution": "whistle", "halftime_sting": "cheer",
	"victory": "cheer", "notification": "whistle", "click": "whistle", "hover": "whistle", "back": "whistle",
}
const ALIASES := {
	"crowd": "ambience", "cheer": "goal", "whistle_short": "whistle",
	"full_time": "whistle_long", "half_time": "halftime_sting", "foul": "whistle",
	"ball_kick": "kick", "swish": "net", "menu": "theme", "music": "theme",
	"goal_away": "goal", "keeper_save": "save", "yellow_card": "card", "red_card": "card",
	"sub": "substitution", "ui_back": "back",
}

static var _cache := {}


static func canonical(kind: String) -> String:
	return str(ALIASES.get(kind, kind))


static func has_asset(kind: String) -> bool:
	var k := canonical(kind)
	return FILES.has(k) and FileAccess.file_exists(DIR + str(FILES[k]))


static func stream(kind: String) -> AudioStream:
	## Returns a cached AudioStreamWAV/AudioStream for the requested cue.
	var k := canonical(kind)
	if _cache.has(k):
		return _cache[k]
	var st: AudioStream = null
	if FILES.has(k):
		var path: String = DIR + str(FILES[k])
		if FileAccess.file_exists(path):
			var wav: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
			if wav != null:
				if LOOPS.has(k):
					wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
					wav.loop_begin = 0
					wav.loop_end = int(round(wav.get_length() * float(wav.mix_rate)))
				st = wav
	if st == null:
		st = AudioSynth.stream_for(str(LEGACY.get(k, "crowd")), LOOPS.has(k))
	_cache[k] = st
	return st


static func is_loaded(kind: String) -> bool:
	return _cache.has(canonical(kind))
