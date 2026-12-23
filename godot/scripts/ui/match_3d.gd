extends Node3D
## 3D match presentation driven by the deterministic match result.
## Builds a stadium (stands, crowd, floodlights, ad boards), a lined pitch,
## goals with nets, 22 animated player figures and the ball entirely in code,
## then plays the event timeline over MATCH_DURATION real seconds.

signal finished
signal halted

const PITCH_LENGTH := 105.0
const PITCH_WIDTH := 68.0
const HALF_LENGTH := 52.5
const HALF_WIDTH := 34.0
const MATCH_DURATION := 24.0  # real seconds for 90 minutes

const SKIN_TONES := ["F1C7A3", "E0AC7E", "C68863", "8D5524", "5C3317", "F5D0B0"]
const HAIR_COLORS := ["1A1A1A", "2B1B0E", "4A2C17", "6B4A2A", "C9A227", "111111"]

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
var _home_goals := 0
var _away_goals := 0
var _rng := RandomNumberGenerator.new()

var _ball: MeshInstance3D
var _ball_shadow: MeshInstance3D
var _ball_pos := Vector3.ZERO

var _camera: Camera3D
var _cam_look := Vector3.ZERO
var _home_rigs: Array = []
var _away_rigs: Array = []
var _home_base: Array = []
var _away_base: Array = []
var _home_color := Color("1B5E3B")
var _away_color := Color("B71C1C")
var _home_short := Color("0E2B1C")
var _away_short := Color("3A0B0B")
var _home_gk_color := Color("F9A825")
var _away_gk_color := Color("00ACC1")
var _celebrate_timer := 0.0
var reduced_motion := false

# Replay of the last goal
var _last_goal_minute := -1.0
var _replay_active := false
var _replay_until := 0.0
var _replay_return_minute := 0.0
var _replay_return_speed := 0.0
var _replay_pending := 0.0
var _scorer_rig = null
var _last_event_side := ""
var _mat_cache := {}
var _frame_accum := 0.0
var _frame_count := 0
var _quality_checked := false
var _key_light: DirectionalLight3D

var _tl_players := PackedFloat32Array()
var _tl_ball := PackedFloat32Array()
var _tl_record := 5
var _tl_frames := 0
var _tl_ball_frames := 0
var _home_lineup: Array = []
var _away_lineup: Array = []
var _rig_pos: Array = []        # displayed positions (smoothed), 22 entries
var _rig_speed := PackedFloat32Array()
var _rig_phase := PackedFloat32Array()
var _rig_action: Array = []     # per rig: {"type": String, "time": float}
var _ball_smooth := Vector3.ZERO
var _last_ball_frame := 0

var last_event_text := "Kick-off"
var last_event_minute := 0
var last_event_team := ""


func setup(world, result: Dictionary) -> void:
	_world = world
	_result = result
	_events = result.get("events", []).duplicate(true)
	_rng.seed = 20261222
	var tl: Dictionary = result.get("timeline", {})
	if not tl.is_empty():
		_tl_players = tl.get("players", PackedFloat32Array())
		_tl_ball = tl.get("ball", PackedFloat32Array())
		_tl_record = int(tl.get("record_every", 5))
		_tl_frames = _tl_players.size() / 44
		_tl_ball_frames = _tl_ball.size() / 3
	var lineups: Dictionary = result.get("lineups", {})
	_home_lineup = lineups.get("home", [])
	_away_lineup = lineups.get("away", [])
	var home = world.clubs.get(result["home_id"])
	var away = world.clubs.get(result["away_id"])
	if home != null:
		_home_color = _hex(home.primary_color, _home_color)
		_home_short = _home_color.darkened(0.55)
	if away != null:
		_away_color = _hex(away.primary_color, _away_color)
		_away_short = _away_color.darkened(0.55)
	if _color_distance(_home_color, _away_color) < 0.4:
		if away != null:
			_away_color = _hex(away.secondary_color, _away_color)
	if _color_distance(_home_color, _away_color) < 0.4:
		_away_color = Color("E53935")
	_away_short = _away_color.darkened(0.55)
	if _home_color.get_luminance() > 0.75:
		_home_color = Color("1B5E3B")
	if _away_color.get_luminance() > 0.75:
		_away_color = Color("B71C1C")
	_build_environment()
	_build_stadium()
	_build_pitch()
	_build_goals()
	_build_ad_boards()
	_build_floodlights()
	var home_slots: Array = home.slot_list() if home != null else ["GK", "DL", "DC", "DC", "DR", "DM", "MC", "MC", "AML", "AMR", "ST"]
	var away_slots: Array = away.slot_list() if away != null else home_slots
	_home_base = _base_positions(home_slots, false)
	_away_base = _base_positions(away_slots, true)
	_build_team(_home_base, _home_color, _home_short, _home_gk_color, _home_rigs, home)
	_build_team(_away_base, _away_color, _away_short, _away_gk_color, _away_rigs, away)
	_build_ball()
	_rig_pos.clear()
	for i in range(_home_rigs.size()):
		_rig_pos.append(_home_base[i])
	for i in range(_away_rigs.size()):
		_rig_pos.append(_away_base[i])
	_rig_speed.resize(22)
	_rig_phase.resize(22)
	_ball_smooth = Vector3(0, 0.16, 0)
	_ball_pos = _ball_smooth
	if _ball != null:
		_ball.position = _ball_smooth


