extends SceneTree
const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")
const Rng = preload("res://scripts/core/rng.gd")
const Match2D = preload("res://scripts/ui/match_2d.gd")

func _init() -> void:
	call_deferred("_run")

func _frames(n: int = 4) -> void:
	for i in range(n):
		await process_frame

func _run() -> void:
	var ww = WorldGenerator.generate(777, ["TR"])
	var wl = ww.leagues["TR_L1"]
	var wr = PositionalMatch.simulate(ww, ww.clubs[wl.club_ids[5]], ww.clubs[wl.club_ids[6]], Rng.new(4242))
	print("events=", wr.get("events", []).size(), " timeline=", not wr.get("timeline", {}).is_empty())
	var m2 = Match2D.new()
	m2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(m2)
	m2.setup(ww, wr)
	m2._minute = 2.0
	m2._paused = true
	m2.queue_redraw()
	await _frames(4)
	print("size=", m2.size, " scale=", m2._scale, " pos0=", m2._pos[0], " grass=", m2._grass_tex, " crowd=", m2._crowd_tex)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png("/tmp/shots/t2d_full.png")
	print("shot full")
	m2.set_camera_mode("ball")
	m2._cam_zoom = 2.2
	m2._paused = false
	await _frames(14)
	m2._paused = true
	await _frames(2)
	img = root.get_texture().get_image()
	img.save_png("/tmp/shots/t2d_ball.png")
	print("shot ball")
	# goal overlay
	m2.set_camera_mode("broadcast")
	m2._cam_zoom = 1.0
	m2._goal_flash = 1.9
	m2._celebrate = 2.2
	m2._scorer_idx = 3
	m2._scorer_name = "O. Ali"
	m2._spawn_confetti("home")
	await _frames(6)
	img = root.get_texture().get_image()
	m2.queue_redraw()
	await _frames(4)
	img = root.get_texture().get_image()
	img.save_png("/tmp/shots/t2d_goal.png")
	print("shot goal")
	quit()
