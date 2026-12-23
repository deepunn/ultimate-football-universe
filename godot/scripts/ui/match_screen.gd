extends Control
## Match screen: professional 2D broadcast view (default) with an optional 3D
## view, a competition-styled scoreboard, camera controls and post-match stats.

const UI = preload("res://scripts/ui/ui.gd")
const Match2D = preload("res://scripts/ui/match_2d.gd")
const Match3D = preload("res://scripts/ui/match_3d.gd")

var _app
var _result: Dictionary
var _match                      # active view (Match2D or Match3D)
var _view_box: Control
var _view_mode := "2d"
var _minute_lbl: Label
var _score_lbl: Label
var _event_lbl: Label
var _continue_btn: Button
var _skip_btn: Button
var _home_lbl: Label
var _away_lbl: Label
var _stats_lbl: Label
var _cam_btn: Button
var _toggle_btn: Button
var _comp_lbl: Label
var _goal_banner: Label
var _goal_banner_time := 0.0
var _last_goal_count := 0
var _comp_name := ""
var _home_club
var _away_club
var _minute_at_switch := 0.0
var _ratings_btn: Button
var _ratings_panel: Control
var _live_lbl: Label


func build(app, result: Dictionary) -> Control:
	_app = app
	_result = result
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return self


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_view_box = Control.new()
	_view_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_view_box)
	_comp_name = _app.career.current_league().name if _app != null and _app.career != null else ""
	if _app != null:
		_view_mode = str(_app.default_match_view)
	_home_club = _app.career.world.clubs.get(_result.get("home_id", "")) if _app != null else null
	_away_club = _app.career.world.clubs.get(_result.get("away_id", "")) if _app != null else null
	_make_view(_view_mode)
	_build_overlay()


func _make_view(mode: String) -> void:
	var old_minute := _minute_at_switch
	for c in _view_box.get_children():
		c.queue_free()
	_view_mode = mode
	if mode == "3d":
		var container := SubViewportContainer.new()
		container.stretch = true
		container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_view_box.add_child(container)
		var sv := SubViewport.new()
		sv.size = Vector2i(1280, 720)
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sv.msaa_3d = Viewport.MSAA_DISABLED
		container.add_child(sv)
		_match = Match3D.new()
		sv.add_child(_match)
		_match.setup(_app.career.world, _result)
		_match.finished.connect(Callable(self, "_on_finished"))
	else:
		_match = Match2D.new()
		_match.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_view_box.add_child(_match)
		_match.setup(_app.career.world, _result)
		_match.finished.connect(Callable(self, "_on_finished"))
	if old_minute > 0.0:
		_match._minute = old_minute
	if _cam_btn != null:
		_cam_btn.visible = mode == "2d"
		_cam_btn.text = "CAM · %s" % _match.camera_mode().to_upper() if mode == "2d" else ""
	if _toggle_btn != null:
		_toggle_btn.text = "3D VIEW" if mode == "2d" else "2D VIEW"


