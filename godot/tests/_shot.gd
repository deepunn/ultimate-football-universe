extends SceneTree

const Transfers = preload("res://scripts/core/transfers.gd")
const Scouting = preload("res://scripts/core/scouting.gd")
const SaveSystem = preload("res://scripts/core/save_system.gd")
const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")
const Rng = preload("res://scripts/core/rng.gd")
const Match2D = preload("res://scripts/ui/match_2d.gd")

var _app

func _init() -> void:
	call_deferred("_run")

func _frames(n: int = 4) -> void:
	for i in range(n):
		await process_frame

func _shot(name: String) -> void:
	await _frames(6)
	var img: Image = get_root().get_texture().get_image()
	var path := "/tmp/shots/%s.png" % name
	img.save_png(path)
	print("SHOT ", path, " ", img.get_width(), "x", img.get_height())

func _run() -> void:
	SaveSystem.delete_slot(1)
	var scene: PackedScene = load("res://scenes/main.tscn")
	_app = scene.instantiate()
	root.add_child(_app)
	await _shot("01_menu")
	_app.show_settings()
	await _shot("15_settings")
	_app.show_menu()
	await _frames(2)
	_app.show_new_career()
	await _frames(4)
	_app.current_screen._name_edit.text = "Alex Morgan"
	_app.current_screen._on_club_selected(_app.current_screen._clubs[0].id)
	await _shot("02_new_career")
	_app.start_new_career("Alex Morgan", _app.current_screen._selected_club_id)
	await _shot("03_dashboard")
	_app.current_screen._show_tab("media")
	await _shot("19_media")
	_app.current_screen._on_press_pick(0, 0)
	_app.current_screen._on_press_pick(1, 0)
	_app.current_screen._on_press_pick(2, 0)
	_app.current_screen._on_press_submit()
	await _shot("20_media_done")
	_app.current_screen._show_tab("squad")
	await _shot("04_squad")
	_app.current_screen._show_player(_app.career.current_club().player_ids[0])
	await _shot("05_player")
	_app.current_screen._on_player_talk("encourage")
	await _shot("23_player_talk")
	_app.current_screen._show_tab("boardroom")
	await _shot("21_boardroom")
	_app.current_screen._on_request_funds("transfer")
	await _shot("22_boardroom_funds")
	_app.current_screen._show_tab("table")
	await _shot("06_table")
	_app.current_screen._show_tab("tactics")
	await _shot("09_tactics")
	_app.current_screen._show_tab("transfers")
	await _shot("10_transfers")
	var cs = _app.current_screen
	var bid_pid := ""
	var scout_pid := ""
	for pid in _app.career.world.players.keys():
		var p = _app.career.world.players[pid]
		if p.club_id == _app.career.club_id:
			continue
		if bid_pid == "" and p.overall >= 65 and Transfers.can_buy(_app.career.world, _app.career.current_club(), p)["ok"]:
			bid_pid = pid
		if scout_pid == "" and pid != bid_pid and Scouting.can_scout(_app.career.world, _app.career, pid)["ok"]:
			scout_pid = pid
		if bid_pid != "" and scout_pid != "":
			break
	if scout_pid != "":
		cs._on_scout_player(scout_pid)
		await _frames(2)
	if bid_pid != "":
		cs._on_start_bid(bid_pid)
	await _shot("17_transfer_bid")
	cs._on_cancel_bid()
	cs._show_tab("youth")
	await _shot("18_youth")
	_app.current_screen._show_tab("training")
	await _shot("11_training")
	_app.current_screen._show_tab("finances")
	await _shot("12_finances")
	_app.current_screen._on_phone()
	await _shot("13_phone")
	_app.current_screen._open_app("social")
	await _shot("14_phone_social")
	_app.current_screen._on_exit()
	_app.play_next_match()
	await create_timer(5.0).timeout
	await _shot("07_match_live")
	var ms = _app.current_screen
	ms._on_skip()
	await _shot("24_halftime")
	# Pick a team talk and a half-time substitution, as a manager would.
	ms._on_ht_talk("demand")
	await _frames(2)
	var out_pid := ""
	for pid in ms._ht_lineup:
		if str(_app.career.world.players[pid].position) != "GK":
			out_pid = str(pid)
			break
	var in_pid := ""
	for pid in ms._ht_bench:
		if str(_app.career.world.players[pid].position) != "GK":
			in_pid = str(pid)
			break
	if out_pid != "" and in_pid != "":
		ms._on_ht_select_out(out_pid)
		await _frames(1)
		ms._on_ht_select_in(in_pid)
		await _frames(1)
		ms._on_ht_make_sub()
		await _frames(1)
	await _shot("25_halftime_plan")
	ms._on_ht_talk("praise")
	await _frames(2)
	ms._on_start_second_half()
	await _frames(4)
	await create_timer(3.0).timeout
	await _shot("26_second_half")
	ms._on_skip()
	await _shot("08_match_end")
	ms._on_toggle_ratings()
	await _shot("16_match_ratings")
	ms._on_toggle_ratings()
	ms._on_continue()
	await _frames(4)
	# Weather presentation: a deterministic storm rendered in the 2D view.
	var ww = WorldGenerator.generate(777, ["TR"])
	var wl = ww.leagues["TR_L1"]
	var storm := {"id": "heavy_rain", "label": "Heavy rain", "temp_c": 9, "wind_kmh": 32, "rain": 1.0, "snow": 0.0, "fog": 0.2, "pass_error": 1.22, "control": 0.90, "stamina": 1.05, "shot_spread": 1.12, "wind_x": -7.0, "wind_z": 4.0}
	var wr = PositionalMatch.simulate(ww, ww.clubs[wl.club_ids[0]], ww.clubs[wl.club_ids[1]], Rng.new(4242), {"weather": storm})
	var m2 = Match2D.new()
	m2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(m2)
	m2.setup(ww, wr)
	m2._minute = 30.0
	await _frames(4)
	await _shot("27_weather")
	m2.queue_free()
	# The match-end autosave writes slot 1; remove it so test runs start clean.
	SaveSystem.delete_slot(1)
	quit()
