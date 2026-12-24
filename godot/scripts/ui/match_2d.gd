extends Control
## Professional 2D match presentation: a top-down broadcast pitch drawn from
## the positional simulation timeline. Players are drawn as small figures with
## kit colours, shirt numbers, skin tone, run cycles and a possession ring; the
## ball follows the recorded physical trajectory with height and shadow.

signal finished
signal halted

const UI = preload("res://scripts/ui/ui.gd")
const Commentary = preload("res://scripts/core/commentary.gd")

const PITCH_L := 105.0
const PITCH_W := 68.0
const HALF_L := 52.5
const HALF_W := 34.0
const MATCH_DURATION := 24.0

const SKIN_TONES := [Color("F1C7A3"), Color("E0AC7E"), Color("C68863"), Color("8D5524"), Color("5C3317"), Color("F5D0B0")]
const CAMERA_MODES := ["broadcast", "full", "tactical", "ball", "free"]

var _world
var _result: Dictionary
var _events: Array = []
var _event_index := 0
var _minute := 0.0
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
var _ball := Vector3.ZERO
var _ball_speed := 0.0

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
	_pos.clear()
	for i in range(22):
		_pos.append(Vector2.ZERO)
	_p_speed.resize(22)
	_p_phase.resize(22)
	_p_skin.clear()
	for i in range(22):
		_p_skin.append(SKIN_TONES[(i * 7919 + 13) % SKIN_TONES.size()])
	_ball = Vector3(0, 0.11, 0)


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


# ------------------------------------------------------------------ loop

func _process(delta: float) -> void:
	if _finished or _paused or _result.is_empty():
		return
	_time += delta
	if _replay_active:
		_minute = minf(_replay_until, _minute + delta * _speed)
		_sample_timeline(delta)
		_update_camera(delta)
		queue_redraw()
		if _minute >= _replay_until:
			_replay_active = false
			_minute = _replay_return_minute
			_speed = _replay_return_speed
		return
	_minute = minf(90.0, _minute + delta * _speed)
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
	for k in range(22):
		_p_phase[k] += delta * (3.0 + _p_speed[k] * 2.4)
	_carrier_idx = -1
	var best := 1.6
	for k in range(22):
		var d: float = (_pos[k] as Vector2).distance_to(Vector2(_ball.x, _ball.z))
		if d < best:
			best = d
			_carrier_idx = k


func _update_camera(delta: float) -> void:
	var zoom_target := 1.0
	match _camera_mode:
		"broadcast":
			zoom_target = 1.15
			_cam_target = Vector2(_ball.x, _ball.z)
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
	var margin := 34.0
	var avail := size - Vector2(margin * 2.0, margin * 2.0)
	var base: float = minf(avail.x / PITCH_L, avail.y / PITCH_W)
	var scale: float = base * zoom_target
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
	# Pitch coordinates: x = width, y = length. Screen: length along x.
	return _origin + Vector2(p.y, p.x) * _scale


func _draw() -> void:
	var bg := Rect2(Vector2.ZERO, size)
	draw_rect(bg, Color("0A0E14"))
	var margin := 34.0
	var avail := size - Vector2(margin * 2.0, margin * 2.0)
	var base: float = minf(avail.x / PITCH_L, avail.y / PITCH_W)
	_scale = base * _cam_zoom
	_origin = size * 0.5 - Vector2(_cam_center.y, _cam_center.x) * _scale
	_draw_pitch()
	_draw_players()
	_draw_ball()
	_draw_weather()
	_draw_overlay()


