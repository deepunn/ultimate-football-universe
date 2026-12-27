extends Node3D
## 3D match presentation driven by the deterministic match result.
## Builds a stadium (stands, crowd, floodlights, ad boards), a lined pitch,
## goals with nets, 22 animated player figures and the ball entirely in code,
## then plays the event timeline over MATCH_DURATION real seconds.

signal finished
signal halted
signal event_applied(ev: Dictionary)

const PITCH_LENGTH := 105.0
const PITCH_WIDTH := 68.0
const HALF_LENGTH := 52.5
const HALF_WIDTH := 34.0
const MATCH_DURATION := 24.0  # real seconds for 90 minutes
const Commentary = preload("res://scripts/core/commentary.gd")
const PlayerRealism = preload("res://scripts/core/player_realism.gd")

const TEX_GRASS := "res://assets/textures/pitch_grass_albedo.png"
const TEX_GRASS_NORMAL := "res://assets/textures/pitch_grass_normal.png"
const TEX_CROWD := "res://assets/textures/crowd_stands.png"
const TEX_GLOW := "res://assets/textures/glow.png"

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
var _grass_tex: Texture2D
var _grass_normal_tex: Texture2D
var _crowd_tex: Texture2D
var _glow_tex: Texture2D
var _hero_mode := false
var _crowd_xforms: Array = []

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


func _reset_runtime_state() -> void:
	_events = []
	_event_index = 0
	_minute = 0.0
	_speed = 90.0 / MATCH_DURATION
	_time = 0.0
	_finished = false
	_pause_at = -1.0
	_paused = false
	_halted_sent = false
	_home_goals = 0
	_away_goals = 0
	_celebrate_timer = 0.0
	_last_goal_minute = -1.0
	_replay_active = false
	_replay_until = 0.0
	_replay_return_minute = 0.0
	_replay_return_speed = 0.0
	_replay_pending = 0.0
	_scorer_rig = null
	_last_event_side = ""
	_frame_accum = 0.0
	_frame_count = 0
	_quality_checked = false
	_last_ball_frame = 0
	_home_rigs = []
	_away_rigs = []
	_home_base = []
	_away_base = []
	_crowd_xforms = []
	_tl_players = PackedFloat32Array()
	_tl_ball = PackedFloat32Array()
	_tl_record = 5
	_tl_frames = 0
	_tl_ball_frames = 0
	_home_lineup = []
	_away_lineup = []
	_rig_pos = []
	_rig_speed = PackedFloat32Array()
	_rig_phase = PackedFloat32Array()
	_ball_smooth = Vector3.ZERO
	_ball_pos = Vector3.ZERO
	last_event_text = "Kick-off"
	last_event_minute = 0
	last_event_team = ""


func setup(world, result: Dictionary) -> void:
	_reset_runtime_state()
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
	_load_textures()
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
	var home_cap_id := ""
	var away_cap_id := ""
	if _world != null:
		var hc = PlayerRealism.captain(_world, home)
		var ac = PlayerRealism.captain(_world, away)
		if hc != null:
			home_cap_id = str(hc.id)
		if ac != null:
			away_cap_id = str(ac.id)
	_build_team(_home_base, _home_color, _home_short, _home_gk_color, _home_rigs, home, _home_lineup, home_cap_id)
	_build_team(_away_base, _away_color, _away_short, _away_gk_color, _away_rigs, away, _away_lineup, away_cap_id)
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


