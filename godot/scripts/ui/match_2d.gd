extends Control
## Professional 2D match presentation: a top-down broadcast pitch drawn from
## the positional simulation timeline. Players are drawn as small figures with
## kit colours, shirt numbers, skin tone, run cycles and a possession ring; the
## ball follows the recorded physical trajectory with height and shadow.

signal finished
signal halted

const UI = preload("res://scripts/ui/ui.gd")
const Commentary = preload("res://scripts/core/commentary.gd")
const PlayerRealism = preload("res://scripts/core/player_realism.gd")

const PITCH_L := 105.0
const PITCH_W := 68.0
const HALF_L := 52.5
const HALF_W := 34.0
const MATCH_DURATION := 150.0  # default: full match in 2.5 real minutes (watchable)

const SKIN_TONES := [Color("F1C7A3"), Color("E0AC7E"), Color("C68863"), Color("8D5524"), Color("5C3317"), Color("F5D0B0")]
const HAIR_TONES := [Color("1B1410"), Color("2C1E12"), Color("4A2E17"), Color("7A5127"), Color("C9A45C"), Color("101010"), Color("5B3A1E")]
const CAMERA_MODES := ["broadcast", "full", "tactical", "ball", "free"]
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
var _speed := 90.0 / MATCH_DURATION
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

# Display state
var _pos: Array = []
var _p_speed := PackedFloat32Array()
var _p_phase := PackedFloat32Array()
var _p_skin: Array = []
var _p_hair: Array = []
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

# Colours
var _home_color := Color("1B5E3B")
var _away_color := Color("B71C1C")
var _home_alt := Color("FFFFFF")
var _away_alt := Color("111111")
var _home_gk := Color("F9A825")
var _away_gk := Color("00ACC1")

# Events / presentation
var last_event_text := "Kick-off"
var last_event_minute := 0
var last_event_team := ""
var _scorer_idx := -1
var _celebrate := 0.0
var _goal_flash := 0.0
var _scorer_name := ""
var _carrier_idx := -1

var _font: Font
var _scale := 10.0
var _origin := Vector2.ZERO


func setup(world, result: Dictionary) -> void:
	_world = world
	_result = result
	_events = result.get("events", []).duplicate(true)
	var tl: Dictionary = result.get("timeline", {})
	if not tl.is_empty():
		_tl_players = tl.get("players", PackedFloat32Array())
		_tl_ball = tl.get("ball", PackedFloat32Array())
		_tl_record = int(tl.get("record_every", 5))
		_tl_frames = _tl_players.size() / 44
		_tl_ball_frames = _tl_ball.size() / 3
	var lineups: Dictionary = result.get("lineups", {})
	var hlu: Array = lineups.get("home", [])
	var alu: Array = lineups.get("away", [])
	_home_lineup = hlu.duplicate()
	_away_lineup = alu.duplicate()
	var home = world.clubs.get(result.get("home_id", ""))
	var away = world.clubs.get(result.get("away_id", ""))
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
	_font = UI.bold_font()
	_load_textures()
	_home_pattern = _kit_pattern(result.get("home_id", ""))
	_away_pattern = _kit_pattern(result.get("away_id", ""))
	_pos.clear()
	for i in range(22):
		_pos.append(Vector2.ZERO)
	_p_speed.resize(22)
	_p_phase.resize(22)
	_p_skin.clear()
	_p_hair.clear()
	for i in range(22):
		_p_skin.append(SKIN_TONES[(i * 7919 + 13) % SKIN_TONES.size()])
		_p_hair.append(HAIR_TONES[(i * 5077 + 5) % HAIR_TONES.size()])
	_ball = Vector3(0, 0.11, 0)
	_ball_trail.clear()
	_confetti.clear()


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
	_update_confetti(delta)
	if _replay_active:
		_minute = minf(_replay_until, _minute + delta * _speed * _speed_mult)
		_sample_timeline(delta)
		_update_camera(delta)
		queue_redraw()
		if _minute >= _replay_until:
			_replay_active = false
			_minute = _replay_return_minute
			_speed = _replay_return_speed
		return
	_minute = minf(90.0, _minute + delta * _speed * _speed_mult)
	if _pause_at > 0.0 and _minute >= _pause_at:
		_minute = _pause_at
	while _event_index < _events.size() and float(_events[_event_index]["minute"]) <= _minute:
		_apply_event(_events[_event_index])
		_event_index += 1
	if _replay_pending > 0.0:
		_replay_pending = maxf(0.0, _replay_pending - delta)
		if _replay_pending == 0.0 and has_replay():
			replay_last_goal()
	if _celebrate > 0.0:
		_celebrate = maxf(0.0, _celebrate - delta)
	if _goal_flash > 0.0:
		_goal_flash = maxf(0.0, _goal_flash - delta)
	_sample_timeline(delta)
	_update_camera(delta)
	queue_redraw()
	if _pause_at > 0.0 and _minute >= _pause_at:
		_paused = true
		if not _halted_sent:
			_halted_sent = true
			halted.emit()
		return
	if _minute >= 90.0 and _event_index >= _events.size():
		_minute = 90.0
		_finished = true
		last_event_text = "Full time"
		last_event_minute = 90
		finished.emit()