func _draw_pitch() -> void:
	var tl := _screen(Vector2(-HALF_W, -HALF_L))
	var br := _screen(Vector2(HALF_W, HALF_L))
	var pitch := Rect2(tl, br - tl)
	# Surrounding track.
	draw_rect(pitch.grow(18), Color("1B2028"))
	# Crowd around the pitch (stadium atmosphere).
	var crowd_color := Color("2A2A3A")
	var crowd_highlight := Color("3A3A4A")
	var crowd_pitch := pitch.grow(18).grow(60)
	draw_rect(crowd_pitch, crowd_color)
	# Crowd blocks (simple blocks representing stands)
	var crowd_block_w := crowd_pitch.size.x / 8
	var crowd_block_h := crowd_pitch.size.y / 6
	for i in range(8):
		for j in range(6):
			var block_x := crowd_pitch.position.x + i * crowd_block_w
			var block_y := crowd_pitch.position.y + j * crowd_block_h
			var block := Rect2(block_x, block_y, crowd_block_w, crowd_block_h)
			var shade: Color = crowd_highlight if (i + j) % 2 == 0 else crowd_color
			draw_rect(block, shade)
	# Grass with mowing stripes.
	var stripes := 14
	var stripe_w: float = pitch.size.x / float(stripes)
	for i in range(stripes):
		var c := Color("2E7D32") if i % 2 == 0 else Color("2A742E")
		draw_rect(Rect2(Vector2(pitch.position.x + i * stripe_w, pitch.position.y), Vector2(stripe_w + 0.5, pitch.size.y)), c)
	var line := Color(0.94, 0.96, 0.94, 0.92)
	var lw := 2.0
	draw_rect(pitch, line, false, lw)
	# Halfway line and centre circle.
	var mid := _screen(Vector2(0, 0))
	draw_line(_screen(Vector2(-HALF_W, 0)), _screen(Vector2(HALF_W, 0)), line, lw)
	draw_arc(mid, 9.15 * _scale, 0.0, TAU, 48, line, lw)
	draw_circle(mid, maxf(2.0, 0.2 * _scale), line)
	# Penalty and goal areas + arcs.
	for side in [-1.0, 1.0]:
		var goal_x: float = side * HALF_L
		var pen_depth: float = 16.5
		var pen_half: float = 20.16
		_box(Vector2(-pen_half, goal_x), Vector2(pen_half, goal_x - side * pen_depth), line, lw)
		_box(Vector2(-9.16, goal_x), Vector2(9.16, goal_x - side * 5.5), line, lw)
		var spot := _screen(Vector2(0, goal_x - side * 11.0))
		draw_circle(spot, maxf(1.5, 0.15 * _scale), line)
		# Penalty arc outside the box.
		var prev := Vector2.ZERO
		for k in range(13):
			var ang: float = deg_to_rad(40.0 + 100.0 * float(k) / 12.0)
			var pt := _screen(Vector2(cos(ang) * 9.15, goal_x - side * 11.0 - side * sin(ang) * 9.15))
			if k > 0:
				draw_line(prev, pt, line, lw)
			prev = pt
			# Corner arcs.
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
			var prevc := Vector2.ZERO
			for k in range(7):
				var a := lerpf(start_a, end_a, float(k) / 6.0)
				var ptc := corner_center + Vector2(cos(a), sin(a)) * (1.0 * _scale)
				if k > 0:
					draw_line(prevc, ptc, line, lw)
				prevc = ptc
		# Goal + net.
		var g1 := _screen(Vector2(-3.66, goal_x))
		var g2 := _screen(Vector2(3.66, goal_x))
		var depth: float = 2.0 * _scale * side
		var net_col := Color(1, 1, 1, 0.55)
		draw_line(g1, g2, Color.WHITE, 3.0)
		draw_line(g1, g1 + Vector2(depth, 0), Color.WHITE, 3.0)
		draw_line(g2, g2 + Vector2(depth, 0), Color.WHITE, 3.0)
		for k in range(1, 8):
			var x: float = lerpf(g1.x, g2.x, float(k) / 8.0)
			draw_line(Vector2(x, g1.y), Vector2(x, g1.y) + Vector2(depth, 0), net_col, 1.0)
		for k in range(1, 4):
			var yy: float = float(k) / 4.0
			draw_line(Vector2(g1.x, g1.y + yy * 8.0), Vector2(g2.x, g2.y + yy * 8.0), net_col, 1.0)