func _color_distance(a: Color, b: Color) -> float:
	return sqrt(pow(a.r - b.r, 2.0) + pow(a.g - b.g, 2.0) + pow(a.b - b.b, 2.0))


func _hex(hex: String, fallback: Color) -> Color:
	if hex.is_valid_html_color():
		return Color(hex)
	return fallback


func _mat(color: Color, unshaded: bool = false, rough: float = 0.9) -> StandardMaterial3D:
	var key := "%s|%s|%.2f" % [color.to_html(), str(unshaded), rough]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cache[key] = m
	return m


# ---------------------------------------------------------------- environment

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("07101F")
	sky_mat.sky_horizon_color = Color("2C3A52")
	sky_mat.ground_horizon_color = Color("1A2230")
	sky_mat.ground_bottom_color = Color("0A0E14")
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-58, 34, 0)
	key.light_color = Color("F2F6FF")
	key.light_energy = 1.5
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 110.0
	key.shadow_bias = 0.04
	key.shadow_normal_bias = 1.4
	add_child(key)
	_key_light = key

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, -140, 0)
	fill.light_color = Color("9FB6D8")
	fill.light_energy = 0.35
	fill.shadow_enabled = false
	add_child(fill)

	_camera = Camera3D.new()
	add_child(_camera)
	_camera.fov = 48.0
	_camera.position = Vector3(46, 24, 8)
	_camera.look_at_from_position(Vector3(46, 24, 8), Vector3(0, 0, 0), Vector3.UP)
	_camera.current = true


# ---------------------------------------------------------------- stadium

