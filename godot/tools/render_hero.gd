extends SceneTree
## Renders the main-menu hero key art from the upgraded 3D stadium.
## Usage: xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/render_hero.gd
## Env UFU_HERO_OUT (path, default res://assets/textures/menu_hero.png),
##     UFU_HERO_W/H (default 1920x1080), UFU_HERO_CAM="x,y,z;tx,ty,tz;fov"

const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")
const Rng = preload("res://scripts/core/rng.gd")
const Match3D = preload("res://scripts/ui/match_3d.gd")
const TEX_GRASS := "res://assets/textures/pitch_grass_albedo.png"
const TEX_GRASS_NORMAL := "res://assets/textures/pitch_grass_normal.png"
const TEX_CROWD := "res://assets/textures/crowd_stands.png"
const TEX_GLOW := "res://assets/textures/glow.png"


func _init() -> void:
	call_deferred("_run")


func _frames(n: int = 4) -> void:
	for i in range(n):
		await process_frame


func _run() -> void:
	var w: int = int(OS.get_environment("UFU_HERO_W")) if OS.get_environment("UFU_HERO_W") != "" else 1920
	var h: int = int(OS.get_environment("UFU_HERO_H")) if OS.get_environment("UFU_HERO_H") != "" else 1080
	var out: String = OS.get_environment("UFU_HERO_OUT")
	if out == "":
		out = "res://assets/textures/menu_hero.png"
	var ww = WorldGenerator.generate(777, ["TR"])
	var wl = ww.leagues["TR_L1"]
	var wr = PositionalMatch.simulate(ww, ww.clubs[wl.club_ids[5]], ww.clubs[wl.club_ids[6]], Rng.new(4242))
	var sv := SubViewport.new()
	sv.size = Vector2i(w, h)
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var m3 = Match3D.new()
	sv.add_child(m3)
	m3.setup(ww, wr)
	m3._minute = 0.0
	m3._paused = true
	await _frames(6)
	var cam_env := OS.get_environment("UFU_HERO_CAM")
	if cam_env != "":
		var parts := cam_env.split(";")
		var p := parts[0].split(",")
		var t := parts[1].split(",")
		m3.set_hero_camera(true, Vector3(float(p[0]), float(p[1]), float(p[2])), Vector3(float(t[0]), float(t[1]), float(t[2])), float(parts[2]) if parts.size() > 2 else 56.0)
	else:
		m3.set_hero_camera(true)
	await _frames(14)
	await RenderingServer.frame_post_draw
	var img: Image = sv.get_texture().get_image()
	var err := img.save_png(out)
	var abs_path := ProjectSettings.globalize_path(out) if out.begins_with("res://") else out
	if out.begins_with("res://"):
		err = img.save_png(abs_path)
	print("HERO %dx%d err=%d -> %s" % [img.get_width(), img.get_height(), err, abs_path])
	quit()