func _apply_event(ev: Dictionary) -> void:
	var team: String = str(ev.get("team", "home"))
	last_event_minute = int(ev.get("minute", 0))
	last_event_team = team
	var pname := ""
	if _world != null:
		var p = _world.players.get(ev.get("player", ""))
		if p != null:
			pname = p.short_name()
	match str(ev["type"]):
		"goal":
			if team == "home":
				_home_goals += 1
			else:
				_away_goals += 1
			_last_goal_minute = float(last_event_minute)
			_replay_pending = 0.0 if reduced_motion else 3.0
			_celebrate = 2.8
			_goal_flash = 0.0 if reduced_motion else 2.2
			_scorer_name = pname
			_scorer_idx = _rig_index_for(str(ev.get("player", "")), team)
			_spawn_confetti(team)
		"sub":
			var out_id := str(ev.get("out", ""))
			var in_id := str(ev.get("player", ""))
			var line: Array = _home_lineup if team == "home" else _away_lineup
			var li := line.find(out_id)
			if li >= 0 and in_id != "":
				line[li] = in_id
	last_event_text = Commentary.line(ev, _world, str(_result.get("home_name", "Home")), str(_result.get("away_name", "Away")), _home_goals, _away_goals)


func _rig_index_for(player_id: String, team: String) -> int:
	if player_id == "":
		return -1
	if team == "home":
		return _home_lineup.find(player_id)
	return 11 + _away_lineup.find(player_id)


func _sample_timeline(delta: float) -> void:
	if _tl_frames <= 0:
		return
	var tick: float = _minute * 60.0
	var fi: float = tick / float(_tl_record)
	var i0: int = clampi(int(floor(fi)), 0, _tl_frames - 1)
	var i1: int = mini(i0 + 1, _tl_frames - 1)
	var t: float = clampf(fi - float(i0), 0.0, 1.0)
	var smooth: float = clampf(delta * 10.0, 0.0, 1.0)
	for k in range(22):
		var o0: int = (i0 * 22 + k) * 2
		var o1: int = (i1 * 22 + k) * 2
		var a := Vector2(_tl_players[o0], _tl_players[o0 + 1])
		var b := Vector2(_tl_players[o1], _tl_players[o1 + 1])
		_p_speed[k] = lerpf(_p_speed[k], clampf(a.distance_to(b) / float(_tl_record), 0.0, 10.0), smooth)
		_pos[k] = (_pos[k] as Vector2).lerp(a.lerp(b, t), smooth)
	var bi: int = clampi(int(tick), 0, _tl_ball_frames - 1)
	var bj: int = mini(bi + 1, _tl_ball_frames - 1)
	var bt: float = clampf(tick - float(bi), 0.0, 1.0)
	var bp0 := Vector3(_tl_ball[bi * 3], _tl_ball[bi * 3 + 1], _tl_ball[bi * 3 + 2])
	var bp1 := Vector3(_tl_ball[bj * 3], _tl_ball[bj * 3 + 1], _tl_ball[bj * 3 + 2])
	_ball = _ball.lerp(bp0.lerp(bp1, bt), smooth)
	_ball_speed = lerpf(_ball_speed, bp0.distance_to(bp1), smooth)
	if _ball_trail.is_empty() or (_ball_trail[_ball_trail.size() - 1] as Vector3).distance_to(_ball) > 0.22:
		if _ball_speed > 0.06 or _ball.y > 0.35:
			_ball_trail.append(_ball)
			if _ball_trail.size() > 10:
				_ball_trail.pop_front()
	elif _ball_speed < 0.02 and _ball_trail.size() > 0:
		_ball_trail.pop_front()
	for k in range(22):
		_p_phase[k] += delta * (3.0 + _p_speed[k] * 2.4)
	_carrier_idx = -1
	var best := 1.6
	for k in range(22):
		var d: float = (_pos[k] as Vector2).distance_to(Vector2(_ball.x, _ball.z))
		if d < best:
			best = d
			_carrier_idx = k


