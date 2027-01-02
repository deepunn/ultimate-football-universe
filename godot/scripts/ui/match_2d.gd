extends Control
## Professional 2D match presentation: a top-down broadcast pitch drawn from
## the positional simulation timeline. Players are drawn as small figures with
## kit colours, shirt numbers, skin tone, run cycles and a possession ring; the
## ball follows the recorded physical trajectory with height and shadow.

signal finished
signal halted
signal event_applied(ev: Dictionary)

const UI = preload("res://scripts/ui/ui.gd")
const Commentary = preload("res://scripts/core/commentary.gd")
const PlayerRealism = preload("res://scripts/core/player_realism.gd")

const PITCH_L := 105.0
const PITCH_W := 68.0
const HALF_L := 52.5
const HALF_W := 34.0
const REAL_MATCH_SECONDS := 5400.0  # a full 90 minutes at 1x (real-time clock)
const ACTION_PASS := 0.30
const ACTION_SHOT := 0.55
const ACTION_DIVE := 0.62
const ACTION_HEADER := 0.50
const ACTION_TACKLE := 0.48
const ACTION_INTERCEPT := 0.40
const ACTION_CONTROL := 0.34
const ACTION_TURN := 0.36

const SKIN_TONES := [Color("F1C7A3"), Color("E0AC7E"), Color("C68863"), Color("8D5524"), Color("5C3317"), Color("F5D0B0")]
const HAIR_TONES := [Color("1B1410"), Color("2C1E12"), Color("4A2E17"), Color("7A5127"), Color("C9A45C"), Color("101010"), Color("5B3A1E")]
const CAMERA_MODES := ["broadcast", "full", "tactical", "ball", "free", "important"]
const TEX_GRASS := "res://assets/textures/pitch_grass_albedo.png"
const TEX_CROWD := "res://assets/textures/crowd_stands.png"
const TEX_GLOW := "res://assets/textures/glow.png"
const TEX_VIGNETTE := "res://assets/textures/vignette.png"

var _world
var _result: Dictionary
var _events: Array = []
var _event_index := 0
var _minute := 0.0
var _speed_mult := 1.0
var _speed := 90.0 / REAL_MATCH_SECONDS
var _time := 0.0
var _finished := false
var _pause_at := -1.0
var _paused := false
var _halted_sent := false
var reduced_motion := false

# Replay of the last goal
var _last_goal_minute := -1.0
var _replay_active := false
var _replay_until := 0.0
var _replay_return_minute := 0.0
var _replay_return_speed := 0.0
var _replay_return_speed_mult := 1.0
var _replay_pending := 0.0
var _home_goals := 0
var _away_goals := 0

# Timeline
var _tl_players := PackedFloat32Array()
var _tl_ball := PackedFloat32Array()
var _tl_record := 5
var _tl_frames := 0
var _tl_ball_frames := 0
var _home_lineup: Array = []
var _away_lineup: Array = []
var _captain_home := -1
var _captain_away := -1

# Display state
var _pos: Array = []
var _p_speed := PackedFloat32Array()
var _p_phase := PackedFloat32Array()
var _p_skin: Array = []
var _p_hair: Array = []
var _p_look: Array = []
var _p_facing: Array = []
var _p_prev_target: Array = []
var _ball := Vector3.ZERO
var _ball_speed := 0.0
var _ball_trail: Array = []
var _home_pattern := 0
var _away_pattern := 0
var _confetti: Array = []

# Textures (raw PNGs loaded at runtime, no editor import needed)
var _grass_tex: Texture2D
var _crowd_tex: Texture2D
var _glow_tex: Texture2D
var _vignette_tex: Texture2D

# Camera
var _camera_mode := "broadcast"
var _cam_center := Vector2.ZERO
var _cam_target := Vector2.ZERO
var _cam_zoom := 1.0
var _cam_zoom_target := 1.0
var _free_pan := Vector2.ZERO
var _dragging := false
var _zoom_user := 1.0
var _touch_pts := {}
var _pinch_dist := 0.0

# Colours
var _home_color := Color("1B5E3B")
var _away_color := Color("B71C1C")
var _home_alt := Color("FFFFFF")
var _away_alt := Color("111111")
var _home_gk := Color("F9A825")
var _away_gk := Color("00ACC1")

# Ad ring cache (rebuilt when teams/result change)
var _ad_colors: Array = []
var _ad_words: Array = []

# Events / presentation
var last_event_text := "Kick-off"
var last_event_minute := 0
var last_event_team := ""
var _scorer_idx := -1
var _celebrate := 0.0
var _goal_flash := 0.0
var _shake := 0.0
var _scorer_name := ""
var _carrier_idx := -1

# Presentation actions / key-event overlays
var _action_kind := ""
var _action_idx := -1
var _action_time := 0.0
var _action_total := 0.3
var _action_dir := 1.0
var _ctx_cool := 0.0
var _frustration_idx := -1
var _frustration_time := 0.0
var _toast_text := ""
var _toast_sub := ""
var _toast_time := 0.0
var _toast_total := 2.2
var _toast_col := Color.WHITE
var _important_time := 0.0
var _last_mover_idx := -1
var _last_carrier_idx := -1

var _font: Font
var _scale := 10.0
var _origin := Vector2.ZERO
var _teto_easter_egg := false


func setup(world, result: Dictionary) -> void:
	_world = world
	_result = result
	_font = UI.bold_font()
	_load_textures()
	_home_color = Color("1B5E3B")
	_away_color = Color("B71C1C")
	_home_alt = Color("FFFFFF")
	_away_alt = Color("111111")
	var home = world.clubs.get(result.get("home_id", "")) if world != null else null
	var away = world.clubs.get(result.get("away_id", "")) if world != null else null
	# Kasane Teto Easter egg: a fan in a fixed tribune seat with a banner when
	# Fenerbahçe play. Purely presentational and never changes match state.
	_teto_easter_egg = _is_fenerbahce_club(home) or _is_fenerbahce_club(away)
	if home != null:
		_home_color = _hex(home.primary_color, _home_color)
		_home_alt = _hex(home.secondary_color, Color.WHITE)
	if away != null:
		_away_color = _hex(away.primary_color, _away_color)
		_away_alt = _hex(away.secondary_color, Color("111111"))
	if _color_distance(_home_color, _away_color) < 0.5:
		_away_color = _away_alt if _color_distance(_home_color, _away_alt) > 0.5 else Color("E53935")
	if _home_color.get_luminance() > 0.8:
		_home_color = _home_color.darkened(0.45)
	if _away_color.get_luminance() > 0.8:
		_away_color = _away_color.darkened(0.45)
	_home_pattern = _kit_pattern(result.get("home_id", ""))
	_away_pattern = _kit_pattern(result.get("away_id", ""))
	_pos.clear()
	_p_speed.resize(22)
	_p_phase.resize(22)
	_p_facing.clear()
	_p_prev_target.clear()
	for i in range(22):
		_pos.append(Vector2.ZERO)
		_p_speed[i] = 0.0
		_p_phase[i] = 0.0
		_p_facing.append(Vector2(0, 1) if i < 11 else Vector2(0, -1))
		_p_prev_target.append(Vector2.ZERO)
	_ball = Vector3(0, 0.11, 0)
	_ball_trail.clear()
	_confetti.clear()
	_load_result_data(result, 0.0, false)


func _initial_lineups(result: Dictionary) -> void:
	var lineups: Dictionary = result.get("lineups", {})
	var hlu: Array = lineups.get("home", [])
	var alu: Array = lineups.get("away", [])
	if not hlu.is_empty():
		_home_lineup = hlu.duplicate()
	if not alu.is_empty():
		_away_lineup = alu.duplicate()


func _load_timeline(result: Dictionary) -> void:
	var tl: Dictionary = result.get("timeline", {})
	if tl.is_empty():
		return
	_tl_players = tl.get("players", PackedFloat32Array())
	_tl_ball = tl.get("ball", PackedFloat32Array())
	_tl_record = maxi(1, int(tl.get("record_every", 5)))
	_tl_frames = _tl_players.size() / 44
	_tl_ball_frames = _tl_ball.size() / 3


func _load_result_data(result: Dictionary, cutoff: float, second_context: bool) -> void:
	## Rebuilds events/timeline/lineups and silently replays everything up to
	## `cutoff` (used at setup, second-half resume and live re-simulations).
	_result = result
	_events = result.get("events", []).duplicate(true)
	_load_timeline(result)
	_home_lineup = []
	_away_lineup = []
	_initial_lineups(result)
	_home_goals = 0
	_away_goals = 0
	_event_index = 0
	_last_goal_minute = -1.0
	last_event_minute = 0
	last_event_team = ""
	var last_ev: Dictionary = {}
	var has_half_marker: bool = false
	for ev in _events:
		if str(ev.get("type", "")) == "half":
			has_half_marker = true
			break
	var interactive_first_half: bool = bool(_result.get("interactive", false))
	var at1: int = int(_result.get("added_time_1", _result.get("halftime", {}).get("added_time", 0)))
	var ht_end: float = 45.99 if at1 > 0 else 45.0
	var in_second_half: bool = has_half_marker and (not interactive_first_half) and cutoff >= ht_end
	var apply_ht_subs: bool = in_second_half and cutoff < 46.0
	var next_index := 0
	for i in range(_events.size()):
		var ev: Dictionary = _events[i]
		var em: float = float(ev.get("minute", 0))
		if em > cutoff:
			next_index = i
			break
		next_index = i + 1
		var etype: String = str(ev.get("type", ""))
		if etype == "half":
			continue
		if etype == "sub":
			_sub_lineup_silent(ev)
		elif etype == "goal":
			if str(ev.get("team", "home")) == "home":
				_home_goals += 1
			else:
				_away_goals += 1
			_last_goal_minute = em
		last_ev = ev
	_event_index = next_index
	if apply_ht_subs:
		# Half-time substitutions are on the pitch from the restart, even
		# though their event marker sits on minute 46.
		for ev2 in _events:
			var em2: float = float(ev2.get("minute", 0))
			if em2 > 46.0:
				break
			if str(ev2.get("type", "")) == "sub" and em2 > cutoff:
				_sub_lineup_silent(ev2)
		# Avoid replaying HT subs when play crosses minute 46.
		while _event_index < _events.size():
			var evn: Dictionary = _events[_event_index]
			var emn: float = float(evn.get("minute", 0))
			if emn > 46.0:
				break
			if str(evn.get("type", "")) == "sub" and emn > cutoff:
				_event_index += 1
				continue
			break
	if not last_ev.is_empty():
		last_event_minute = int(last_ev.get("minute", 0))
		last_event_team = str(last_ev.get("team", ""))
		last_event_text = Commentary.line(last_ev, _world, str(_result.get("home_name", "Home")), str(_result.get("away_name", "Away")), _home_goals, _away_goals)
	elif in_second_half:
		last_event_text = "Second half"
	else:
		last_event_text = "Kick-off"
	_refresh_looks()
	_refresh_ad_cache()


func _sub_lineup_silent(ev: Dictionary) -> void:
	var team: String = str(ev.get("team", "home"))
	var out_id: String = str(ev.get("out", ""))
	var in_id: String = str(ev.get("player", ""))
	if out_id == "" or in_id == "":
		return
	var line: Array = _home_lineup if team == "home" else _away_lineup
	var li: int = line.find(out_id)
	if li >= 0:
		line[li] = in_id


func refresh_result(result: Dictionary, keep_minute: bool = true) -> void:
	## Live re-simulation refresh: keeps the clock/action state, rebuilds the
	## timeline and recomputes score, lineup and event cursor for the current
	## minute so nothing already shown is replayed or lost.
	_cancel_replay()
	var cutoff: float = _minute if keep_minute else 0.0
	var at1: int = int(result.get("added_time_1", _result.get("halftime", {}).get("added_time", 0)))
	var ht_end: float = 45.99 if at1 > 0 else 45.0
	_load_result_data(result, cutoff, cutoff > ht_end)
	_replay_pending = 0.0
	_celebrate = 0.0
	_goal_flash = 0.0
	_action_time = 0.0
	_action_kind = ""
	_action_idx = -1
	_action_dir = 1.0
	_ctx_cool = 0.0
	_toast_time = 0.0
	_toast_text = ""
	_toast_sub = ""
	_frustration_time = 0.0
	_frustration_idx = -1
	_important_time = 0.0
	_scorer_idx = -1
	_scorer_name = ""
	_carrier_idx = -1
	_last_carrier_idx = -1
	_last_mover_idx = -1
	_ball_trail.clear()
	_confetti.clear()
	if not keep_minute:
		_minute = 0.0
		_event_index = 0
		_home_goals = 0
		_away_goals = 0
		_last_goal_minute = -1.0
		_finished = false
		_paused = false
		_halted_sent = false
		_pause_at = -1.0
		last_event_text = "Kick-off"
		_ball = Vector3(0, 0.11, 0)
		_refresh_looks()
	queue_redraw()


func get_zoom() -> float:
	return _zoom_user


func _make_look(pid: String, idx: int) -> Dictionary:
	## Deterministic Taso-card-style identity per player id: skin tone, hair
	## style/colour, build, height, facial hair and boots stay stable across
	## matches and differ between squad members.
	var h1: int = absi(hash(pid + "|skin")) if pid != "" else (idx * 7919 + 13)
	var h2: int = absi(hash(pid + "|hair")) if pid != "" else (idx * 5077 + 5)
	var h3: int = absi(hash(pid + "|body")) if pid != "" else (idx * 3571 + 3)
	var skin: Color = SKIN_TONES[h1 % SKIN_TONES.size()]
	var hair_styles: Array = ["short", "buzz", "curly", "long", "afro", "ponytail", "short", "bald"]
	var hair_style: String = str(hair_styles[(h2 / 7) % hair_styles.size()])
	var hair_col: Color = HAIR_TONES[h2 % HAIR_TONES.size()]
	if hair_style == "bald":
		hair_col = skin.darkened(0.12)
	var builds: Array = [0.88, 0.94, 1.0, 1.0, 1.06, 1.12]
	var heights: Array = [0.94, 0.97, 1.0, 1.02, 1.05, 1.08]
	var boot_palette: Array = [Color("101418"), Color("F2F2F2"), Color("FFD54F"), Color("E53935"), Color("1E88E5"), Color("43A047")]
	return {
		"skin": skin,
		"skin_dark": skin.darkened(0.16),
		"hair_style": hair_style,
		"hair_col": hair_col,
		"build": float(builds[h3 % builds.size()]),
		"height": float(heights[(h3 / 5) % heights.size()]),
		"beard": (h1 / 11) % 5,
		"boots": boot_palette[(h2 / 13) % boot_palette.size()],
		"gloves": Color("F4F6F8"),
	}