func _load_tex(path: String, max_w: int = 0) -> Texture2D:
	## Raw PNG loader (works without the editor import cache and inside
	## exported builds where assets/* ship verbatim). Mipmaps keep the pitch
	## and crowd clean when the camera pulls back.
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load(path) != OK or img.is_empty():
		return null
	if max_w > 0 and img.get_width() > max_w:
		var ratio: float = float(max_w) / float(img.get_width())
		img.resize(max_w, int(round(float(img.get_height()) * ratio)), Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _load_textures() -> void:
	_grass_tex = _load_tex(TEX_GRASS, 1024)
	_grass_normal_tex = _load_tex(TEX_GRASS_NORMAL, 1024)
	_crowd_tex = _load_tex(TEX_CROWD, 2048)
	_glow_tex = _load_tex(TEX_GLOW, 256)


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
	sky_mat.sky_top_color = Color("040915")
	sky_mat.sky_horizon_color = Color("1B2B48")
	sky_mat.sky_curve = 0.11
	sky_mat.ground_horizon_color = Color("131B2A")
	sky_mat.ground_bottom_color = Color("06090F")
	sky_mat.sun_angle_max = 8.0
	sky_mat.use_debanding = true
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.35
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.03
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.03
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color("18223A")
	env.fog_density = 0.0009
	env.fog_sky_affect = 0.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-54, 28, 0)
	key.light_color = Color("FFF3DC")
	key.light_energy = 1.55
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 115.0
	key.shadow_bias = 0.04
	key.shadow_normal_bias = 1.2
	add_child(key)
	_key_light = key

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-32, -138, 0)
	fill.light_color = Color("A6BEE6")
	fill.light_energy = 0.5
	fill.shadow_enabled = false
	add_child(fill)

	_camera = Camera3D.new()
	add_child(_camera)
	_camera.fov = 46.0
	_camera.position = Vector3(38, 21, 9)
	_camera.look_at_from_position(Vector3(38, 21, 9), Vector3(0, 1.0, 0), Vector3.UP)
	_camera.current = true


# ---------------------------------------------------------------- stadium

