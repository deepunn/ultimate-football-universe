extends Control
## Career shell: top bar, side navigation and the Dashboard / Squad / Table tabs.

const UI = preload("res://scripts/ui/ui.gd")

var _app
var _career
var _content: VBoxContainer
var _tab := "dashboard"
var _nav_buttons := {}
var _continue_btn: Button
var _status_lbl: Label
var _toast: Label
var _toast_time := 0.0


func build(app) -> Control:
	_app = app
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return self


func _ready() -> void:
	_career = _app.career
	var root := UI.vbox(0)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# ---------- Top bar ----------
	var top_panel := UI.panel(UI.SURFACE, 0, 12)
	root.add_child(top_panel)
	var top := UI.hbox(16)
	top_panel.add_child(top)
	var club = _career.current_club()
	var swatch := ColorRect.new()
	swatch.color = UI.hex_color(club.primary_color)
	swatch.custom_minimum_size = Vector2(8, 44)
	top.add_child(swatch)
	var title_box := UI.vbox(0)
	top.add_child(title_box)
	title_box.add_child(UI.label(club.name, 22, UI.TEXT, true))
	title_box.add_child(UI.label("%s  ·  %s  ·  Reputation %d" % [_career.current_league().name, _career.manager_name, _career.manager_reputation], 13, UI.MUTED))
	top.add_child(UI.spacer())
	var date_box := UI.vbox(0)
	top.add_child(date_box)
	date_box.add_child(UI.label(_career.date_string(), 17, UI.TEXT, true))
	date_box.add_child(UI.label("Season %s" % _career.season_label(), 13, UI.MUTED))
	var money_box := UI.vbox(0)
	top.add_child(money_box)
	money_box.add_child(UI.label(UI.money(club.budget), 17, UI.GOLD, true))
	money_box.add_child(UI.label("Bank %s" % UI.money(int(_career.personal.get("bank", 0))), 13, UI.MUTED))
	_toast = UI.label("", 13, UI.GREEN_LIGHT)
	top.add_child(_toast)
	top.add_child(UI.small_button("SAVE", Callable(self, "_on_save")))
	top.add_child(UI.small_button("MENU", Callable(self, "_on_menu")))

	# ---------- Body ----------
	var body := UI.hbox(0)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var nav_panel := UI.panel(UI.SURFACE, 0, 14)
	nav_panel.custom_minimum_size = Vector2(230, 0)
	body.add_child(nav_panel)
	var nav := UI.vbox(8)
	nav_panel.add_child(nav)
	nav.add_child(UI.label("CLUB", 12, UI.MUTED, true))
	_add_nav(nav, "dashboard", "Dashboard")
	_add_nav(nav, "squad", "Squad")
	_add_nav(nav, "table", "League Table")
	nav.add_child(UI.divider())
	_status_lbl = UI.wrapped_label("", 13, UI.MUTED)
	nav.add_child(_status_lbl)
	nav.add_child(UI.spacer())
	_continue_btn = UI.button("CONTINUE", Callable(self, "_on_continue"), true, 54)
	nav.add_child(_continue_btn)
	nav.add_child(UI.label("Offline career  ·  Autosave on match end", 11, UI.MUTED))

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 24)
	scroll.add_child(pad)
	_content = UI.vbox(14)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(_content)

	_refresh_nav()
	_show_tab("dashboard")


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.text = ""


func _add_nav(nav: VBoxContainer, key: String, text: String) -> void:
	var b := UI.button(text, Callable(self, "_show_tab").bind(key), false, 46)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nav.add_child(b)
	_nav_buttons[key] = b


func _refresh_nav() -> void:
	for key in _nav_buttons.keys():
		var b: Button = _nav_buttons[key]
		b.add_theme_color_override("font_color", UI.GOLD if key == _tab else UI.TEXT)
		b.add_theme_color_override("font_hover_color", UI.GOLD if key == _tab else UI.TEXT)
	if _career.season_over():
		var table = _career.league_table()
		var pos: int = _career.user_position()
		_status_lbl.text = "Season complete  ·  %s place" % _ordinal(pos)
		_continue_btn.text = "START NEXT SEASON"
	else:
		var fx = _career.next_fixture()
		if fx.is_empty():
			_status_lbl.text = "No fixtures scheduled."
		else:
			var home = fx["home"]
			var away = fx["away"]
			_status_lbl.text = "Next: %s vs %s  (Round %d)" % [home.short_name, away.short_name, int(fx["round"]) + 1]
		_continue_btn.text = "PLAY NEXT MATCH"