func _view_margin() -> float:
	## The full/tactical camera leaves room for the stadium bowl; the follow
	## cameras pull closer to the turf.
	return 56.0 if _camera_mode == "full" or _camera_mode == "tactical" else 24.0


func _update_camera(delta: float) -> void:
	var zoom_target := 1.0
	match _camera_mode:
		"broadcast":
			zoom_target = 1.05
			_cam_target = Vector2(_ball.x * 0.72, _ball.z * 0.72)
		"full", "tactical":
			zoom_target = 1.0 if _camera_mode == "full" else 1.05
			_cam_target = Vector2.ZERO
		"ball":
			zoom_target = 2.2
			_cam_target = Vector2(_ball.x, _ball.z)
		"free":
			zoom_target = 1.8
			_cam_target = _free_pan
	# Clamp so the pitch never leaves the viewport.
	var margin := _view_margin()
	var avail := size - Vector2(margin * 2.0, margin * 2.0)
	# For zoomed follow modes the clamp is computed from the fitted scale.
	var fit_margin := 24.0
	var fit_avail := size - Vector2(fit_margin * 2.0, fit_margin * 2.0)
	var base: float = minf(fit_avail.x / PITCH_L, fit_avail.y / PITCH_W)
	var scale: float = base * zoom_target
	if zoom_target <= 1.06:
		base = minf(avail.x / PITCH_L, avail.y / PITCH_W)
		scale = base * zoom_target
	var half_view := size * 0.5 / scale
	var max_c := Vector2(maxf(0.0, HALF_W - half_view.x), maxf(0.0, HALF_L - half_view.y))
	_cam_target.x = clampf(_cam_target.x, -max_c.x, max_c.x)
	_cam_target.y = clampf(_cam_target.y, -max_c.y, max_c.y)
	_cam_zoom = lerpf(_cam_zoom, zoom_target, clampf(delta * 2.2, 0.0, 1.0))
	_cam_center = _cam_center.lerp(_cam_target, clampf(delta * 3.0, 0.0, 1.0))


# ------------------------------------------------------------------ input (free camera)

func _gui_input(event: InputEvent) -> void:
	if _camera_mode != "free":
		return
	if event is InputEventMouseButton:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_free_pan -= event.relative / maxf(_scale, 0.1)
	elif event is InputEventScreenDrag:
		_free_pan -= event.relative / maxf(_scale, 0.1)
	elif event is InputEventScreenTouch:
		_dragging = event.pressed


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
	_origin = size * 0.5 - Vector2(_cam_center.y, _cam_center.x) * _scale
	_draw_pitch()
	_draw_players()
	_draw_ball()
	_draw_weather()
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
		var depth: float = 2.0 * _scale * side
		var net_col := Color(1, 1, 1, 0.42)
		# Net shading fill.
		var net_poly := PackedVector2Array([g1, g2, g2 + Vector2(depth, 0), g1 + Vector2(depth, 0)])
		draw_colored_polygon(net_poly, Color(1, 1, 1, 0.07))
		for k in range(1, 9):
			var x: float = lerpf(g1.x, g2.x, float(k) / 9.0)
			draw_line(Vector2(x, g1.y), Vector2(x, g1.y) + Vector2(depth, 0), net_col, 1.0)
		for k in range(1, 4):
			var yy: float = float(k) / 4.0
			draw_line(Vector2(g1.x, g1.y) + Vector2(depth * yy, 0), Vector2(g2.x, g2.y) + Vector2(depth * yy, 0), net_col, 1.0)
		# Posts + crossbar.
		draw_line(g1 + Vector2(1.0, 1.5), g2 + Vector2(1.0, 1.5), Color(0, 0, 0, 0.35), maxf(3.0, lw * 1.9))
		draw_line(g1, g2, Color.WHITE, maxf(2.4, lw * 1.6))
		draw_line(g1, g1 + Vector2(depth, 0), Color.WHITE, maxf(2.0, lw * 1.3))
		draw_line(g2, g2 + Vector2(depth, 0), Color.WHITE, maxf(2.0, lw * 1.3))
		draw_line(g1 + Vector2(depth, 0), g2 + Vector2(depth, 0), Color(1, 1, 1, 0.75), maxf(1.4, lw))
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


