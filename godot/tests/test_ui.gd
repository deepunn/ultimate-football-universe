extends SceneTree
## Headless UI smoke test: boots the real main scene and walks the full
## New Career -> Dashboard -> Squad -> Player -> Table -> Match -> Finish flow.
## Run: godot --headless --path godot --script res://tests/test_ui.gd

const SaveSystem = preload("res://scripts/core/save_system.gd")
const Transfers = preload("res://scripts/core/transfers.gd")
const Loans = preload("res://scripts/core/loans.gd")
const Scouting = preload("res://scripts/core/scouting.gd")
const AppSettings = preload("res://scripts/core/app_settings.gd")
const UITheme = preload("res://scripts/ui/ui.gd")
const Responsive = preload("res://scripts/ui/responsive.gd")
const Media = preload("res://scripts/core/media.gd")
const Boardroom = preload("res://scripts/core/boardroom.gd")
const StadiumCommercial = preload("res://scripts/core/stadium_commercial.gd")
const Talks = preload("res://scripts/core/talks.gd")
const DbEditor = preload("res://scripts/core/db_editor.gd")
const ModManager = preload("res://scripts/core/mod_manager.gd")
const HeroBackdrop = preload("res://scripts/ui/hero_backdrop.gd")
const ClubCrest = preload("res://scripts/ui/club_crest.gd")
const Medical = preload("res://scripts/core/medical.gd")
const ClubHistory = preload("res://scripts/core/club_history.gd")
const StatsHistory = preload("res://scripts/core/stats_history.gd")
const ClubManagement = preload("res://scripts/core/club_management.gd")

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