func _build_overlay() -> void:
	var palette := _palette(_comp_name)
	var bg: Color = palette[0]
	var accent: Color = palette[1]

	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	# ---------- broadcast scoreboard ----------
	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_left", 24)
	top.add_theme_constant_override("margin_right", 24)
	top.add_theme_constant_override("margin_top", 14)
	overlay.add_child(top)
	var top_row := UI.hbox(10)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(top_row)

	var sb := PanelContainer.new()
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = Color(bg.r, bg.g, bg.b, 0.95)
	sb_style.set_corner_radius_all(6)
	sb_style.border_color = accent
	sb_style.border_width_bottom = 3
	sb_style.content_margin_left = 14
	sb_style.content_margin_right = 14
	sb_style.content_margin_top = 6
	sb_style.content_margin_bottom = 8
	sb.add_theme_stylebox_override("panel", sb_style)
	top_row.add_child(sb)
	var sbv := UI.vbox(2)
	sb.add_child(sbv)
	_comp_lbl = UI.label(_comp_name.to_upper(), 11, accent, true)
	_comp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sbv.add_child(_comp_lbl)
	var row := UI.hbox(14)
	sbv.add_child(row)
	var home_chip := ColorRect.new()
	home_chip.color = _club_color(_home_club, UI.GREEN)
	home_chip.custom_minimum_size = Vector2(6, 30)
	home_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(home_chip)
	_home_lbl = UI.label(str(_result.get("home_name", "Home")), 20, Color.WHITE, true)
	_home_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_home_lbl.custom_minimum_size = Vector2(230, 0)
	_home_lbl.clip_text = true
	row.add_child(_home_lbl)
	_score_lbl = UI.label("0 - 0", 26, Color.WHITE, true)
	_score_lbl.custom_minimum_size = Vector2(96, 0)
	_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_score_lbl)
	_away_lbl = UI.label(str(_result.get("away_name", "Away")), 20, Color.WHITE, true)
	_away_lbl.custom_minimum_size = Vector2(230, 0)
	_away_lbl.clip_text = true
	row.add_child(_away_lbl)
	var away_chip := ColorRect.new()
	away_chip.color = _club_color(_away_club, UI.RED)
	away_chip.custom_minimum_size = Vector2(6, 30)
	away_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(away_chip)

	var clock_panel := PanelContainer.new()
	var cp_style := StyleBoxFlat.new()
	cp_style.bg_color = Color(bg.r, bg.g, bg.b, 0.95)
	cp_style.set_corner_radius_all(6)
	cp_style.border_color = accent
	cp_style.border_width_bottom = 3
	cp_style.content_margin_left = 14
	cp_style.content_margin_right = 14
	clock_panel.add_theme_stylebox_override("panel", cp_style)
	top_row.add_child(clock_panel)
	var clock_v := UI.vbox(0)
	clock_panel.add_child(clock_v)
	_minute_lbl = UI.label("0'", 22, Color.WHITE, true)
	_minute_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_v.add_child(_minute_lbl)
	_live_lbl = UI.label("LIVE", 10, accent, true)
	_live_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_v.add_child(_live_lbl)

	# ---------- view controls ----------
	var ctrl := MarginContainer.new()
	ctrl.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	ctrl.add_theme_constant_override("margin_top", 110)
	ctrl.add_theme_constant_override("margin_right", 24)
	overlay.add_child(ctrl)
	var ctrl_h := UI.hbox(8)
	ctrl.add_child(ctrl_h)
	_toggle_btn = UI.small_button("3D VIEW" if _view_mode == "2d" else "2D VIEW", Callable(self, "_on_toggle_view"))
	ctrl_h.add_child(_toggle_btn)
	_cam_btn = UI.small_button("CAM · BROADCAST", Callable(self, "_on_camera"))
	_cam_btn.visible = _view_mode == "2d"
	ctrl_h.add_child(_cam_btn)

	# ---------- goal banner ----------
	_goal_banner = UI.label("", 44, accent, true)
	_goal_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_goal_banner.offset_top = 150
	_goal_banner.offset_left = -400
	_goal_banner.offset_right = 400
	_goal_banner.modulate.a = 0.0
	overlay.add_child(_goal_banner)

	# ---------- bottom bar ----------
	var bottom := UI.vbox(8)
	bottom.anchor_left = 0.0
	bottom.anchor_right = 1.0
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_left = 24.0
	bottom.offset_right = -24.0
	bottom.offset_top = -12.0
	bottom.offset_bottom = -16.0
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	overlay.add_child(bottom)
	var ticker_panel := UI.panel(Color(0.05, 0.07, 0.09, 0.90), 10, 12, UI.OUTLINE)
	bottom.add_child(ticker_panel)
	var ticker_v := UI.vbox(6)
	ticker_panel.add_child(ticker_v)
	var ticker_h := UI.hbox(12)
	ticker_v.add_child(ticker_h)
	_event_lbl = UI.label("Kick-off", 17, UI.TEXT, true)
	_event_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ticker_h.add_child(_event_lbl)
	_ratings_btn = UI.small_button("RATINGS", Callable(self, "_on_toggle_ratings"))
	_ratings_btn.custom_minimum_size = Vector2(110, 38)
	_ratings_btn.visible = false
	ticker_h.add_child(_ratings_btn)
	_skip_btn = UI.small_button("SKIP", Callable(self, "_on_skip"))
	_skip_btn.custom_minimum_size = Vector2(90, 38)
	ticker_h.add_child(_skip_btn)
	_continue_btn = UI.button("CONTINUE", Callable(self, "_on_continue"), true, 44)
	_continue_btn.visible = false
	_continue_btn.custom_minimum_size = Vector2(180, 44)
	ticker_h.add_child(_continue_btn)
	_stats_lbl = UI.label("", 13, UI.MUTED)
	_stats_lbl.visible = false
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ticker_v.add_child(_stats_lbl)


func _club_color(club, fallback: Color) -> Color:
	if club == null:
		return fallback
	var s: String = str(club.primary_color)
	return Color(s) if s.is_valid_html_color() else fallback