func _rig_player_id(k: int) -> String:
	var is_home: bool = k < 11
	var ci: int = k if is_home else k - 11
	var lu: Array = _home_lineup if is_home else _away_lineup
	if ci >= 0 and ci < lu.size():
		return str(lu[ci])
	return ""


func _refresh_looks() -> void:
	## Rebuilds all 22 appearance records and team captains from current lineups.
	_p_look.clear()
	_p_skin.clear()
	_p_hair.clear()
	_captain_home = -1
	_captain_away = -1
	var home_best := -1.0
	var away_best := -1.0
	for k in range(22):
		var pid: String = _rig_player_id(k)
		var look: Dictionary = _make_look(pid, k)
		_p_look.append(look)
		_p_skin.append(look["skin"])
		_p_hair.append(look["hair_col"])
		if _world != null and _world.players.has(pid):
			var lead: float = float(_world.players[pid].leadership)
			if k < 11 and lead > home_best:
				home_best = lead
				_captain_home = k
			elif k >= 11 and lead > away_best:
				away_best = lead
				_captain_away = k


func _load_tex(path: String, max_w: int = 0, mipmaps: bool = false) -> Texture2D:
	## Loads a raw PNG straight from disk (works without the import cache and
	## in exported builds where assets/* are packed verbatim).
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load(path) != OK or img.is_empty():
		return null
	if max_w > 0 and img.get_width() > max_w:
		var ratio: float = float(max_w) / float(img.get_width())
		img.resize(max_w, int(round(float(img.get_height()) * ratio)), Image.INTERPOLATE_LANCZOS)
	if mipmaps:
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _load_textures() -> void:
	if _grass_tex == null:
		_grass_tex = _load_tex(TEX_GRASS, 1024, true)
	if _crowd_tex == null:
		_crowd_tex = _load_tex(TEX_CROWD, 1024, true)
	if _glow_tex == null:
		_glow_tex = _load_tex(TEX_GLOW, 256)
	if _vignette_tex == null:
		_vignette_tex = _load_tex(TEX_VIGNETTE, 512)


func _kit_pattern(club_id: String) -> int:
	## Deterministic kit style per club: 0 classic yoke, 1 stripes, 2 sash.
	if _world == null:
		return 0
	var c = _world.clubs.get(club_id)
	if c == null:
		return 0
	var h: int = absi((str(c.name) + str(c.id)).hash())
	return h % 3


func _hex(hex: String, fallback: Color) -> Color:
	if hex.is_valid_html_color():
		return Color(hex)
	return fallback


func _color_distance(a: Color, b: Color) -> float:
	return sqrt(pow(a.r - b.r, 2.0) + pow(a.g - b.g, 2.0) + pow(a.b - b.b, 2.0))


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_cam_center = Vector2.ZERO


func set_camera_mode(mode: String) -> void:
	if CAMERA_MODES.has(mode):
		_camera_mode = mode
		if mode == "free":
			_free_pan = _cam_center


func cycle_camera_mode() -> String:
	var i := CAMERA_MODES.find(_camera_mode)
	_camera_mode = CAMERA_MODES[(i + 1) % CAMERA_MODES.size()]
	if _camera_mode == "free":
		_free_pan = _cam_center
	return _camera_mode


func camera_mode() -> String:
	return _camera_mode


func set_speed(mult: float) -> void:
	_speed_mult = clampf(mult, 0.0, 20.0)


func get_speed() -> float:
	return _speed_mult


func toggle_pause() -> void:
	_speed_mult = 0.0 if _speed_mult > 0.01 else 1.0


func is_paused() -> bool:
	return _speed_mult <= 0.01


# ------------------------------------------------------------------ loop

func _process(delta: float) -> void:
	if _finished or _paused or _result.is_empty():
		return
	_time += delta
	var cam_before := _cam_center
	var zoom_before := _cam_zoom
	_update_confetti(delta)
	_update_camera(delta)
	_update_presentation(delta)
	if _replay_active:
		_minute = minf(_replay_until, _minute + delta * _speed * _speed_mult)
		_sample_timeline(delta)
		queue_redraw()
		if _minute >= _replay_until:
			_replay_active = false
			_minute = _replay_return_minute
			_speed = _replay_return_speed
			_speed_mult = _replay_return_speed_mult
		return
	var advancing := _speed_mult > 0.01
	if not advancing:
		# User-paused (speed 0): keep transient visuals alive without advancing match time.
		if _replay_pending > 0.0:
			_replay_pending = maxf(0.0, _replay_pending - delta)
			if _replay_pending == 0.0 and has_replay():
				replay_last_goal()
		var camera_moving := cam_before.distance_squared_to(_cam_center) > 0.0001 or absf(zoom_before - _cam_zoom) > 0.0001
		var anim_active := not _confetti.is_empty() or _goal_flash > 0.0 or _toast_time > 0.0 or _celebrate > 0.0 or _frustration_time > 0.0 or _action_time > 0.0 or _important_time > 0.0 or _ctx_cool > 0.0 or _replay_active
		if anim_active or camera_moving:
			queue_redraw()
		return
	var at2: int = int(_result.get("added_time_2", _result.get("added_time", 0)))
	var max_minute: float = 90.99 if at2 > 0 else 90.0
	if _pause_at > 0.0 and _pause_at < 90.0:
		max_minute = _pause_at
	_minute = minf(max_minute, _minute + delta * _speed * _speed_mult)
	if _pause_at > 0.0 and _minute >= _pause_at:
		_minute = _pause_at
	while _event_index < _events.size() and float(_events[_event_index]["minute"]) <= _minute:
		_apply_event(_events[_event_index])
		_event_index += 1
	if _replay_pending > 0.0:
		_replay_pending = maxf(0.0, _replay_pending - delta)
		if _replay_pending == 0.0 and has_replay():
			replay_last_goal()
	_sample_timeline(delta)
	queue_redraw()
	if _pause_at > 0.0 and _minute >= _pause_at:
		_paused = true
		if not _halted_sent:
			_halted_sent = true
			halted.emit()
		return
	var end_limit: float = 90.99 if at2 > 0 else 90.0
	if _minute >= end_limit and _event_index >= _events.size():
		_minute = end_limit
		_finished = true
		last_event_text = "Full time"
		last_event_minute = 90
		finished.emit()


func _start_action(kind: String, idx: int, duration: float, dir: float = 1.0) -> void:
	if idx < 0 or idx >= 22:
		return
	_action_kind = kind
	_action_idx = idx
	_action_time = duration
	_action_total = maxf(duration, 0.05)
	_action_dir = dir


func _show_toast(text: String, sub: String, col: Color, duration: float = 2.2) -> void:
	_toast_text = text
	_toast_sub = sub
	_toast_col = col
	_toast_time = duration
	_toast_total = maxf(duration, 0.1)


func _update_presentation(delta: float) -> void:
	if _action_time > 0.0:
		_action_time = maxf(0.0, _action_time - delta)
		if _action_time == 0.0:
			_action_kind = ""
			_action_idx = -1
	if _celebrate > 0.0:
		_celebrate = maxf(0.0, _celebrate - delta)
	if _goal_flash > 0.0:
		_goal_flash = maxf(0.0, _goal_flash - delta)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 3.0)
	if _frustration_time > 0.0:
		_frustration_time = maxf(0.0, _frustration_time - delta)
	if _toast_time > 0.0:
		_toast_time = maxf(0.0, _toast_time - delta)
	if _important_time > 0.0:
		_important_time = maxf(0.0, _important_time - delta)
	if _ctx_cool > 0.0:
		_ctx_cool = maxf(0.0, _ctx_cool - delta)


func _apply_event(ev: Dictionary) -> void:
	var team: String = str(ev.get("team", "home"))
	var etype: String = str(ev.get("type", ""))
	last_event_minute = int(ev.get("minute", 0))
	last_event_team = team
	var pname := ""
	if _world != null:
		var p = _world.players.get(ev.get("player", ""))
		if p != null:
			pname = p.short_name()
	var rig: int = _rig_index_for(str(ev.get("player", "")), team)
	var team_col: Color = _home_color if team == "home" else _away_color
	var team_accent: Color = team_col.lightened(0.30)
	var dir: float = 1.0
	if rig >= 0:
		var gk_pos: Vector2 = _pos[rig]
		if absf(_ball.z - gk_pos.y) > 0.4:
			dir = 1.0 if _ball.z > gk_pos.y else -1.0
	match etype:
		"goal":
			if team == "home":
				_home_goals += 1
			else:
				_away_goals += 1
			_last_goal_minute = float(last_event_minute)
			_replay_pending = 0.0 if reduced_motion else 3.0
			_celebrate = 2.8
			_goal_flash = 0.0 if reduced_motion else 2.2
			_shake = 0.0 if reduced_motion else 1.0
			_scorer_name = pname
			_scorer_idx = rig
			_spawn_confetti(team)
			_start_action("shot", rig, ACTION_SHOT, dir)
			_important_time = 4.0
		"penalty":
			_start_action("shot", rig, ACTION_SHOT, dir)
			_important_time = 3.2
			_show_toast("PENALTY!", pname, Color("FFD54F"), 2.2)
		"save":
			_start_action("dive", rig, ACTION_DIVE, dir)
			_important_time = 2.8
			var save_big: bool = float(ev.get("xg", 0.0)) >= 0.22
			_show_toast("SAVE!", ("KEY CHANCE · " + pname) if save_big else pname, Color("7FD8FF"), 1.9)
		"miss":
			_start_action("shot", rig, ACTION_SHOT, dir)
			if rig >= 0:
				_frustration_idx = rig
				_frustration_time = 2.0
			_important_time = 1.8
			var miss_big: bool = float(ev.get("xg", 0.0)) >= 0.22
			_show_toast("OFF TARGET", ("KEY CHANCE · " + pname) if miss_big else pname, Color("F0B45A"), 1.5)
		"pass":
			_start_action("pass", rig, ACTION_PASS, dir)
		"offside":
			_start_action("frustration", rig, ACTION_CONTROL, dir)
			_show_toast("OFFSIDE", pname, Color("F0B45A"), 1.4)
		"corner":
			_start_action("pass", rig, ACTION_PASS, dir)
		"freekick":
			_start_action("pass", rig, ACTION_PASS, dir)
		"yellow":
			_start_action("tackle", rig, ACTION_TACKLE, dir)
			_show_toast("YELLOW CARD", pname, Color("FFD54F"), 1.6)
		"red":
			_start_action("tackle", rig, ACTION_TACKLE, dir)
			_important_time = 2.4
			_show_toast("RED CARD", pname, Color("EF5350"), 2.2)
		"injury":
			if rig >= 0:
				_frustration_idx = rig
				_frustration_time = 2.4
			_show_toast("INJURY", pname, Color("F0B45A"), 1.8)
		"sub":
			var out_id := str(ev.get("out", ""))
			var in_id := str(ev.get("player", ""))
			var line: Array = _home_lineup if team == "home" else _away_lineup
			var li := line.find(out_id)
			if li >= 0 and in_id != "":
				line[li] = in_id
			_refresh_looks()
			_start_action("walk", rig, ACTION_CONTROL, dir)
			var out_name := out_id
			if _world != null:
				var outp = _world.players.get(out_id)
				if outp != null:
					out_name = outp.short_name()
			_show_toast("SUBSTITUTION", "%s  ▶  %s" % [pname, out_name], team_accent, 1.6)
		"talk":
			_show_toast("TEAM TALK", "", team_accent, 1.4)
	last_event_text = Commentary.line(ev, _world, str(_result.get("home_name", "Home")), str(_result.get("away_name", "Away")), _home_goals, _away_goals)
	event_applied.emit(ev)


func _rig_index_for(player_id: String, team: String) -> int:
	if player_id == "":
		return -1
	if team == "home":
		return _home_lineup.find(player_id)
	return 11 + _away_lineup.find(player_id)


func _minute_to_tick(m: float) -> float:
	# Map display minute to the actual timeline tick index. Stoppage time is
	# simulated as extra ticks but displayed in a compressed 45-46 / 90-91 window.
	var at1: int = int(_result.get("added_time_1", _result.get("added_time", _result.get("halftime", {}).get("added_time", 0))))
	var at2: int = int(_result.get("added_time_2", 0))
	var r1_total: float = float(2700 + at1 * 60)
	if m <= 45.0:
		return clampf(m * 60.0, 0.0, 2700.0)
	if at1 > 0 and m < 46.0:
		return 2700.0 + clampf((m - 45.0) / 0.99, 0.0, 1.0) * float(at1 * 60)
	# Second half: r2 starts at timeline index r1_total; r2 minute_offset was 45.
	var m2: float = maxf(m, 45.0)
	if at2 > 0 and m2 > 90.0:
		return r1_total + 2700.0 + clampf((m2 - 90.0) / 0.99, 0.0, 1.0) * float(at2 * 60)
	return r1_total + clampf((m2 - 45.0) * 60.0, 0.0, 2700.0)


