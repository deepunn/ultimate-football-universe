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
	"ambience": "crowd", "chant": "crowd", "goal": "cheer", "goal_home": "cheer", "boo": "boo",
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
					var loop_end := int(round(wav.get_length() * float(maxi(wav.mix_rate, 1))))
					wav.loop_end = maxi(loop_end, 0)
				else:
					wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
				st = wav
	if st == null:
		var synth_kind := str(LEGACY.get(k, k))
		st = AudioSynth.stream_for(synth_kind, LOOPS.has(k))
	_cache[k] = st
	return st


static func is_loaded(kind: String) -> bool:
	return _cache.has(canonical(kind))