func _palette(comp: String) -> Array:
	var c := comp.to_lower()
	if c.contains("süper") or c.contains("super lig"):
		return [Color("0B1220"), Color("F5821F")]
	if c.contains("premier"):
		return [Color("2B0B3F"), Color("00FF85")]
	if c.contains("la liga"):
		return [Color("1A0A0A"), Color("E63946")]
	if c.contains("bundesliga"):
		return [Color("0B0B0B"), Color("D20515")]
	if c.contains("serie a"):
		return [Color("0A1A2F"), Color("19A0FF")]
	if c.contains("ligue 1"):
		return [Color("06121F"), Color("CDFF00")]
	if c.contains("champions"):
		return [Color("050A2A"), Color("7DB2FF")]
	if c.contains("championship") or c.contains("league one") or c.contains("league two"):
		return [Color("0D1B2A"), Color("4FC3F7")]
	return [Color("12161D"), UI.GOLD]


func _score_at(minute: float) -> Vector2i:
	var h := 0
	var a := 0
	for ev in _result.get("events", []):
		if int(ev.get("minute", 0)) > minute:
			break
		if str(ev.get("type", "")) == "goal":
			if str(ev.get("team", "home")) == "home":
				h += 1
			else:
				a += 1
	return Vector2i(h, a)


func _process(delta: float) -> void:
	if _match == null:
		return
	_minute_at_switch = float(_match._minute)
	_minute_lbl.text = "%d'" % _match.get_minute()
	var sc := _score_at(float(_match._minute))
	_score_lbl.text = "%d - %d" % [sc.x, sc.y]
	_event_lbl.text = _match.last_event_text
	var goals := sc.x + sc.y
	if goals > _last_goal_count:
		_last_goal_count = goals
		_goal_banner_time = 2.6
		_goal_banner.text = _event_lbl.text
	if _goal_banner_time > 0.0:
		_goal_banner_time -= delta
		_goal_banner.modulate.a = clampf(_goal_banner_time / 0.6, 0.0, 1.0)
	else:
		_goal_banner.modulate.a = 0.0


func _on_toggle_view() -> void:
	_make_view("3d" if _view_mode == "2d" else "2d")


func _on_camera() -> void:
	if _view_mode != "2d" or _match == null:
		return
	var mode: String = _match.cycle_camera_mode()
	_cam_btn.text = "CAM · %s" % mode.to_upper()


func _on_skip() -> void:
	if _match != null and not _match.is_finished():
		_match.skip()


func _on_finished() -> void:
	_skip_btn.visible = false
	_continue_btn.visible = true
	_goal_banner_time = 0.0
	_goal_banner.modulate.a = 0.0
	if _live_lbl != null:
		_live_lbl.text = "FT"
		_live_lbl.add_theme_color_override("font_color", UI.MUTED)
	var has_ratings: bool = not _result.get("player_ratings", []).is_empty()
	_ratings_btn.visible = has_ratings
	var st: Dictionary = _result.get("stats", {})
	if not st.is_empty():
		_stats_lbl.visible = true
		var hs: Dictionary = st["home"]
		var as_: Dictionary = st["away"]
		var stats_text := "Possession %d%% - %d%%   ·   Shots %d - %d   ·   On target %d - %d   ·   xG %.2f - %.2f   ·   Corners %d - %d   ·   Fouls %d - %d" % [
			int(hs["possession"]), int(as_["possession"]), int(hs["shots"]), int(as_["shots"]),
			int(hs["on_target"]), int(as_["on_target"]), float(hs["xg"]), float(as_["xg"]),
			int(hs["corners"]), int(as_["corners"]), int(hs.get("fouls", 0)), int(as_.get("fouls", 0))]
		if has_ratings:
			var motm_id := str(_result.get("motm", ""))
			var motm_name := ""
			var motm_rating := 0.0
			for pr in _result["player_ratings"]:
				if str(pr["id"]) == motm_id:
					motm_name = str(pr["name"])
					motm_rating = float(pr["rating"])
					break
			if motm_name != "":
				stats_text += "   ·   MOTM: %s (%.1f)" % [motm_name, motm_rating]
		_stats_lbl.text = stats_text


func _on_toggle_ratings() -> void:
	if _ratings_panel == null:
		_build_ratings_panel()
	_ratings_panel.visible = not _ratings_panel.visible


func _rating_color(rating: float) -> Color:
	if rating >= 7.5:
		return UI.GREEN_LIGHT
	if rating >= 6.5:
		return UI.GOLD
	if rating < 5.5:
		return UI.RED
	return UI.SURFACE3


