extends SceneTree
## Headless UI smoke test: boots the real main scene and walks the full
## New Career -> Dashboard -> Squad -> Player -> Table -> Match -> Finish flow.
## Run: godot --headless --path godot --script res://tests/test_ui.gd

const SaveSystem = preload("res://scripts/core/save_system.gd")

var _passed := 0
var _failed := 0
var _app


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  PASS  ", label)
	else:
		_failed += 1
		print("  FAIL  ", label)


func _init() -> void:
	call_deferred("_run")


func _frames(n: int = 2) -> void:
	for i in range(n):
		await process_frame


func _run() -> void:
	print("== UFU UI smoke test ==")
	SaveSystem.delete_slot(1)
	var scene: PackedScene = load("res://scenes/main.tscn")
	_check(scene != null, "main.tscn loads")
	var app = scene.instantiate()
	root.add_child(app)
	_app = app
	await _frames(3)
	_check(app.current_screen != null, "menu screen is shown on boot")
	_check(app.current_screen.get_child_count() > 0, "menu screen has content")

	app.show_new_career()
	await _frames(3)
	var nc = app.current_screen
	_check(nc != null and nc.get("_club_list") != null, "new career screen is shown")
	_check(nc._country_opt.item_count == 6, "6 countries listed")
	_check(nc._league_opt.item_count == 2, "2 leagues listed for the first country")
	_check(nc._clubs.size() == 16, "16 clubs listed for the first league")
	_check(nc._start_btn.disabled, "start button disabled until name + club chosen")
	nc._name_edit.text = "Test Manager"
	nc._on_club_selected(nc._clubs[0].id)
	await _frames(1)
	_check(not nc._start_btn.disabled, "start button enabled after name + club chosen")
	var chosen_club_id: String = nc._selected_club_id
	nc._on_start()
	await _frames(3)
	_check(app.career != null, "career created")
	_check(app.career.club_id == chosen_club_id, "career uses the chosen club")
	var cs = app.current_screen
	_check(cs != null and cs.get("_content") != null, "career screen is shown")
	_check(cs._content.get_child_count() > 0, "dashboard has content")

	cs._show_tab("squad")
	await _frames(2)
	_check(cs._content.get_child_count() == 26, "squad tab lists header + 24 players + column header (got %d)" % cs._content.get_child_count())
	var first_pid: String = app.career.current_club().player_ids[0]
	cs._show_player(first_pid)
	await _frames(2)
	_check(cs._content.get_child_count() > 0, "player profile renders")
	cs._show_tab("table")
	await _frames(2)
	_check(cs._content.get_child_count() == 2, "league table renders")
	cs._show_tab("dashboard")
	await _frames(2)

	# Play a match through the 3D screen, skip, finish.
	app.play_next_match()
	await _frames(3)
	var ms = app.current_screen
	_check(ms != null and ms.get("_match") != null, "match screen with 3D match is shown")
	_check(app.career.current_league().round_index == 1, "round advanced before match screen")
	ms._on_skip()
	await _frames(3)
	_check(ms._match.is_finished(), "match finished after skip")
	_check(ms._continue_btn.visible, "continue button visible after match")
	_check(ms._score_lbl.text == "%d - %d" % [int(app.career.last_match["home_goals"]), int(app.career.last_match["away_goals"])], "scoreboard matches final score")
	_check(ms._stats_lbl.text.contains("Possession"), "match stats populated")
	ms._on_continue()
	await _frames(3)
	_check(app.current_screen.get("_content") != null, "returned to career screen after match")
	_check(SaveSystem.load_slot(1).size() > 0, "autosave written after match")

	# Save / load roundtrip through the app layer.
	app.show_menu()
	await _frames(2)
	_check(app.current_screen.get("_load_box") != null, "menu shown again")
	var loaded: bool = app.load_career(1)
	await _frames(3)
	_check(loaded and app.career.manager_name == "Test Manager", "career loaded from slot 1")
	_check(app.career.current_league().round_index == 1, "loaded career keeps round progress")

	# Season end -> next season through the app.
	app.career.world.leagues[app.career.league_id].round_index = 29
	app.play_next_match()
	await _frames(3)
	app.current_screen._on_skip()
	await _frames(2)
	app.current_screen._on_continue()
	await _frames(3)
	_check(app.career.season_over(), "season marked over after final round")
	app.start_next_season()
	await _frames(3)
	_check(app.career.world.season == 2027, "next season started through the app")
	_check(not app.career.next_fixture().is_empty(), "new season has a next fixture")

	SaveSystem.delete_slot(1)
	print("== UI RESULT: %d passed, %d failed ==" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