func _build_stadium() -> void:
	# Surrounding apron / concourse.
	var apron := BoxMesh.new()
	apron.size = Vector3(150, 0.4, 200)
	var am := MeshInstance3D.new()
	am.mesh = apron
	am.material_override = _mat(Color("20262E"))
	am.position = Vector3(0, -0.22, 0)
	add_child(am)

	var concrete := _mat(Color("2A3038"))
	var seat_hi := _mat(Color("39424E"))
	var roof_mat := _mat(Color("151A21"))
	var tier_rows := 6
	var crowd_xforms: Array = []
	var crowd_colors: Array = []

	# Long sides (stands along x, facing the pitch).
	for side in [-1.0, 1.0]:
		for r in range(tier_rows):
			var w := BoxMesh.new()
			w.size = Vector3(2.4, 1.5, 118.0)
			var mi := MeshInstance3D.new()
			mi.mesh = w
			mi.material_override = concrete if r % 2 == 0 else seat_hi
			mi.position = Vector3(side * (HALF_WIDTH + 6.0 + r * 2.2), 1.0 + r * 1.5, 0)
			add_child(mi)
			# Crowd dots on each row.
			for k in range(int(118.0 / 1.9)):
				var z := -57.0 + k * 1.9 + _rng.randf_range(-0.3, 0.3)
				if _rng.randf() < 0.12:
					continue
				var x: float = side * (HALF_WIDTH + 5.2 + r * 2.2) + _rng.randf_range(-0.5, 0.5)
				var y: float = 1.9 + r * 1.5
				var basis := Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4))
				crowd_xforms.append(Transform3D(basis, Vector3(x, y, z)))
				crowd_colors.append(_crowd_color())
		# Roof over the back rows.
		var roof := BoxMesh.new()
		roof.size = Vector3(16.0, 0.4, 122.0)
		var rm := MeshInstance3D.new()
		rm.mesh = roof
		rm.material_override = roof_mat
		rm.position = Vector3(side * (HALF_WIDTH + 13.0), 12.4, 0)
		add_child(rm)

	# Short sides (behind the goals).
	for side in [-1.0, 1.0]:
		for r in range(tier_rows):
			var w := BoxMesh.new()
			w.size = Vector3(74.0, 1.5, 2.4)
			var mi := MeshInstance3D.new()
			mi.mesh = w
			mi.material_override = concrete if r % 2 == 0 else seat_hi
			mi.position = Vector3(0, 1.0 + r * 1.5, side * (HALF_LENGTH + 6.0 + r * 2.2))
			add_child(mi)
			for k in range(int(74.0 / 1.9)):
				var x := -37.0 + k * 1.9 + _rng.randf_range(-0.3, 0.3)
				if _rng.randf() < 0.12:
					continue
				var z: float = side * (HALF_LENGTH + 5.2 + r * 2.2) + _rng.randf_range(-0.5, 0.5)
				crowd_xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4)), Vector3(x, 1.9 + r * 1.5, z)))
				crowd_colors.append(_crowd_color())
		var roof2 := BoxMesh.new()
		roof2.size = Vector3(78.0, 0.4, 16.0)
		var rm2 := MeshInstance3D.new()
		rm2.mesh = roof2
		rm2.material_override = roof_mat
		rm2.position = Vector3(0, 12.4, side * (HALF_LENGTH + 13.0))
		add_child(rm2)

	# Dugouts on the near touchline.
	for side in [-1.0, 1.0]:
		var dug := BoxMesh.new()
		dug.size = Vector3(1.6, 0.3, 9.0)
		var dm := MeshInstance3D.new()
		dm.mesh = dug
		dm.material_override = _mat(Color("11161C"))
		dm.position = Vector3(-HALF_WIDTH - 3.0, 2.6, side * 22.0)
		add_child(dm)
		for k in range(4):
			var post := BoxMesh.new()
			post.size = Vector3(0.12, 2.6, 0.12)
			var pm := MeshInstance3D.new()
			pm.mesh = post
			pm.material_override = _mat(Color("3A4150"))
			pm.position = Vector3(-HALF_WIDTH - 3.0, 1.3, side * 22.0 - 4.0 + k * 2.6)
			add_child(pm)

	# Crowd as one multimesh draw call.
	if not crowd_xforms.is_empty():
		var crowd_mesh := BoxMesh.new()
		crowd_mesh.size = Vector3(0.38, 0.62, 0.32)
		var crowd_mat := StandardMaterial3D.new()
		crowd_mat.vertex_color_use_as_albedo = true
		crowd_mat.roughness = 1.0
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = crowd_mesh
		mm.instance_count = crowd_xforms.size()
		for i in range(crowd_xforms.size()):
			mm.set_instance_transform(i, crowd_xforms[i])
			mm.set_instance_color(i, crowd_colors[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = crowd_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _crowd_color() -> Color:
	var roll := _rng.randf()
	if roll < 0.22:
		return _home_color.lightened(_rng.randf_range(0.0, 0.25))
	if roll < 0.36:
		return _away_color.lightened(_rng.randf_range(0.0, 0.25))
	var base := _rng.randf_range(0.08, 0.45)
	return Color(base, base * 1.02, base * 1.12)


# ---------------------------------------------------------------- pitch

func _build_pitch() -> void:
	var stripe_count := 14
	var stripe_len: float = PITCH_LENGTH / float(stripe_count)
	for i in range(stripe_count):
		var plane := PlaneMesh.new()
		plane.size = Vector2(PITCH_WIDTH, stripe_len)
		var mi := MeshInstance3D.new()
		mi.mesh = plane
		var mat := _mat(Color(0.13, 0.38, 0.17) if i % 2 == 0 else Color(0.11, 0.32, 0.145), false, 0.95)
		mi.material_override = mat
		mi.position = Vector3(0, 0.0, -HALF_LENGTH + stripe_len * (i + 0.5))
		add_child(mi)

	var line_mat := _mat(Color(0.94, 0.95, 0.94), true)
	var lw := 0.12
	_add_line(-HALF_WIDTH, -HALF_LENGTH, HALF_WIDTH, -HALF_LENGTH, lw, line_mat)
	_add_line(-HALF_WIDTH, HALF_LENGTH, HALF_WIDTH, HALF_LENGTH, lw, line_mat)
	_add_line(-HALF_WIDTH, -HALF_LENGTH, -HALF_WIDTH, HALF_LENGTH, lw, line_mat)
	_add_line(HALF_WIDTH, -HALF_LENGTH, HALF_WIDTH, HALF_LENGTH, lw, line_mat)
	_add_line(-HALF_WIDTH, 0, HALF_WIDTH, 0, lw, line_mat)
	# Center circle + spot.
	var torus := TorusMesh.new()
	torus.inner_radius = 9.0
	torus.outer_radius = 9.0 + lw
	torus.rings = 48
	torus.ring_segments = 6
	var circle := MeshInstance3D.new()
	circle.mesh = torus
	circle.material_override = line_mat
	circle.position = Vector3(0, 0.02, 0)
	add_child(circle)
	_add_disc(Vector3(0, 0.02, 0), 0.18, line_mat)
	for side in [-1.0, 1.0]:
		var goal_z: float = side * HALF_LENGTH
		var pen_depth: float = 16.5
		var pen_half: float = 20.16
		_add_line(-pen_half, goal_z, -pen_half, goal_z - side * pen_depth, lw, line_mat)
		_add_line(pen_half, goal_z, pen_half, goal_z - side * pen_depth, lw, line_mat)
		_add_line(-pen_half, goal_z - side * pen_depth, pen_half, goal_z - side * pen_depth, lw, line_mat)
		var six_half: float = 9.16
		var six_depth: float = 5.5
		_add_line(-six_half, goal_z, -six_half, goal_z - side * six_depth, lw, line_mat)
		_add_line(six_half, goal_z, six_half, goal_z - side * six_depth, lw, line_mat)
		_add_line(-six_half, goal_z - side * six_depth, six_half, goal_z - side * six_depth, lw, line_mat)
		var spot_z: float = goal_z - side * 11.0
		_add_disc(Vector3(0, 0.02, spot_z), 0.16, line_mat)
		# Penalty arc (only the part outside the box).
		var prev := Vector2.ZERO
		for k in range(13):
			var ang: float = deg_to_rad(40.0 + 100.0 * float(k) / 12.0)
			var pt := Vector2(cos(ang) * 9.15, spot_z - side * sin(ang) * 9.15)
			if k > 0:
				_add_line(prev.x, prev.y, pt.x, pt.y, lw, line_mat)
			prev = pt
		# Corner arcs.
		for cx in [-1.0, 1.0]:
			var cprev := Vector2.ZERO
			for k in range(7):
				var ang2: float = deg_to_rad(90.0 * float(k) / 6.0)
				var pt2 := Vector2(cx * HALF_WIDTH - cx * cos(ang2) * 1.0, goal_z - side * sin(ang2) * 1.0)
				if k > 0:
					_add_line(cprev.x, cprev.y, pt2.x, pt2.y, lw, line_mat)
				cprev = pt2


func _add_disc(pos: Vector3, radius: float, mat: Material) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.02
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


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
	mi.position = Vector3((x1 + x2) * 0.5, 0.02, (z1 + z2) * 0.5)
	mi.rotation.y = atan2(-dz, dx)
	add_child(mi)


# ---------------------------------------------------------------- goals

func _build_goals() -> void:
	var post_mat := _mat(Color(0.97, 0.97, 0.97), true)
	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_color = Color(1, 1, 1, 0.28)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var half_w := 3.66
	var bar_h := 2.44
	for side in [-1.0, 1.0]:
		var z: float = side * HALF_LENGTH
		for sx in [-1.0, 1.0]:
			var post := BoxMesh.new()
			post.size = Vector3(0.12, bar_h, 0.12)
			var pm := MeshInstance3D.new()
			pm.mesh = post
			pm.material_override = post_mat
			pm.position = Vector3(sx * half_w, bar_h * 0.5, z)
			add_child(pm)
		var bar := BoxMesh.new()
		bar.size = Vector3(half_w * 2.0 + 0.12, 0.12, 0.12)
		var bm := MeshInstance3D.new()
		bm.mesh = bar
		bm.material_override = post_mat
		bm.position = Vector3(0, bar_h, z)
		add_child(bm)
		# Net: back plane + side planes drawn with thin lines.
		var depth := 2.0
		var nz: float = z + side * depth
		for k in range(13):
			var x := -half_w + k * (half_w * 2.0 / 12.0)
			_add_net_line(Vector3(x, 0.05, z), Vector3(x, bar_h, nz), net_mat)
		for k in range(6):
			var y := bar_h * float(k) / 5.0
			_add_net_line(Vector3(-half_w, maxf(0.05, y), z), Vector3(-half_w, maxf(0.05, y), nz), net_mat)
			_add_net_line(Vector3(half_w, maxf(0.05, y), z), Vector3(half_w, maxf(0.05, y), nz), net_mat)
		for k in range(5):
			var y2 := bar_h * float(k) / 4.0
			_add_net_line(Vector3(-half_w, maxf(0.05, y2), nz), Vector3(half_w, maxf(0.05, y2), nz), net_mat)


func _add_net_line(from: Vector3, to: Vector3, mat: Material) -> void:
	var box := BoxMesh.new()
	var d: Vector3 = to - from
	box.size = Vector3(0.02, 0.02, maxf(d.length(), 0.02))
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = mat
	mi.position = (from + to) * 0.5
	# Orient the long axis (z) along the segment.
	var dir: Vector3 = d.normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right: Vector3 = dir.cross(up).normalized()
	var new_up: Vector3 = right.cross(dir).normalized()
	mi.transform.basis = Basis(right, new_up, dir)
	add_child(mi)


# ---------------------------------------------------------------- ad boards

func _build_ad_boards() -> void:
	var texts := ["UFU", "ULTIMATE FOOTBALL", "NIGHT SHIFT", "GODOT", "FUTBOL", "STADIUM"]
	var colors := ["0D47A1", "1A1A1A", "B71C1C", "00695C", "F9A825", "283593"]
	var idx := 0
	# Long sides.
	for side in [-1.0, 1.0]:
		for k in range(9):
			var z := -40.0 + k * 10.0
			_add_ad_board(Vector3(side * (HALF_WIDTH + 2.4), 0.55, z), Vector3(0.25, 1.1, 9.0), colors[idx % colors.size()], texts[idx % texts.size()], Vector3(-side, 0, 0))
			idx += 1
	# Short sides.
	for side in [-1.0, 1.0]:
		for k in range(6):
			var x := -25.0 + k * 10.0
			_add_ad_board(Vector3(x, 0.55, side * (HALF_LENGTH + 2.6)), Vector3(9.0, 1.1, 0.25), colors[idx % colors.size()], texts[idx % texts.size()], Vector3(0, 0, -side))
			idx += 1


func _add_ad_board(pos: Vector3, size: Vector3, color_hex: String, text: String, face_dir: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = _mat(Color(color_hex))
	mi.position = pos
	add_child(mi)
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 64
	lbl.pixel_size = 0.006
	lbl.modulate = Color("F2F2F2")
	lbl.outline_size = 0
	lbl.double_sided = false
	lbl.shaded = false
	lbl.position = pos + face_dir * 0.15
	lbl.rotation = Vector3(0, atan2(face_dir.x, face_dir.z), 0)
	add_child(lbl)


# ---------------------------------------------------------------- floodlights

func _build_floodlights() -> void:
	var mast_mat := _mat(Color("3A4150"))
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color("FFF7E0")
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color("FFF1C9")
	lamp_mat.emission_energy_multiplier = 2.2
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var mast := CylinderMesh.new()
			mast.top_radius = 0.25
			mast.bottom_radius = 0.45
			mast.height = 20.0
			var mm := MeshInstance3D.new()
			mm.mesh = mast
			mm.material_override = mast_mat
			mm.position = Vector3(sx * 54.0, 10.0, sz * 62.0)
			add_child(mm)
			var head := BoxMesh.new()
			head.size = Vector3(5.0, 2.2, 0.5)
			var hm := MeshInstance3D.new()
			hm.mesh = head
			hm.material_override = lamp_mat
			hm.position = Vector3(sx * 54.0, 20.6, sz * 62.0)
			hm.rotation_degrees = Vector3(24.0, 0, 0)
			add_child(hm)
			var glow := OmniLight3D.new()
			glow.light_color = Color("FFF2D0")
			glow.light_energy = 1.2
			glow.omni_range = 40.0
			glow.position = Vector3(sx * 50.0, 18.0, sz * 58.0)
			glow.shadow_enabled = false
			add_child(glow)


# ---------------------------------------------------------------- players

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
				p = Vector2(0, -48)
			"DL":
				p = Vector2(-26, -32)
			"DR":
				p = Vector2(26, -32)
			"DC":
				p = Vector2(-9 if dc_i == 0 else 9, -35)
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


func _build_team(base: Array, color: Color, short_color: Color, gk_color: Color, into: Array, club) -> void:
	for i in range(base.size()):
		var is_gk: bool = i == 0
		var rig: Dictionary = _make_player_rig(color, short_color, gk_color if is_gk else color, is_gk, i)
		rig["base"] = base[i]
		rig["node"].position = Vector3(base[i].x, 0.02, base[i].y)
		add_child(rig["node"])
		into.append(rig)


func _make_player_rig(kit: Color, shorts: Color, gk_kit: Color, is_gk: bool, index: int) -> Dictionary:
	var node := Node3D.new()
	var jersey := gk_kit if is_gk else kit
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_rng.randi()) + index * 7919
	var skin := Color(SKIN_TONES[rng.randi_range(0, SKIN_TONES.size() - 1)])
	var hair_col := Color(HAIR_COLORS[rng.randi_range(0, HAIR_COLORS.size() - 1)])

	var torso := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 0.78
	torso.mesh = cap
	torso.material_override = _mat(jersey, false, 0.8)
	torso.position = Vector3(0, 1.18, 0)
	node.add_child(torso)

	var shorts_m := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.38, 0.24, 0.26)
	shorts_m.mesh = sb
	shorts_m.material_override = _mat(shorts if not is_gk else Color("1A1A1A"), false, 0.9)
	shorts_m.position = Vector3(0, 0.82, 0)
	node.add_child(shorts_m)

	var head := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.13
	hs.height = 0.26
	head.mesh = hs
	head.material_override = _mat(skin, false, 0.7)
	head.position = Vector3(0, 1.67, 0)
	node.add_child(head)

	var hair := MeshInstance3D.new()
	var hh := SphereMesh.new()
	hh.radius = 0.135
	hh.height = 0.15
	hair.mesh = hh
	hair.material_override = _mat(hair_col, false, 1.0)
	hair.position = Vector3(0, 1.72, -0.01)
	node.add_child(hair)

	var legs: Array = []
	var arms: Array = []
	for sx in [-1.0, 1.0]:
		var leg_pivot := Node3D.new()
		leg_pivot.position = Vector3(sx * 0.12, 0.78, 0)
		node.add_child(leg_pivot)
		var leg := MeshInstance3D.new()
		var lc := CapsuleMesh.new()
		lc.radius = 0.075
		lc.height = 0.56
		leg.mesh = lc
		leg.material_override = _mat(skin, false, 0.8)
		leg.position = Vector3(0, -0.32, 0)
		leg_pivot.add_child(leg)
		var sock := MeshInstance3D.new()
		var sk := CylinderMesh.new()
		sk.top_radius = 0.08
		sk.bottom_radius = 0.07
		sk.height = 0.24
		sock.mesh = sk
		sock.material_override = _mat(jersey, false, 0.9)
		sock.position = Vector3(0, -0.5, 0)
		leg_pivot.add_child(sock)
		legs.append(leg_pivot)

		var arm_pivot := Node3D.new()
		arm_pivot.position = Vector3(sx * 0.3, 1.42, 0)
		node.add_child(arm_pivot)
		var arm := MeshInstance3D.new()
		var ac := CapsuleMesh.new()
		ac.radius = 0.055
		ac.height = 0.48
		arm.mesh = ac
		arm.material_override = _mat(skin, false, 0.8)
		arm.position = Vector3(0, -0.22, 0)
		arm_pivot.add_child(arm)
		arms.append(arm_pivot)

	return {
		"node": node, "legs": legs, "arms": arms, "is_gk": is_gk,
		"phase": rng.randf_range(0.0, TAU), "speed": 0.0,
		"jitter": Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2)),
	}


