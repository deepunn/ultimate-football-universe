extends SceneTree
## Visual check of the 3D match presentation at several timeline points.

var _app

func _init() -> void:
	call_deferred("_run")

func _frames(n: int = 3) -> void:
	for i in range(n):
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _shot(name: String) -> void:
	await _frames(2)
	var img: Image = get_root().get_texture().get_image()
	img.save_png("/tmp/shots/%s.png" % name)
	print("SHOT ", name)

func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	_app = scene.instantiate()
	root.add_child(_app)
	await _frames(2)
	_app.show_new_career()
	await _frames(4)
	var nc = _app.current_screen
	nc._name_edit.text = "Alex Morgan"
	nc._on_club_selected(nc._clubs[0].id)
	nc._on_start()
	await _frames(4)
	print("career club: ", _app.career.current_club().name, " players: ", _app.career.world.players.size())
	_app.play_next_match()
	await _wait(4.0)
	await _shot("m1_kickoff")
	await _wait(5.0)
	await _shot("m2_mid")
	await _wait(4.0)
	await _shot("m2b_halftime")
	var ms = _app.current_screen
	if ms != null and ms.get("_ht_panel") != null and ms._ht_panel.visible:
		ms._on_ht_talk("calm")
		await _frames(2)
		ms._on_start_second_half()
	await _wait(6.0)
	await _shot("m3_late")
	await _wait(8.0)
	await _shot("m4_end")
	quit()