func _sample_timeline(delta: float) -> void:
	if _tl_frames <= 0:
		return
	var tick: float = _minute_to_tick(_minute)
	var fi: float = tick / float(_tl_record)
	var i0: int = clampi(int(floor(fi)), 0, _tl_frames - 1)
	var i1: int = mini(i0 + 1, _tl_frames - 1)
	var t: float = clampf(fi - float(i0), 0.0, 1.0)
	var smooth: float = clampf(delta * 10.0, 0.0, 1.0)
	var ball_flat := Vector2(_ball.x, _ball.z)
	for k in range(22):
		var o0: int = (i0 * 22 + k) * 2
		var o1: int = (i1 * 22 + k) * 2
		var a := Vector2(_tl_players[o0], _tl_players[o0 + 1])
		var b := Vector2(_tl_players[o1], _tl_players[o1 + 1])
		var target: Vector2 = a.lerp(b, t)
		_p_speed[k] = lerpf(_p_speed[k], clampf(a.distance_to(b) / float(_tl_record), 0.0, 10.0), smooth)
		_pos[k] = (_pos[k] as Vector2).lerp(target, smooth)
		var prev: Vector2 = _p_prev_target[k]
		var moved: Vector2 = target - prev
		_p_prev_target[k] = target
		var facing: Vector2 = _p_facing[k]
		if moved.length() > 0.003:
			var nf: Vector2 = moved.normalized()
			var old_f: Vector2 = facing
			if old_f.dot(nf) < -0.25 and _p_speed[k] > 1.1 and _ctx_cool <= 0.0 and _action_time <= 0.0 and k != _carrier_idx:
				_start_action("turn", k, ACTION_TURN, 1.0 if nf.y >= 0.0 else -1.0)
				_ctx_cool = 0.45
			facing = facing.lerp(nf, clampf(delta * 5.0, 0.0, 1.0))
			if facing.length() > 0.01:
				facing = facing.normalized()
		elif _p_speed[k] < 0.45 and target.distance_to(ball_flat) < 6.0:
			var to_ball: Vector2 = ball_flat - target
			if to_ball.length() > 0.35:
				facing = facing.lerp(to_ball.normalized(), clampf(delta * 4.0, 0.0, 1.0))
		_p_facing[k] = facing
		_p_phase[k] += delta * (2.2 + _p_speed[k] * 2.6)
	var bi: int = clampi(int(tick), 0, _tl_ball_frames - 1)
	var bj: int = mini(bi + 1, _tl_ball_frames - 1)
	var bt: float = clampf(tick - float(bi), 0.0, 1.0)
	var bp0 := Vector3(_tl_ball[bi * 3], _tl_ball[bi * 3 + 1], _tl_ball[bi * 3 + 2])
	var bp1 := Vector3(_tl_ball[bj * 3], _tl_ball[bj * 3 + 1], _tl_ball[bj * 3 + 2])
	var target_ball: Vector3 = bp0.lerp(bp1, bt)
	_ball = _ball.lerp(target_ball, smooth)
	_ball_speed = lerpf(_ball_speed, bp0.distance_to(bp1), smooth)
	if _ball_trail.is_empty() or (_ball_trail[_ball_trail.size() - 1] as Vector3).distance_to(_ball) > 0.22:
		if _ball_speed > 0.06 or _ball.y > 0.35:
			_ball_trail.append(_ball)
			if _ball_trail.size() > 10:
				_ball_trail.pop_front()
	elif _ball_speed < 0.02 and _ball_trail.size() > 0:
		_ball_trail.pop_front()
	_carrier_idx = -1
	var best := 1.6
	var ball2 := Vector2(_ball.x, _ball.z)
	for k in range(22):
		var d: float = (_pos[k] as Vector2).distance_to(ball2)
		if d < best:
			best = d
			_carrier_idx = k
	if _carrier_idx != _last_carrier_idx:
		if _carrier_idx >= 0 and _last_carrier_idx >= 0 and _action_time <= 0.0 and _ctx_cool <= 0.0:
			var prev_side_home: bool = _last_carrier_idx < 11
			var new_side_home: bool = _carrier_idx < 11
			if prev_side_home != new_side_home:
				_start_action("intercept", _carrier_idx, ACTION_INTERCEPT, 1.0 if (_pos[_carrier_idx] as Vector2).y >= (_pos[_last_carrier_idx] as Vector2).y else -1.0)
			else:
				_start_action("control", _carrier_idx, ACTION_CONTROL, 1.0)
			_ctx_cool = 0.42
		_last_carrier_idx = _carrier_idx
	_update_actions(delta, ball2)


func _update_actions(delta: float, ball2: Vector2) -> void:
	if _action_time > 0.0 or _ctx_cool > 0.0 or _celebrate > 0.0:
		return
	if _ball.y > 0.85 and _ball_speed > 0.05:
		var nearest := -1
		var nd := 2.4
		for k in range(22):
			var d: float = (_pos[k] as Vector2).distance_to(ball2)
			if d < nd:
				nd = d
				nearest = k
		if nearest >= 0:
			var p: Vector2 = _pos[nearest]
			_start_action("header", nearest, ACTION_HEADER, 1.0 if ball2.y >= p.y else -1.0)
			_ctx_cool = 1.1
			return
	if _carrier_idx >= 0 and _ball_speed < 0.9:
		var carrier_pos: Vector2 = _pos[_carrier_idx]
		var nearest_opp := -1
		var od := 1.25
		for k in range(22):
			if (_carrier_idx < 11) == (k < 11):
				continue
			var d2: float = (_pos[k] as Vector2).distance_to(carrier_pos)
			if d2 < od:
				od = d2
				nearest_opp = k
		if nearest_opp >= 0 and _p_speed[_carrier_idx] > 0.8:
			var cpos: Vector2 = _pos[_carrier_idx]
			var opos: Vector2 = _pos[nearest_opp]
			_start_action("tackle", nearest_opp, ACTION_TACKLE, 1.0 if cpos.y >= opos.y else -1.0)
			_ctx_cool = 1.25


func _view_margin() -> float:
	## The full/tactical camera leaves room for the stadium bowl; the follow
	## cameras pull closer to the turf.
	return 56.0 if _camera_mode == "full" or _camera_mode == "tactical" else 24.0


func _update_camera(delta: float) -> void:
	var zoom_target := 1.0
	var focus := Vector2.ZERO
	match _camera_mode:
		"broadcast":
			zoom_target = 1.12
			focus = Vector2(_ball.x * 0.72, _ball.z * 0.72)
			if _important_time > 0.0:
				zoom_target = 1.58
				focus = Vector2(_ball.x, _ball.z)
		"full", "tactical":
			zoom_target = 1.0 if _camera_mode == "full" else 1.05
			focus = Vector2.ZERO
		"ball":
			zoom_target = 2.2
			focus = Vector2(_ball.x, _ball.z)
		"free":
			zoom_target = 1.8
			focus = _free_pan
		"important":
			zoom_target = 2.0 if _important_time > 0.0 else 1.7
			focus = Vector2(_ball.x, _ball.z)
		_:
			zoom_target = 1.12
			focus = Vector2(_ball.x * 0.72, _ball.z * 0.72)
	zoom_target = clampf(zoom_target * _zoom_user, 0.65, 3.6)
	_cam_target = focus
	# Clamp so the pitch never leaves the viewport.
	var margin := _view_margin()
	var avail := size - Vector2(margin * 2.0, margin * 2.0)
	var fit_margin := 24.0
	var fit_avail := size - Vector2(fit_margin * 2.0, fit_margin * 2.0)
	var base: float = minf(fit_avail.x / PITCH_L, fit_avail.y / PITCH_W)
	var scale: float = base * zoom_target
	if zoom_target <= 1.06:
		base = minf(avail.x / PITCH_L, avail.y / PITCH_W)
		scale = base * zoom_target
	var half_view := size * 0.5 / maxf(scale, 0.01)
	var max_c := Vector2(maxf(0.0, HALF_W - half_view.x), maxf(0.0, HALF_L - half_view.y))
	_cam_target.x = clampf(_cam_target.x, -max_c.x, max_c.x)
	_cam_target.y = clampf(_cam_target.y, -max_c.y, max_c.y)
	_cam_zoom = lerpf(_cam_zoom, zoom_target, clampf(delta * 2.6, 0.0, 1.0))
	var follow: float = 4.6 if _important_time > 0.0 or _camera_mode == "ball" or _camera_mode == "important" else 3.0
	_cam_center = _cam_center.lerp(_cam_target, clampf(delta * follow, 0.0, 1.0))


# ------------------------------------------------------------------ input (zoom + touch pan)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_user = clampf(_zoom_user * 1.1, 0.65, 2.4)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_user = clampf(_zoom_user / 1.1, 0.65, 2.4)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			if _dragging and _camera_mode == "free":
				_free_pan = _cam_center
	elif event is InputEventMouseMotion and _dragging and _camera_mode == "free":
		_free_pan -= event.relative / maxf(_scale, 0.1)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touch_pts[event.index] = event.position
		else:
			_touch_pts.erase(event.index)
		_pinch_dist = 0.0
		_dragging = event.pressed
		if event.pressed and _camera_mode == "free":
			_free_pan = _cam_center
	elif event is InputEventScreenDrag:
		_touch_pts[event.index] = event.position
		if _touch_pts.size() >= 2:
			var pts: Array = _touch_pts.keys()
			var d: float = (_touch_pts[pts[0]] as Vector2).distance_to(_touch_pts[pts[1]])
			if _pinch_dist > 1.0 and d > 1.0:
				_zoom_user = clampf(_zoom_user * (d / _pinch_dist), 0.65, 2.4)
			_pinch_dist = d
		elif _camera_mode == "free":
			_free_pan -= event.relative / maxf(_scale, 0.1)


# ------------------------------------------------------------------ drawing

func _screen(p: Vector2) -> Vector2:
	# 2.5D broadcast perspective: pitch coordinates (x=width, y=length).
	# Length maps to screen X; width maps to screen Y with far-side compression.
	var depth: float = clampf((p.x + HALF_W) / PITCH_W, 0.0, 1.0)
	var persp: float = lerpf(0.84, 1.0, depth)
	return _origin + Vector2(p.y * _scale, p.x * _scale * persp)


func _screen_flat(p: Vector2) -> Vector2:
	# Non-perspective mapping (used for axis-aligned UI overlays anchored to pitch).
	return _origin + Vector2(p.y, p.x) * _scale


func _poly_world(points: Array, col: Color) -> void:
	var pts := PackedVector2Array()
	for p in points:
		pts.append(_screen(p))
	if pts.size() >= 3:
		draw_colored_polygon(pts, col)


func _ball_screen(b: Vector3) -> Vector2:
	var ground := _screen(Vector2(b.x, b.z))
	return ground - Vector2(0, b.y * _scale)


func _spawn_confetti(team: String) -> void:
	_confetti.clear()
	if reduced_motion:
		return
	var team_col: Color = _home_color if team == "home" else _away_color
	var palette: Array = [team_col, _home_alt, _away_alt, Color("FFD54F"), Color.WHITE]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_minute * 1000.0) + _home_goals * 17 + _away_goals * 31 + 7
	var vw: float = size.x if size.x > 0.0 else 1280.0
	var vh: float = size.y if size.y > 0.0 else 800.0
	for i in range(110):
		_confetti.append({
			"x": rng.randf_range(0.04, 0.96) * vw,
			"y": rng.randf_range(-0.30, 0.10) * vh,
			"vx": rng.randf_range(-70.0, 70.0),
			"vy": rng.randf_range(60.0, 190.0),
			"spin": rng.randf_range(-9.0, 9.0),
			"phase": rng.randf_range(0.0, TAU),
			"w": rng.randf_range(4.0, 9.0),
			"h": rng.randf_range(2.0, 4.5),
			"col": palette[rng.randi_range(0, palette.size() - 1)],
		})


func _update_confetti(delta: float) -> void:
	if _confetti.is_empty():
		return
	var vw: float = size.x if size.x > 0.0 else 1280.0
	var vh: float = size.y if size.y > 0.0 else 800.0
	var i: int = _confetti.size() - 1
	while i >= 0:
		var c: Dictionary = _confetti[i]
		c["vy"] = float(c["vy"]) + 170.0 * delta
		c["vx"] = float(c["vx"]) + sin(_time * 3.2 + float(c["phase"])) * 26.0 * delta
		c["x"] = float(c["x"]) + float(c["vx"]) * delta
		c["y"] = float(c["y"]) + float(c["vy"]) * delta
		c["spin"] = float(c["spin"]) + 2.4 * delta
		if float(c["y"]) > vh + 40.0 or _celebrate <= 0.0:
			_confetti.remove_at(i)
		i -= 1


func _draw_confetti() -> void:
	for c in _confetti:
		var w: float = float(c["w"]) * absf(cos(float(c["spin"]))) + 1.5
		var h: float = float(c["h"])
		var x: float = float(c["x"])
		var y: float = float(c["y"])
		draw_rect(Rect2(x, y, w, h), c["col"])


func _draw() -> void:
	var bg := Rect2(Vector2.ZERO, size)
	draw_rect(bg, Color("070A0F"))
	var margin := _view_margin()
	var avail := size - Vector2(margin * 2.0, margin * 2.0)
	var base: float = minf(avail.x / PITCH_L, avail.y / PITCH_W)
	_scale = base * _cam_zoom
	var shake_off := Vector2.ZERO
	if _shake > 0.0 and not reduced_motion:
		shake_off = Vector2(sin(_time * 42.0), cos(_time * 36.0)) * _shake * 4.0
	_origin = size * 0.5 - Vector2(_cam_center.y, _cam_center.x) * _scale + shake_off
	_draw_pitch()
	_draw_pitch_depth_fx()
	_draw_players()
	_draw_ball()
	_draw_weather()
	_draw_teto_easter_egg()
	_draw_overlay()
	if _vignette_tex != null:
		draw_texture_rect(_vignette_tex, bg, false)


func _pitch_poly(margin_x: float = 0.0, margin_y: float = 0.0) -> PackedVector2Array:
	# World-space margin in meters, mapped through perspective.
	return PackedVector2Array([
		_screen(Vector2(-HALF_W - margin_x, -HALF_L - margin_y)),
		_screen(Vector2(-HALF_W - margin_x, HALF_L + margin_y)),
		_screen(Vector2(HALF_W + margin_x, HALF_L + margin_y)),
		_screen(Vector2(HALF_W + margin_x, -HALF_L - margin_y)),
	])


func _draw_pitch_poly(pts: PackedVector2Array, col: Color) -> void:
	if pts.size() >= 3:
		draw_colored_polygon(pts, col)


func _draw_pitch_depth_fx() -> void:
	# Subtle 2.5D broadcast depth: darker far touchline, brighter near centre, soft floodlight cones.
	var top := _screen(Vector2(-HALF_W, -HALF_L))
	var bottom := _screen(Vector2(HALF_W, HALF_L))
	var rect := Rect2(Vector2(minf(top.x, bottom.x), minf(top.y, bottom.y)), Vector2(absf(bottom.x - top.x), absf(bottom.y - top.y)))
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	# Far-end depth shadow (gives pseudo-3D distance).
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, rect.size.y * 0.22), Color(0.02, 0.05, 0.10, 0.10))
	draw_rect(Rect2(rect.position.x, rect.position.y + rect.size.y * 0.78, rect.size.x, rect.size.y * 0.22), Color(0.0, 0.0, 0.0, 0.08))
	# Soft centre glow.
	if _glow_tex != null:
		var c := _screen(Vector2.ZERO)
		var gr := rect.size.x * 0.28
		draw_texture_rect(_glow_tex, Rect2(c - Vector2(gr, gr * 0.65), Vector2(gr * 2.0, gr * 1.3)), false, Color(0.75, 0.90, 1.0, 0.06))
		# Floodlight hotspots.
		for p in [Vector2(-HALF_W * 0.55, -HALF_L * 0.35), Vector2(HALF_W * 0.55, -HALF_L * 0.35), Vector2(-HALF_W * 0.55, HALF_L * 0.35), Vector2(HALF_W * 0.55, HALF_L * 0.35)]:
			var sp := _screen(p)
			var rr := rect.size.x * 0.18
			draw_texture_rect(_glow_tex, Rect2(sp - Vector2(rr, rr * 0.7), Vector2(rr * 2.0, rr * 1.4)), false, Color(1.0, 0.96, 0.82, 0.04))