func _build_ball() -> void:
	var sph := SphereMesh.new()
	sph.radius = 0.14
	sph.height = 0.28
	_ball = MeshInstance3D.new()
	_ball.mesh = sph
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.97, 0.97, 0.97)
	m.roughness = 0.35
	m.metallic = 0.1
	_ball.material_override = m
	add_child(_ball)
	_ball_shadow = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.16
	disc.bottom_radius = 0.16
	disc.height = 0.005
	_ball_shadow.mesh = disc
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0, 0.35)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ball_shadow.material_override = sm
	add_child(_ball_shadow)


# ---------------------------------------------------------------- match loop

func _process(delta: float) -> void:
	if _finished or _paused or _result.is_empty():
		return
	_adapt_quality(delta)
	_time += delta
	if _replay_active:
		_minute = minf(_replay_until, _minute + delta * _speed)
		_update_from_timeline(delta)
		_update_camera(delta)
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
	if _celebrate_timer > 0.0:
		_celebrate_timer = maxf(0.0, _celebrate_timer - delta)
	_update_from_timeline(delta)
	_update_camera(delta)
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
			last_event_text = "GOAL!  %s  %d-%d  (%d')" % [pname, _home_goals, _away_goals, last_event_minute]
			_last_goal_minute = float(last_event_minute)
			_replay_pending = 0.0 if reduced_motion else 3.0
			_celebrate_timer = 0.0 if reduced_motion else 2.6
			_scorer_rig = _rig_for_player(str(ev.get("player", "")), team)
		"save":
			last_event_text = "%d'  Save!  %s" % [last_event_minute, pname]
		"miss":
			last_event_text = "%d'  Off target  %s" % [last_event_minute, pname]
		"yellow":
			last_event_text = "%d'  Yellow card  %s" % [last_event_minute, pname]
		"red":
			last_event_text = "%d'  RED CARD  %s" % [last_event_minute, pname]
		"offside":
			last_event_text = "%d'  Offside" % last_event_minute
		"corner":
			last_event_text = "%d'  Corner  %s" % [last_event_minute, pname]
		"freekick":
			last_event_text = "%d'  Free kick  %s" % [last_event_minute, pname]
		"penalty":
			last_event_text = "%d'  PENALTY!  %s" % [last_event_minute, pname]
		"injury":
			last_event_text = "%d'  Injury  %s" % [last_event_minute, pname]
		"sub":
			last_event_text = "%d'  %s" % [last_event_minute, str(ev.get("text", "Substitution"))]
			var out_id := str(ev.get("out", ""))
			var in_id := str(ev.get("player", ""))
			var line: Array = _home_lineup if team == "home" else _away_lineup
			var li := line.find(out_id)
			if li >= 0 and in_id != "":
				line[li] = in_id
		"half":
			last_event_text = "Half time"
		_:
			last_event_text = "%d'  %s" % [last_event_minute, str(ev.get("text", ""))]