func _build_ratings_panel() -> void:
	_ratings_panel = Control.new()
	_ratings_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ratings_panel.visible = false
	add_child(_ratings_panel)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.04, 0.80)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ratings_panel.add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	_ratings_panel.add_child(margin)
	var card := UI.panel(Color(0.06, 0.08, 0.10, 0.98), 14, 20, UI.OUTLINE)
	margin.add_child(card)
	var root := UI.vbox(10)
	card.add_child(root)

	var head := UI.hbox(14)
	root.add_child(head)
	head.add_child(UI.label("PLAYER RATINGS", 26, UI.GOLD, true))
	head.add_child(UI.spacer())
	head.add_child(UI.small_button("CLOSE", Callable(self, "_on_toggle_ratings")))
	root.add_child(UI.wrapped_label("Ratings come from the simulated match: goals, assists, passes, tackles, saves, cards, minutes played and the result.", 13, UI.MUTED))

	var cols := UI.hbox(28)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	for team_key in ["home", "away"]:
		var club = _home_club if team_key == "home" else _away_club
		var col := UI.vbox(4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(col)
		var team_name := str(_result.get("home_name" if team_key == "home" else "away_name", team_key.capitalize()))
		var avg_rating: float = float(_result.get("ratings", {}).get(team_key, 0.0))
		var thead := UI.hbox(8)
		col.add_child(thead)
		thead.add_child(UI.label(team_name, 18, UI.TEXT, true))
		thead.add_child(UI.spacer())
		thead.add_child(UI.label("avg %.2f" % avg_rating, 14, UI.MUTED, true))
		var hrow := UI.hbox(8)
		col.add_child(hrow)
		hrow.add_child(UI.label("#", 11, UI.MUTED, true))
		var pl_head := UI.label("PLAYER", 11, UI.MUTED, true)
		pl_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hrow.add_child(pl_head)
		hrow.add_child(UI.label("MIN", 11, UI.MUTED, true))
		hrow.add_child(UI.label("G/A", 11, UI.MUTED, true))
		hrow.add_child(UI.label("RTG", 11, UI.MUTED, true))
		col.add_child(UI.divider())
		var motm_id := str(_result.get("motm", ""))
		for pr in _result.get("player_ratings", []):
			if str(pr["team"]) != team_key:
				continue
			var row := UI.hbox(8)
			col.add_child(row)
			var num_lbl := UI.label(str(int(pr.get("number", 0))), 13, UI.MUTED)
			num_lbl.custom_minimum_size = Vector2(24, 0)
			row.add_child(num_lbl)
			var name_lbl := UI.label(str(pr.get("short_name", pr.get("name", "?"))), 15, UI.TEXT, true)
			name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_lbl.clip_text = true
			row.add_child(name_lbl)
			if str(pr["id"]) == motm_id:
				var tag := UI.label("MOTM", 10, UI.GOLD, true)
				row.add_child(tag)
			row.add_child(UI.label(str(pr.get("position", "")), 11, UI.MUTED))
			var min_lbl := UI.label(str(int(pr.get("minutes", 0))), 13, UI.MUTED)
			min_lbl.custom_minimum_size = Vector2(26, 0)
			min_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(min_lbl)
			var ga_text := ""
			if int(pr.get("goals", 0)) > 0:
				ga_text += "%dG" % int(pr["goals"])
			if int(pr.get("assists", 0)) > 0:
				ga_text += (" " if ga_text != "" else "") + "%dA" % int(pr["assists"])
			var ga_lbl := UI.label(ga_text if ga_text != "" else "-", 12, UI.GOLD if ga_text != "" else UI.MUTED)
			ga_lbl.custom_minimum_size = Vector2(44, 0)
			ga_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(ga_lbl)
			var rating: float = float(pr.get("rating", 0.0))
			var chip := PanelContainer.new()
			var csb := StyleBoxFlat.new()
			csb.bg_color = _rating_color(rating)
			csb.set_corner_radius_all(4)
			csb.content_margin_left = 6
			csb.content_margin_right = 6
			csb.content_margin_top = 1
			csb.content_margin_bottom = 1
			chip.add_theme_stylebox_override("panel", csb)
			chip.custom_minimum_size = Vector2(42, 0)
			row.add_child(chip)
			var rl := UI.label("%.1f" % rating, 13, Color.WHITE, true)
			rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			chip.add_child(rl)
		# Substitutions for this team.
		var sub_lines: Array = []
		for ev in _result.get("events", []):
			if str(ev.get("type", "")) == "sub" and str(ev.get("team", "")) == team_key:
				sub_lines.append("%d' %s" % [int(ev.get("minute", 0)), str(ev.get("text", ""))])
		if not sub_lines.is_empty():
			col.add_child(UI.divider())
			col.add_child(UI.wrapped_label("Substitutions: " + "  ·  ".join(sub_lines), 12, UI.MUTED))


func _on_continue() -> void:
	_app.finish_match()