func _box(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	draw_line(_screen(a), _screen(Vector2(b.x, a.y)), color, width)
	draw_line(_screen(Vector2(b.x, a.y)), _screen(b), color, width)
	draw_line(_screen(b), _screen(Vector2(a.x, b.y)), color, width)
	draw_line(_screen(Vector2(a.x, b.y)), _screen(a), color, width)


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
		var num := 0
		var pid: String = str(lineup[club_idx]) if club_idx < lineup.size() else ""
		if _world != null and _world.players.has(pid):
			num = int(_world.players[pid].squad_number)
		_draw_player(_pos[k], kit, alt, is_gk, num, _p_speed[k], _p_phase[k], k)


func _draw_player(p: Vector2, kit: Color, alt: Color, is_gk: bool, num: int, speed: float, phase: float, idx: int) -> void:
	var s := _screen(p)
	var r: float = maxf(3.0, _scale * 0.55)
	var amp: float = clampf(speed / 9.0, 0.0, 1.0)
	var swing: float = sin(phase) * amp * r * 0.9
	# Shadow.
	draw_circle(s + Vector2(r * 0.25, r * 0.45), r * 0.95, Color(0, 0, 0, 0.32))
	# Possession ring for the player closest to the ball.
	if idx == _carrier_idx:
		draw_arc(s, r * 1.25, 0.0, TAU, 20, Color(1.0, 0.85, 0.2, 0.9), maxf(1.5, r * 0.22))
	# Legs.
	draw_line(s + Vector2(-r * 0.32, r * 0.15), s + Vector2(-r * 0.32, r * 0.85) + Vector2(swing, 0), alt, maxf(1.5, r * 0.28))
	draw_line(s + Vector2(r * 0.32, r * 0.15), s + Vector2(r * 0.32, r * 0.85) - Vector2(swing, 0), alt, maxf(1.5, r * 0.28))
	# Body.
	draw_circle(s, r, kit)
	# Kit detail: horizontal band in the alt colour.
	draw_arc(s, r * 0.62, PI, TAU, 10, alt, maxf(1.0, r * 0.22))
	# Arms (raised while celebrating).
	if _celebrate > 0.0 and idx == _scorer_idx:
		draw_line(s + Vector2(-r * 0.7, r * 0.1), s + Vector2(-r * 0.9, -r * 1.0), kit, maxf(1.5, r * 0.26))
		draw_line(s + Vector2(r * 0.7, r * 0.1), s + Vector2(r * 0.9, -r * 1.0), kit, maxf(1.5, r * 0.26))
	# Head.
	draw_circle(s + Vector2(0, -r * 0.95), r * 0.52, _p_skin[idx])
	# Shirt number.
	if num > 0 and _font != null:
		var fs: int = clampi(int(r * 0.95), 6, 16)
		draw_string(_font, Vector2(s.x - r, s.y + fs * 0.36), str(num), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(1, 1, 1, 0.95))


func _draw_ball() -> void:
	var ground := _screen(Vector2(_ball.x, _ball.z))
	var height_px: float = _ball.y * _scale
	var s := ground - Vector2(0, height_px)
	var r: float = maxf(3.2, _scale * 0.16)
	draw_circle(ground, r * clampf(1.0 - _ball.y * 0.15, 0.4, 1.0), Color(0, 0, 0, 0.35))
	draw_circle(s, r + 1.0, Color("1A1A1A"))
	draw_circle(s, r, Color.WHITE)
	draw_circle(s + Vector2(-r * 0.25, -r * 0.2), r * 0.35, Color("1A1A1A"))


func _draw_weather() -> void:
	var w: Dictionary = _result.get("weather", {})
	if w.is_empty():
		return
	var rain: float = float(w.get("rain", 0.0))
	var snow: float = float(w.get("snow", 0.0))
	var fog: float = float(w.get("fog", 0.0))
	var t: float = 0.0 if reduced_motion else _time
	if rain > 0.0:
		var drops: int = int(110.0 * rain)
		for i in range(drops):
			var x: float = fmod(float(i) * 137.5 + t * 60.0, size.x)
			var y: float = fmod(float(i) * 71.3 + t * 380.0, size.y)
			draw_line(Vector2(x, y), Vector2(x - 4.0, y + 14.0), Color(0.72, 0.82, 0.95, 0.30 * rain + 0.08), 1.5)
	if snow > 0.0:
		var flakes: int = int(90.0 * snow)
		for i in range(flakes):
			var x2: float = fmod(float(i) * 97.1 + sin(t * 0.8 + float(i)) * 24.0 + size.x, size.x)
			var y2: float = fmod(float(i) * 53.7 + t * 70.0, size.y)
			draw_circle(Vector2(x2, y2), 1.8, Color(0.95, 0.97, 1.0, 0.45 * snow))
	if fog > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.82, 0.86, 0.90, 0.10 * fog))


func _draw_overlay() -> void:
	if _goal_flash > 0.0:
		var a: float = clampf(_goal_flash / 2.2, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.25 * a))
		var fs: int = clampi(int(size.y * 0.10), 24, 72)
		var text := "GOAL!"
		var tw: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if _font != null else 120.0
		draw_string(_font, Vector2((size.x - tw) * 0.5 + 3, size.y * 0.30 + 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.5 * a))
		draw_string(_font, Vector2((size.x - tw) * 0.5, size.y * 0.30), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.85, 0.2, a))
		var sub := _scorer_name
		if sub != "":
			var sw: float = _font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.45)).x if _font != null else 80.0
			draw_string(_font, Vector2((size.x - sw) * 0.5, size.y * 0.30 + fs * 0.8), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.45), Color(1, 1, 1, a))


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