func _draw_ad_ring(pitch: Rect2) -> void:
	var outer: Rect2 = pitch.grow(22.0)
	var inner: Rect2 = pitch.grow(11.0)
	draw_rect(outer, Color("0B1016"))
	var colors: Array = [_home_color, Color("151D27"), _away_color, Color("1F2834"), Color("D4AF37"), Color("F5F5F5")]
	var words: Array = [str(_result.get("home_name", "HOME")).to_upper(), "UFU", str(_result.get("away_name", "AWAY")).to_upper(), "ULTIMATE FOOTBALL", "GODOT 4.8", "LIVE"]
	var seg_w := 104.0
	var band_h: float = 10.0
	for side in [-1.0, 1.0]:
		var x: float = inner.position.x
		var idx := 0 if side < 0.0 else 2
		while x < inner.end.x - 0.5:
			var w: float = minf(seg_w, inner.end.x - x)
			var col: Color = colors[idx % colors.size()]
			var y: float = outer.position.y if side < 0.0 else inner.end.y
			draw_rect(Rect2(x, y, w - 1.5, band_h), col)
			draw_rect(Rect2(x, y, w - 1.5, 1.0), Color(1, 1, 1, 0.14))
			draw_rect(Rect2(x, y + band_h - 1.0, w - 1.5, 1.0), Color(0, 0, 0, 0.35))
			var word: String = words[idx % words.size()]
			if _font != null:
				var fs: int = 8
				var tw: float = _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				if tw < w - 10.0:
					var tc: Color = Color("101418") if col.get_luminance() > 0.62 else Color(1, 1, 1, 0.86)
					draw_string(_font, Vector2(x + (w - tw) * 0.5, y + 8.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)
			x += seg_w
			idx += 1
	for side in [-1.0, 1.0]:
		var y2: float = inner.position.y
		var idx2 := 1 if side < 0.0 else 0
		while y2 < inner.end.y - 0.5:
			var h2: float = minf(seg_w, inner.end.y - y2)
			var col2: Color = colors[idx2 % colors.size()]
			var x2: float = outer.position.x if side < 0.0 else inner.end.x
			draw_rect(Rect2(x2, y2, band_h, h2 - 1.5), col2)
			draw_rect(Rect2(x2, y2, 1.0, h2 - 1.5), Color(1, 1, 1, 0.10))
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


func _draw_players() -> void:
	# Draw in pitch-length order so the nearer player overlaps correctly.
	var order: Array = []
	for k in range(22):
		order.append([(_pos[k] as Vector2).y, k])
	order.sort_custom(func(a, b): return a[0] > b[0])
	# Captains: the highest-leadership player in each starting XI.
	var home_cap := -1
	var away_cap := -1
	var home_best := -1.0
	var away_best := -1.0
	for k in range(22):
		var is_home_k: bool = k < 11
		var ci_k: int = k if is_home_k else k - 11
		var lu_k: Array = _home_lineup if is_home_k else _away_lineup
		var pid_k: String = str(lu_k[ci_k]) if ci_k < lu_k.size() else ""
		if _world != null and _world.players.has(pid_k):
			var lead_k: float = float(_world.players[pid_k].leadership)
			if is_home_k and lead_k > home_best:
				home_best = lead_k
				home_cap = k
			elif not is_home_k and lead_k > away_best:
				away_best = lead_k
				away_cap = k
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
		var pid: String = str(lineup[club_idx]) if club_idx < lineup.size() else ""
		if _world != null and _world.players.has(pid):
			num = int(_world.players[pid].squad_number)
		_draw_player(_pos[k], kit, alt, is_gk, num, _p_speed[k], _p_phase[k], k, k == home_cap or k == away_cap, pattern)


func _draw_player(p: Vector2, kit: Color, alt: Color, is_gk: bool, num: int, speed: float, phase: float, idx: int, is_captain: bool = false, pattern: int = 0) -> void:
	var s := _screen(p)
	# 2.5D depth cue: figures nearer the bottom of the screen read slightly larger.
	var depth: float = clampf((p.x + HALF_W) / PITCH_W, 0.0, 1.0)
	var ds: float = lerpf(0.88, 1.12, depth)
	var r: float = maxf(3.4, _scale * 0.64) * ds
	var amp: float = clampf(speed / 8.0, 0.0, 1.0)
	var swing: float = sin(phase) * amp * r * 1.05
	var walk_phase: float = phase * 0.7
	# Soft two-lobe ground shadow.
	draw_circle(s + Vector2(r * 0.34, r * 0.55), r * 0.98, Color(0, 0, 0, 0.24))
	draw_circle(s + Vector2(r * 0.58, r * 0.46), r * 0.60, Color(0, 0, 0, 0.16))
	# Possession pulse ring under the ball carrier.
	if idx == _carrier_idx:
		var pulse: float = 0.0 if reduced_motion else 0.5 + 0.5 * sin(_time * 6.0)
		draw_arc(s, r * (1.48 + 0.08 * pulse), 0.0, TAU, 24, Color(1.0, 0.85, 0.25, 0.90), maxf(1.6, r * 0.20))
		draw_arc(s, r * (1.82 + 0.12 * pulse), 0.0, TAU, 24, Color(1.0, 0.85, 0.25, 0.28), maxf(1.0, r * 0.10))
	# Legs: shorts, socks and boots with a run cycle.
	var hip_l: Vector2 = s + Vector2(-r * 0.34, r * 0.22)
	var hip_r: Vector2 = s + Vector2(r * 0.34, r * 0.22)
	var foot_l: Vector2 = hip_l + Vector2(swing * 0.9, r * 0.66 - absf(swing) * 0.18)
	var foot_r: Vector2 = hip_r + Vector2(-swing * 0.9, r * 0.66 - absf(swing) * 0.18)
	var shorts_col: Color = alt.darkened(0.15) if not is_gk else Color("20262E")
	draw_line(hip_l, hip_l.lerp(foot_l, 0.5), shorts_col, maxf(1.8, r * 0.36))
	draw_line(hip_r, hip_r.lerp(foot_r, 0.5), shorts_col, maxf(1.8, r * 0.36))
	var leg_col: Color = _p_skin[idx].darkened(0.08)
	draw_line(hip_l.lerp(foot_l, 0.5), foot_l, leg_col, maxf(1.5, r * 0.28))
	draw_line(hip_r.lerp(foot_r, 0.5), foot_r, leg_col, maxf(1.5, r * 0.28))
	draw_circle(foot_l, maxf(1.3, r * 0.21), Color("12161C"))
	draw_circle(foot_r, maxf(1.3, r * 0.21), Color("12161C"))
	# Arms swinging in opposite phase.
	var arm_l: Vector2 = s + Vector2(-r * 0.88, r * (0.16 - 0.16 * sin(phase) * amp))
	var arm_r: Vector2 = s + Vector2(r * 0.88, r * (0.16 + 0.16 * sin(phase) * amp))
	draw_line(s + Vector2(-r * 0.66, -r * 0.10), arm_l, kit.darkened(0.14), maxf(1.5, r * 0.27))
	draw_line(s + Vector2(r * 0.66, -r * 0.10), arm_r, kit.darkened(0.14), maxf(1.5, r * 0.27))
	# Torso rim + shirt.
	draw_circle(s + Vector2(0, r * 0.07), r * 1.04, Color(0, 0, 0, 0.30))
	draw_circle(s, r, kit)
	# Kit pattern.
	if not is_gk:
		var alt_a := Color(alt.r, alt.g, alt.b, 0.88)
		if pattern == 1:
			for sx in [-0.40, 0.0, 0.40]:
				draw_line(s + Vector2(sx * r, -r * 0.66), s + Vector2(sx * r, r * 0.66), alt_a, maxf(1.2, r * 0.24))
		elif pattern == 2:
			draw_line(s + Vector2(-r * 0.58, -r * 0.5), s + Vector2(r * 0.58, r * 0.5), alt_a, maxf(1.5, r * 0.36))
		else:
			draw_arc(s, r * 0.66, PI * 0.10, PI * 0.90, 12, alt_a, maxf(1.0, r * 0.20))
	else:
		draw_arc(s, r * 0.62, PI * 0.10, PI * 0.90, 10, Color(1, 1, 1, 0.35), maxf(1.0, r * 0.18))
	# Glossy shoulder highlight.
	draw_circle(s + Vector2(-r * 0.28, -r * 0.34), r * 0.36, Color(1, 1, 1, 0.10))
	# Hands / gloves.
	if is_gk:
		draw_circle(arm_l, maxf(1.2, r * 0.21), Color("F4F6F8"))
		draw_circle(arm_r, maxf(1.2, r * 0.21), Color("F4F6F8"))
	else:
		draw_circle(arm_l, maxf(1.0, r * 0.16), _p_skin[idx])
		draw_circle(arm_r, maxf(1.0, r * 0.16), _p_skin[idx])
	# Captain's armband on the left sleeve.
	if is_captain:
		var bc: Vector2 = s + Vector2(-r * 0.86, -r * 0.02)
		draw_line(bc + Vector2(-r * 0.08, -r * 0.13), bc + Vector2(-r * 0.22, r * 0.16), Color("FFD54F"), maxf(2.2, r * 0.28))
	# Arms raised while celebrating.
	if _celebrate > 0.0 and idx == _scorer_idx:
		draw_line(arm_l, arm_l + Vector2(-r * 0.22, -r * 0.88), kit, maxf(1.6, r * 0.28))
		draw_line(arm_r, arm_r + Vector2(r * 0.22, -r * 0.88), kit, maxf(1.6, r * 0.28))
		draw_circle(arm_l + Vector2(-r * 0.22, -r * 0.88), maxf(1.1, r * 0.17), _p_skin[idx])
		draw_circle(arm_r + Vector2(r * 0.22, -r * 0.88), maxf(1.1, r * 0.17), _p_skin[idx])
	# Head with hair and a drop shadow.
	var head_c: Vector2 = s + Vector2(0, -r * 1.02)
	draw_circle(head_c + Vector2(r * 0.10, r * 0.14), r * 0.56, Color(0, 0, 0, 0.24))
	draw_circle(head_c, r * 0.52, _p_skin[idx])
	_draw_hair(head_c, r * 0.52, idx, walk_phase)
	# Shirt number with a dark outline for legibility.
	if num > 0 and _font != null and r >= 4.6:
		var fs: int = clampi(int(r * 0.95), 6, 16)
		var nx: float = s.x - r
		var ny: float = s.y + fs * 0.34
		draw_string(_font, Vector2(nx + 1.0, ny + 1.2), str(num), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(0, 0, 0, 0.55))
		draw_string(_font, Vector2(nx, ny), str(num), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(1, 1, 1, 0.96))


func _draw_hair(head_c: Vector2, hr: float, idx: int, phase: float) -> void:
	var hair_col: Color = _p_hair[idx]
	var style: int = idx % 4
	if style == 0:
		# Short crop cap on the upper half.
		draw_arc(head_c + Vector2(0, hr * 0.05), hr * 0.86, PI * 1.04, PI * 1.96, 10, hair_col, hr * 0.62)
	elif style == 1:
		# Buzz cut: thin crescent.
		draw_arc(head_c, hr * 0.90, PI * 1.08, PI * 1.92, 10, hair_col, hr * 0.36)
	elif style == 2:
		# Curly / afro: a slightly larger rounded cap.
		draw_circle(head_c + Vector2(0, -hr * 0.30), hr * 0.86, hair_col)
		draw_circle(head_c + Vector2(0, hr * 0.04), hr * 0.70, _p_skin[idx])
		draw_circle(head_c + Vector2(-hr * 0.30, -hr * 0.34), hr * 0.34, hair_col.lightened(0.06))
	else:
		# Side-part / longer hair: asymmetric sweep.
		draw_arc(head_c + Vector2(-hr * 0.08, 0), hr * 0.86, PI * 1.02, PI * 1.92, 10, hair_col, hr * 0.58)
		var swing: float = sin(phase) * hr * 0.12
		draw_line(head_c + Vector2(hr * 0.58, -hr * 0.30), head_c + Vector2(hr * 0.66 + swing, hr * 0.22), hair_col, hr * 0.30)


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
	# Shadow shrinks and fades with height.
	var shadow_k: float = clampf(1.0 - _ball.y * 0.12, 0.35, 1.0)
	draw_circle(ground + Vector2(r * 0.2, r * 0.25), r * 1.15 * shadow_k, Color(0, 0, 0, 0.30 * shadow_k))
	# Ball panel pattern.
	draw_circle(s, r + maxf(1.0, r * 0.18), Color("14181F"))
	draw_circle(s, r, Color("F7F7F2"))
	draw_circle(s + Vector2(-r * 0.28, -r * 0.24), r * 0.36, Color("171B22"))
	draw_circle(s + Vector2(r * 0.42, r * 0.34), r * 0.22, Color(0.10, 0.11, 0.13, 0.8))
	draw_circle(s + Vector2(-r * 0.46, r * 0.42), r * 0.18, Color(0.10, 0.11, 0.13, 0.65))
	draw_circle(s + Vector2(-r * 0.32, -r * 0.34), r * 0.16, Color(1, 1, 1, 0.85))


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


func _draw_overlay() -> void:
	_draw_confetti()
	if _goal_flash > 0.0:
		var a: float = clampf(_goal_flash / 2.2, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.22 * a))
		var fs: int = clampi(int(size.y * 0.105), 24, 76)
		var text := "GOAL!"
		var team_is_home: bool = _scorer_idx >= 0 and _scorer_idx < 11
		var accent: Color = _home_color.lightened(0.35) if team_is_home else _away_color.lightened(0.35)
		var gold := Color(1.0, 0.85, 0.2, a)
		var tw: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if _font != null else 120.0
		var tx: float = (size.x - tw) * 0.5
		var ty: float = size.y * 0.29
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
	_replay_until = _last_goal_minute + 0.5
	_minute = maxf(0.0, _last_goal_minute - 0.6)
	_speed = _replay_return_speed * 0.45
	return true