func _draw_pitch() -> void:
	var tl := _screen(Vector2(-HALF_W, -HALF_L))
	var br := _screen(Vector2(HALF_W, HALF_L))
	var pitch := Rect2(tl, br - tl)
	draw_rect(Rect2(Vector2.ZERO, size), Color("070A0F"))
	# --- stadium bowl: perspective-aware layers ---
	_draw_pitch_poly(_pitch_poly(10.0, 14.0), Color("0B0F16"))
	_draw_stand_band(pitch, 64.0, 122.0, Color(0.62, 0.66, 0.78))
	_draw_pitch_poly(_pitch_poly(5.2, 7.4), Color("11161E"))
	# Concourse wall + LED ribbon.
	_draw_pitch_poly(_pitch_poly(5.0, 7.0), Color("1B2330"))
	_draw_stand_band(pitch, 22.0, 58.0, Color(0.86, 0.89, 0.97))
	# LED ribbon lines (perspective)
	var led_col := Color(0.95, 0.82, 0.38, 0.55)
	_line_px(_screen(Vector2(-HALF_W - 5.0, -HALF_L - 7.0)), _screen(Vector2(-HALF_W - 5.0, HALF_L + 7.0)), led_col, 2.0)
	_line_px(_screen(Vector2(HALF_W + 5.0, -HALF_L - 7.0)), _screen(Vector2(HALF_W + 5.0, HALF_L + 7.0)), led_col, 2.0)
	_draw_ad_ring(pitch)
	_draw_pitch_poly(_pitch_poly(1.0, 1.4), Color("0E1A13"))
	_draw_pitch_poly(_pitch_poly(0.5, 0.7), Color("153A24"))
	# --- grass: perspective trapezoid with mown stripes ---
	var grass := _pitch_poly(0.0, 0.0)
	if _grass_tex != null:
		draw_colored_polygon(grass, Color(1.0, 1.02, 0.96), PackedVector2Array([Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,1)]), _grass_tex)
	else:
		_draw_pitch_poly(grass, Color("1E5E2E"))
	# Mown stripes as perspective quads.
	var stripes := 14
	for i in range(stripes):
		var x0: float = -HALF_L + (PITCH_L / float(stripes)) * float(i)
		var x1: float = -HALF_L + (PITCH_L / float(stripes)) * float(i + 1)
		var sc: Color = Color(1.0, 0.98, 0.88, 0.065) if i % 2 == 0 else Color(0.0, 0.03, 0.0, 0.10)
		_poly_world([Vector2(-HALF_W, x0), Vector2(-HALF_W, x1), Vector2(HALF_W, x1), Vector2(HALF_W, x0)], sc)
		if i % 2 == 0:
			var xm: float = (x0 + x1) * 0.5
			_poly_world([Vector2(-HALF_W, xm), Vector2(-HALF_W, x1), Vector2(HALF_W, x1), Vector2(HALF_W, xm)], Color(1.0, 1.0, 0.92, 0.02))
	# Top/bottom light falloff (perspective bands).
	_poly_world([Vector2(-HALF_W,-HALF_L), Vector2(-HALF_W,-HALF_L + PITCH_L*0.10), Vector2(HALF_W,-HALF_L + PITCH_L*0.10), Vector2(HALF_W,-HALF_L)], Color(0,0,0,0.10))
	_poly_world([Vector2(-HALF_W,HALF_L - PITCH_L*0.10), Vector2(-HALF_W,HALF_L), Vector2(HALF_W,HALF_L), Vector2(HALF_W,HALF_L - PITCH_L*0.10)], Color(0,0,0,0.10))
	# Worn goalmouth / centre patches.
	var wear := Color(0.42, 0.36, 0.18, 0.10)
	_poly_world([Vector2(-10.0,-HALF_L), Vector2(-10.0,-HALF_L+10.0), Vector2(10.0,-HALF_L+10.0), Vector2(10.0,-HALF_L)], wear)
	_poly_world([Vector2(-10.0,HALF_L-10.0), Vector2(-10.0,HALF_L), Vector2(10.0,HALF_L), Vector2(10.0,HALF_L-10.0)], wear)
	_poly_world([Vector2(-12.0,-6.0), Vector2(-12.0,6.0), Vector2(12.0,6.0), Vector2(12.0,-6.0)], Color(wear.r, wear.g, wear.b, 0.06))
	var weather: Dictionary = _result.get("weather", {})
	var rain_amt: float = float(weather.get("rain", 0.0)) if not weather.is_empty() else 0.0
	if rain_amt > 0.0:
		_draw_pitch_poly(grass, Color(0.72, 0.84, 1.0, 0.06 * rain_amt))
		snow_check(pitch, weather)
	# Subtle interior edge shading.
	_line_px(_screen(Vector2(-HALF_W+0.3,-HALF_L+0.3)), _screen(Vector2(-HALF_W+0.3,HALF_L-0.3)), Color(0,0,0,0.12), 5.0)
	_line_px(_screen(Vector2(HALF_W-0.3,-HALF_L+0.3)), _screen(Vector2(HALF_W-0.3,HALF_L-0.3)), Color(0,0,0,0.12), 5.0)
	var line := Color(0.97, 0.99, 0.97, 0.98)
	var lw: float = maxf(1.8, _scale * 0.165)
	# Outer boundary.
	_line_px(tl, Vector2(br.x, tl.y), line, lw)
	_line_px(Vector2(br.x, tl.y), br, line, lw)
	_line_px(br, Vector2(tl.x, br.y), line, lw)
	_line_px(Vector2(tl.x, br.y), tl, line, lw)
	# Halfway line, centre circle and spot.
	var mid := _screen(Vector2(0, 0))
	_line_px(_screen(Vector2(-HALF_W, 0)), _screen(Vector2(HALF_W, 0)), line, lw)
	_arc_px(mid, 9.15 * _scale, 0.0, TAU, line, lw, 56)
	draw_circle(mid + Vector2(1.0, 1.3), maxf(2.0, 0.2 * _scale), Color(0, 0, 0, 0.3))
	draw_circle(mid, maxf(1.8, 0.18 * _scale), line)
	# Centre-circle watermark.
	if _font != null and _scale >= 6.0:
		var wfs: int = clampi(int(_scale * 3.6), 16, 46)
		var wtxt := "UFU"
		var ww: float = _font.get_string_size(wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs).x
		draw_string(_font, Vector2(mid.x - ww * 0.5, mid.y - 24.0 * _scale / 10.0 - 4.0), wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs, Color(1, 1, 1, 0.16))
	# Penalty and goal areas + arcs + goals.
	for side in [-1.0, 1.0]:
		var goal_x: float = side * HALF_L
		var pen_depth: float = 16.5
		var pen_half: float = 20.16
		_pitch_box(Vector2(-pen_half, goal_x), Vector2(pen_half, goal_x - side * pen_depth), line, lw)
		_pitch_box(Vector2(-9.16, goal_x), Vector2(9.16, goal_x - side * 5.5), line, lw)
		var spot := _screen(Vector2(0, goal_x - side * 11.0))
		draw_circle(spot + Vector2(1.0, 1.2), maxf(1.5, 0.15 * _scale), Color(0, 0, 0, 0.3))
		draw_circle(spot, maxf(1.4, 0.14 * _scale), line)
		# Penalty arc outside the box.
		var arc_c := _screen(Vector2(0, goal_x - side * 11.0))
		var a_start: float = deg_to_rad(130.0) if side > 0 else deg_to_rad(-50.0)
		var a_end: float = deg_to_rad(230.0) if side > 0 else deg_to_rad(50.0)
		_arc_px(arc_c, 9.15 * _scale, a_start, a_end, line, lw, 16)
		for cx in [-HALF_W, HALF_W]:
			var corner_center := _screen(Vector2(cx, goal_x))
			var start_a := 0.0
			var end_a := PI * 0.5
			if cx < 0 and side < 0:
				start_a = 0.0; end_a = PI * 0.5
			elif cx > 0 and side < 0:
				start_a = PI * 0.5; end_a = PI
			elif cx < 0 and side > 0:
				start_a = -PI * 0.5; end_a = 0.0
			else:
				start_a = PI; end_a = PI * 1.5
			_arc_px(corner_center, 1.0 * _scale, start_a, end_a, line, lw, 8, false)
			# Corner flag: slim pole with a shaded flag.
			var flag_dir: float = -side
			var pole_base := _screen(Vector2(cx, goal_x))
			var pole_top := pole_base + Vector2(0, -maxf(8.0, _scale * 1.5))
			draw_line(pole_base, pole_top, Color("E8EAED"), maxf(1.2, _scale * 0.12))
			var flag_pts := PackedVector2Array([pole_top, pole_top + Vector2(flag_dir * maxf(6.0, _scale * 0.9), maxf(2.0, _scale * 0.28)), pole_top + Vector2(0, maxf(4.0, _scale * 0.55))])
			draw_colored_polygon(flag_pts, Color("FFD54F") if side < 0 else Color("EF5350"))
		# Goal frame + net.
		var g1 := _screen(Vector2(-3.66, goal_x))
		var g2 := _screen(Vector2(3.66, goal_x))
		var depth: float = 2.2 * _scale * side
		var net_col := Color(1, 1, 1, 0.46)
		# Goal mouth depth: dark interior + layered net for a clearer 2.5D pocket.
		var back1 := g1 + Vector2(depth, 0)
		var back2 := g2 + Vector2(depth, 0)
		var mouth_poly := PackedVector2Array([g1, g2, back2, back1])
		draw_colored_polygon(mouth_poly, Color(0.04, 0.06, 0.08, 0.28))
		draw_colored_polygon(PackedVector2Array([g1, g2, g2 + Vector2(depth * 0.45, 0), g1 + Vector2(depth * 0.45, 0)]), Color(1, 1, 1, 0.07))
		draw_line(g1, g2, Color(0, 0, 0, 0.18), maxf(1.0, lw * 0.8))
		for k in range(1, 10):
			var x: float = lerpf(g1.x, g2.x, float(k) / 10.0)
			draw_line(Vector2(x, g1.y), Vector2(x, g1.y) + Vector2(depth, 0), net_col, 1.0)
		for k in range(1, 5):
			var yy: float = float(k) / 5.0
			draw_line(Vector2(g1.x, g1.y) + Vector2(depth * yy, 0), Vector2(g2.x, g2.y) + Vector2(depth * yy, 0), Color(1, 1, 1, 0.28 + 0.10 * (1.0 - yy)), 1.0)
		# Small ground shadow at the goal mouth to sell depth.
		draw_line(g1 + Vector2(0, 1.0), g2 + Vector2(0, 1.0), Color(0, 0, 0, 0.16), maxf(1.0, lw * 0.9))
		# Posts + crossbar.
		draw_line(g1 + Vector2(1.0, 1.5), g2 + Vector2(1.0, 1.5), Color(0, 0, 0, 0.35), maxf(3.0, lw * 1.9))
		draw_line(g1, g2, Color.WHITE, maxf(2.6, lw * 1.7))
		draw_line(g1, g1 + Vector2(depth, 0), Color.WHITE, maxf(2.1, lw * 1.35))
		draw_line(g2, g2 + Vector2(depth, 0), Color.WHITE, maxf(2.1, lw * 1.35))
		draw_line(back1, back2, Color(1, 1, 1, 0.78), maxf(1.4, lw))
		draw_line(g1, back1, Color(1, 1, 1, 0.55), maxf(1.0, lw * 0.7))
		draw_line(g2, back2, Color(1, 1, 1, 0.55), maxf(1.0, lw * 0.7))
	# Technical areas (subtle broadcast/detail touch).
	var ta_col := Color(1, 1, 1, 0.30)
	var ta_w := 5.0
	var ta_d := 0.8
	for ty in [-10.0, 1.0]:
		_line_px(_screen(Vector2(-HALF_W, ty)), _screen(Vector2(-HALF_W + ta_d, ty)), ta_col, maxf(1.0, lw * 0.7))
		_line_px(_screen(Vector2(-HALF_W, ty + ta_w)), _screen(Vector2(-HALF_W + ta_d, ty + ta_w)), ta_col, maxf(1.0, lw * 0.7))
		_line_px(_screen(Vector2(-HALF_W + ta_d, ty)), _screen(Vector2(-HALF_W + ta_d, ty + ta_w)), ta_col, maxf(1.0, lw * 0.7))
	# --- floodlight pools at the four corners ---
	if _glow_tex != null:
		var gs: float = pitch.size.y * 1.05
		var corners := [pitch.position + Vector2(-34.0, -44.0), Vector2(pitch.end.x + 34.0, pitch.position.y - 44.0), Vector2(pitch.position.x - 34.0, pitch.end.y + 44.0), pitch.end + Vector2(34.0, 44.0)]
		for cp in corners:
			draw_texture_rect(_glow_tex, Rect2(cp - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), false, Color(1.0, 0.93, 0.78, 0.13))
		# Soft top-light sheen across the turf.
		draw_texture_rect(_glow_tex, Rect2(Vector2(pitch.position.x + pitch.size.x * 0.18, pitch.position.y - pitch.size.y * 0.25), Vector2(pitch.size.x * 0.64, pitch.size.y * 1.4)), false, Color(1.0, 0.97, 0.88, 0.06))
	_draw_camera_flashes(pitch)


func snow_check(pitch: Rect2, weather: Dictionary) -> void:
	var snow_amt: float = float(weather.get("snow", 0.0))
	if snow_amt <= 0.0:
		return
	# Light frost build-up around the edges of the pitch.
	var edge := Color(0.92, 0.96, 1.0, 0.16 * snow_amt)
	var t: float = maxf(6.0, pitch.size.y * 0.045)
	draw_rect(Rect2(pitch.position, Vector2(pitch.size.x, t)), edge)
	draw_rect(Rect2(pitch.position.x, pitch.end.y - t, pitch.size.x, t), edge)


func _draw_stand_band(pitch: Rect2, inner_grow: float, outer_grow: float, tint: Color) -> void:
	var outer := pitch.grow(outer_grow)
	var inner := pitch.grow(inner_grow)
	var band: float = outer_grow - inner_grow
	# Back wall/shadow behind the stand + the fan strip itself.
	# Top and bottom strips (full width).
	_draw_crowd_strip(Rect2(outer.position.x, outer.position.y, outer.size.x, band), tint, false)
	_draw_crowd_strip(Rect2(outer.position.x, inner.end.y, outer.size.x, band), tint, false)
	# Left and right strips between them.
	_draw_crowd_strip(Rect2(outer.position.x, inner.position.y, band, inner.size.y), tint.darkened(0.05), true)
	_draw_crowd_strip(Rect2(inner.end.x, inner.position.y, band, inner.size.y), tint.darkened(0.05), true)
	# Railing / fascia at the front of the tier.
	var rail := Color(0.72, 0.76, 0.84, 0.35)
	draw_line(Vector2(inner.position.x, inner.position.y), Vector2(inner.end.x, inner.position.y), rail, 1.2)
	draw_line(Vector2(inner.position.x, inner.end.y), Vector2(inner.end.x, inner.end.y), rail, 1.2)
	draw_line(Vector2(inner.position.x, inner.position.y), Vector2(inner.position.x, inner.end.y), rail, 1.2)
	draw_line(Vector2(inner.end.x, inner.position.y), Vector2(inner.end.x, inner.end.y), rail, 1.2)