func _show_tab(key: String) -> void:
	_tab = key
	_refresh_nav()
	for c in _content.get_children():
		c.queue_free()
	match key:
		"squad":
			_build_squad()
		"table":
			_build_table()
		_:
			_build_dashboard()


func _on_continue() -> void:
	if _career.season_over():
		_app.start_next_season()
	else:
		_app.play_next_match()


func _on_save() -> void:
	var ok: bool = _app.save_career(1)
	_toast.text = "Saved" if ok else "Save failed"
	_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT if ok else UI.RED)
	_toast_time = 2.5


func _on_menu() -> void:
	_app.show_menu()


func _ordinal(n: int) -> String:
	if n <= 0:
		return "-"
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		match n % 10:
			1: suffix = "st"
			2: suffix = "nd"
			3: suffix = "rd"
	return "%d%s" % [n, suffix]


# ---------------------------------------------------------------- Dashboard

func _build_dashboard() -> void:
	var club = _career.current_club()
	# Next match / season state card
	var hero := UI.panel(UI.SURFACE, 14, 20, UI.OUTLINE)
	_content.add_child(hero)
	var hero_v := UI.vbox(10)
	hero.add_child(hero_v)
	if _career.season_over():
		hero_v.add_child(UI.label("SEASON COMPLETE", 13, UI.MUTED, true))
		hero_v.add_child(UI.label("%s finished %s in %s" % [club.name, _ordinal(_career.user_position()), _career.current_league().name], 24, UI.TEXT, true))
		hero_v.add_child(UI.wrapped_label("Review the final table, then start the new season. Players age, develop and decline, and fresh fixtures are drawn.", 15, UI.MUTED))
		hero_v.add_child(UI.button("START NEXT SEASON", Callable(self, "_on_continue"), true, 52))
	else:
		var fx = _career.next_fixture()
		if fx.is_empty():
			hero_v.add_child(UI.label("No fixtures scheduled", 20, UI.TEXT, true))
		else:
			var home = fx["home"]
			var away = fx["away"]
			hero_v.add_child(UI.label("ROUND %d  ·  %s" % [int(fx["round"]) + 1, _career.current_league().name], 13, UI.MUTED, true))
			var matchup := UI.hbox(18)
			hero_v.add_child(matchup)
			var home_lbl := UI.label(home.name, 26, UI.TEXT, true)
			home_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			home_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			matchup.add_child(home_lbl)
			matchup.add_child(UI.label("VS", 18, UI.GOLD, true))
			var away_lbl := UI.label(away.name, 26, UI.TEXT, true)
			away_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			matchup.add_child(away_lbl)
			var sub := "%s (%s)  vs  %s (%s)" % [home.short_name, _position_label(home.id), away.short_name, _position_label(away.id)]
			hero_v.add_child(UI.label(sub, 14, UI.MUTED))
			hero_v.add_child(UI.button("PLAY MATCH", Callable(self, "_on_continue"), true, 54))

	# Stat cards
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(grid)
	var table = _career.league_table()
	grid.add_child(_stat_card("LEAGUE POSITION", "%s of %d" % [_ordinal(_career.user_position()), table.size()], "Points: %d" % _user_points()))
	grid.add_child(_stat_card("SQUAD", "%d players" % club.player_ids.size(), "Avg overall: %d" % _squad_avg(club)))
	grid.add_child(_stat_card("TRANSFER BUDGET", UI.money(club.budget), "Wage budget %s/wk" % UI.money(club.wage_budget)))
	var board_card := _stat_card("BOARD CONFIDENCE", "%d%%" % club.board_confidence, "")
	(board_card.get_child(0) as VBoxContainer).add_child(UI.progress(club.board_confidence, UI.GOLD))
	grid.add_child(board_card)
	var fan_card := _stat_card("FAN CONFIDENCE", "%d%%" % club.fan_confidence, "")
	(fan_card.get_child(0) as VBoxContainer).add_child(UI.progress(club.fan_confidence, UI.GREEN_LIGHT))
	grid.add_child(fan_card)
	grid.add_child(_stat_card("MANAGER RECORD", "%d-%d-%d" % [_career.wins, _career.draws, _career.losses], "Reputation: %d" % _career.manager_reputation))

	# News
	var news_panel := UI.panel(UI.SURFACE, 14, 18, UI.OUTLINE)
	_content.add_child(news_panel)
	var nv := UI.vbox(8)
	news_panel.add_child(nv)
	nv.add_child(UI.label("CLUB NEWS", 13, UI.MUTED, true))
	for item in _career.news.slice(0, 12):
		var row := UI.hbox(10)
		var d := UI.label(str(item["date"]), 13, UI.GOLD)
		d.custom_minimum_size = Vector2(120, 0)
		row.add_child(d)
		var t := UI.wrapped_label(str(item["text"]), 14, UI.TEXT)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		nv.add_child(row)


