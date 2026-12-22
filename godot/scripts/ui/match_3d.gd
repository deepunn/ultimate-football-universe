extends Node3D
## Stylized 3D match presentation driven by the deterministic match result.
## Builds the pitch, goals, 22 players and ball in code and plays the event
## timeline (goals, saves, cards) over ~24 seconds.

signal finished

const PITCH_LENGTH := 105.0
const PITCH_WIDTH := 68.0
const HALF_LENGTH := 52.5
const MATCH_DURATION := 24.0  # real seconds for 90 minutes

var _world
var _result
var _events: Array = []
var _event_index := 0
var _minute := 0.0
var _speed := 3.75
var _finished := false
var _home_goals := 0
var _away_goals := 0
var _ball: MeshInstance3D
var _ball_pos := Vector3.ZERO
var _ball_target := Vector3.ZERO
var _home_meshes: Array = []
var _away_meshes: Array = []
var _home_base: Array = []
var _away_base: Array = []
var _home_color := Color("1B5E3B")
var _away_color := Color("B71C1C")
var _rng := RandomNumberGenerator.new()
var last_event_text := "Kick-off"
var last_event_minute := 0
var last_event_team := ""


func setup(world, result: Dictionary) -> void:
	_world = world
	_result = result
	_events = result.get("events", []).duplicate(true)
	_rng.seed = 12345
	var home = world.clubs.get(result["home_id"])
	var away = world.clubs.get(result["away_id"])
	if home != null:
		_home_color = _hex(home.primary_color, _home_color)
	if away != null:
		_away_color = _hex(away.primary_color, _away_color)
	if _home_color.is_equal_approx(_away_color):
		_away_color = Color("E53935")
	_build_environment()
	_build_pitch()
	_build_goals()
	var home_slots: Array = home.slot_list() if home != null else ["GK", "DL", "DC", "DC", "DR", "DM", "MC", "MC", "AML", "AMR", "ST"]
	var away_slots: Array = away.slot_list() if away != null else home_slots
	_home_base = _base_positions(home_slots, false)
	_away_base = _base_positions(away_slots, true)
	_build_team(_home_base, _home_color, _home_meshes)
	_build_team(_away_base, _away_color, _away_meshes)
	_build_ball()
	_ball_pos = Vector3(0, 0.22, 0)
	_ball_target = _ball_pos
	if _ball != null:
		_ball.position = _ball_pos


func _hex(hex: String, fallback: Color) -> Color:
	if hex.is_valid_html_color():
		return Color(hex)
	return fallback


func _mat(color: Color, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0A1018")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9FB3C8")
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 28, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = false
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 42.0
	cam.look_at_from_position(Vector3(0, 70, 94), Vector3(0, 0, 16), Vector3.UP)
	cam.current = true