func _draw_crowd_strip(r: Rect2, tint: Color, vertical: bool = false) -> void:
	draw_rect(r, Color("0C1118"))
	if _crowd_tex != null and r.size.x > 0.5 and r.size.y > 0.5:
		# Tile the 1024px crowd texture along the stand strip. Source rects are
		# picked to preserve the aspect ratio of the seats so fans read as
		# people (not streaks) at any zoom level.
		if vertical:
			var tile_h := 190.0
			var ny: int = maxi(1, int(ceil(r.size.y / tile_h)))
			var step_y: float = r.size.y / float(ny)
			var sw := 140.0
			var sh: float = clampf(sw * (step_y / r.size.x), 6.0, 1024.0)
			for j in range(ny):
				var q: int = (j * 3 + 1) % 9
				var sx: float = fposmod(float(q) * 137.0, maxf(1.0, 1024.0 - sw))
				var sy: float = fposmod(float(q) * 79.0 + 30.0, maxf(1.0, 1024.0 - sh))
				draw_texture_rect_region(_crowd_tex, Rect2(r.position.x, r.position.y + j * step_y, r.size.x, step_y + 1.0), Rect2(sx, sy, sw, sh), tint)
		else:
			var tile_w := 230.0
			var nx: int = maxi(1, int(ceil(r.size.x / tile_w)))
			var step_x: float = r.size.x / float(nx)
			var sh2 := 140.0
			var sw2: float = clampf(sh2 * (step_x / r.size.y), 6.0, 1024.0)
			for i in range(nx):
				var qi: int = (i * 5 + 2) % 11
				var sx2: float = fposmod(float(qi) * 151.0, maxf(1.0, 1024.0 - sw2))
				var sy2: float = fposmod(float(qi) * 67.0 + 24.0, maxf(1.0, 1024.0 - sh2))
				draw_texture_rect_region(_crowd_tex, Rect2(r.position.x + i * step_x, r.position.y, step_x + 1.0, r.size.y), Rect2(sx2, sy2, sw2, sh2), tint)
	# Depth shading: darker toward the back of the tier.
	draw_rect(r, Color(0, 0, 0, 0.10))
	# Subtle ambient crowd movement (cheap shimmer, no extra assets).
	if not reduced_motion and r.size.x > 8.0 and r.size.y > 4.0:
		var t: float = _time * 0.35
		if vertical:
			for i in range(3):
				var yy: float = r.position.y + fposmod(t * (18.0 + float(i) * 7.0) + float(i) * 53.0, maxf(1.0, r.size.y))
				draw_rect(Rect2(r.position.x, yy, r.size.x, 2.0), Color(1, 1, 1, 0.018))
		else:
			for i in range(4):
				var xx: float = r.position.x + fposmod(t * (24.0 + float(i) * 9.0) + float(i) * 71.0, maxf(1.0, r.size.x))
				draw_rect(Rect2(xx, r.position.y, 2.0, r.size.y), Color(1, 1, 1, 0.015))


func _refresh_ad_cache() -> void:
	_ad_colors = [_home_color, Color("151D27"), _away_color, Color("1F2834"), Color("D4AF37"), Color("F5F5F5")]
	_ad_words = [
		str(_result.get("home_name", "HOME")).to_upper(),
		"UFU",
		str(_result.get("away_name", "AWAY")).to_upper(),
		"ULTIMATE FOOTBALL",
		"GODOT 4.8",
		"LIVE",
	]