func _position_label(club_id: String) -> String:
	var pos: int = _career.current_league().position_of(club_id)
	return _ordinal(pos) if pos > 0 else "-"


func _user_points() -> int:
	for row in _career.league_table():
		if row["is_user"]:
			return int(row["pts"])
	return 0


func _squad_avg(club) -> int:
	if club.player_ids.is_empty():
		return 0
	var total := 0
	for pid in club.player_ids:
		total += _career.world.players[pid].overall
	return int(round(float(total) / float(club.player_ids.size())))


func _stat_card(title: String, value: String, sub: String) -> PanelContainer:
	var card := UI.panel(UI.SURFACE, 12, 16, UI.OUTLINE)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(4)
	card.add_child(v)
	v.add_child(UI.label(title, 12, UI.MUTED, true))
	v.add_child(UI.label(value, 22, UI.TEXT, true))
	if sub != "":
		v.add_child(UI.label(sub, 13, UI.MUTED))
	return card


# ---------------------------------------------------------------- Squad

func _build_squad() -> void:
	var club = _career.current_club()
	var players: Array = _career.world.squad_of(club.id)
	players.sort_custom(func(a, b): return a.overall > b.overall)
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label("SQUAD", 26, UI.GOLD, true))
	head.add_child(UI.label("%d players  ·  formation %s" % [players.size(), club.formation], 14, UI.MUTED))
	head.add_child(UI.spacer())
	head.add_child(UI.label("Sorted by overall", 13, UI.MUTED))

	var header := UI.panel(UI.SURFACE2, 8, 10)
	_content.add_child(header)
	var hh := UI.hbox(10)
	header.add_child(hh)
	var cols := [["#", 40], ["NAME", 0], ["POS", 56], ["AGE", 48], ["OVR", 52], ["VALUE", 90], ["MORALE", 80], ["", 64]]
	for col in cols:
		var l := UI.label(col[0], 12, UI.MUTED, true)
		if col[1] == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			l.custom_minimum_size = Vector2(col[1], 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if col[0] != "" else HORIZONTAL_ALIGNMENT_RIGHT
		hh.add_child(l)

	for p in players:
		var row_panel := UI.panel(UI.SURFACE, 8, 10)
		_content.add_child(row_panel)
		var h := UI.hbox(10)
		row_panel.add_child(h)
		var num := UI.label(str(p.squad_number), 14, UI.MUTED)
		num.custom_minimum_size = Vector2(40, 0)
		h.add_child(num)
		var name_lbl := UI.label(p.full_name(), 16, UI.TEXT, true)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		h.add_child(name_lbl)
		var pos := UI.label(p.position, 14, UI.GOLD, true)
		pos.custom_minimum_size = Vector2(56, 0)
		pos.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(pos)
		var age := UI.label(str(p.age), 14, UI.MUTED)
		age.custom_minimum_size = Vector2(48, 0)
		age.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(age)
		var ovr := UI.label(str(p.overall), 16, _ovr_color(p.overall), true)
		ovr.custom_minimum_size = Vector2(52, 0)
		ovr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(ovr)
		var val := UI.label(UI.money(p.value), 14, UI.MUTED)
		val.custom_minimum_size = Vector2(90, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(val)
		var mor := UI.label(str(p.morale), 14, UI.MUTED)
		mor.custom_minimum_size = Vector2(80, 0)
		mor.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(mor)
		var view := UI.small_button("VIEW", Callable(self, "_show_player").bind(p.id))
		view.custom_minimum_size = Vector2(64, 34)
		h.add_child(view)


func _ovr_color(ovr: int) -> Color:
	if ovr >= 78:
		return UI.GOLD
	if ovr >= 68:
		return UI.GREEN_LIGHT
	if ovr >= 58:
		return UI.TEXT
	return UI.MUTED


func _show_player(player_id: String) -> void:
	for c in _content.get_children():
		c.queue_free()
	var p = _career.world.players[player_id]
	var top := UI.hbox(12)
	_content.add_child(top)
	top.add_child(UI.button("BACK TO SQUAD", Callable(self, "_show_tab").bind("squad"), false, 42))
	top.add_child(UI.label("PLAYER PROFILE", 22, UI.GOLD, true))
	top.add_child(UI.spacer())

	var head_panel := UI.panel(UI.SURFACE, 14, 20, UI.OUTLINE)
	_content.add_child(head_panel)
	var hv := UI.hbox(24)
	head_panel.add_child(hv)
	var name_v := UI.vbox(2)
	name_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(name_v)
	name_v.add_child(UI.label(p.full_name(), 30, UI.TEXT, true))
	name_v.add_child(UI.label("%s  ·  %d years  ·  %s  ·  #%d  ·  %s foot" % [p.position, p.age, p.country, p.squad_number, p.foot], 15, UI.MUTED))
	name_v.add_child(UI.label("Club: %s" % _career.world.clubs.get(p.club_id, _career.current_club()).name, 14, UI.MUTED))
	var ovr_v := UI.vbox(0)
	hv.add_child(ovr_v)
	ovr_v.add_child(UI.label("OVERALL", 11, UI.MUTED, true))
	ovr_v.add_child(UI.label(str(p.overall), 38, _ovr_color(p.overall), true))
	var pot_v := UI.vbox(0)
	hv.add_child(pot_v)
	pot_v.add_child(UI.label("POTENTIAL", 11, UI.MUTED, true))
	pot_v.add_child(UI.label(str(p.potential), 38, UI.TEXT, true))

	var cond_panel := UI.panel(UI.SURFACE, 14, 18, UI.OUTLINE)
	_content.add_child(cond_panel)
	var cg := GridContainer.new()
	cg.columns = 3
	cg.add_theme_constant_override("h_separation", 28)
	cg.add_theme_constant_override("v_separation", 12)
	cond_panel.add_child(cg)
	cg.add_child(_bar_block("MORALE", p.morale, UI.GREEN_LIGHT))
	cg.add_child(_bar_block("FORM", p.form, UI.GOLD))
	cg.add_child(_bar_block("FITNESS", p.fitness, UI.GREEN_LIGHT))
	cg.add_child(_text_block("MARKET VALUE", UI.money(p.value)))
	cg.add_child(_text_block("WAGE", UI.money(p.wage) + " / week"))
	cg.add_child(_text_block("CONTRACT", "%d year(s) left" % p.contract_years))
	cg.add_child(_text_block("SEASON", "%d apps  ·  %d goals  ·  %d assists" % [int(p.season_stats.get("apps", 0)), int(p.season_stats.get("goals", 0)), int(p.season_stats.get("assists", 0))]))
	cg.add_child(_text_block("CAREER", "%d apps  ·  %d goals  ·  %d assists" % [int(p.career_stats.get("apps", 0)), int(p.career_stats.get("goals", 0)), int(p.career_stats.get("assists", 0))]))
	cg.add_child(_text_block("PERSONALITY", "Ambition %d · Loyalty %d · Professionalism %d" % [int(p.personality.get("ambition", 50)), int(p.personality.get("loyalty", 50)), int(p.personality.get("professionalism", 50))]))

	var groups := [["technical", "TECHNICAL"], ["mental", "MENTAL"], ["physical", "PHYSICAL"], ["goalkeeping", "GOALKEEPING"]]
	var cols := GridContainer.new()
	cols.columns = 2
	cols.add_theme_constant_override("h_separation", 14)
	cols.add_theme_constant_override("v_separation", 14)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(cols)
	for g in groups:
		var gp := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
		gp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(gp)
		var gv := UI.vbox(6)
		gp.add_child(gv)
		gv.add_child(UI.label(g[1], 12, UI.MUTED, true))
		for attr_key in _career.world.players[player_id].attrs.keys():
			pass
		var attr_list: Array = _attrs_in_group(g[0])
		for key in attr_list:
			var row := UI.hbox(8)
			var k := UI.label(_attr_name(key), 14, UI.TEXT)
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(k)
			var val: int = int(p.attrs.get(key, 50))
			var v := UI.label(str(val), 15, _ovr_color(val), true)
			v.custom_minimum_size = Vector2(34, 0)
			v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(v)
			gv.add_child(row)


func _attrs_in_group(group: String) -> Array:
	const GROUPS := {
		"technical": ["passing", "shooting", "dribbling", "crossing", "finishing", "tackling", "marking", "heading", "ball_control", "first_touch", "technique"],
		"mental": ["decisions", "vision", "composure", "leadership", "concentration", "anticipation", "teamwork", "determination", "professionalism", "pressure", "consistency"],
		"physical": ["pace", "acceleration", "strength", "stamina", "agility", "balance", "jumping", "natural_fitness"],
		"goalkeeping": ["reflexes", "handling", "one_on_ones", "aerial_reach", "kicking"],
	}
	return GROUPS.get(group, [])


func _attr_name(key: String) -> String:
	return key.capitalize()


func _bar_block(title: String, value: float, color: Color) -> VBoxContainer:
	var v := UI.vbox(4)
	v.add_child(UI.label(title, 11, UI.MUTED, true))
	var row := UI.hbox(8)
	row.add_child(UI.progress(value, color, 10))
	row.add_child(UI.label(str(int(value)), 14, UI.TEXT, true))
	v.add_child(row)
	return v


func _text_block(title: String, value: String) -> VBoxContainer:
	var v := UI.vbox(2)
	v.add_child(UI.label(title, 11, UI.MUTED, true))
	v.add_child(UI.label(value, 15, UI.TEXT, true))
	return v


# ---------------------------------------------------------------- Table

func _build_table() -> void:
	var league = _career.current_league()
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label("LEAGUE TABLE", 26, UI.GOLD, true))
	head.add_child(UI.label("%s  ·  Round %d of %d" % [league.name, league.round_index, league.fixtures.size()], 14, UI.MUTED))

	var panel := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
	_content.add_child(panel)
	var grid := GridContainer.new()
	grid.columns = 10
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	panel.add_child(grid)
	var headers := ["#", "CLUB", "P", "W", "D", "L", "GF", "GA", "GD", "PTS"]
	for i in range(headers.size()):
		var h := UI.label(headers[i], 12, UI.MUTED, true)
		if i == 1:
			h.custom_minimum_size = Vector2(240, 0)
		else:
			h.custom_minimum_size = Vector2(40, 0)
			h.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(h)
	for row in _career.league_table():
		var is_user: bool = row["is_user"]
		var color: Color = UI.GOLD if is_user else UI.TEXT
		var club_cell: String = str(row["club_name"]) + ("   ◀" if is_user else "")
		var cells := [
			str(row["pos"]), club_cell, str(row["played"]), str(row["won"]), str(row["drawn"]),
			str(row["lost"]), str(row["gf"]), str(row["ga"]), ("+%d" % int(row["gd"])) if int(row["gd"]) >= 0 else str(row["gd"]), str(row["pts"]),
		]
		for i in range(cells.size()):
			var l := UI.label(cells[i], 15, color, is_user or i == 9)
			if i == 1:
				l.custom_minimum_size = Vector2(240, 0)
				l.clip_text = true
			else:
				l.custom_minimum_size = Vector2(40, 0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(l)