func resume_with(result: Dictionary) -> void:
	_cancel_replay()
	## Continues the replay into the second half with the merged match result.
	## Events already shown (first-half minutes 0-44) are skipped; the clock is
	## expected to be at the pause minute (45).
	_result = result
	_replay_active = false
	_events = result.get("events", []).duplicate(true)
	_event_index = 0
	# First-half goals were fast-forwarded, so remember the last one for replay.
	for ev in _events:
		if int(ev.get("minute", 0)) <= 44 and str(ev.get("type", "")) == "goal":
			_last_goal_minute = float(ev["minute"])
	while _event_index < _events.size() and int(_events[_event_index].get("minute", 0)) <= 44:
		_event_index += 1
	var tl: Dictionary = result.get("timeline", {})
	if not tl.is_empty():
		_tl_players = tl.get("players", PackedFloat32Array())
		_tl_ball = tl.get("ball", PackedFloat32Array())
		_tl_record = int(tl.get("record_every", 5))
		_tl_frames = _tl_players.size() / 44
		_tl_ball_frames = _tl_ball.size() / 3
	_pause_at = -1.0
	_paused = false
	_halted_sent = false
	_finished = false
	last_event_text = "Second half"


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
	if _finished or _paused:
		return
	if _pause_at > 0.0 and _pause_at < 90.0 and _minute < _pause_at:
		_halt_at_pause()
		return
	while _event_index < _events.size():
		_apply_event(_events[_event_index])
		_event_index += 1
	_minute = 90.0
	_finished = true
	last_event_text = "Full time"
	last_event_minute = 90
	finished.emit()


func get_minute() -> int:
	return clampi(int(_minute), 0, 90)


func is_finished() -> bool:
	return _finished


func home_goals() -> int:
	return _home_goals


func away_goals() -> int:
	return _away_goals