func _draw_ad_ring(pitch: Rect2) -> void:
	var outer: Rect2 = pitch.grow(22.0)
	var inner: Rect2 = pitch.grow(11.0)
	draw_rect(outer, Color("0B1016"))
	var colors: Array = _ad_colors
	var words: Array = _ad_words
	if colors.is_empty() or words.is_empty():
		_refresh_ad_cache()
		colors = _ad_colors
		words = _ad_words
	var seg_w := 104.0
	var band_h: float = 10.0
	var pulse: float = 0.0 if reduced_motion else (0.5 + 0.5 * sin(_time * 1.8)) * 0.06
	for side in [-1.0, 1.0]:
		var x: float = inner.position.x
		var idx := 0 if side < 0.0 else 2
		while x < inner.end.x - 0.5:
			var w: float = minf(seg_w, inner.end.x - x)
			var col: Color = colors[idx % colors.size()]
			col = col.lightened(pulse if idx % 2 == 0 else 0.0)
			var y: float = outer.position.y if side < 0.0 else inner.end.y
			draw_rect(Rect2(x, y, w - 1.5, band_h), col)
			draw_rect(Rect2(x, y, w - 1.5, 1.0), Color(1, 1, 1, 0.20))
			draw_rect(Rect2(x, y + band_h - 1.0, w - 1.5, 1.0), Color(0, 0, 0, 0.35))
			# Top lip gives the board a bit of physical depth.
			draw_rect(Rect2(x, y - 1.0, w - 1.5, 1.0), Color(0, 0, 0, 0.25))
			var word: String = words[idx % words.size()]
			if _font != null:
				var fs: int = 8
				var tw: float = _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				if tw < w - 10.0:
					var tc: Color = Color("101418") if col.get_luminance() > 0.62 else Color(1, 1, 1, 0.90)
					draw_string(_font, Vector2(x + (w - tw) * 0.5, y + 8.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)
			x += seg_w
			idx += 1
	for side in [-1.0, 1.0]:
		var y2: float = inner.position.y
		var idx2 := 1 if side < 0.0 else 0
		while y2 < inner.end.y - 0.5:
			var h2: float = minf(seg_w, inner.end.y - y2)
			var col2: Color = colors[idx2 % colors.size()]
			col2 = col2.lightened(pulse if idx2 % 2 == 1 else 0.0)
			var x2: float = outer.position.x if side < 0.0 else inner.end.x
			draw_rect(Rect2(x2, y2, band_h, h2 - 1.5), col2)
			draw_rect(Rect2(x2, y2, 1.0, h2 - 1.5), Color(1, 1, 1, 0.14))
			y2 += seg_w
			idx2 += 1


func _draw_camera_flashes(pitch: Rect2) -> void:
	if reduced_motion:
		return
	var view := Rect2(Vector2.ZERO, size)
	for i in range(30):
		var phase: float = fposmod(float(i) * 0.37 + _time * 0.62, 3.0)
		if phase > 0.085:
			continue
		var a: float = 1.0 - phase / 0.085
		var side: int = i % 4
		var u: float = absf(fposmod(sin(float(i) * 12.9898 + 4.1) * 43758.5453, 1.0))
		var d: float = 34.0 + absf(fposmod(float(i) * 17.3, 68.0))
		var p := Vector2.ZERO
		if side == 0:
			p = Vector2(lerpf(pitch.position.x, pitch.end.x, u), pitch.position.y - d)
		elif side == 1:
			p = Vector2(lerpf(pitch.position.x, pitch.end.x, u), pitch.end.y + d)
		elif side == 2:
			p = Vector2(pitch.position.x - d, lerpf(pitch.position.y, pitch.end.y, u))
		else:
			p = Vector2(pitch.end.x + d, lerpf(pitch.position.y, pitch.end.y, u))
		if not view.has_point(p):
			continue
		draw_circle(p, 6.0 + 5.0 * a, Color(1, 1, 1, 0.12 * a))
		draw_circle(p, 1.9, Color(1, 1, 1, 0.85 * a))


func _line_px(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	draw_line(a + Vector2(1.2, 1.5), b + Vector2(1.2, 1.5), Color(0, 0, 0, 0.28), width)
	draw_line(a, b, color, width)


func _arc_px(center: Vector2, radius: float, a0: float, a1: float, color: Color, width: float, segments: int = 32, shadow: bool = true) -> void:
	if shadow:
		draw_arc(center + Vector2(1.2, 1.5), radius, a0, a1, segments, Color(0, 0, 0, 0.28), width)
	draw_arc(center, radius, a0, a1, segments, color, width)


func _pitch_box(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	_line_px(_screen(a), _screen(Vector2(b.x, a.y)), color, width)
	_line_px(_screen(Vector2(b.x, a.y)), _screen(b), color, width)
	_line_px(_screen(b), _screen(Vector2(a.x, b.y)), color, width)
	_line_px(_screen(Vector2(a.x, b.y)), _screen(a), color, width)


func _ellipse(center: Vector2, rx: float, ry: float, col: Color, segments: int = 12) -> void:
	if rx <= 0.05 or ry <= 0.05:
		return
	if minf(rx, ry) < 1.6:
		draw_circle(center, (rx + ry) * 0.5, col)
		return
	var pts := PackedVector2Array()
	for i in range(segments):
		var a: float = TAU * float(i) / float(segments)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_players() -> void:
	# Draw in pitch-length order so the nearer player overlaps correctly.
	var order: Array = []
	for k in range(22):
		order.append([(_pos[k] as Vector2).y, k])
	order.sort_custom(func(a, b): return a[0] > b[0])
	for entry in order:
		var k: int = int(entry[1])
		var is_home: bool = k < 11
		var club_idx: int = k if is_home else k - 11
		var lineup: Array = _home_lineup if is_home else _away_lineup
		var is_gk: bool = club_idx == 0
		var kit: Color = (_home_gk if is_home else _away_gk) if is_gk else (_home_color if is_home else _away_color)
		var alt: Color = _home_alt if is_home else _away_alt
		var pattern: int = _home_pattern if is_home else _away_pattern
		var num := 0
		var pid: String = str(lineup[club_idx]) if club_idx >= 0 and club_idx < lineup.size() else ""
		if _world != null and _world.players.has(pid):
			num = int(_world.players[pid].squad_number)
		_draw_player(_pos[k], kit, alt, is_gk, num, _p_speed[k], _p_phase[k], k, k == _captain_home or k == _captain_away, pattern)


func _fallback_look(idx: int) -> Dictionary:
	return {
		"skin": SKIN_TONES[(idx * 3 + 1) % SKIN_TONES.size()],
		"skin_dark": SKIN_TONES[(idx * 3 + 1) % SKIN_TONES.size()].darkened(0.16),
		"hair_style": "short",
		"hair_col": HAIR_TONES[(idx * 2) % HAIR_TONES.size()],
		"build": 1.0,
		"height": 1.0,
		"beard": 0,
		"boots": Color("101418"),
		"gloves": Color("F4F6F8"),
	}


func _draw_limb(a: Vector2, b: Vector2, col: Color, width: float) -> void:
	draw_line(a, b, col, width)
	draw_circle(b, width * 0.5, col)


func _draw_player(p: Vector2, kit: Color, alt: Color, is_gk: bool, num: int, speed: float, phase: float, idx: int, is_captain: bool = false, pattern: int = 0) -> void:
	var look: Dictionary = _p_look[idx] if idx >= 0 and idx < _p_look.size() else _fallback_look(idx)
	var skin: Color = look.get("skin", Color("E0AC7E"))
	var skin_dark: Color = look.get("skin_dark", skin.darkened(0.16))
	var hair_col: Color = look.get("hair_col", HAIR_TONES[0])
	var build: float = float(look.get("build", 1.0))
	var height: float = float(look.get("height", 1.0))
	var beard: int = int(look.get("beard", 0))
	var boots: Color = look.get("boots", Color("101418"))
	var gloves: Color = look.get("gloves", Color("F4F6F8"))
	var s := _screen(p)
	# 2.5D depth cue: figures nearer the bottom of the screen read slightly larger.
	var depth: float = clampf((p.x + HALF_W) / PITCH_W, 0.0, 1.0)
	var ds: float = lerpf(0.86, 1.14, depth)
	var r: float = maxf(4.0, _scale * 0.70) * ds * height
	var facing: Vector2 = _p_facing[idx] if idx >= 0 and idx < _p_facing.size() else Vector2(0, 1)
	var dir: float = 1.0 if facing.y >= 0.0 else -1.0
	var action := ""
	var ap := 0.0
	if _action_time > 0.0 and _action_idx == idx:
		action = _action_kind
		ap = clampf(1.0 - _action_time / _action_total, 0.0, 1.0)
		if action == "pass" or action == "shot" or action == "dive":
			dir = _action_dir if absf(_action_dir) > 0.01 else dir
		elif action == "tackle":
			dir = _action_dir if absf(_action_dir) > 0.01 else dir
	var pulse: float = sin(ap * PI)
	var celebrate_me: bool = _celebrate > 0.0 and idx == _scorer_idx
	var frustrated: bool = _frustration_time > 0.0 and idx == _frustration_idx
	var amp: float = clampf(speed / 7.5, 0.0, 1.0)
	var walking: bool = amp < 0.28
	var stride_amp: float = amp if not walking else 0.22
	# Ground shadow: soft two-lobe ellipse that shrinks when airborne.
	var lift_px := 0.0
	if action == "header":
		lift_px = pulse * r * 0.95
	elif celebrate_me:
		lift_px = absf(sin(_time * 7.0)) * r * 0.16
	var sh_k: float = clampf(1.0 - lift_px / maxf(r, 0.1) * 0.35, 0.55, 1.0)
	_ellipse(s + Vector2(dir * r * 0.10, r * 0.60), r * 1.10 * sh_k, r * 0.40 * sh_k, Color(0, 0, 0, 0.26))
	_ellipse(s + Vector2(dir * r * 0.20, r * 0.66), r * 0.72 * sh_k, r * 0.25 * sh_k, Color(0, 0, 0, 0.18))
	# Possession pulse ring under the ball carrier.
	if idx == _carrier_idx and action != "dive":
		var pulse_ring: float = 0.0 if reduced_motion else 0.5 + 0.5 * sin(_time * 6.0)
		draw_arc(s, r * (1.48 + 0.08 * pulse_ring), 0.0, TAU, 26, Color(1.0, 0.85, 0.25, 0.90), maxf(1.6, r * 0.18))
		draw_arc(s, r * (1.82 + 0.12 * pulse_ring), 0.0, TAU, 26, Color(1.0, 0.85, 0.25, 0.28), maxf(1.0, r * 0.09))
	# Goalkeeper dive is a separate horizontal pose.
	if action == "dive":
		_draw_gk_dive(s, r, dir, pulse, kit, alt, skin, hair_col, look, phase)
		return
	# Body offset for action slides / jumps / leans.
	var base: Vector2 = s
	var lean := dir * r * 0.10 * pulse if (action == "pass" or action == "shot" or action == "turn") else 0.0
	if action == "tackle":
		base.x += dir * r * 0.95 * pulse
		base.y += r * 0.10 * pulse
	elif action == "intercept":
		base.x += dir * r * 0.25 * pulse
	elif action == "control":
		base.x += dir * r * 0.08 * pulse
	base.y -= lift_px
	base.x += lean
	# ---- legs ----
	var hip_y: float = r * 0.28
	var hip_l: Vector2 = base + Vector2(-r * 0.30 * build, hip_y)
	var hip_r: Vector2 = base + Vector2(r * 0.30 * build, hip_y)
	var swing: float = sin(phase) * stride_amp * r * 1.05
	var foot_l: Vector2 = hip_l + Vector2(-swing, r * 0.66 - maxf(0.0, -cos(phase)) * stride_amp * r * 0.34)
	var foot_r: Vector2 = hip_r + Vector2(swing, r * 0.66 - maxf(0.0, cos(phase)) * stride_amp * r * 0.34)
	if walking:
		foot_l = hip_l + Vector2(-r * 0.20, r * 0.66)
		foot_r = hip_r + Vector2(r * 0.20, r * 0.66)
	if action == "pass":
		foot_r = hip_r + Vector2(dir * (r * 0.55 + r * 0.95 * pulse), r * 0.60 - r * 0.18 * pulse)
		foot_l = hip_l + Vector2(-dir * r * 0.12, r * 0.68)
	elif action == "shot":
		foot_r = hip_r + Vector2(dir * (r * 0.45 + r * 1.35 * pulse), r * 0.58 - r * 0.42 * pulse)
		foot_l = hip_l + Vector2(-dir * r * 0.16, r * 0.68)
	elif action == "tackle":
		foot_l = hip_l + Vector2(dir * r * 1.25, r * 0.60)
		foot_r = hip_r + Vector2(dir * r * 0.95, r * 0.72)
	elif action == "header":
		foot_l = hip_l + Vector2(-dir * r * 0.26, r * 0.44)
		foot_r = hip_r + Vector2(dir * r * 0.26, r * 0.50)
	elif action == "intercept":
		foot_r = hip_r + Vector2(dir * (r * 0.40 + r * 0.95 * pulse), r * 0.62)
	elif action == "control":
		foot_r = hip_r + Vector2(dir * (r * 0.20 + r * 0.55 * pulse), r * 0.68 - r * 0.20 * pulse)
	elif action == "turn":
		foot_l = hip_l + Vector2(-dir * r * 0.34, r * 0.66)
		foot_r = hip_r + Vector2(dir * r * 0.30, r * 0.66 - r * 0.16 * pulse)
	var shorts_col: Color = alt.darkened(0.18) if not is_gk else Color("20262E")
	var sock_col: Color = alt.darkened(0.05) if not is_gk else Color("20262E")
	if _color_distance(sock_col, kit) < 0.25:
		sock_col = Color("F2F2F2") if kit.get_luminance() < 0.5 else Color("20262E")
	var leg_w: float = maxf(1.7, r * 0.34)
	for foot in [foot_l, foot_r]:
		var hip: Vector2 = hip_l if foot == foot_l else hip_r
		var mid: Vector2 = hip.lerp(foot, 0.52) + Vector2(0, r * 0.02)
		_draw_limb(hip, mid, shorts_col, leg_w)
		_draw_limb(mid, foot, sock_col, leg_w * 0.82)
		_ellipse(foot + Vector2(dir * r * 0.10, r * 0.04), r * 0.28, r * 0.19, boots)
		_ellipse(foot + Vector2(dir * r * 0.13, r * 0.0), r * 0.14, r * 0.09, boots.lightened(0.25))
	# ---- arms ----
	var shoulder_l: Vector2 = base + Vector2(-r * 0.70 * build, -r * 0.24)
	var shoulder_r: Vector2 = base + Vector2(r * 0.70 * build, -r * 0.24)
	var arm_swing: float = -sin(phase) * stride_amp * r * 0.72
	var hand_l: Vector2 = shoulder_l + Vector2(-r * 0.24 + arm_swing * 0.5, r * 0.70 - absf(arm_swing) * 0.2)
	var hand_r: Vector2 = shoulder_r + Vector2(r * 0.24 + arm_swing * 0.5, r * 0.70 - absf(arm_swing) * 0.2)
	if walking:
		hand_l = shoulder_l + Vector2(-r * 0.14, r * 0.68)
		hand_r = shoulder_r + Vector2(r * 0.14, r * 0.68)
	if is_gk and action == "" and not celebrate_me and _carrier_idx != idx:
		hand_l = shoulder_l + Vector2(-r * 0.55, r * 0.36)
		hand_r = shoulder_r + Vector2(r * 0.55, r * 0.36)
	if action == "pass" or action == "shot":
		hand_l = shoulder_l + Vector2(-r * 0.52, r * 0.28)
		hand_r = shoulder_r + Vector2(r * 0.30, r * 0.44)
	elif action == "header":
		hand_l = shoulder_l + Vector2(-r * 0.78, r * 0.18)
		hand_r = shoulder_r + Vector2(r * 0.78, r * 0.18)
	elif action == "tackle":
		hand_l = shoulder_l + Vector2(-r * 0.36, r * 0.38)
		hand_r = shoulder_r + Vector2(r * 0.60, r * 0.24)
	elif action == "intercept" or action == "control" or action == "turn":
		hand_l = shoulder_l + Vector2(-r * 0.60, r * 0.18)
		hand_r = shoulder_r + Vector2(r * 0.60, r * 0.18)
	if celebrate_me or action == "celebrate":
		var cj: float = absf(sin(_time * 8.0)) * r * 0.14
		hand_l = shoulder_l + Vector2(-r * 0.58, -r * 0.86 - cj)
		hand_r = shoulder_r + Vector2(r * 0.58, -r * 0.86 - cj)
	if frustrated:
		hand_l = shoulder_l + Vector2(-r * 0.18, -r * 0.62)
		hand_r = shoulder_r + Vector2(r * 0.18, -r * 0.62)
	var arm_w: float = maxf(1.5, r * 0.26)
	var sleeve_w: float = arm_w * 1.25
	for side_i in [0, 1]:
		var sh: Vector2 = shoulder_l if side_i == 0 else shoulder_r
		var hd: Vector2 = hand_l if side_i == 0 else hand_r
		var elbow: Vector2 = sh.lerp(hd, 0.52)
		elbow += Vector2((-1.0 if side_i == 0 else 1.0) * r * 0.10, r * 0.06)
		_draw_limb(sh, elbow, kit.darkened(0.10), sleeve_w)
		_draw_limb(elbow, hd, skin_dark, arm_w)
		draw_circle(hd, r * (0.19 if is_gk else 0.16), gloves if is_gk else skin)
	# ---- torso / shirt ----
	# Rim shadow behind the shirt.
	_ellipse(base + Vector2(0, r * 0.05), r * 0.92 * build, r * 0.84, kit.darkened(0.28))
	# Shorts waist.
	_ellipse(base + Vector2(0, r * 0.38), r * 0.66 * build, r * 0.28, shorts_col.darkened(0.12))
	# Shoulders + torso.
	_ellipse(base + Vector2(0, -r * 0.26), r * 0.86 * build, r * 0.44, kit.darkened(0.06))
	_ellipse(base + Vector2(0, r * 0.02), r * 0.82 * build, r * 0.76, kit)
	# Collar detail.
	draw_arc(base + Vector2(0, -r * 0.40), r * 0.42, PI * 0.14, PI * 0.86, 12, alt if not is_gk else Color(1, 1, 1, 0.75), maxf(1.0, r * 0.14))
	# Kit pattern.
	if not is_gk:
		var alt_a := Color(alt.r, alt.g, alt.b, 0.86)
		if pattern == 1:
			for sx in [-0.42, -0.14, 0.14, 0.42]:
				draw_line(base + Vector2(sx * r * build, -r * 0.56), base + Vector2(sx * r * build, r * 0.60), alt_a, maxf(1.2, r * 0.17))
		elif pattern == 2:
			draw_line(base + Vector2(-r * 0.62 * build, -r * 0.44), base + Vector2(r * 0.58 * build, r * 0.48), alt_a, maxf(1.6, r * 0.34))
		else:
			_ellipse(base + Vector2(0, -r * 0.20), r * 0.62 * build, r * 0.36, Color(alt.r, alt.g, alt.b, 0.42))
	else:
		_ellipse(base + Vector2(0, -r * 0.16), r * 0.54, r * 0.42, Color(1, 1, 1, 0.10))
	# Glossy shoulder highlight.
	_ellipse(base + Vector2(-r * 0.30 * build, -r * 0.34), r * 0.34, r * 0.22, Color(1, 1, 1, 0.13))
	# Captain's armband on the left sleeve.
	if is_captain:
		var bc: Vector2 = shoulder_l.lerp(hand_l, 0.34)
		draw_line(bc + Vector2(-r * 0.16, -r * 0.04), bc + Vector2(r * 0.16, r * 0.04), Color("FFD54F"), maxf(2.4, r * 0.28))
	# Shirt number with a dark outline for legibility.
	if num > 0 and _font != null and r >= 4.0:
		var fs: int = clampi(int(r * 0.96), 7, 18)
		var nx: float = base.x - r
		var ny: float = base.y + fs * 0.32 + r * 0.05
		var num_text := str(num)
		var outline := Color(0, 0, 0, 0.72)
		for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
			draw_string(_font, Vector2(nx, ny) + o, num_text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, outline)
		draw_string(_font, Vector2(nx, ny), num_text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(1, 1, 1, 0.98))
	# Small name label for key players (carrier/action/scorer) when readable.
	var show_name: bool = _font != null and r >= 5.2 and (idx == _carrier_idx or idx == _action_idx or (celebrate_me and _celebrate > 0.0))
	if show_name:
		var pname := ""
		if _world != null:
			var is_home_p: bool = idx < 11
			var ci_p: int = idx if is_home_p else idx - 11
			var lu_p: Array = _home_lineup if is_home_p else _away_lineup
			if ci_p >= 0 and ci_p < lu_p.size():
				var pp = _world.players.get(str(lu_p[ci_p]))
				if pp != null:
					pname = pp.short_name()
		if pname != "":
			var nfs: int = clampi(int(r * 0.58), 7, 12)
			var nw: float = _font.get_string_size(pname, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
			var tag := Rect2(base.x - nw * 0.5 - 4.0, base.y - r * 2.35 - nfs - 4.0, nw + 8.0, nfs + 5.0)
			var tag_col: Color = kit.darkened(0.15)
			tag_col.a = 0.72
			draw_rect(tag, tag_col)
			draw_rect(Rect2(tag.position.x, tag.position.y, 2.0, tag.size.y), Color(alt.r, alt.g, alt.b, 0.9))
			draw_string(_font, Vector2(tag.position.x + 5.0, tag.position.y + nfs + 1.0), pname, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color(1, 1, 1, 0.96))
	# ---- head ----
	var hr: float = r * 0.55
	var head_c: Vector2 = base + Vector2(dir * r * 0.05, -r * 1.02)
	# Neck shadow.
	_ellipse(head_c + Vector2(0, hr * 0.92), hr * 0.48, hr * 0.30, skin_dark)
	# Hair behind the face for long / afro / ponytail styles.
	_draw_hair_back(head_c, hr, hair_col, str(look.get("hair_style", "short")), dir, phase)
	# Head shape: soft rounded face with an ear on the far side.
	_ellipse(head_c + Vector2(dir * hr * 0.08, hr * 0.10), hr * 0.98, hr * 1.02, Color(0, 0, 0, 0.18))
	_ellipse(head_c, hr, hr * 1.02, skin)
	_ellipse(head_c + Vector2(-dir * hr * 0.85, hr * 0.10), hr * 0.22, hr * 0.30, skin_dark)
	# Cheek warmth.
	_ellipse(head_c + Vector2(dir * hr * 0.34, hr * 0.28), hr * 0.24, hr * 0.16, Color(skin.r + 0.05, skin.g - 0.05, skin.b - 0.05, 0.28))
	# Eyes.
	var eye_x: float = dir * hr * 0.12
	var eye_y: float = -hr * 0.06
	var eye_r: float = maxf(0.9, hr * 0.095)
	_ellipse(head_c + Vector2(eye_x - hr * 0.24, eye_y), eye_r, eye_r * 1.15, Color("15181D"))
	_ellipse(head_c + Vector2(eye_x + hr * 0.26, eye_y), eye_r, eye_r * 1.15, Color("15181D"))
	draw_circle(head_c + Vector2(eye_x - hr * 0.24 + hr * 0.03, eye_y - hr * 0.04), eye_r * 0.36, Color(1, 1, 1, 0.85))
	draw_circle(head_c + Vector2(eye_x + hr * 0.26 + hr * 0.03, eye_y - hr * 0.04), eye_r * 0.36, Color(1, 1, 1, 0.85))
	# Brows express mood.
	var brow_y: float = eye_y - hr * 0.20
	var brow_tilt: float = hr * 0.07 if frustrated or action == "tackle" else 0.0
	draw_line(head_c + Vector2(eye_x - hr * 0.36, brow_y + brow_tilt), head_c + Vector2(eye_x - hr * 0.10, brow_y), hair_col, maxf(1.0, hr * 0.075))
	draw_line(head_c + Vector2(eye_x + hr * 0.12, brow_y), head_c + Vector2(eye_x + hr * 0.38, brow_y + brow_tilt), hair_col, maxf(1.0, hr * 0.075))
	# Nose + mouth.
	draw_line(head_c + Vector2(dir * hr * 0.30, hr * 0.06), head_c + Vector2(dir * hr * 0.36, hr * 0.26), skin_dark, maxf(0.9, hr * 0.07))
	if celebrate_me or action == "celebrate":
		draw_arc(head_c + Vector2(dir * hr * 0.06, hr * 0.34), hr * 0.22, PI * 0.12, PI * 0.88, 8, Color("5A2A22"), maxf(1.0, hr * 0.09))
	elif frustrated:
		draw_arc(head_c + Vector2(dir * hr * 0.06, hr * 0.58), hr * 0.18, PI * 1.14, PI * 1.86, 8, Color("5A2A22"), maxf(1.0, hr * 0.09))
	else:
		draw_line(head_c + Vector2(dir * hr * 0.06 - hr * 0.13, hr * 0.42), head_c + Vector2(dir * hr * 0.06 + hr * 0.13, hr * 0.42), Color("5A2A22"), maxf(1.0, hr * 0.085))
	# Facial hair.
	if beard == 1:
		_ellipse(head_c + Vector2(0, hr * 0.50), hr * 0.62, hr * 0.34, Color(hair_col.r, hair_col.g, hair_col.b, 0.22))
	elif beard == 2:
		draw_arc(head_c + Vector2(0, hr * 0.06), hr * 0.80, PI * 0.16, PI * 0.84, 14, hair_col, hr * 0.30)
		draw_line(head_c + Vector2(-hr * 0.26, hr * 0.38), head_c + Vector2(hr * 0.26, hr * 0.38), hair_col, maxf(1.0, hr * 0.12))
	elif beard == 3:
		draw_line(head_c + Vector2(-hr * 0.24, hr * 0.33), head_c + Vector2(hr * 0.24, hr * 0.33), hair_col, maxf(1.2, hr * 0.11))
	elif beard == 4:
		_ellipse(head_c + Vector2(0, hr * 0.64), hr * 0.24, hr * 0.22, hair_col)
	# Hair on top.
	_draw_hair(head_c, hr, idx, phase, look, dir)
	# Elbow / sleeve overlay for GK gloves cuff.
	if is_gk:
		draw_arc(shoulder_l, r * 0.44, PI * 0.55, PI * 1.0, 6, alt, maxf(1.2, r * 0.13))
		draw_arc(shoulder_r, r * 0.44, 0.0, PI * 0.45, 6, alt, maxf(1.2, r * 0.13))


func _draw_gk_dive(s: Vector2, r: float, dir: float, pulse: float, kit: Color, alt: Color, skin: Color, hair_col: Color, look: Dictionary, phase: float) -> void:
	var ext: float = lerpf(r * 0.18, r * 1.25, pulse)
	var body: Vector2 = s + Vector2(dir * ext, -r * (0.20 + 0.55 * pulse))
	# Trailing legs.
	_draw_limb(body + Vector2(-dir * r * 0.30, r * 0.06), body + Vector2(-dir * r * 1.10, r * 0.22), Color("20262E"), r * 0.40)
	_draw_limb(body + Vector2(-dir * r * 1.10, r * 0.22), body + Vector2(-dir * r * 1.62, r * 0.34), Color("20262E"), r * 0.32)
	_ellipse(body + Vector2(-dir * r * 1.66, r * 0.36), r * 0.28, r * 0.18, look.get("boots", Color("101418")))
	_draw_limb(body + Vector2(-dir * r * 0.25, r * 0.20), body + Vector2(-dir * r * 0.98, r * 0.46), alt.darkened(0.15), r * 0.36)
	_ellipse(body + Vector2(-dir * r * 1.04, r * 0.48), r * 0.26, r * 0.17, look.get("boots", Color("101418")))
	# Torso and extended arms.
	_ellipse(body + Vector2(0, r * 0.08), r * 0.78, r * 0.54, kit.darkened(0.25))
	_ellipse(body, r * 0.72, r * 0.50, kit)
	_ellipse(body + Vector2(0, -r * 0.06), r * 0.44, r * 0.24, Color(1, 1, 1, 0.12))
	var arm_a: Vector2 = body + Vector2(dir * r * 0.36, -r * 0.20)
	var hand_a: Vector2 = body + Vector2(dir * r * 1.38, -r * 0.52)
	_draw_limb(arm_a, hand_a, kit.darkened(0.10), r * 0.30)
	draw_circle(hand_a, r * 0.26, look.get("gloves", Color("F4F6F8")))
	var hand_b: Vector2 = body + Vector2(dir * r * 1.12, r * 0.12)
	_draw_limb(body + Vector2(dir * r * 0.28, r * 0.06), hand_b, kit.darkened(0.15), r * 0.26)
	draw_circle(hand_b, r * 0.22, look.get("gloves", Color("F4F6F8")))
	# Head.
	var hr: float = r * 0.50
	var head_c: Vector2 = body + Vector2(dir * r * 0.60, -r * 0.36)
	_ellipse(head_c + Vector2(0, 0), hr, hr, Color(0, 0, 0, 0.16))
	_ellipse(head_c, hr, hr * 1.02, skin)
	var hc: Color = look.get("hair_col", hair_col)
	_draw_hair_back(head_c, hr, hc, str(look.get("hair_style", "short")), dir, phase)
	_ellipse(head_c + Vector2(dir * hr * 0.24, -hr * 0.04), maxf(0.8, hr * 0.085), maxf(1.0, hr * 0.10), Color("15181D"))
	draw_line(head_c + Vector2(dir * hr * 0.28, hr * 0.04), head_c + Vector2(dir * hr * 0.42, hr * 0.22), skin.darkened(0.16), maxf(0.9, hr * 0.07))
	_draw_hair(head_c, hr, 0, phase, look, dir)


func _draw_hair_back(head_c: Vector2, hr: float, hair_col: Color, style: String, dir: float, phase: float) -> void:
	match style:
		"long":
			_ellipse(head_c + Vector2(0, hr * 0.36), hr * 1.08, hr * 1.16, hair_col)
		"afro":
			_ellipse(head_c + Vector2(0, -hr * 0.28), hr * 1.28, hr * 1.16, hair_col)
			_ellipse(head_c + Vector2(-hr * 0.86, -hr * 0.02), hr * 0.48, hr * 0.50, hair_col)
			_ellipse(head_c + Vector2(hr * 0.86, -hr * 0.02), hr * 0.48, hr * 0.50, hair_col)
		"ponytail":
			var swing: float = sin(phase) * hr * 0.18
			_ellipse(head_c + Vector2(-dir * (hr * 1.02 + swing), hr * 0.46), hr * 0.34, hr * 0.62, hair_col)
			_ellipse(head_c + Vector2(-dir * (hr * 1.16 + swing), hr * 1.04), hr * 0.24, hr * 0.30, hair_col)
			_ellipse(head_c + Vector2(-dir * hr * 0.92, hr * 0.10), hr * 0.18, hr * 0.18, Color("E8C56B"))


func _draw_hair(head_c: Vector2, hr: float, idx: int, phase: float, look: Dictionary = {}, dir: float = 1.0) -> void:
	var hair_col: Color = look.get("hair_col", _p_hair[idx] if idx >= 0 and idx < _p_hair.size() else HAIR_TONES[0])
	var style: String = str(look.get("hair_style", ["short", "buzz", "curly", "long"][idx % 4]))
	var sway: float = sin(phase) * hr * 0.06
	match style:
		"buzz":
			draw_arc(head_c + Vector2(0, hr * 0.02), hr * 0.88, PI * 1.06, PI * 1.94, 12, hair_col, hr * 0.30)
		"curly":
			for i in range(6):
				var ang: float = PI * (1.05 + float(i) * 0.16)
				var c: Vector2 = head_c + Vector2(cos(ang) * hr * 0.76, sin(ang) * hr * 0.78 - hr * 0.06)
				draw_circle(c, hr * 0.34, hair_col)
			draw_circle(head_c + Vector2(-hr * 0.30, -hr * 0.62), hr * 0.32, hair_col.lightened(0.08))
			draw_circle(head_c + Vector2(hr * 0.34, -hr * 0.56), hr * 0.30, hair_col.lightened(0.04))
			draw_arc(head_c + Vector2(0, hr * 0.06), hr * 0.84, PI * 1.12, PI * 1.88, 10, hair_col, hr * 0.26)
		"long":
			# Crown + side curtains framing the face.
			draw_arc(head_c + Vector2(0, hr * 0.02), hr * 0.94, PI * 1.04, PI * 1.96, 12, hair_col, hr * 0.56)
			draw_line(head_c + Vector2(-hr * 0.84, -hr * 0.30), head_c + Vector2(-hr * 0.92 + sway, hr * 0.72), hair_col, hr * 0.32)
			draw_line(head_c + Vector2(hr * 0.84, -hr * 0.30), head_c + Vector2(hr * 0.92 + sway, hr * 0.72), hair_col, hr * 0.32)
			draw_circle(head_c + Vector2(hr * 0.30 * dir, -hr * 0.78), hr * 0.30, hair_col.lightened(0.07))
		"afro":
			draw_arc(head_c + Vector2(0, hr * 0.02), hr * 0.92, PI * 1.10, PI * 1.90, 12, hair_col, hr * 0.34)
			draw_circle(head_c + Vector2(-hr * 0.24, -hr * 0.66), hr * 0.48, hair_col)
			draw_circle(head_c + Vector2(hr * 0.28, -hr * 0.70), hr * 0.52, hair_col)
			draw_circle(head_c + Vector2(0, -hr * 0.92), hr * 0.50, hair_col.lightened(0.06))
		"ponytail":
			draw_arc(head_c + Vector2(0, hr * 0.02), hr * 0.90, PI * 1.04, PI * 1.96, 12, hair_col, hr * 0.46)
			draw_line(head_c + Vector2(dir * hr * 0.10, -hr * 0.86), head_c + Vector2(dir * hr * 0.56, -hr * 0.62), hair_col, hr * 0.26)
		"bald":
			draw_arc(head_c + Vector2(-hr * 0.18, -hr * 0.52), hr * 0.30, PI * 0.95, PI * 1.55, 8, Color(1, 1, 1, 0.28), hr * 0.12)
		_:
			# Short crop with a slight quiff toward the facing direction.
			draw_arc(head_c + Vector2(0, hr * 0.04), hr * 0.90, PI * 1.02, PI * 1.98, 12, hair_col, hr * 0.54)
			draw_circle(head_c + Vector2(dir * hr * 0.28, -hr * 0.76), hr * 0.34, hair_col.lightened(0.06))
			draw_circle(head_c + Vector2(-dir * hr * 0.10, -hr * 0.82), hr * 0.28, hair_col)


func _draw_ball() -> void:
	var ground := _screen(Vector2(_ball.x, _ball.z))
	var height_px: float = _ball.y * _scale
	var s := ground - Vector2(0, height_px)
	var r: float = maxf(3.2, _scale * 0.17)
	# Motion trail while the ball is moving fast or airborne.
	if _ball_trail.size() > 1:
		for i in range(_ball_trail.size() - 1):
			var tb: Vector3 = _ball_trail[i]
			var fade: float = float(i + 1) / float(_ball_trail.size())
			var tp := _screen(Vector2(tb.x, tb.z)) - Vector2(0, tb.y * _scale)
			draw_circle(tp, r * (0.35 + 0.45 * fade), Color(1, 1, 1, 0.06 + 0.13 * fade))
	# Height cue: shadow shrinks/fades with height and a faint vertical guide for lofted balls.
	var shadow_k: float = clampf(1.0 - _ball.y * 0.11, 0.28, 1.0)
	var sh_r: float = r * (0.95 + 0.35 * (1.0 - shadow_k))
	var sh_col: Color = Color(0, 0, 0, 0.16 + 0.18 * shadow_k)
	_ellipse(ground + Vector2(r * 0.18, r * 0.22), sh_r * 1.25 * shadow_k, sh_r * 0.62 * shadow_k, sh_col)
	_ellipse(ground + Vector2(r * 0.10, r * 0.14), sh_r * 0.72 * shadow_k, sh_r * 0.34 * shadow_k, Color(0, 0, 0, 0.10 + 0.10 * shadow_k))
	if _ball.y > 0.55:
		var h_a: float = clampf((_ball.y - 0.55) / 2.8, 0.0, 1.0)
		draw_line(ground, ground.lerp(s, 0.22), Color(1, 1, 1, 0.10 * h_a), maxf(1.0, r * 0.12))
		draw_arc(ground, r * (1.2 + 0.25 * h_a), 0.0, TAU, 18, Color(1, 1, 1, 0.07 * h_a), 1.0)
	# Ball panel pattern (slightly larger when high for depth readability).
	var draw_r: float = r * (1.0 + clampf(_ball.y, 0.0, 2.2) * 0.03)
	draw_circle(s + Vector2(0, 1.0), draw_r + maxf(1.0, draw_r * 0.18), Color(0, 0, 0, 0.18))
	draw_circle(s, draw_r + maxf(1.0, draw_r * 0.18), Color("14181F"))
	draw_circle(s, draw_r, Color("F7F7F2"))
	draw_circle(s + Vector2(-draw_r * 0.28, -draw_r * 0.24), draw_r * 0.36, Color("171B22"))
	draw_circle(s + Vector2(draw_r * 0.42, draw_r * 0.34), draw_r * 0.22, Color(0.10, 0.11, 0.13, 0.8))
	draw_circle(s + Vector2(-draw_r * 0.46, draw_r * 0.42), draw_r * 0.18, Color(0.10, 0.11, 0.13, 0.65))
	draw_circle(s + Vector2(-draw_r * 0.32, -draw_r * 0.34), draw_r * 0.16, Color(1, 1, 1, 0.85))


func _draw_weather() -> void:
	var w: Dictionary = _result.get("weather", {})
	if w.is_empty():
		return
	var rain: float = float(w.get("rain", 0.0))
	var snow: float = float(w.get("snow", 0.0))
	var fog: float = float(w.get("fog", 0.0))
	var t: float = 0.0 if reduced_motion else _time
	if rain > 0.0:
		# Slanted streaks with per-drop speed variation.
		var drops: int = int(150.0 * rain)
		for i in range(drops):
			var speed: float = 520.0 + float((i * 37) % 190)
			var x: float = fposmod(float(i) * 137.5 + t * 90.0, size.x + 80.0) - 40.0
			var y: float = fposmod(float(i) * 71.3 + t * speed, size.y + 30.0) - 15.0
			var ln: float = 12.0 + float((i * 13) % 12)
			draw_line(Vector2(x, y), Vector2(x - ln * 0.35, y + ln), Color(0.72, 0.82, 0.95, 0.24 * rain + 0.06), 1.4)
		# Splash ripples on the pitch area.
		for i in range(int(18.0 * rain)):
			var p: Vector2 = _screen(Vector2(fposmod(sin(float(i) * 91.7) * 43.0 + 40.0, 100.0) - 50.0, fposmod(sin(float(i) * 53.3 + 1.7) * 31.0 + 30.0, 64.0) - 32.0))
			var ph: float = fposmod(t * 1.6 + float(i) * 0.37, 1.0)
			draw_arc(p, 2.0 + ph * 6.0, 0.0, TAU, 10, Color(0.82, 0.90, 1.0, 0.30 * (1.0 - ph) * rain), 1.0)
	if snow > 0.0:
		var flakes: int = int(110.0 * snow)
		for i in range(flakes):
			var x2: float = fposmod(float(i) * 97.1 + sin(t * 0.8 + float(i)) * 26.0 + size.x, size.x)
			var y2: float = fposmod(float(i) * 53.7 + t * (38.0 + float((i * 7) % 30)), size.y)
			var fr: float = 1.2 + float((i * 9) % 5) * 0.35
			draw_circle(Vector2(x2, y2), fr, Color(0.95, 0.97, 1.0, 0.50 * snow))
	if fog > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.82, 0.86, 0.90, 0.13 * fog))


func _is_fenerbahce_club(club) -> bool:
	if club == null:
		return false
	var nm: String = str(club.name).to_lower()
	return nm.contains("fenerbah") or nm.contains("fenerbahce")


func _draw_teto_easter_egg() -> void:
	## Fixed-seat tribune fan (2.5D overlay drawn on the stand): red twin-tail
	## hair, unique dark/red outfit and a Fenerbahçe scarf, next to the
	## "ERDEM'İ SEVİYORUZ" banner. Drawn only on 2D match surface/presentation
	## and does not touch simulation or result data.
	if not _teto_easter_egg:
		return
	var tl := _screen(Vector2(-HALF_W, -HALF_L))
	var br := _screen(Vector2(HALF_W, HALF_L))
	var pitch := Rect2(tl, br - tl)
	var banner_w := 184.0
	var banner_h := 24.0
	var base_x: float = clampf(pitch.position.x - 152.0, 10.0, maxf(10.0, size.x - banner_w - 52.0))
	var base_y: float = clampf(pitch.position.y - 74.0, 10.0, maxf(10.0, size.y - 96.0))
	if size.x <= 0.0 or size.y <= 0.0:
		return
	base_x = minf(base_x, maxf(10.0, size.x - banner_w - 16.0))
	base_y = minf(base_y, maxf(10.0, size.y - 70.0))
	var wave: float = 0.0 if reduced_motion else sin(_time * 3.0) * 1.5
	# Fixed tribune seat.
	var seat := Rect2(base_x, base_y + 36.0, 40.0, 34.0)
	draw_rect(seat, Color(0.08, 0.11, 0.16, 0.92))
	draw_rect(seat, Color(0.75, 0.80, 0.90, 0.45), false, 1.0)
	draw_rect(Rect2(seat.position.x + 5.0, seat.position.y + 4.0, 30.0, 6.0), Color(0.42, 0.48, 0.60, 0.75))
	# Teto chibi: red twin tails and ahoge, unique dark outfit with red trim.
	var cx: float = base_x + 20.0
	var cy: float = base_y + 52.0
	var hair := Color(0.86, 0.18, 0.22)
	var hair_dark := Color(0.55, 0.08, 0.12)
	draw_circle(Vector2(cx - 12.0, cy + 2.0), 6.0, hair_dark)
	draw_circle(Vector2(cx + 12.0, cy + 2.0), 6.0, hair_dark)
	draw_circle(Vector2(cx - 10.0, cy), 4.8, hair)
	draw_circle(Vector2(cx + 10.0, cy), 4.8, hair)
	draw_circle(Vector2(cx - 13.0, cy + 11.0), 4.0, hair)
	draw_circle(Vector2(cx + 13.0, cy + 11.0), 4.0, hair)
	# Outfit / shoulders (dark uniform with red piping, not a club kit).
	draw_rect(Rect2(cx - 11.0, cy + 10.0, 22.0, 12.0), Color(0.12, 0.13, 0.18))
	draw_rect(Rect2(cx - 11.0, cy + 10.0, 3.0, 12.0), hair)
	draw_rect(Rect2(cx + 8.0, cy + 10.0, 3.0, 12.0), hair)
	# Face and hair cap.
	draw_circle(Vector2(cx, cy + 1.0), 9.5, Color(0.97, 0.84, 0.76))
	draw_rect(Rect2(cx - 9.0, cy - 9.0, 18.0, 5.5), hair)
	draw_circle(Vector2(cx - 9.5, cy - 2.0), 4.0, hair)
	draw_circle(Vector2(cx + 9.5, cy - 2.0), 4.0, hair)
	draw_line(Vector2(cx - 2.0, cy - 11.0), Vector2(cx + 3.0, cy - 17.0), hair, 2.0)
	draw_line(Vector2(cx + 3.0, cy - 17.0), Vector2(cx + 6.0, cy - 13.0), hair, 2.0)
	# Eyes.
	draw_circle(Vector2(cx - 3.5, cy + 0.5), 1.6, Color(0.12, 0.12, 0.18))
	draw_circle(Vector2(cx + 3.5, cy + 0.5), 1.6, Color(0.12, 0.12, 0.18))
	# Scarf: navy/yellow Fenerbahçe colours with red ends.
	draw_rect(Rect2(cx - 11.0, cy + 8.0, 22.0, 4.0), Color(0.05, 0.12, 0.36))
	draw_rect(Rect2(cx - 11.0, cy + 9.5, 22.0, 1.2), Color(1.0, 0.86, 0.12))
	draw_rect(Rect2(cx - 12.0, cy + 8.0, 2.5, 5.0), hair)
	# Banner "ERDEM'İ SEVİYORUZ" in the stand beside the fixed seat.
	var bx: float = base_x + 46.0
	var by: float = base_y + 36.0 + wave
	var banner := Rect2(bx, by, banner_w, banner_h)
	draw_rect(Rect2(banner.position.x + 2.0, banner.position.y + 3.0, banner_w, banner_h), Color(0, 0, 0, 0.45))
	draw_rect(banner, Color(0.34, 0.06, 0.10, 0.94))
	draw_rect(banner, Color(1.0, 0.85, 0.2, 0.95), false, 1.5)
	draw_rect(Rect2(bx + banner_w - 24.0, by, 24.0, banner_h), Color(0.05, 0.12, 0.36, 0.95))
	draw_rect(Rect2(bx + banner_w - 24.0, by + banner_h * 0.5 - 2.0, 24.0, 4.0), Color(1.0, 0.86, 0.12, 0.95))
	if _font != null:
		draw_string(_font, Vector2(bx + 9.0, by + 17.0), "ERDEM'İ SEVİYORUZ", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.90, 0.42, 0.98))


func _draw_overlay() -> void:
	_draw_confetti()
	if _goal_flash > 0.0:
		var t_in: float = clampf((2.2 - _goal_flash) / 0.18, 0.0, 1.0)
		var t_out: float = clampf(_goal_flash / 0.45, 0.0, 1.0)
		var a: float = t_in * t_out
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.20 * a))
		var fs: int = clampi(int(size.y * 0.105), 24, 76)
		var text := "GOAL!"
		var team_is_home: bool = _scorer_idx >= 0 and _scorer_idx < 11
		var accent: Color = _home_color.lightened(0.35) if team_is_home else _away_color.lightened(0.35)
		var gold := Color(1.0, 0.85, 0.2, a)
		var tw: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if _font != null else 120.0
		var tx: float = (size.x - tw) * 0.5
		var ty: float = size.y * 0.30
		draw_string(_font, Vector2(tx + 4.0, ty + 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.55 * a))
		draw_string(_font, Vector2(tx, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, gold)
		draw_string(_font, Vector2(tx + 2.0, ty - 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.20 * a))
		var sub := _scorer_name
		if sub != "":
			var sfs: int = int(fs * 0.42)
			var sw: float = _font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x if _font != null else 80.0
			var pill := Rect2((size.x - sw) * 0.5 - 18.0, ty + fs * 0.34, sw + 36.0, sfs + 18.0)
			draw_rect(pill, Color(0.04, 0.06, 0.09, 0.72 * a))
			draw_rect(Rect2(pill.position.x, pill.position.y, 5.0, pill.size.y), Color(accent.r, accent.g, accent.b, a))
			draw_string(_font, Vector2((size.x - sw) * 0.5, ty + fs * 0.34 + sfs + 5.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(1, 1, 1, a))
	# Replay label makes the slow-motion replay state obvious on TV presentation.
	if _font != null and (_replay_active or _replay_pending > 0.0):
		var label := "REPLAY" if _replay_active else "REPLAY..."
		var lfs: int = clampi(int(size.y * 0.028), 12, 20)
		var lw2: float = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x
		var pad := 12.0
		var box_w: float = lw2 + pad * 2.0 + (10.0 if _replay_active else 0.0)
		var bx := size.x - box_w - 18.0
		var by := 18.0
		var pulse: float = 0.85 + 0.15 * sin(_time * 6.0)
		var bg := Color(0.55, 0.06, 0.08, 0.88) if _replay_active else Color(0.10, 0.12, 0.16, 0.78)
		draw_rect(Rect2(bx, by, box_w, lfs + 10.0), bg)
		draw_rect(Rect2(bx, by, 4.0, lfs + 10.0), Color(1.0, 0.85, 0.2, pulse))
		if _replay_active:
			var dot_a: float = 0.35 + 0.65 * (0.5 + 0.5 * sin(_time * 10.0))
			draw_circle(Vector2(bx + 12.0, by + (lfs + 10.0) * 0.5), 3.5, Color(1.0, 0.3, 0.3, dot_a))
			draw_string(_font, Vector2(bx + 22.0, by + lfs + 2.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, Color(1, 1, 1, 0.96))
		else:
			draw_string(_font, Vector2(bx + pad, by + lfs + 2.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, Color(1, 1, 1, 0.90))
	# Key-event / key-chance pill below the top safe area (goal has its own flash).
	if _toast_time > 0.0 and _font != null and _toast_text != "":
		var elapsed: float = _toast_total - _toast_time
		var ta: float = clampf(minf(elapsed / 0.14, _toast_time / 0.40), 0.0, 1.0)
		if ta > 0.01:
			var mfs: int = clampi(int(size.x * 0.019), 14, 24)
			var sfs2: int = maxi(10, int(mfs * 0.68))
			var mw: float = _font.get_string_size(_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, mfs).x
			var sw2: float = _font.get_string_size(_toast_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs2).x if _toast_sub != "" else 0.0
			var pill_w: float = maxf(mw, sw2) + 52.0
			var pill_h: float = float(mfs + sfs2) + (18.0 if _toast_sub != "" else 8.0)
			var px: float = (size.x - pill_w) * 0.5
			var py: float = size.y * 0.115
			draw_rect(Rect2(px + 2.0, py + 3.0, pill_w, pill_h), Color(0, 0, 0, 0.34 * ta))
			draw_rect(Rect2(px, py, pill_w, pill_h), Color(0.04, 0.06, 0.09, 0.88 * ta))
			draw_rect(Rect2(px, py, 4.0, pill_h), Color(_toast_col.r, _toast_col.g, _toast_col.b, ta))
			draw_rect(Rect2(px, py, pill_w, 1.0), Color(1, 1, 1, 0.12 * ta))
			draw_string(_font, Vector2(px + 18.0, py + mfs + 4.0), _toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, mfs, Color(_toast_col.r, _toast_col.g, _toast_col.b, ta))
			if _toast_sub != "":
				draw_string(_font, Vector2(px + 18.0, py + mfs + sfs2 + 10.0), _toast_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs2, Color(1, 1, 1, 0.88 * ta))


# ------------------------------------------------------------------ control

func pause_at(minute: float) -> void:
	_cancel_replay()
	## Stops the replay at `minute` and emits `halted` (interactive half time).
	_pause_at = minute
	_paused = false
	_halted_sent = false


func _cancel_replay() -> void:
	_replay_pending = 0.0
	if _replay_active:
		_replay_active = false
		_speed = _replay_return_speed
		_speed_mult = _replay_return_speed_mult


func has_replay() -> bool:
	return _last_goal_minute >= 0.0 and not _finished


func replay_last_goal() -> bool:
	## Rewinds to just before the last goal, plays it in slow motion and
	## returns to the live minute. Purely presentational: the result does not change.
	if _last_goal_minute < 0.0 or _finished or _replay_active:
		return false
	_replay_pending = 0.0
	_replay_active = true
	_replay_return_minute = _minute
	_replay_return_speed = _speed
	_replay_return_speed_mult = _speed_mult
	_replay_until = _last_goal_minute + 0.5
	_minute = maxf(0.0, _last_goal_minute - 0.6)
	_speed = _replay_return_speed * 0.45
	if _speed_mult <= 0.01:
		_speed_mult = 1.0
	return true


func resume_with(result: Dictionary) -> void:
	## Continues into the second half with the merged 90-minute result. The
	## clock stays at 45', events up to and including half time are considered
	## seen, half-time substitutions are already on the pitch and the second
	## half plays from minute 46 onward.
	_cancel_replay()
	_result = result
	_replay_active = false
	_replay_pending = 0.0
	_pause_at = -1.0
	_paused = false
	_halted_sent = false
	_finished = false
	var at1r: int = int(result.get("added_time_1", result.get("added_time", result.get("halftime", {}).get("added_time", 0))))
	var ht_min: float = 45.99 if at1r > 0 else 45.0
	_minute = 46.0
	_load_result_data(result, ht_min, true)
	_celebrate = 0.0
	_goal_flash = 0.0
	_shake = 0.0
	_frustration_time = 0.0
	_frustration_idx = -1
	_action_time = 0.0
	_action_kind = ""
	_action_idx = -1
	_action_dir = 1.0
	_ctx_cool = 0.0
	_toast_time = 0.0
	_toast_text = ""
	_toast_sub = ""
	_important_time = 0.0
	_scorer_idx = -1
	_scorer_name = ""
	_carrier_idx = -1
	_last_carrier_idx = -1
	_last_mover_idx = -1
	_ball_trail.clear()
	_confetti.clear()
	last_event_text = "Second half"
	last_event_minute = 45
	queue_redraw()


func _halt_at_pause() -> void:
	_minute = _pause_at
	while _event_index < _events.size() and float(_events[_event_index]["minute"]) <= _minute:
		_apply_event(_events[_event_index])
		_event_index += 1
	queue_redraw()
	_paused = true
	if not _halted_sent:
		_halted_sent = true
		halted.emit()


func skip() -> void:
	_cancel_replay()
	if _finished:
		return
	# If we're before a configured halt point (e.g. first half), skip to that halt.
	if _pause_at > 0.0 and _minute < _pause_at:
		_halt_at_pause()
		return
	# Already halted at the pause point; nothing sensible to skip past here.
	if _paused and _pause_at > 0.0 and _minute >= _pause_at:
		queue_redraw()
		return
	while _event_index < _events.size():
		_apply_event(_events[_event_index])
		_event_index += 1
	var at2s: int = int(_result.get("added_time_2", 0))
	var end_limit: float = 90.99 if at2s > 0 else 90.0
	_minute = end_limit
	_finished = true
	last_event_text = "Full time"
	last_event_minute = 90
	queue_redraw()
	finished.emit()


func get_minute() -> int:
	return clampi(int(_minute), 0, 90)


func is_finished() -> bool:
	return _finished


func home_goals() -> int:
	return _home_goals


func away_goals() -> int:
	return _away_goals