func _build_pitch() -> void:
	# Grass stripes
	var stripe_count := 10
	var stripe_len: float = PITCH_LENGTH / float(stripe_count)
	for i in range(stripe_count):
		var plane := PlaneMesh.new()
		plane.size = Vector2(PITCH_WIDTH, stripe_len)
		var mi := MeshInstance3D.new()
		mi.mesh = plane
		var shade := 0.0 if i % 2 == 0 else 0.045
		mi.material_override = _mat(Color(0.11 + shade, 0.40 + shade, 0.17 + shade * 0.6))
		mi.position = Vector3(0, 0.0, -HALF_LENGTH + stripe_len * (i + 0.5))
		add_child(mi)
	var line_mat := _mat(Color(0.92, 0.94, 0.92), true)
	var lw := 0.14
	_add_line(-PITCH_WIDTH * 0.5, -HALF_LENGTH, PITCH_WIDTH * 0.5, -HALF_LENGTH, lw, line_mat)
	_add_line(-PITCH_WIDTH * 0.5, HALF_LENGTH, PITCH_WIDTH * 0.5, HALF_LENGTH, lw, line_mat)
	_add_line(-PITCH_WIDTH * 0.5, -HALF_LENGTH, -PITCH_WIDTH * 0.5, HALF_LENGTH, lw, line_mat)
	_add_line(PITCH_WIDTH * 0.5, -HALF_LENGTH, PITCH_WIDTH * 0.5, HALF_LENGTH, lw, line_mat)
	_add_line(-PITCH_WIDTH * 0.5, 0, PITCH_WIDTH * 0.5, 0, lw, line_mat)
	# Center circle
	var torus := TorusMesh.new()
	torus.inner_radius = 9.0
	torus.outer_radius = 9.3
	torus.rings = 40
	torus.ring_segments = 8
	var circle := MeshInstance3D.new()
	circle.mesh = torus
	circle.material_override = line_mat
	circle.position = Vector3(0, 0.12, 0)
	circle.rotation_degrees = Vector3(90, 0, 0)
	add_child(circle)
	# Penalty and six-yard boxes
	for side in [-1.0, 1.0]:
		var goal_z: float = side * HALF_LENGTH
		var pen_depth: float = 16.5 * side
		var pen_half: float = 20.16
		_add_line(-pen_half, goal_z, -pen_half, goal_z - pen_depth, lw, line_mat)
		_add_line(pen_half, goal_z, pen_half, goal_z - pen_depth, lw, line_mat)
		_add_line(-pen_half, goal_z - pen_depth, pen_half, goal_z - pen_depth, lw, line_mat)
		var six_half: float = 9.16
		var six_depth: float = 5.5 * side
		_add_line(-six_half, goal_z, -six_half, goal_z - six_depth, lw, line_mat)
		_add_line(six_half, goal_z, six_half, goal_z - six_depth, lw, line_mat)
		_add_line(-six_half, goal_z - six_depth, six_half, goal_z - six_depth, lw, line_mat)


func _add_line(x1: float, z1: float, x2: float, z2: float, width: float, mat: Material) -> void:
	var dx: float = x2 - x1
	var dz: float = z2 - z1
	var length: float = sqrt(dx * dx + dz * dz)
	if length <= 0.001:
		return
	var box := BoxMesh.new()
	box.size = Vector3(length, 0.02, width)
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = mat
	mi.position = Vector3((x1 + x2) * 0.5, 0.03, (z1 + z2) * 0.5)
	mi.rotation.y = atan2(-dz, dx)
	add_child(mi)


func _build_goals() -> void:
	var post_mat := _mat(Color(0.95, 0.95, 0.95), true)
	var half_w := 3.66
	var bar_h := 2.44
	for side in [-1.0, 1.0]:
		var z: float = side * HALF_LENGTH
		for sx in [-1.0, 1.0]:
			var post := BoxMesh.new()
			post.size = Vector3(0.14, bar_h, 0.14)
			var pm := MeshInstance3D.new()
			pm.mesh = post
			pm.material_override = post_mat
			pm.position = Vector3(sx * half_w, bar_h * 0.5, z)
			add_child(pm)
		var bar := BoxMesh.new()
		bar.size = Vector3(half_w * 2.0 + 0.14, 0.14, 0.14)
		var bm := MeshInstance3D.new()
		bm.mesh = bar
		bm.material_override = post_mat
		bm.position = Vector3(0, bar_h, z)
		add_child(bm)


func _base_positions(slots: Array, mirror: bool) -> Array:
	var out: Array = []
	var dc_i := 0
	var dm_i := 0
	var mc_i := 0
	var st_i := 0
	for slot in slots:
		var p := Vector2(0, 0)
		match slot:
			"GK":
				p = Vector2(0, -46)
			"DL":
				p = Vector2(-26, -32)
			"DR":
				p = Vector2(26, -32)
			"DC":
				p = Vector2(-9 if dc_i == 0 else 9, -34)
				dc_i += 1
			"DM":
				if dm_i == 0:
					p = Vector2(0, -20)
				else:
					p = Vector2(12 if dm_i == 1 else -12, -20)
				dm_i += 1
			"ML":
				p = Vector2(-24, -10)
			"MR":
				p = Vector2(24, -10)
			"MC":
				if mc_i == 0:
					p = Vector2(-12, -10)
				elif mc_i == 1:
					p = Vector2(12, -10)
				else:
					p = Vector2(0, -8)
				mc_i += 1
			"AMC":
				p = Vector2(0, 0)
			"AML":
				p = Vector2(-24, 8)
			"AMR":
				p = Vector2(24, 8)
			"ST":
				p = Vector2(0, 20) if st_i == 0 else Vector2(6, 28)
				st_i += 1
			_:
				p = Vector2(0, 0)
		if mirror:
			p = Vector2(-p.x, -p.y)
		out.append(p)
	return out