func _crowd_material(length: float, slope_len: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if _crowd_tex != null:
		m.albedo_texture = _crowd_tex
		m.albedo_color = Color(0.94, 0.96, 1.0)
		m.roughness = 1.0
		m.metallic_specular = 0.08
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		# 157 seats x 78 rows per tile -> roughly 0.56 m per person.
		m.uv1_scale = Vector3(length / 118.0, slope_len / 58.0, 1.0)
	else:
		m.albedo_color = Color(0.18, 0.22, 0.30)
	return m


func _add_crowd_quad(center: Vector3, x_axis: Vector3, y_axis: Vector3, w: float, h: float, mat: Material) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(w, h)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	var xa: Vector3 = x_axis.normalized()
	var ya: Vector3 = y_axis.normalized()
	var za: Vector3 = xa.cross(ya).normalized()
	mi.transform = Transform3D(Basis(xa, ya, za), center + za * 0.10)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _add_slope_box(center: Vector3, x_axis: Vector3, y_axis: Vector3, w: float, h: float, thickness: float, mat: Material) -> void:
	## Slab lying along a stand slope, giving the crowd quad a solid back.
	var box := BoxMesh.new()
	box.size = Vector3(w, h, thickness)
	var mi := MeshInstance3D.new()
	mi.mesh = box
	var xa: Vector3 = x_axis.normalized()
	var ya: Vector3 = y_axis.normalized()
	var za: Vector3 = xa.cross(ya).normalized()
	mi.transform = Transform3D(Basis(xa, ya, za), center - za * (thickness * 0.5 + 0.02))
	mi.material_override = mat
	add_child(mi)


func _build_stadium() -> void:
	# Concourse apron.
	var apron := PlaneMesh.new()
	apron.size = Vector2(230, 270)
	var am := MeshInstance3D.new()
	am.mesh = apron
	am.material_override = _mat(Color("121821"), false, 0.95)
	am.position = Vector3(0, -0.10, 0)
	add_child(am)
	# Darker mown runoff / technical area around the touchlines.
	var runoff := PlaneMesh.new()
	runoff.size = Vector2(PITCH_WIDTH + 14.0, PITCH_LENGTH + 14.0)
	var rm := MeshInstance3D.new()
	rm.mesh = runoff
	if _grass_tex != null:
		var rmat := StandardMaterial3D.new()
		rmat.albedo_texture = _grass_tex
		rmat.albedo_color = Color(0.52, 0.60, 0.54)
		rmat.roughness = 0.95
		rmat.uv1_scale = Vector3((PITCH_WIDTH + 14.0) / 9.0, (PITCH_LENGTH + 14.0) / 9.0, 1.0)
		rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		rm.material_override = rmat
	else:
		rm.material_override = _mat(Color("14261B"), false, 0.95)
	rm.position = Vector3(0, -0.04, 0)
	add_child(rm)

	var concrete := _mat(Color("242B36"), false, 0.92)
	var concrete_dark := _mat(Color("141A23"), false, 0.92)
	var roof_mat := _mat(Color("0B1017"), false, 0.72)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color("FFF2D2")
	led_mat.emission_enabled = true
	led_mat.emission = Color("FFE9B6")
	led_mat.emission_energy_multiplier = 1.7
	led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for side in [-1.0, 1.0]:
		_add_side_stand(true, side, concrete, concrete_dark, roof_mat, led_mat)
	for side in [-1.0, 1.0]:
		_add_side_stand(false, side, concrete, concrete_dark, roof_mat, led_mat)
	# Slim corner pylons carry the floodlight masts and visually close the
	# corners between the four stands without blocking the bowl.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cb := BoxMesh.new()
			cb.size = Vector3(5.5, 22.0, 5.5)
			var cbm := MeshInstance3D.new()
			cbm.mesh = cb
			cbm.material_override = concrete
			cbm.position = Vector3(sx * (HALF_WIDTH + 4.6 + 1.4), 11.0, sz * (HALF_LENGTH + 4.6 + 1.4))
			add_child(cbm)
			var led := BoxMesh.new()
			led.size = Vector3(0.28, 19.0, 0.28)
			var lm := MeshInstance3D.new()
			lm.mesh = led
			lm.material_override = led_mat
			lm.position = Vector3(sx * (HALF_WIDTH + 4.6 + 1.4) - sx * 2.78, 11.2, sz * (HALF_LENGTH + 4.6 + 1.4) - sz * 2.78)
			add_child(lm)


func _add_side_stand(long_side: bool, side: float, concrete: Material, concrete_dark: Material, roof_mat: Material, led_mat: Material) -> void:
	## Builds one two-tier stand. long_side = stand runs along z at x = ±front;
	## otherwise behind a goal at z = ±front, running along x.
	var front: float = (HALF_WIDTH if long_side else HALF_LENGTH) + 4.6
	var run1 := 10.6
	var rise1 := 7.6
	var base1 := 1.4
	var len1: float = 122.0 if long_side else 76.0
	var walk_w := 2.8
	var run2 := 12.0
	var rise2 := 8.8
	var base2: float = base1 + rise1 + 0.4
	var len2: float = 132.0 if long_side else 82.0
	var x_ax: Vector3
	var front_base_pos: Vector3
	var slope1: Vector3
	var slope2: Vector3
	if long_side:
		x_ax = Vector3(0, 0, side)
		slope1 = Vector3(side * run1, rise1, 0)
		slope2 = Vector3(side * run2, rise2, 0)
	else:
		x_ax = Vector3(-side, 0, 0)
		slope1 = Vector3(0, rise1, side * run1)
		slope2 = Vector3(0, rise2, side * run2)
	var y1: Vector3 = slope1.normalized()
	var y2: Vector3 = slope2.normalized()
	var sl1: float = slope1.length()
	var sl2: float = slope2.length()

	# Lower tier front wall + crowd slope.
	var wall1_pos: Vector3
	if long_side:
		wall1_pos = Vector3(side * (front - 0.3), (base1 + 0.5) * 0.5 - 0.1, 0)
	else:
		wall1_pos = Vector3(0, (base1 + 0.5) * 0.5 - 0.1, side * (front - 0.3))
	var wall1 := BoxMesh.new()
	wall1.size = Vector3(0.8, base1 + 0.5, len1 + 4.0) if long_side else Vector3(len1 + 4.0, base1 + 0.5, 0.8)
	var w1 := MeshInstance3D.new()
	w1.mesh = wall1
	w1.material_override = concrete_dark
	w1.position = wall1_pos
	add_child(w1)

	var c1: Vector3 = (Vector3(side * (front + run1 * 0.5), base1 + rise1 * 0.5, 0) if long_side else Vector3(0, base1 + rise1 * 0.5, side * (front + run1 * 0.5)))
	_add_slope_box(c1, x_ax, y1, len1, sl1, 0.5, concrete_dark)
	_add_crowd_quad(c1, x_ax, y1, len1, sl1, _crowd_material(len1, sl1))

	# Walkway / box level between tiers.
	var walk_center: float = front + run1 + walk_w * 0.5
	var walk_y: float = base1 + rise1 + 0.15
	var wb := BoxMesh.new()
	wb.size = Vector3(walk_w, 0.5, len1 + 3.0) if long_side else Vector3(len1 + 3.0, 0.5, walk_w)
	var wm := MeshInstance3D.new()
	wm.mesh = wb
	wm.material_override = concrete
	wm.position = Vector3(side * walk_center, walk_y, 0) if long_side else Vector3(0, walk_y, side * walk_center)
	add_child(wm)

	# Upper tier.
	var front2: float = front + run1 + walk_w
	var c2: Vector3 = (Vector3(side * (front2 + run2 * 0.5), base2 + rise2 * 0.5, 0) if long_side else Vector3(0, base2 + rise2 * 0.5, side * (front2 + run2 * 0.5)))
	_add_slope_box(c2, x_ax, y2, len2, sl2, 0.5, concrete_dark)
	_add_crowd_quad(c2, x_ax, y2, len2, sl2, _crowd_material(len2, sl2))
	# Upper front lip wall.
	var lip := BoxMesh.new()
	lip.size = Vector3(0.5, 1.1, len2 + 2.0) if long_side else Vector3(len2 + 2.0, 1.1, 0.5)
	var lm := MeshInstance3D.new()
	lm.mesh = lip
	lm.material_override = concrete
	lm.position = Vector3(side * (front2 + 0.2), base2 - 0.2, 0) if long_side else Vector3(0, base2 - 0.2, side * (front2 + 0.2))
	add_child(lm)

	# Back wall rising to the roof.
	var back_x: float = front2 + run2 + 0.8
	var bw := BoxMesh.new()
	bw.size = Vector3(1.4, base2 + rise2 + 2.2, len2 + 6.0) if long_side else Vector3(len2 + 6.0, base2 + rise2 + 2.2, 1.4)
	var bwm := MeshInstance3D.new()
	bwm.mesh = bw
	bwm.material_override = concrete_dark
	bwm.position = Vector3(side * back_x, (base2 + rise2 + 2.2) * 0.5 - 0.1, 0) if long_side else Vector3(0, (base2 + rise2 + 2.2) * 0.5 - 0.1, side * back_x)
	add_child(bwm)

	# Roof canopy with overhang and lit fascia.
	var roof_y: float = base2 + rise2 + 2.9
	var roof_front: float = front2 - 6.5
	var roof_back: float = back_x + 2.2
	var roof_w: float = roof_back - roof_front
	var roof_c: float = (roof_front + roof_back) * 0.5
	var rb := BoxMesh.new()
	rb.size = Vector3(roof_w, 0.55, len2 + 10.0) if long_side else Vector3(len2 + 10.0, 0.55, roof_w)
	var rbm := MeshInstance3D.new()
	rbm.mesh = rb
	rbm.material_override = roof_mat
	rbm.position = Vector3(side * roof_c, roof_y, 0) if long_side else Vector3(0, roof_y, side * roof_c)
	add_child(rbm)
	# LED fascia along the roof edge.
	var fb := BoxMesh.new()
	fb.size = Vector3(0.30, 0.34, len2 + 9.0) if long_side else Vector3(len2 + 9.0, 0.34, 0.30)
	var fbm := MeshInstance3D.new()
	fbm.mesh = fb
	fbm.material_override = led_mat
	fbm.position = Vector3(side * (roof_front + 0.05), roof_y - 0.42, 0) if long_side else Vector3(0, roof_y - 0.42, side * (roof_front + 0.05))
	add_child(fbm)
	# Support columns under the roof every ~16 m.
	var cols := 7
	for i in range(cols):
		var t: float = (float(i) / float(cols - 1) - 0.5) * (len2 - 6.0)
		var col := CylinderMesh.new()
		col.top_radius = 0.26
		col.bottom_radius = 0.34
		col.height = roof_y
		var cm := MeshInstance3D.new()
		cm.mesh = col
		cm.material_override = concrete
		if long_side:
			cm.position = Vector3(side * (back_x - 5.0), roof_y * 0.5, t)
		else:
			cm.position = Vector3(t, roof_y * 0.5, side * (back_x - 5.0))
		add_child(cm)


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
	var base_mat := StandardMaterial3D.new()
	if _grass_tex != null:
		base_mat.albedo_texture = _grass_tex
	base_mat.roughness = 0.88
	base_mat.metallic_specular = 0.32
	if _grass_normal_tex != null:
		base_mat.normal_enabled = true
		base_mat.normal_texture = _grass_normal_tex
		base_mat.normal_scale = 0.75
	base_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	base_mat.uv1_scale = Vector3(PITCH_WIDTH / 7.0, stripe_len / 7.0, 1.0)
	for i in range(stripe_count):
		var plane := PlaneMesh.new()
		plane.size = Vector2(PITCH_WIDTH, stripe_len)
		var mi := MeshInstance3D.new()
		mi.mesh = plane
		var mat: StandardMaterial3D = base_mat.duplicate()
		mat.albedo_color = Color(0.94, 0.98, 0.90) if i % 2 == 0 else Color(0.76, 0.84, 0.78)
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
	var mast_mat := _mat(Color("2C3442"), false, 0.7)
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color("FFF8E6")
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color("FFF0C6")
	lamp_mat.emission_energy_multiplier = 3.4
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var glow_mat := StandardMaterial3D.new()
	if _glow_tex != null:
		glow_mat.albedo_texture = _glow_tex
	glow_mat.albedo_color = Color(1.0, 0.92, 0.72, 0.95)
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow_mat.billboard_keep_scale = true
	glow_mat.no_depth_test = true
	glow_mat.disable_receive_shadows = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var tower := Vector3(sx * (HALF_WIDTH + 4.6 + 1.4), 22.0, sz * (HALF_LENGTH + 4.6 + 1.4))
			var h := 9.0
			var mast := CylinderMesh.new()
			mast.top_radius = 0.30
			mast.bottom_radius = 0.62
			mast.height = h
			mast.radial_segments = 10
			var mm := MeshInstance3D.new()
			mm.mesh = mast
			mm.material_override = mast_mat
			mm.position = tower + Vector3(0, h * 0.5, 0)
			add_child(mm)
			var dir := Vector3(-sx, 0.0, -sz).normalized()
			var head := BoxMesh.new()
			head.size = Vector3(9.5, 4.0, 0.8)
			var hm := MeshInstance3D.new()
			hm.mesh = head
			hm.material_override = lamp_mat
			var hp: Vector3 = tower + Vector3(0, h + 0.6, 0)
			hm.position = hp
			hm.rotation = Vector3(-0.42, atan2(dir.x, dir.z), 0.0)
			add_child(hm)
			# Soft halo spheres around the lamp head (readable in any renderer).
			for hr in [2.4, 4.0, 6.0, 8.5]:
				var halo := SphereMesh.new()
				halo.radius = hr
				halo.height = hr * 2.0
				halo.radial_segments = 20
				halo.rings = 10
				var hm2 := MeshInstance3D.new()
				hm2.mesh = halo
				var hmat := StandardMaterial3D.new()
				hmat.albedo_color = Color(1.0, 0.92, 0.72, 0.22 / (hr * 0.55))
				hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				hmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				hm2.material_override = hmat
				hm2.position = hp + dir * 0.9
				hm2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(hm2)
			var glow := OmniLight3D.new()
			glow.light_color = Color("FFEFC8")
			glow.light_energy = 2.0
			glow.omni_range = 95.0
			glow.omni_attenuation = 1.4
			glow.position = hp + dir * 9.0 + Vector3(0, -1.5, 0)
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


func _build_team(base: Array, color: Color, short_color: Color, gk_color: Color, into: Array, club, lineup: Array = [], captain_id: String = "") -> void:
	for i in range(base.size()):
		var is_gk: bool = i == 0
		var is_captain: bool = captain_id != "" and i < lineup.size() and str(lineup[i]) == captain_id
		var rig: Dictionary = _make_player_rig(color, short_color, gk_color if is_gk else color, is_gk, i, is_captain)
		rig["base"] = base[i]
		rig["node"].position = Vector3(base[i].x, 0.02, base[i].y)
		add_child(rig["node"])
		into.append(rig)


func _make_player_rig(kit: Color, shorts: Color, gk_kit: Color, is_gk: bool, index: int, is_captain: bool = false) -> Dictionary:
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

	if is_captain and arms.size() > 0:
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.082
		bm.bottom_radius = 0.082
		bm.height = 0.11
		band.mesh = bm
		band.material_override = _mat(Color("FFD54F"), true, 0.35)
		band.position = Vector3(0, -0.12, 0)
		(arms[0] as Node3D).add_child(band)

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
		var replay_target: float = _replay_until
		if _pause_at > 0.0 and _pause_at < 90.0:
			replay_target = minf(replay_target, _pause_at)
		_minute = minf(replay_target, _minute + delta * _speed)
		_update_from_timeline(delta)
		_update_camera(delta)
		if _pause_at > 0.0 and _minute >= _pause_at:
			_minute = _pause_at
			_cancel_replay()
			_paused = true
			if not _halted_sent:
				_halted_sent = true
				halted.emit()
			return
		if _minute >= _replay_until:
			_replay_active = false
			_minute = _replay_return_minute
			_speed = _replay_return_speed
		return
	var at2: int = _added_time_2()
	var max_minute: float = 90.99 if at2 > 0 else 90.0
	if _pause_at > 0.0 and _pause_at < 90.0:
		max_minute = _pause_at
	_minute = minf(max_minute, _minute + delta * _speed)
	if _pause_at > 0.0 and _minute >= _pause_at:
		_minute = _pause_at
	while _event_index < _events.size() and float((_events[_event_index] as Dictionary).get("minute", 0)) <= _minute:
		_apply_event(_events[_event_index] as Dictionary)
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
		_minute = _pause_at
		_cancel_replay()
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


func _apply_event(ev: Dictionary) -> void:
	var team: String = str(ev.get("team", "home"))
	var ev_minute: float = float(ev.get("minute", 0))
	last_event_minute = int(ev_minute)
	last_event_team = team
	match str(ev.get("type", "")):
		"goal":
			if team == "home":
				_home_goals += 1
			else:
				_away_goals += 1
			_last_goal_minute = ev_minute
			_replay_pending = 0.0 if reduced_motion else 3.0
			_celebrate_timer = 0.0 if reduced_motion else 2.6
			_scorer_rig = _rig_for_player(str(ev.get("player", "")), team)
		"sub":
			var out_id := str(ev.get("out", ""))
			var in_id := str(ev.get("player", ""))
			var line: Array = _home_lineup if team == "home" else _away_lineup
			var li := line.find(out_id)
			if li >= 0 and in_id != "":
				line[li] = in_id
	last_event_text = Commentary.line(ev, _world, str(_result.get("home_name", "Home")), str(_result.get("away_name", "Away")), _home_goals, _away_goals)
	event_applied.emit(ev)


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


func _added_time_1() -> int:
	return int(_result.get("added_time_1", _result.get("added_time", _result.get("halftime", {}).get("added_time", 0))))


func _added_time_2() -> int:
	return int(_result.get("added_time_2", 0))


func _minute_to_tick(m: float) -> float:
	# Map display minute to the actual timeline tick index. Stoppage time is
	# simulated as extra ticks but displayed in a compressed 45-46 / 90-91 window.
	var at1: int = _added_time_1()
	var at2: int = _added_time_2()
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


func _update_from_timeline(delta: float) -> void:
	if _tl_frames <= 0:
		return
	var tick: float = _minute_to_tick(_minute)
	var fi: float = tick / float(maxi(1, _tl_record))
	var i0: int = clampi(int(floor(fi)), 0, _tl_frames - 1)
	var i1: int = mini(i0 + 1, _tl_frames - 1)
	var t: float = clampf(fi - float(i0), 0.0, 1.0)
	var smooth: float = clampf(delta * 10.0, 0.0, 1.0)
	for k in range(22):
		var o0: int = (i0 * 22 + k) * 2
		var o1: int = (i1 * 22 + k) * 2
		if o0 + 1 >= _tl_players.size() or o1 + 1 >= _tl_players.size():
			continue
		var a := Vector2(_tl_players[o0], _tl_players[o0 + 1])
		var b := Vector2(_tl_players[o1], _tl_players[o1 + 1])
		var target: Vector2 = a.lerp(b, t)
		var mt_speed: float = a.distance_to(b) / float(maxi(1, _tl_record))
		_rig_speed[k] = lerpf(_rig_speed[k], clampf(mt_speed, 0.0, 10.0), smooth)
		_rig_pos[k] = (_rig_pos[k] as Vector2).lerp(target, smooth)
	# Ball follows the recorded physical trajectory (optional).
	var has_ball := _tl_ball_frames > 0 and _tl_ball.size() >= 3
	var ball_speed: float = 0.0
	if has_ball:
		var bi: int = clampi(int(tick), 0, _tl_ball_frames - 1)
		var bj: int = mini(bi + 1, _tl_ball_frames - 1)
		var bt: float = clampf(tick - float(bi), 0.0, 1.0)
		var bp0 := Vector3(_tl_ball[bi * 3], _tl_ball[bi * 3 + 1], _tl_ball[bi * 3 + 2])
		var bp1 := Vector3(_tl_ball[bj * 3], _tl_ball[bj * 3 + 1], _tl_ball[bj * 3 + 2])
		_ball_smooth = _ball_smooth.lerp(bp0.lerp(bp1, bt), smooth)
		ball_speed = bp0.distance_to(bp1)
	var carrier := -1
	if has_ball:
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
	if _ball != null and has_ball:
		_ball.position = _ball_smooth
		_ball.rotation.x += delta * 8.0
	if _ball_shadow != null and has_ball:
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


func set_hero_camera(on: bool = true, pos: Vector3 = Vector3(33.0, 13.0, 47.0), target: Vector3 = Vector3(-10.0, 1.5, -12.0), fov_deg: float = 56.0) -> void:
	## Cinematic free camera used for the menu hero render (and previews).
	_hero_mode = on
	if on and _camera != null:
		_camera.fov = fov_deg
		_camera.position = pos
		_cam_look = target
		_camera.look_at_from_position(pos, target, Vector3.UP)


func _update_camera(delta: float) -> void:
	if _hero_mode or _camera == null:
		return
	var focus := Vector3(_ball_smooth.x * 0.55, 1.1, _ball_smooth.z * 0.9)
	if _celebrate_timer > 0.0 and _scorer_rig != null:
		var scorer_node: Node3D = _scorer_rig.get("node", null) as Node3D
		if scorer_node != null and is_instance_valid(scorer_node):
			var sp: Vector3 = scorer_node.position
			focus = Vector3(sp.x, 0.8, sp.z)
	var desired: Vector3
	if _celebrate_timer > 0.0:
		desired = focus + Vector3(18.0, 9.0, 18.0)
	else:
		desired = Vector3(focus.x + 37.0, 20.5 + absf(focus.z) * 0.03, focus.z * 0.60 + 9.0)
	_camera.position = _camera.position.lerp(desired, clampf(delta * 1.6, 0.0, 1.0))
	_cam_look = _cam_look.lerp(focus + Vector3(-2.0, 0.0, 0.0), clampf(delta * 2.0, 0.0, 1.0))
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
	if _last_goal_minute < 0.0 or _finished or _paused or _replay_active:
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
	# Reconstruct score/lineups minimally from the merged result up to half time.
	var lineups: Dictionary = result.get("lineups", {})
	if not lineups.is_empty():
		var h: Array = lineups.get("home", [])
		var a: Array = lineups.get("away", [])
		if not h.is_empty():
			_home_lineup = h.duplicate()
		if not a.is_empty():
			_away_lineup = a.duplicate()
	_home_goals = 0
	_away_goals = 0
	_last_goal_minute = -1.0
	_scorer_rig = null
	_celebrate_timer = 0.0
	var at1r: int = int(_result.get("added_time_1", _result.get("added_time", _result.get("halftime", {}).get("added_time", 0))))
	var ht_min: float = 45.99 if at1r > 0 else 45.0
	for ev in _events:
		var evd: Dictionary = ev as Dictionary
		var m: float = float(evd.get("minute", 0))
		if m > ht_min:
			break
		var tname: String = str(evd.get("type", ""))
		var team: String = str(evd.get("team", "home"))
		if tname == "goal":
			if team == "home":
				_home_goals += 1
			else:
				_away_goals += 1
			_last_goal_minute = m
		elif tname == "sub":
			var out_id := str(evd.get("out", ""))
			var in_id := str(evd.get("player", ""))
			var line: Array = _home_lineup if team == "home" else _away_lineup
			var li: int = line.find(out_id)
			if li >= 0 and in_id != "":
				line[li] = in_id
	while _event_index < _events.size() and float((_events[_event_index] as Dictionary).get("minute", 0)) <= ht_min:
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
	_minute = 46.0
	last_event_text = "Second half"
	last_event_minute = 45
	last_event_team = ""


func skip() -> void:
	_cancel_replay()
	if _finished or _paused:
		return
	if _pause_at > 0.0 and _pause_at < 90.0 and _minute < _pause_at:
		_minute = _pause_at
		while _event_index < _events.size() and float((_events[_event_index] as Dictionary).get("minute", 0)) <= _minute:
			_apply_event(_events[_event_index] as Dictionary)
			_event_index += 1
		_paused = true
		if not _halted_sent:
			_halted_sent = true
			halted.emit()
		return
	while _event_index < _events.size():
		_apply_event(_events[_event_index] as Dictionary)
		_event_index += 1
	var at2: int = _added_time_2()
	var end_limit: float = 90.99 if at2 > 0 else 90.0
	_minute = end_limit
	_finished = true
	last_event_text = "Full time"
	last_event_minute = 90
	finished.emit()


func get_minute() -> int:
	return clampi(int(_minute), 0, 90)


func home_goals() -> int:
	return _home_goals


func away_goals() -> int:
	return _away_goals


func is_finished() -> bool:
	return _finished


func is_paused() -> bool:
	return _paused