func _rig_for_player(player_id: String, team: String):
	if player_id == "":
		return null
	if team == "home":
		var idx: int = _home_lineup.find(player_id)
		if idx >= 0 and idx < _home_rigs.size():
			return _home_rigs[idx]
	else:
		var idx2: int = _away_lineup.find(player_id)
		if idx2 >= 0 and idx2 < _away_rigs.size():
			return _away_rigs[idx2]
	return null


func _update_from_timeline(delta: float) -> void:
	if _tl_frames <= 0:
		return
	var tick: float = _minute * 60.0   # DT = 1 match second per tick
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
		var target: Vector2 = a.lerp(b, t)
		var mt_speed: float = a.distance_to(b) / float(_tl_record)
		_rig_speed[k] = lerpf(_rig_speed[k], clampf(mt_speed, 0.0, 10.0), smooth)
		_rig_pos[k] = (_rig_pos[k] as Vector2).lerp(target, smooth)
	# Ball follows the recorded physical trajectory.
	var bi: int = clampi(int(tick), 0, _tl_ball_frames - 1)
	var bj: int = mini(bi + 1, _tl_ball_frames - 1)
	var bt: float = clampf(tick - float(bi), 0.0, 1.0)
	var bp0 := Vector3(_tl_ball[bi * 3], _tl_ball[bi * 3 + 1], _tl_ball[bi * 3 + 2])
	var bp1 := Vector3(_tl_ball[bj * 3], _tl_ball[bj * 3 + 1], _tl_ball[bj * 3 + 2])
	_ball_smooth = _ball_smooth.lerp(bp0.lerp(bp1, bt), smooth)
	var ball_speed: float = bp0.distance_to(bp1)
	var carrier := -1
	var best := 1.6
	for k in range(22):
		var d: float = (_rig_pos[k] as Vector2).distance_to(Vector2(_ball_smooth.x, _ball_smooth.z))
		if d < best:
			best = d
			carrier = k
	for k in range(22):
		var rig: Dictionary = _home_rigs[k] if k < 11 else _away_rigs[k - 11]
		var node: Node3D = rig["node"]
		var pos: Vector2 = _rig_pos[k]
		var prev := Vector2(node.position.x, node.position.z)
		node.position.x = pos.x
		node.position.z = pos.y
		var move: Vector2 = pos - prev
		if move.length() > 0.02:
			node.rotation.y = lerp_angle(node.rotation.y, atan2(move.x, move.y), clampf(delta * 8.0, 0.0, 1.0))
		_animate_rig(rig, delta, _rig_speed[k], k == carrier, ball_speed, k)
	if _ball != null:
		_ball.position = _ball_smooth
		_ball.rotation.x += delta * 8.0
	if _ball_shadow != null:
		_ball_shadow.position = Vector3(_ball_smooth.x, 0.03, _ball_smooth.z)
		var sc: float = clampf(1.0 - (_ball_smooth.y - 0.11) * 0.3, 0.35, 1.0)
		_ball_shadow.scale = Vector3(sc, 1.0, sc)