func _build_team(base: Array, color: Color, into: Array) -> void:
	var cap := CapsuleMesh.new()
	cap.radius = 0.42
	cap.height = 1.85
	var mat := _mat(color)
	for i in range(base.size()):
		var mi := MeshInstance3D.new()
		mi.mesh = cap
		mi.material_override = mat
		mi.position = Vector3(base[i].x, 0.92, base[i].y)
		add_child(mi)
		into.append(mi)


func _build_ball() -> void:
	var sph := SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.44
	_ball = MeshInstance3D.new()
	_ball.mesh = sph
	_ball.material_override = _mat(Color(0.98, 0.98, 0.98))
	add_child(_ball)


func _process(delta: float) -> void:
	if _finished:
		return
	if _result == null:
		return
	_minute += delta * _speed
	# Process all events reached so far.
	while _event_index < _events.size() and float(_events[_event_index]["minute"]) <= _minute:
		_apply_event(_events[_event_index])
		_event_index += 1
	_update_motion(delta)
	if _minute >= 90.0 and _event_index >= _events.size():
		_minute = 90.0
		_finished = true
		last_event_text = "Full time"
		last_event_minute = 90
		finished.emit()


func _apply_event(ev: Dictionary) -> void:
	var team: String = str(ev.get("team", "home"))
	var ex: float = float(ev.get("x", 0.0))
	var ez: float = float(ev.get("z", 50.0))
	var tx: float = ex if team == "home" else -ex
	var tz: float = (ez - HALF_LENGTH) if team == "home" else (HALF_LENGTH - ez)
	_ball_target = Vector3(tx, 0.22, tz)
	last_event_minute = int(ev.get("minute", 0))
	last_event_team = team
	var pname := ""
	if _world != null:
		var p = _world.players.get(ev.get("player", ""))
		if p != null:
			pname = p.short_name()
	var text: String = str(ev.get("text", ""))
	if ev["type"] == "goal":
		if team == "home":
			_home_goals += 1
		else:
			_away_goals += 1
		_ball_target = Vector3(tx * 0.35, 0.22, tz + (3.0 if team == "home" else -3.0))
		last_event_text = "GOAL!  %s  (%d')  %s" % [pname, int(ev.get("minute", 0)), text]
	elif ev["type"] == "save":
		last_event_text = "%d'  Save!  %s" % [int(ev.get("minute", 0)), pname]
	elif ev["type"] == "miss":
		last_event_text = "%d'  Off target  %s" % [int(ev.get("minute", 0)), pname]
	elif ev["type"] == "yellow":
		last_event_text = "%d'  Yellow card  %s" % [int(ev.get("minute", 0)), pname]
	elif ev["type"] == "red":
		last_event_text = "%d'  RED CARD  %s" % [int(ev.get("minute", 0)), pname]
	else:
		last_event_text = "%d'  %s" % [int(ev.get("minute", 0)), text]


func _update_motion(delta: float) -> void:
	if _ball != null:
		_ball_pos = _ball_pos.lerp(_ball_target, clampf(delta * 5.0, 0.0, 1.0))
		_ball.position = _ball_pos
	var ball2 := Vector2(_ball_pos.x, _ball_pos.z)
	var t := clampf(delta * 2.2, 0.0, 1.0)
	for i in range(_home_meshes.size()):
		var target: Vector2 = _home_base[i] + Vector2(ball2.x * 0.22, clampf(ball2.y * 0.25, -18.0, 22.0))
		var cur: Vector3 = _home_meshes[i].position
		_home_meshes[i].position = Vector3(lerpf(cur.x, target.x, t), 0.92, lerpf(cur.z, target.y, t))
	for i in range(_away_meshes.size()):
		var target: Vector2 = _away_base[i] + Vector2(ball2.x * 0.22, clampf(ball2.y * 0.25, -18.0, 22.0))
		var cur: Vector3 = _away_meshes[i].position
		_away_meshes[i].position = Vector3(lerpf(cur.x, target.x, t), 0.92, lerpf(cur.z, target.y, t))


func skip() -> void:
	if _finished:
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