func _has_script(node: Node, script_res) -> bool:
	if node.get_script() == script_res:
		return true
	for c in node.get_children():
		if _has_script(c, script_res):
			return true
	return false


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
	_check(_has_script(app.current_screen, HeroBackdrop), "menu screen renders the stadium key-art backdrop")
	_check(app.get("_music") != null and app._music.stream != null, "menu theme music is wired")
	UITheme.play_click()
	await _frames(1)
	_check(UITheme._click_player != null and UITheme._click_player.stream != null, "UI click sound player is initialised")

	await app.show_new_career()
	await _frames(3)
	var nc = app.current_screen
	_check(nc != null and nc.get("_club_list") != null, "new career screen is shown")
	_check(nc._country_opt.item_count == 159, "159 countries listed")
	_check(nc._league_opt.item_count == 3, "3 leagues listed for the first country")
	_check(nc._clubs.size() == 18, "18 clubs listed for the first league")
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
	_check(_has_script(cs, ClubCrest), "career top bar and dashboard show procedural club crests")

	# Phone-width layout pass: breakpoints, collapsible sidebar and table columns.
	_check(Responsive.mode_for(480) == "phone" and Responsive.mode_for(700) == "compact" and Responsive.mode_for(1280) == "wide", "responsive breakpoints map widths to modes")
	_check(Responsive.content_margin(480) < Responsive.content_margin(1280) and Responsive.sidebar_width(480) < Responsive.sidebar_width(1280), "narrow layouts use tighter margins and a narrower sidebar")
	cs._apply_layout(480)
	await _frames(1)
	_check(cs._layout_mode == "phone" and not cs._sidebar_panel.visible and cs._nav_toggle.visible, "phone layout collapses the sidebar behind NAV")
	cs._on_toggle_nav()
	await _frames(1)
	_check(cs._sidebar_panel.visible, "NAV button opens the sidebar on a phone")
	cs._show_tab("squad")
	await _frames(1)
	_check(cs._squad_columns().size() == 4, "phone squad table drops secondary columns")
	cs._apply_layout(1280)
	await _frames(1)
	_check(cs._layout_mode == "wide" and cs._sidebar_panel.visible and not cs._nav_toggle.visible, "wide layout restores the fixed sidebar")
	cs._show_tab("squad")
	await _frames(1)
	_check(cs._squad_columns().size() == 9, "wide squad table shows all columns")

	cs._show_tab("squad")
	await _frames(2)
	_check(cs._content.get_child_count() == app.career.current_club().player_ids.size() + 2, "squad tab lists header + all players + column header (got %d)" % cs._content.get_child_count())
	var first_pid: String = app.career.current_club().player_ids[0]
	cs._show_player(first_pid)
	await _frames(2)
	_check(cs._content.get_child_count() > 0, "player profile renders")
	cs._show_tab("table")
	await _frames(2)
	_check(cs._content.get_child_count() == 4, "league table renders (head + table + cup + continental panels)")
	var cup_label := false
	var cont_label := false
	for lbl in cs._content.find_children("*", "Label", true, false):
		if str(lbl.text).contains("NATIONAL CUP"):
			cup_label = true
		if str(lbl.text).contains("CONTINENTAL"):
			cont_label = true
	_check(cup_label, "league table tab shows the national cup panel")
	_check(cont_label, "league table tab shows the continental panel")
	cs._show_tab("dashboard")
	await _frames(2)

	# Play a match: first half, interactive half time (talk + substitution), second half.
	app.play_next_match()
	await _frames(3)
	var ms = app.current_screen
	_check(ms != null and ms.get("_match") != null, "match screen with 2D match is shown")
	_check(ms.get("_ambience") != null and ms._ambience.stream != null and ms.get("_sfx") != null, "match audio ambience and effects are set up")
	_check(app.career.current_league().round_index == 0, "round is not advanced while the match is at half time")
	_check(ms._replay_btn != null and bool(ms._replay_btn.disabled) == not bool(ms._match.has_replay()), "replay button follows goal availability")
	var replay_before: float = float(ms._match._minute)
	var replayed: bool = bool(ms._match.replay_last_goal())
	_check(replayed == bool(ms._match.has_replay()), "replay starts only when a goal is available")
	if replayed:
		await _frames(2)
		_check(float(ms._match._minute) < replay_before, "replay rewinds to before the goal")
		for _ri in range(120):
			if not bool(ms._match._replay_active):
				break
			await _frames(1)
	_check(bool(ms._result.get("interactive", false)), "match screen receives the interactive first-half result")
	_check(is_equal_approx(float(ms._match._speed), 90.0 / 5400.0), "2.5D match clock runs a real 90-minute simulation at 1x")
	_check(ms._live_tactics_btn != null and ms._live_shout_btn != null and ms._live_tactics_btn.visible and ms._live_shout_btn.visible, "top-right touchline buttons are visible during the match")
	_check(ms._live_tactics_btn.text == "TACTICS" and ms._live_shout_btn.text == "SHOUT", "touchline buttons use the live action labels")
	_check(ms._xi_panel != null and ms._xi_panel.visible and ms._xi_row.get_child_count() == 11, "bottom own-XI strip shows all 11 players")
	ms._on_toggle_pause()
	_check(ms._match.get_speed() <= 0.01 and ms._pause_btn.text == "PLAY", "pause freezes the match clock")
	ms._on_toggle_pause()
	_check(ms._match.get_speed() > 0.01 and ms._pause_btn.text == "PAUSE", "resume restores the match clock")
	ms._on_cycle_speed()
	_check(is_equal_approx(float(ms._match.get_speed()), 2.0), "speed button cycles 1x -> 2x")
	ms._on_cycle_speed()
	_check(is_equal_approx(float(ms._match.get_speed()), 4.0), "speed button cycles 2x -> 4x")
	ms._on_cycle_speed()
	_check(is_equal_approx(float(ms._match.get_speed()), 0.5), "speed button cycles 4x -> 0.5x")
	ms._on_cycle_speed()
	_check(is_equal_approx(float(ms._match.get_speed()), 1.0), "speed button cycles 0.5x -> 1x")
	var zoom_before: float = float(ms._match.get_zoom())
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	ms._match._gui_input(wheel)
	_check(float(ms._match.get_zoom()) > zoom_before, "mouse wheel / pinch zoom changes the camera zoom")
	# Player action sheet: call out (live team talk) from the own-XI strip.
	var user_side := str(ms._result.get("user_side", "home"))
	var lu_now: Array = ms._current_user_lineup()
	_check(lu_now.size() == 11, "current user lineup resolves 11 players at minute 0")
	var sheet_pid := str(lu_now[10]) if lu_now.size() > 10 else str(lu_now[0])
	var clock_speed_before: float = float(ms._match.get_speed())
	ms._on_xi_player(sheet_pid)
	await _frames(1)
	_check(ms._sheet != null and ms._sheet.visible and ms._sheet_pid == sheet_pid and ms._sheet_mode == "actions", "tapping an own-XI player opens the action sheet")
	_check(ms._match.get_speed() <= 0.01, "action sheet freezes the clock while open")
	ms._on_sheet_talk()
	await _frames(1)
	_check(ms._sheet_mode == "talk", "call out opens the team talk options")
	ms._sheet_apply_talk("demand")
	await _frames(2)
	_check(not ms._sheet.visible and is_equal_approx(float(ms._match.get_speed()), clock_speed_before), "applying a live talk closes the sheet and resumes the clock")
	var live_talk_found := false
	for ev in ms._result.get("events", []):
		if str(ev.get("type", "")) == "talk" and str(ev.get("team", "")) == user_side:
			live_talk_found = true
	_check(live_talk_found, "live call-out is recorded as a real team talk event")
	# Live tactics modal: formation + slider changes.
	var tac_formation_before: String = ms._live_formation
	ms._open_tactics_modal()
	await _frames(1)
	_check(ms._tactics_modal != null and ms._tactics_modal.visible and ms._match.get_speed() <= 0.01, "tactics modal opens and freezes the clock")
	ms._on_tac_formation(1)
	var tac_form_picked: String = ms._tac_formation
	var press_before: int = int(ms._tac_tactics.get("pressing", 3))
	var press_new: int = press_before + 1 if press_before < 5 else press_before - 1
	ms._on_tac_tactic("pressing", 1 if press_before < 5 else -1)
	ms._on_tac_apply()
	await _frames(2)
	_check(not ms._tactics_modal.visible and ms._match.get_speed() > 0.01, "applying tactics closes the modal and resumes the clock")
	_check(ms._live_formation == tac_form_picked and ms._live_formation != tac_formation_before, "live formation change applies to the current match")
	_check(int(ms._live_tactics.get("pressing", 0)) == press_new, "live pressing change applies to the current match")
	# Live first-half substitution through the own-XI action sheet.
	var field_out_live := ""
	for pid in ms._current_user_lineup():
		var pl = app.career.world.players.get(str(pid))
		if pl != null and str(pl.position) != "GK" and not ms._is_player_sent_off(str(pid)):
			field_out_live = str(pid)
			break
	var field_in_live := ""
	for pid in ms._bench_players():
		var pl2 = app.career.world.players.get(str(pid))
		if pl2 != null and str(pl2.position) != "GK":
			field_in_live = str(pid)
			break
	_check(field_out_live != "" and field_in_live != "", "live bench offers an outfield substitute")
	ms._on_xi_player(field_out_live)
	await _frames(1)
	ms._on_sheet_sub()
	await _frames(1)
	_check(ms._sheet_mode == "sub", "substitute action opens the bench list")
	ms._sheet_apply_sub(field_in_live)
	await _frames(2)
	_check(not ms._sheet.visible, "live substitution closes the action sheet")
	var live_sub_found := false
	for ev in ms._result.get("events", []):
		if str(ev.get("type", "")) == "sub" and str(ev.get("team", "")) == user_side and str(ev.get("out", "")) == field_out_live and str(ev.get("player", "")) == field_in_live:
			live_sub_found = true
	_check(live_sub_found, "live substitution is recorded in the match events")
	_check(ms._current_user_lineup().has(field_in_live) and not ms._current_user_lineup().has(field_out_live), "live substitution updates the own-XI lineup")
	_check(not ms._bench_players().has(field_in_live) and not ms._bench_players().has(field_out_live), "substituted players leave the live bench")
	_check(ms._xi_row.get_child_count() == 11, "own-XI strip refreshes after the live substitution")
	ms._on_skip()
	await _frames(2)
	_check(ms._match._paused and ms._match._minute >= 45.0 and ms._match._minute <= 46.0, "skip stops the replay at half time (including stoppage)")
	_check(ms._ht_panel != null and ms._ht_panel.visible, "half-time decisions panel is shown at 45 minutes")
	_check(ms._live_lbl.text == "HT" and not ms._skip_btn.visible, "HUD shows half time and hides skip while paused")
	_check(ms._event_lbl.text == ms._match.last_event_text and ms._match.last_event_text != "", "ticker shows the latest commentary line")
	_check(not ms._match.is_finished(), "match is not finished at half time")
	ms._on_ht_talk("praise")
	await _frames(1)
	_check(ms._ht_talk_id == "praise", "team talk can be selected at half time")
	var form_before: String = ms._ht_formation
	ms._on_ht_formation(1)
	await _frames(1)
	_check(ms._ht_formation != form_before and ms._ht_formation_lbl.text == ms._ht_formation, "formation can be changed at half time")
	var ment_before: int = int(ms._ht_tactics.get("mentality", 3))
	ms._on_ht_tactic("mentality", 1 if ment_before < 5 else -1)
	await _frames(1)
	_check(int(ms._ht_tactics["mentality"]) != ment_before and int(ms._ht_tactics["mentality"]) >= 1 and int(ms._ht_tactics["mentality"]) <= 5, "half-time mentality instruction changes within 1-5")
	# Goalkeeper may only be replaced by a goalkeeper (UI validation).
	var ht_line: Array = ms._ht_lineup
	var gk_out := ""
	var field_out := ""
	for pid in ht_line:
		var pid_s := str(pid)
		if str(app.career.world.players[pid].position) == "GK" and not ms._ht_sent_off.has(pid_s):
			gk_out = pid_s
		elif field_out == "" and not ms._ht_sent_off.has(pid_s):
			field_out = pid_s
	var field_in := ""
	var gk_in := ""
	for pid in ms._ht_bench:
		if str(app.career.world.players[pid].position) == "GK" and gk_in == "":
			gk_in = str(pid)
		elif str(app.career.world.players[pid].position) != "GK" and field_in == "":
			field_in = str(pid)
	_check(gk_out != "" and field_out != "" and field_in != "", "half-time panel lists a goalkeeper, outfield player and bench option")
	# Try to bring an outfield player on for the goalkeeper: blocked.
	ms._on_ht_select_out(gk_out)
	await _frames(1)
	ms._on_ht_select_in(field_in)
	await _frames(1)
	ms._on_ht_make_sub()
	await _frames(1)
	_check(ms._ht_subs.is_empty() and ms._ht_notice.contains("goalkeeper"), "UI blocks an outfield player replacing the goalkeeper")
	ms._on_ht_select_out(gk_out)
	ms._on_ht_select_in(field_in)
	await _frames(1)
	_check(ms._ht_sel_out == "" and ms._ht_sel_in == "", "selections can be cleared")
	if gk_in != "":
		ms._on_ht_select_out(gk_out)
		ms._on_ht_select_in(gk_in)
		await _frames(1)
		ms._on_ht_make_sub()
		await _frames(1)
		_check(ms._ht_subs.size() == 1 and ms._ht_lineup[0] == gk_in and not ms._ht_lineup.has(gk_out), "goalkeeper can be replaced by a bench goalkeeper")
		ms._on_ht_undo_sub()
		await _frames(1)
		_check(ms._ht_subs.is_empty() and ms._ht_lineup[0] == gk_out, "undo restores the previous goalkeeper")
		_check(ms._ht_sel_out == "" and ms._ht_sel_in == "", "undo clears the selection")
	# Make the outfield substitution that will be applied at the restart.
	ms._on_ht_select_out(field_out)
	ms._on_ht_select_in(field_in)
	await _frames(1)
	ms._on_ht_make_sub()
	await _frames(1)
	_check(ms._ht_subs.size() == 1 and ms._ht_lineup.has(field_in) and not ms._ht_lineup.has(field_out), "bench player replaces the selected outfield player at half time")
	_check(not ms._ht_start_btn.disabled, "start second half button is enabled")
	ms._on_start_second_half()
	await _frames(5)
	_check(ms._second_half_started, "second half is started through the half-time panel")
	_check(not ms._ht_panel.visible, "half-time panel closes when second half starts")
	_check(app.career.current_league().round_index == 0 and app.career.last_match.is_empty(), "round stays uncommitted when the second half starts")
	_check(str(ms._result.get("team_talk", {}).get("id", "")) == "praise" and float(ms._result.get("team_talk", {}).get("stamina", 0.0)) > 0.0, "selected team talk is applied to the second half")
	var ht_sub_event := false
	for ev in ms._result.get("events", []):
		if str(ev.get("type", "")) == "sub" and str(ev.get("out", "")) == field_out and str(ev.get("player", "")) == field_in:
			ht_sub_event = true
	_check(ht_sub_event, "half-time substitution is recorded in the merged match events")
	_check(ms._live_lbl.text == "LIVE" and ms._skip_btn.visible and not ms._match._paused, "match resumes live after half time")
	# Live second-half touchline change (re-simulates the current half only).
	var second_talk_ok: bool = ms._apply_live_change([{"kind": "talk", "minute": int(ms._match._minute), "team_talk": "calm"}])
	await _frames(2)
	_check(second_talk_ok and ms._result.has("player_ratings") and not ms._match.is_finished(), "second-half live change refreshes the full match payload")
	var second_talk_found := false
	for ev in ms._result.get("events", []):
		if str(ev.get("type", "")) == "talk" and str(ev.get("team", "")) == user_side and int(ev.get("minute", 0)) >= 45:
			second_talk_found = true
	_check(second_talk_found, "second-half live talk is recorded in the merged events")
	var sc_live: Vector2i = ms._score_at(float(ms._match._minute))
	_check(ms._score_lbl.text == "%d - %d" % [sc_live.x, sc_live.y], "scoreboard stays synced after the second-half replay")
	ms._on_skip()
	await _frames(3)
	_check(ms._match.is_finished(), "match finished after skipping the second half")
	_check(app.career.current_league().round_index == 1 and not app.career.last_match.is_empty(), "round advances when the match is finalized at full time")
	_check(ms._continue_btn.visible, "continue button visible after match")
	_check(ms._ft_panel != null and ms._ft_panel.visible, "full-time summary panel is shown")
	_check(ms._ft_assessment_lbl != null and ms._ft_assessment_lbl.text.length() > 20, "manager assessment is populated")
	_check(ms._ft_next_lbl != null and ms._ft_next_lbl.text != "", "next match is shown after full time")
	_check(ms._ft_key_box != null and ms._ft_key_box.get_child_count() > 0, "key events are listed in the full-time summary")
	_check(ms._ft_stats_box != null and ms._ft_stats_box.get_child_count() >= 6, "match stats are listed in the full-time summary")
	_check(not ms._live_tactics_btn.visible and not ms._live_shout_btn.visible, "live touchline buttons hide at full time")
	_check(not ms._xi_panel.visible, "own-XI strip hides at full time")
	_check(ms._score_lbl.text == "%d - %d" % [int(app.career.last_match["home_goals"]), int(app.career.last_match["away_goals"])], "scoreboard matches final score")
	_check(ms._stats_lbl.text.contains("Possession"), "match stats populated")
	_check(ms._stats_lbl.text.contains("MOTM"), "man of the match shown after the match")
	_check(ms._ratings_btn.visible, "ratings button visible after the match")
	ms._on_toggle_ratings()
	await _frames(2)
	_check(ms._ratings_panel != null and ms._ratings_panel.visible, "player ratings panel opens")
	ms._on_toggle_ratings()
	await _frames(1)
	_check(not ms._ratings_panel.visible, "player ratings panel closes")
	_check(ms._view_mode == "2d", "2.5D broadcast view is the default")
	ms._on_camera()
	_check(ms._match.camera_mode() == "full", "camera mode cycles")
	ms._on_toggle_view()
	await _frames(2)
	_check(ms._view_mode == "2d", "view stays in 2.5D after camera preset toggle")
	_check(ms._match.camera_mode() == "tactical", "camera preset toggle cycles camera modes")
	ms._on_toggle_view()
	await _frames(2)
	_check(ms._view_mode == "2d", "still 2.5D after another camera toggle")
	ms._on_continue()
	await _frames(3)
	_check(app.current_screen.get("_content") != null, "returned to career screen after match")
	_check(SaveSystem.load_slot(1).size() > 0, "autosave written after match")

	# Tactics tab: formation + slider mutation.
	cs = app.current_screen
	cs._show_tab("tactics")
	await _frames(2)
	_check(cs._content.get_child_count() == 5, "tactics tab renders (head + formation + XI + individual instructions + team instructions)")
	cs._on_formation_selected("4-4-2")
	await _frames(2)
	_check(app.career.current_club().formation == "4-4-2", "formation change applied to club")
	var auto_was: bool = app.career.auto_subs
	cs._on_toggle_auto_subs()
	await _frames(2)
	_check(app.career.auto_subs != auto_was, "assistant auto-subs toggle changes the setting")
	cs._on_toggle_auto_subs()
	await _frames(2)
	_check(app.career.auto_subs == auto_was, "assistant auto-subs toggle toggles back")
	var slider_found := false
	for node in cs._content.find_children("*", "HSlider", true, false):
		slider_found = true
		node.value = 5
		break
	await _frames(1)
	_check(slider_found, "tactics sliders exist")
	var tac_values: Array = app.career.current_club().tactics.values()
	_check(tac_values.has(5), "slider change writes into club tactics")
	# Individual instructions cycle through the tactics tab and reach the plan.
	var instr_pid: String = str(app.career.current_club().best_xi(app.career.world.players)[10])
	var before_instr: String = app.career.get_instruction(instr_pid)
	cs._on_cycle_instruction(instr_pid)
	await _frames(2)
	_check(app.career.get_instruction(instr_pid) != before_instr, "cycling through the tactics tab changes the player's instruction")
	_check(app.career.instruction_plan().has(instr_pid), "the instructed player is in the match plan")
	app.career.set_instruction(instr_pid, "balanced")

	# Transfers tab: buy then sell through the UI handlers.
	cs._show_tab("transfers")
	await _frames(2)
	_check(cs._content.get_child_count() > 3, "transfer market renders")
	var squad_before: int = app.career.current_club().player_ids.size()
	var budget_before: int = app.career.current_club().budget
	var buy_id := ""
	for pid in app.career.world.players.keys():
		var p = app.career.world.players[pid]
		if p.club_id != app.career.club_id and Transfers.can_buy(app.career.world, app.career.current_club(), p)["ok"] and p.overall >= 60:
			buy_id = pid
			break
	_check(buy_id != "", "an affordable UI transfer target exists")
	cs._on_buy_player(buy_id)
	await _frames(2)
	_check(app.career.current_club().player_ids.has(buy_id), "player signed via transfers tab")
	_check(app.career.current_club().player_ids.size() == squad_before + 1, "squad grew after UI signing")
	_check(app.career.current_club().budget < budget_before, "budget decreased after UI signing")
	_check(cs._transfer_notice.begins_with("Signed"), "transfer notice shown")
	cs._on_sell_player(buy_id)
	await _frames(2)
	_check(not app.career.current_club().player_ids.has(buy_id), "player sold via player profile handler")
	_check(app.career.current_club().player_ids.size() == squad_before, "squad size restored after sale")
	cs = app.current_screen

	# Transfer negotiation, windows and scouting through the UI handlers.
	cs._show_tab("transfers")
	await _frames(2)
	_check(cs._content.get_child_count() > 3, "transfer market renders after selling")
	var neg_id := ""
	var neg_fee := 0
	var neg_wage := 0
	for pid in app.career.world.players.keys():
		var p = app.career.world.players[pid]
		if p.club_id == app.career.club_id:
			continue
		var seller_c = app.career.world.clubs.get(p.club_id)
		if seller_c != null and seller_c.player_ids.size() <= Transfers.MIN_SQUAD:
			continue
		var ask: int = Transfers.asking_price(app.career.world, p)
		var wd: int = Transfers.wage_demand(p, app.career.current_club())
		if Transfers.evaluate_bid(app.career.world, app.career.current_club(), p, ask, wd)["status"] == "accepted":
			neg_id = pid
			neg_fee = ask
			neg_wage = wd
			break
	_check(neg_id != "", "a negotiation target exists in the UI")
	if neg_id != "":
		cs._on_start_bid(neg_id)
		await _frames(2)
		_check(cs._bid_player_id == neg_id and cs._bid_fee == neg_fee and cs._bid_wage == neg_wage, "BID opens the negotiation panel with asking price and wage demand")
		cs._on_submit_bid()
		await _frames(2)
		_check(app.career.current_club().player_ids.has(neg_id) and cs._bid_player_id == "", "submitting an accepted bid signs the player")
	var s_before: int = app.career.current_club().player_ids.size()
	app.career.date_month = 10
	cs._show_tab("transfers")
	await _frames(2)
	var closed_target := ""
	for pid in app.career.world.players.keys():
		var p = app.career.world.players[pid]
		if p.club_id != app.career.club_id:
			closed_target = pid
			break
	cs._on_buy_player(closed_target)
	await _frames(2)
	_check(app.career.current_club().player_ids.size() == s_before and cs._transfer_notice.contains("closed"), "transfers are blocked when the window is closed")
	cs._on_start_bid(closed_target)
	await _frames(2)
	_check(cs._bid_player_id == "" and cs._transfer_notice.contains("closed"), "negotiation is blocked outside the transfer window")
	app.career.date_month = 8
	cs._show_tab("transfers")
	await _frames(2)
	var scout_id := ""
	for pid in app.career.world.players.keys():
		if pid == neg_id or pid == closed_target:
			continue
		if Scouting.can_scout(app.career.world, app.career, pid)["ok"]:
			scout_id = pid
			break
	_check(scout_id != "", "a scouting target exists in the UI")
	var budget_b4: int = app.career.current_club().budget
	if scout_id != "":
		cs._on_scout_player(scout_id)
		await _frames(2)
		_check(not Scouting.assignment_for(app.career, scout_id).is_empty() and app.career.current_club().budget == budget_b4 - Scouting.COST, "scout can be assigned from the transfer tab")
		_check(cs._content.get_child_count() > 3, "transfer tab re-renders with the scouting section")

	# Free agents through the UI handlers (free agents need no transfer window).
	cs._show_tab("transfers")
	await _frames(2)
	_check(app.career.free_agent_ids.size() > 0, "free-agent pool is shown in the transfers tab")
	var fa_id: String = app.career.free_agent_ids[0]
	var fa_budget: int = app.career.current_club().budget
	var fa_squad: int = app.career.current_club().player_ids.size()
	var fa_wage: int = int(app.career.world.players[fa_id].wage)
	var fa_wages: int = Transfers.wage_bill(app.career.world, app.career.current_club())
	app.career.date_month = 10
	cs._on_sign_free_agent(fa_id)
	await _frames(2)
	_check(app.career.current_club().player_ids.has(fa_id) and not app.career.free_agent_ids.has(fa_id), "free agent signed via the transfers tab")
	_check(app.career.current_club().player_ids.size() == fa_squad + 1 and app.career.current_club().budget == fa_budget, "free agent costs wage only (no transfer fee)")
	_check(Transfers.wage_bill(app.career.world, app.career.current_club()) == fa_wages + fa_wage and cs._transfer_notice.begins_with("Signed free agent"), "free-agent wage and notice updated")
	_check(app.career.current_club().player_ids.has(fa_id), "free agents can be signed outside the transfer window")
	app.career.date_month = 8
	cs._show_tab("transfers")
	await _frames(2)
	var loan_id := ""
	for pid in app.career.world.players.keys():
		if Loans.can_loan(app.career.world, app.career, pid)["ok"]:
			loan_id = pid
			break
	_check(loan_id != "", "a loanable target exists in the UI")
	if loan_id != "":
		var loan_parent: String = str(app.career.world.players[loan_id].club_id)
		var loan_budget: int = app.career.current_club().budget
		cs._on_loan_player(loan_id)
		await _frames(2)
		_check(app.career.current_club().player_ids.has(loan_id) and app.career.loans.has(loan_id), "player loaned via the transfers tab")
		_check(str(app.career.loans[loan_id]["parent_club_id"]) == loan_parent and app.career.current_club().budget == loan_budget, "loan records the parent club and costs no fee")
		_check(cs._transfer_notice.begins_with("Loaned"), "loan notice shown")
		cs._show_tab("squad")
		await _frames(2)
		var loan_note := false
		for lbl in cs._content.find_children("*", "Label", true, false):
			if str(lbl.text).contains("ON LOAN"):
				loan_note = true
		_check(loan_note, "squad tab marks the loanee")
		cs._show_player(loan_id)
		await _frames(2)
		var profile_note := false
		for lbl in cs._content.find_children("*", "Label", true, false):
			if str(lbl.text).contains("ON LOAN"):
				profile_note = true
		_check(profile_note, "player profile shows the loan status")
		cs._show_tab("transfers")
		await _frames(2)
	# Loans are blocked outside the transfer window.
	app.career.date_month = 10
	cs._show_tab("transfers")
	await _frames(2)
	var closed_loan := ""
	for pid in app.career.world.players.keys():
		if app.career.world.players[pid].club_id != app.career.club_id:
			closed_loan = pid
			break
	var loans_before: int = app.career.loans.size()
	cs._on_loan_player(closed_loan)
	await _frames(2)
	_check(app.career.loans.size() == loans_before and cs._transfer_notice.contains("closed"), "loans are blocked when the window is closed")
	app.career.date_month = 8
	cs._show_tab("transfers")
	await _frames(2)

	# Youth academy tab: promote and release through handlers.
	cs._show_tab("youth")
	await _frames(2)
	_check(cs._content.get_child_count() > 3, "youth academy tab renders")
	_check(app.career.youth_ids.size() > 0, "career has youth prospects")
	var youth_pid: String = app.career.youth_ids[0]
	var squad_pre: int = app.career.current_club().player_ids.size()
	cs._on_promote_youth(youth_pid)
	await _frames(2)
	_check(app.career.current_club().player_ids.has(youth_pid) and not app.career.youth_ids.has(youth_pid) and app.career.current_club().player_ids.size() == squad_pre + 1, "prospect promoted via the youth tab")
	var rel_pid: String = app.career.youth_ids[0]
	var ycount: int = app.career.youth_ids.size()
	cs._on_release_youth(rel_pid)
	await _frames(2)
	_check(app.career.youth_ids.size() == ycount - 1 and not app.career.world.players.has(rel_pid), "prospect released via the youth tab")
	cs = app.current_screen

	# Media tab: hold a press conference and check the dashboard prompt.
	cs._show_tab("media")
	await _frames(2)
	_check(cs._content.get_child_count() > 4, "media tab renders the board expectation and press conference")
	_check(app.career.press_history.is_empty(), "no press conference held yet")
	cs._on_press_pick(0, 0)
	await _frames(1)
	cs._on_press_pick(1, 0)
	await _frames(1)
	cs._on_press_pick(2, 0)
	await _frames(1)
	cs._on_press_submit()
	await _frames(2)
	_check(app.career.press_history.size() == 1 and cs._media_notice.contains("Press conference before"), "press conference submitted through the media tab")
	_check(not Media.can_hold(app.career)["ok"], "press conference unavailable until the next round")
	_check(cs._content.get_child_count() > 3, "media tab shows press history after the conference")
	cs._show_tab("dashboard")
	await _frames(2)
	_check(cs._content.get_child_count() > 0, "dashboard renders with the media prompt")
	cs = app.current_screen

	# Boardroom: request funds, cooldown, facility upgrade.
	cs._show_tab("boardroom")
	await _frames(2)
	_check(cs._content.get_child_count() > 5, "boardroom tab renders requests, facilities and overview")
	var br_budget: int = app.career.current_club().budget
	var br_conf: int = app.career.current_club().board_confidence
	cs._on_request_funds("transfer")
	await _frames(2)
	if br_conf >= Boardroom.FUND_APPROVAL_CONFIDENCE:
		_check(app.career.board_history.size() == 1 and app.career.current_club().budget > br_budget, "transfer funds requested through the boardroom tab")
	else:
		_check(app.career.board_history.size() == 1 and app.career.current_club().budget >= br_budget, "boardroom request handled according to board confidence (%d)" % br_conf)
	_check(cs._board_notice.contains("Boardroom:"), "boardroom notice shows the board response")
	var br_budget2: int = app.career.current_club().budget
	cs._on_request_funds("wage")
	await _frames(2)
	_check(app.career.current_club().budget == br_budget2 and app.career.board_history.size() == 1 and cs._board_notice.contains("round"), "second funding request is blocked by the cooldown")
	var up_check: Dictionary = Boardroom.can_upgrade(app.career, "training")
	_check(up_check["ok"], "training ground upgrade is available (budget %d, cost %d, conf %d)" % [app.career.current_club().budget, int(up_check.get("cost", 0)), app.career.current_club().board_confidence])
	if up_check["ok"]:
		var up_cost: int = int(up_check["cost"])
		cs._on_upgrade_facility("training")
		await _frames(2)
		_check(Boardroom.level(app.career, "training") == 1 and app.career.current_club().budget == br_budget2 - up_cost, "training ground upgraded through the boardroom tab")
		_check(cs._board_notice.contains("upgraded") and cs._content.get_child_count() > 5, "boardroom re-renders with the upgrade log")
	cs = app.current_screen

	# Staff tab: roles and candidates render; hire and dismiss through the tab.
	cs._show_tab("staff")
	await _frames(2)
	_check(cs._content.get_child_count() > 5, "staff tab renders roles and candidates")
	var hire_cand: Dictionary = app.career.staff_pool[0]
	cs._on_hire_staff(str(hire_cand["id"]))
	await _frames(2)
	_check(app.career.staff.has(str(hire_cand["role"])), "hiring through the staff tab fills the role")
	_check(cs._staff_notice.contains("Hired"), "staff notice shows the hire outcome")
	cs._on_fire_staff(str(hire_cand["role"]))
	await _frames(2)
	_check(not app.career.staff.has(str(hire_cand["role"])), "dismissing through the staff tab clears the role")
	cs = app.current_screen

	# Player talk on the profile.
	cs._show_tab("squad")
	await _frames(2)
	var talk_pid: String = app.career.current_club().player_ids[0]
	cs._show_player(talk_pid)
	await _frames(2)
	cs._on_player_talk("encourage")
	await _frames(2)
	_check(app.career.player_talks.has(talk_pid) and app.career.player_talks[talk_pid].size() == 1, "player talk held from the profile")
	_check(cs._content.get_child_count() >= 5 and cs._player_notice != "", "player profile shows the talk outcome and history")
	cs._on_player_talk("encourage")
	await _frames(2)
	_check(app.career.player_talks[talk_pid].size() == 1 and cs._player_notice.contains("already"), "second talk in the same week is blocked")
	cs._show_tab("training")
	await _frames(2)

	# Training and finances tabs.
	cs = app.current_screen
	cs._show_tab("training")
	await _frames(2)
	_check(cs._content.get_child_count() >= 3, "training tab renders")
	cs._on_training_focus("attacking")
	await _frames(2)
	_check(app.career.training_focus == "attacking", "training focus applied")
	cs._show_tab("finances")
	await _frames(2)
	_check(cs._content.get_child_count() >= 3, "finances tab renders")

	# Club & Fans tab: commercial, supporter and partner-club panels.
	cs._show_tab("commercial")
	await _frames(2)
	_check(cs._content.get_child_count() >= 6, "club & fans tab renders supporters, stadium, partners and events")
	cs._on_set_ticket_price(20)
	await _frames(2)
	_check(StadiumCommercial.ticket_price(app.career) == 20 and cs._club_notice != "", "ticket price can be changed from the club & fans tab")
	cs._on_set_ticket_price(10)
	await _frames(2)
	var mem_before: bool = StadiumCommercial.memberships_enabled(app.career)
	cs._on_toggle_memberships()
	await _frames(2)
	_check(StadiumCommercial.memberships_enabled(app.career) != mem_before, "membership programme can be toggled from the club & fans tab")
	cs._on_toggle_memberships()
	await _frames(2)
	_check(StadiumCommercial.memberships_enabled(app.career) == mem_before, "membership toggle can be reverted")

	# Medical centre: workload report and rehab through core from the career.
	var med_summary := Medical.summary(app.career.world, app.career)
	_check(med_summary is Dictionary and med_summary.has("injured"), "medical summary is callable from career")
	var wl := Medical.workload_report(app.career.world, app.career)
	_check(wl is Array, "medical workload report returns an array")

	# Club history: rivals and season archive render through core.
	var rivals := ClubHistory.rivals(app.career.world, app.career)
	_check(rivals.size() > 0, "club history rivals are available from career")
	var hist_entry := ClubHistory.archive_season(app.career.world, app.career, app.career.league_table(), 1, str(app.career.current_club().name))
	_check(hist_entry.has("position") and hist_entry.has("champion"), "season archive entry carries position and champion")
	_check(int(ClubHistory.seasons(app.career).size()) >= 1, "club history seasons persist")

	# Stats history: archive and comparison.
	var stats_entry := StatsHistory.archive_season(app.career.world, app.career, app.career.league_table(), 1, str(app.career.current_club().name))
	_check(stats_entry.has("pts") and stats_entry.has("position"), "stats history season entry carries points and position")
	var comp := StatsHistory.compare(app.career, 1, 2)
	_check(comp is Dictionary, "stats comparison returns a dictionary")

	# Club management: chairman, board members and TD shortlist.
	var chairman := ClubManagement.chairman(app.career)
	_check(chairman.has("name") and str(chairman.get("name", "")) != "", "club management chairman is seeded")
	var members := ClubManagement.board_members(app.career)
	_check(members.size() == 4, "club management board members are seeded")
	var cands := ClubManagement.td_candidates(app.career.world, app.career, 3)
	_check(cands.size() > 0, "club management TD candidates are shortlisted")

	# Smartphone apps.
	cs._on_phone()
	await _frames(2)
	var ph = app.current_screen
	_check(ph.get("_body") != null, "phone screen opens")
	for phone_app in ["messages", "news", "bank", "calendar", "contacts", "social", "table", "settings", "casino", "manager"]:
		ph._open_app(phone_app)
		await _frames(1)
		_check(ph._body.get_child_count() > 0, "phone app %s renders content" % phone_app)
	ph._on_post("fans")
	await _frames(1)
	_check(app.career.social_posts.size() > 0, "social post created")
	ph._on_exit()
	await _frames(2)

	# Save / load roundtrip through the app layer.
	app.show_menu()
	await _frames(2)
	_check(app.current_screen.get("_load_box") != null, "menu shown again")
	var loaded: bool = app.load_career(1)
	await _frames(3)
	_check(loaded and app.career.manager_name == "Test Manager", "career loaded from slot 1")
	_check(app.career.current_league().round_index == 1, "loaded career keeps round progress")
	_check(app.career.training_focus == "attacking", "training focus persists in the save")
	_check(Boardroom.level(app.career, "training") == 1, "facility upgrade persists after loading the save")
	_check(app.career.player_talks.has(talk_pid) and app.career.player_talks[talk_pid].size() == 1, "player talk history persists after loading the save")
	_check(loan_id == "" or app.career.loans.has(loan_id), "loan state persists through the app save/load")
	cs = app.current_screen

	# Database editor: edit a player, export/import the layer, revert.
	cs._show_tab("editor")
	await _frames(2)
	_check(cs._content.get_child_count() >= 4, "editor tab renders (head + sections + list + json)")
	var edit_pid: String = app.career.current_club().player_ids[0]
	var edit_old: String = str(app.career.world.players[edit_pid].first_name)
	cs._on_editor_select(edit_pid)
	await _frames(2)
	_check(cs._editor_fields.has("first_name"), "selecting a player opens the edit form")
	cs._editor_fields["first_name"].text = "UiEdited"
	cs._on_editor_apply()
	await _frames(2)
	_check(str(app.career.world.players[edit_pid].first_name) == "UiEdited", "editor applies a player name change")
	_check(DbEditor.count(app.career.database_overrides) >= 1, "editor stores the override in the career")
	cs._on_editor_select(edit_pid)
	await _frames(2)
	cs._editor_fields["age"].text = "99"
	cs._on_editor_apply()
	await _frames(2)
	_check(cs._editor_notice.contains("between"), "editor shows validation errors")
	cs._on_editor_export()
	await _frames(2)
	_check(cs._editor_notice.contains("Exported"), "editor exports the override layer")
	cs._on_editor_import()
	await _frames(2)
	_check(cs._editor_notice.contains("Imported"), "editor imports the override layer")
	cs._on_editor_revert_all()
	await _frames(2)
	_check(str(app.career.world.players[edit_pid].first_name) == edit_old, "revert all restores the original name")
	_check(DbEditor.count(app.career.database_overrides) == 0, "revert all clears the override layer")

	# Mods through the editor tab: install, enable, apply, disable, apply.
	var ui_mod_dir: String = ModManager.DEFAULT_ROOT.path_join("ui_test_mod")
	DirAccess.make_dir_recursive_absolute(ui_mod_dir)
	var mf := FileAccess.open(ui_mod_dir.path_join("mod.json"), FileAccess.WRITE)
	mf.store_string(JSON.stringify({"id": "ui_test_mod", "name": "UI Test Mod", "version": "0.1.0",
		"overrides": {"clubs": {str(app.career.club_id): {"name": "Modded Club"}}}}))
	mf.close()
	ModManager.set_enabled("ui_test_mod", true)
	cs._on_mods_rescan()
	await _frames(2)
	var mod_label := false
	for lbl in cs._content.find_children("*", "Label", true, false):
		if str(lbl.text).contains("UI Test Mod"):
			mod_label = true
	_check(mod_label, "mods panel lists an installed mod")
	cs._on_mods_apply()
	await _frames(2)
	_check(str(app.career.current_club().name) == "Modded Club", "mod override applied through the UI")
	_check(cs._mods_notice.contains("1 mod"), "mod apply summary is shown")
	ModManager.set_enabled("ui_test_mod", false)
	cs._on_mods_apply()
	await _frames(2)
	_check(str(app.career.current_club().name) != "Modded Club", "disabling the mod reverts through the UI")
	DirAccess.remove_absolute(ui_mod_dir.path_join("mod.json"))
	DirAccess.remove_absolute(ui_mod_dir)
	DirAccess.remove_absolute(ModManager.BACKUP)

	# Season end -> next season through the app (second half skipped after the break).
	# Park the cup and the continental matchday so the final round is a league match.
	app.career.cup["next_round_at"] = 1_000_000
	app.career.continental["next_round_at"] = 1_000_000
	app.career.world.leagues[app.career.league_id].round_index = app.career.world.leagues[app.career.league_id].fixtures.size() - 1
	app.play_next_match()
	await _frames(3)
	app.current_screen._on_skip()
	await _frames(2)
	app.current_screen._on_start_second_half()
	await _frames(4)
	app.current_screen._on_skip()
	await _frames(2)
	app.current_screen._on_continue()
	await _frames(3)
	_check(app.career.season_over(), "season marked over after final round")
	app.start_next_season(true, true)
	await _frames(3)
	_check(app.career.world.season == 2027, "next season started through the app")
	_check(not app.career.next_fixture().is_empty(), "new season has a next fixture")
	_check(app.career.loans.is_empty(), "loans return to their clubs at the season rollover")
	_check(app.career.free_agent_ids.size() > 0, "free-agent pool survives into the next season")

	# Settings: colour modes apply immediately and persist.
	app.show_settings()
	await _frames(2)
	var ss = app.current_screen
	_check(ss != null and ss.get("_motion_btn") != null, "settings screen opens")
	ss._on_color_mode(1)
	await _frames(2)
	_check(app.color_mode == "colourblind" and UITheme.RED == AppSettings.palette("colourblind")["red"], "colour-blind palette applied from settings")
	_check(str(AppSettings.load_settings().get("color_mode", "")) == "colourblind", "colour mode persists in settings")
	app.current_screen._on_color_mode(2)
	await _frames(2)
	_check(app.color_mode == "high_contrast" and UITheme.TEXT == AppSettings.palette("high_contrast")["text"], "high-contrast palette applied")
	app.current_screen._on_color_mode(0)
	await _frames(2)
	_check(app.color_mode == "default" and UITheme.RED == Color("C0504D"), "palette restored to default")
	app.current_screen._on_audio_volume(0)
	await _frames(1)
	_check(is_zero_approx(float(app.audio_volume)) and is_zero_approx(float(AppSettings.load_settings().get("audio_volume", -1.0))), "sound can be muted from settings")
	app.current_screen._on_audio_volume(3)
	await _frames(1)
	_check(is_equal_approx(float(app.audio_volume), 0.75), "sound volume restored from settings")
	app.show_menu()
	await _frames(2)

	SaveSystem.delete_slot(1)
	print("== UI RESULT: %d passed, %d failed ==" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