func _animate_rig(rig: Dictionary, delta: float, speed: float, is_carrier: bool, ball_speed: float, idx: int) -> void:
	var node: Node3D = rig["node"]
	var amp: float = clampf(speed / 9.0, 0.0, 1.0)
	_rig_phase[idx] = _rig_phase[idx] + delta * (3.0 + speed * 2.4)
	var ph: float = _rig_phase[idx]
	var swing: float = sin(ph) * amp * 0.85
	var legs: Array = rig["legs"]
	var arms: Array = rig["arms"]
	legs[0].rotation.x = swing
	legs[1].rotation.x = -swing
	if _celebrate_timer > 0.0 and rig == _scorer_rig:
		arms[0].rotation.x = -2.6
		arms[1].rotation.x = -2.6
		node.position.y = 0.02 + absf(sin(_time * 6.0)) * 0.35
	elif rig["is_gk"] and ball_speed > 14.0:
		var dx: float = clampf(_ball_smooth.x - node.position.x, -1.0, 1.0)
		node.rotation.z = lerp(node.rotation.z, -dx * 1.1, clampf(delta * 6.0, 0.0, 1.0))
		arms[0].rotation.x = -2.2
		arms[1].rotation.x = -2.2
		node.position.y = 0.02
	else:
		node.rotation.z = lerp(node.rotation.z, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		arms[0].rotation.x = -swing * 0.8
		arms[1].rotation.x = swing * 0.8
		node.position.y = 0.02 + absf(sin(ph)) * 0.05 * amp
		if is_carrier:
			node.position.y += 0.02


func _update_camera(delta: float) -> void:
	var focus := Vector3(_ball_smooth.x * 0.55, 0.0, _ball_smooth.z * 0.9)
	if _celebrate_timer > 0.0 and _scorer_rig != null:
		var sp: Vector3 = _scorer_rig["node"].position
		focus = Vector3(sp.x, 0.8, sp.z)
	var desired: Vector3
	if _celebrate_timer > 0.0:
		desired = focus + Vector3(20.0, 11.0, 20.0)
	else:
		desired = Vector3(focus.x + 46.0, 30.0 + absf(focus.z) * 0.04, focus.z * 0.62 + 6.0)
	_camera.position = _camera.position.lerp(desired, clampf(delta * 1.6, 0.0, 1.0))
	_cam_look = _cam_look.lerp(focus, clampf(delta * 2.0, 0.0, 1.0))
	if _camera.position.distance_to(_cam_look) > 0.5:
		_camera.look_at(_cam_look, Vector3.UP)


func _adapt_quality(delta: float) -> void:
	## Mobile safety net: if the first seconds run slowly, drop shadows once.
	if _quality_checked:
		return
	_frame_accum += delta
	_frame_count += 1
	if _frame_accum < 2.5:
		return
	_quality_checked = true
	var avg_fps: float = float(_frame_count) / _frame_accum
	if avg_fps < 26.0 and _key_light != null:
		_key_light.shadow_enabled = false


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


func skip() -> void:
	_cancel_replay()
	if _finished or _paused:
		return
	if _pause_at > 0.0 and _pause_at < 90.0 and _minute < _pause_at:
		_minute = _pause_at
		while _event_index < _events.size() and float(_events[_event_index]["minute"]) <= _minute:
			_apply_event(_events[_event_index])
			_event_index += 1
		_paused = true
		if not _halted_sent:
			_halted_sent = true
			halted.emit()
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
