extends SceneTree
const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")
const Rng = preload("res://scripts/core/rng.gd")
const Match3D = preload("res://scripts/ui/match_3d.gd")

func _init() -> void:
	call_deferred("_run")

func _frames(n: int = 4) -> void:
	for i in range(n):
		await process_frame

func _run() -> void:
	var ww = WorldGenerator.generate(777, ["TR"])
	var wl = ww.leagues["TR_L1"]
	var wr = PositionalMatch.simulate(ww, ww.clubs[wl.club_ids[5]], ww.clubs[wl.club_ids[6]], Rng.new(4242))
	var container := SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(container)
	var sv := SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(sv)
	var m3 = Match3D.new()
	sv.add_child(m3)
	m3.setup(ww, wr)
	m3._minute = 0.0
	await _frames(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/shots/t3d_kickoff.png")
	print("shot kickoff")
	m3._minute = 30.0
	await _frames(30)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/shots/t3d_mid.png")
	print("shot mid")
	quit()
