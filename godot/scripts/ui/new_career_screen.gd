extends Control
## New career setup: manager name, country, league and club selection.

const UI = preload("res://scripts/ui/ui.gd")
const PitchBackdrop = preload("res://scripts/ui/pitch_backdrop.gd")
const Responsive = preload("res://scripts/ui/responsive.gd")
const I18N = preload("res://scripts/ui/i18n.gd")

var _app
var _world
var _name_edit: LineEdit
var _country_opt: OptionButton
var _league_opt: OptionButton
var _club_list: VBoxContainer
var _club_info: VBoxContainer
var _club_count_label: Label
var _selection_summary: Label
var _start_hint: Label
var _start_btn: Button
var _selected_club_id := ""
var _leagues_for_country: Array = []
var _clubs: Array = []


func build(app) -> Control:
	_app = app
	if _app == null:
		return self
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return self


func _ready() -> void:
	if _app == null or _app.world_preview == null:
		_show_missing_world_state()
		return
	_world = _app.world_preview
	var backdrop = PitchBackdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var width: float = get_viewport_rect().size.x
	var narrow: bool = Responsive.is_narrow(width)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := Responsive.page_margin(width)
	margin.add_theme_constant_override("margin_left", m)
	margin.add_theme_constant_override("margin_right", m)
	margin.add_theme_constant_override("margin_top", 12 if narrow else 24)
	margin.add_theme_constant_override("margin_bottom", 12 if narrow else 24)
	add_child(margin)

	var outer := ScrollContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.follow_focus = true
	margin.add_child(outer)

	var root := UI.vbox(12 if narrow else 16)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(root)

	var header := UI.hbox(10 if narrow else 12)
	root.add_child(header)
	header.add_child(UI.button(I18N.t("BACK"), Callable(self, "_on_back"), false, 40 if narrow else 44))
	var title_box := UI.vbox(2)
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)
	var title := UI.label(I18N.t("NEW CAREER"), 26 if narrow else 30, UI.PRIMARY, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(title)
	var subtitle := UI.wrapped_label(I18N.t("Set up your manager profile and choose a club to lead."), 14, UI.MUTED)
	title_box.add_child(subtitle)

	var src_label := I18N.tr2("Real-world database", "Gerçek dünya veritabanı") if _world.source == "real" else I18N.tr2("Fictional world", "Kurgusal dünya")
	var meta_text := "%s  |  %s %d" % [src_label, I18N.tr2("Seed", "Tohum"), int(_world.seed_value)]
	if not narrow:
		header.add_child(UI.spacer())
		header.add_child(UI.label(meta_text, 14, UI.MUTED))
	else:
		root.add_child(UI.wrapped_label(meta_text, 13, UI.MUTED))

	var body: BoxContainer = UI.vbox(12) if narrow else UI.hbox(20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	# Left/top: manager identity + choices
	var left := UI.vbox(12)
	left.custom_minimum_size = Vector2(0 if narrow else 360, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)

	var id_card := UI.panel(UI.PANEL, 12 if narrow else 14, 14 if narrow else 16, UI.OUTLINE)
	left.add_child(id_card)
	var id_box := UI.vbox(8 if narrow else 10)
	id_card.add_child(id_box)
	id_box.add_child(UI.label(I18N.t("MANAGER PROFILE"), 13, UI.MUTED, true))
	id_box.add_child(UI.wrapped_label(I18N.t("Pick a name and the league you want to compete in."), 14, UI.MUTED))

	id_box.add_child(UI.label(I18N.t("MANAGER NAME"), 13, UI.MUTED, true))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = I18N.t("Enter your manager name")
	_name_edit.max_length = 32
	_name_edit.clear_button_enabled = true
	_name_edit.custom_minimum_size = Vector2(0, 50)
	_name_edit.add_theme_font_size_override("font_size", 18)
	_name_edit.text_submitted.connect(func(_t): _on_start())
	_name_edit.text_changed.connect(func(_t): _refresh_start())
	id_box.add_child(_name_edit)

	id_box.add_child(UI.label(I18N.t("COUNTRY"), 13, UI.MUTED, true))
	_country_opt = OptionButton.new()
	_country_opt.custom_minimum_size = Vector2(0, 48)
	_country_opt.add_theme_font_size_override("font_size", 16)
	_country_opt.item_selected.connect(Callable(self, "_on_country_selected"))
	id_box.add_child(_country_opt)
	id_box.add_child(UI.wrapped_label(I18N.t("Country determines the available leagues."), 12, UI.MUTED))

	id_box.add_child(UI.label(I18N.t("LEAGUE"), 13, UI.MUTED, true))
	_league_opt = OptionButton.new()
	_league_opt.custom_minimum_size = Vector2(0, 48)
	_league_opt.add_theme_font_size_override("font_size", 16)
	_league_opt.item_selected.connect(Callable(self, "_on_league_selected"))
	id_box.add_child(_league_opt)
	id_box.add_child(UI.wrapped_label(I18N.t("Choose a league to see its clubs."), 12, UI.MUTED))

	var start_panel := UI.panel(UI.PANEL, 12 if narrow else 14, 14 if narrow else 16, UI.OUTLINE)
	left.add_child(start_panel)
	var sp := UI.vbox(8 if narrow else 10)
	start_panel.add_child(sp)
	sp.add_child(UI.label(I18N.t("READY TO BEGIN?"), 13, UI.MUTED, true))
	_selection_summary = UI.wrapped_label(I18N.t("Select a club to continue."), 14, UI.TEXT)
	sp.add_child(_selection_summary)
	_start_btn = UI.button(I18N.t("START CAREER"), Callable(self, "_on_start"), true, 56)
	_start_btn.disabled = true
	sp.add_child(_start_btn)
	_start_hint = UI.wrapped_label(I18N.t("Enter your name and choose a club to start."), 13, UI.MUTED)
	sp.add_child(_start_hint)

	# Middle: club list
	var mid := UI.vbox(8)
	mid.custom_minimum_size = Vector2(0 if narrow else 360, 240 if narrow else 0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(mid)

	var list_header := UI.hbox(8)
	mid.add_child(list_header)
	var list_title := UI.label(I18N.t("CHOOSE YOUR CLUB"), 13, UI.MUTED, true)
	list_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_header.add_child(list_title)
	_club_count_label = UI.label("", 13, UI.MUTED)
	list_header.add_child(_club_count_label)
	mid.add_child(UI.wrapped_label(I18N.t("Tap a club to see its profile and start your career there."), 13, UI.MUTED))

	var list_panel := UI.panel(UI.PANEL, 10, 10, UI.OUTLINE)
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(list_panel)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 240 if narrow else 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	list_panel.add_child(scroll)
	_club_list = UI.vbox(8)
	_club_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_club_list)

	# Right/bottom: club details
	var right := UI.vbox(8)
	right.custom_minimum_size = Vector2(0 if narrow else 320, 0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(UI.label(I18N.t("CLUB PROFILE"), 13, UI.MUTED, true))
	right.add_child(UI.wrapped_label(I18N.t("Review the club before taking charge."), 13, UI.MUTED))
	var info_panel := UI.panel(UI.PANEL, 12 if narrow else 14, 14 if narrow else 18, UI.OUTLINE)
	info_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(info_panel)
	_club_info = UI.vbox(8 if narrow else 10)
	_club_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_panel.add_child(_club_info)

	# Populate countries
	for c in _world.countries:
		var flag := UI.flag_tex(str(c.get("code", "")))
		if flag != null:
			_country_opt.add_icon_item(flag, "%s" % c["name"])
		else:
			_country_opt.add_item("%s" % c["name"])
	if _country_opt.item_count > 0:
		_country_opt.select(0)
		_on_country_selected(0)

	if _name_edit != null:
		_name_edit.call_deferred("grab_focus")


func _on_country_selected(idx: int) -> void:
	_leagues_for_country.clear()
	_league_opt.clear()
	if idx < 0 or idx >= _world.countries.size():
		_clubs = []
		_selected_club_id = ""
		_rebuild_club_list()
		_refresh_club_info()
		_refresh_start()
		return
	var code: String = _world.countries[idx]["code"]
	for lid in _world.league_order:
		var l = _world.leagues[lid]
		if l.country_code == code:
			_leagues_for_country.append(l)
			_league_opt.add_item("%s  (%s %d)" % [l.name, I18N.tr2("Tier", "Kademe"), l.tier])
	if _league_opt.item_count > 0:
		_league_opt.select(0)
		_on_league_selected(0)
	else:
		_clubs = []
		_selected_club_id = ""
		_rebuild_club_list()
		_refresh_club_info()
		_refresh_start()


func _on_league_selected(idx: int) -> void:
	if idx < 0 or idx >= _leagues_for_country.size():
		_clubs = []
		_selected_club_id = ""
		_rebuild_club_list()
		_refresh_club_info()
		_refresh_start()
		return
	var league = _leagues_for_country[idx]
	_clubs = _world.clubs_in_league(league.id)
	_selected_club_id = ""
	_rebuild_club_list()
	_refresh_club_info()
	_refresh_start()


func _rebuild_club_list() -> void:
	for c in _club_list.get_children():
		c.queue_free()
	if _club_count_label != null:
		var club_n := _clubs.size()
		if club_n == 1:
			_club_count_label.text = I18N.tr2("1 club", "1 kulüp")
		else:
			_club_count_label.text = I18N.tr2("%d clubs", "%d kulüp") % club_n

	if _clubs.is_empty():
		var empty := UI.panel(UI.PANEL, 14, 18, UI.OUTLINE)
		_club_list.add_child(empty)
		var ev := UI.vbox(6)
		empty.add_child(ev)
		ev.add_child(UI.wrapped_label(I18N.tr2("No clubs available for this league.", "Bu ligde uygun kulüp yok."), 15, UI.MUTED))
		ev.add_child(UI.wrapped_label(I18N.tr2("Choose a different country or league.", "Farklı bir ülke veya lig seç."), 13, UI.MUTED))
		return

	for club in _clubs:
		var selected: bool = club.id == _selected_club_id
		var card := UI.panel(UI.SURFACE2 if selected else UI.PANEL, 10, 12, UI.PRIMARY if selected else UI.OUTLINE)
		var h := UI.hbox(12)
		card.add_child(h)
		var swatch := ColorRect.new()
		swatch.color = UI.hex_color(club.primary_color)
		swatch.custom_minimum_size = Vector2(8, 46)
		h.add_child(swatch)

		var v := UI.vbox(4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)

		var name_row := UI.hbox(8)
		v.add_child(name_row)
		var name_lbl := UI.label(club.name, 17, UI.TEXT, true)
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_row.add_child(name_lbl)
		if selected:
			name_row.add_child(_badge(I18N.tr2("SELECTED", "SEÇİLDİ"), UI.GOLD))

		var meta := UI.label("%s  |  %s %d" % [club.city, I18N.tr2("Rep", "İtibar"), club.reputation], 13, UI.MUTED)
		meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(meta)
		var detail := UI.label("%s  |  %s" % [UI.money(club.budget), club.formation], 12, UI.MUTED)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(detail)

		var right_box := UI.vbox(2)
		right_box.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(right_box)
		var rep_lbl := UI.label(_stars(club.reputation), 15, UI.PRIMARY)
		rep_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right_box.add_child(rep_lbl)
		var rep_num := UI.label(str(club.reputation), 12, UI.MUTED)
		rep_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right_box.add_child(rep_num)

		var btn := Button.new()
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card.add_child(btn)
		btn.pressed.connect(Callable(self, "_on_club_selected").bind(club.id))
		_club_list.add_child(card)


func _on_club_selected(club_id: String) -> void:
	_selected_club_id = club_id
	_rebuild_club_list()
	_refresh_club_info()
	_refresh_start()


func _refresh_club_info() -> void:
	for c in _club_info.get_children():
		c.queue_free()
	if _selected_club_id == "" or not _world.clubs.has(_selected_club_id):
		_club_info.add_child(UI.label(I18N.tr2("No club selected", "Kulüp seçilmedi"), 20, UI.TEXT, true))
		_club_info.add_child(UI.wrapped_label(I18N.tr2("Pick a club from the list to preview its reputation, finances, and squad.", "İtibarını, finansını ve kadrosunu görmek için listeden bir kulüp seç."), 15, UI.MUTED))
		_club_info.add_child(UI.divider())
		_club_info.add_child(UI.wrapped_label(I18N.tr2("Tip: Higher reputation clubs usually have stronger squads but tougher expectations.", "İpucu: İtibarı yüksek kulüplerin kadroları genelde daha güçlüdür ama beklentiler de daha yüksektir."), 13, UI.MUTED))
		return

	var club = _world.clubs[_selected_club_id]
	var league = _world.leagues.get(club.league_id, null)
	var league_name := str(league.name) if league != null else str(club.league_id)
	var league_tier := int(league.tier) if league != null else 0

	var top := UI.hbox(10)
	_club_info.add_child(top)
	var swatch := ColorRect.new()
	swatch.color = UI.hex_color(club.primary_color)
	swatch.custom_minimum_size = Vector2(10, 44)
	top.add_child(swatch)
	var title_box := UI.vbox(2)
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_box)
	var name_lbl := UI.label(club.name, 24, UI.TEXT, true)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(name_lbl)
	title_box.add_child(UI.wrapped_label("%s  |  %s" % [club.city, club.country], 14, UI.MUTED))

	var badge_row := UI.hbox(8)
	_club_info.add_child(badge_row)
	badge_row.add_child(_badge(_stars(club.reputation), UI.GOLD))
	if league_tier > 0:
		badge_row.add_child(_badge(I18N.tr2("Tier %d", "Kademe %d") % league_tier, Color("5BA3E6")))

	_club_info.add_child(UI.wrapped_label(I18N.tr2("You will take charge of %s in %s.", "%s kulübünün başına %s liginde geçeceksin.") % [club.name, league_name], 14, UI.MUTED))
	_club_info.add_child(UI.divider())

	_club_info.add_child(UI.label(I18N.tr2("COMPETITION", "MÜSABAKA"), 13, UI.MUTED, true))
	_club_info.add_child(_info_row(I18N.t("League"), league_name))
	_club_info.add_child(_info_row(I18N.tr2("Country", "Ülke"), str(club.country)))
	_club_info.add_child(_info_row(I18N.t("Reputation"), "%d / 100  (%s)" % [club.reputation, _rep_label(club.reputation)]))

	_club_info.add_child(UI.divider())
	_club_info.add_child(UI.label(I18N.tr2("FACILITIES & FINANCES", "TESİSLER & FİNANS"), 13, UI.MUTED, true))
	_club_info.add_child(_info_row(I18N.t("Stadium"), "%s" % club.stadium_name))
	_club_info.add_child(_info_row(I18N.t("Capacity"), _format_number(int(club.stadium_capacity))))
	_club_info.add_child(_info_row(I18N.t("Transfer budget"), UI.money(club.budget)))
	_club_info.add_child(_info_row(I18N.t("Wage budget"), UI.money(club.wage_budget) + " / " + I18N.tr2("week", "hafta")))

	_club_info.add_child(UI.divider())
	_club_info.add_child(UI.label(I18N.t("SQUAD"), 13, UI.MUTED, true))
	_club_info.add_child(_info_row(I18N.tr2("Squad size", "Kadro boyutu"), I18N.tr2("%d players", "%d oyuncu") % club.player_ids.size()))
	_club_info.add_child(_info_row(I18N.t("Formation"), str(club.formation)))
	var best = null
	for pid in club.player_ids:
		var p = _world.players[pid]
		if best == null or p.overall > best.overall:
			best = p
	if best != null:
		_club_info.add_child(_info_row(I18N.t("Star player"), "%s  (%s, %s %d)" % [best.full_name(), best.position, I18N.tr2("OVR", "GÜÇ"), best.overall]))


func _info_row(key: String, value: String) -> HBoxContainer:
	var h := UI.hbox(8)
	var k := UI.label(key, 14, UI.MUTED)
	k.custom_minimum_size = Vector2(130, 0)
	h.add_child(k)
	var v := UI.label(value, 14, UI.TEXT)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(v)
	return h


func _stars(rep: int) -> String:
	var n := clampi(int(round(float(rep) / 20.0)), 1, 5)
	return "*".repeat(n) + "-".repeat(5 - n)


func _rep_label(rep: int) -> String:
	if rep >= 85:
		return I18N.tr2("Elite", "Elit")
	if rep >= 70:
		return I18N.tr2("Renowned", "Ünlü")
	if rep >= 55:
		return I18N.tr2("Respected", "Saygın")
	if rep >= 40:
		return I18N.tr2("Growing", "Yükselen")
	return I18N.tr2("Modest", "Mütevazı")


func _format_number(value: int) -> String:
	var text := str(abs(value))
	var out := ""
	while text.length() > 3:
		out = ",%s%s" % [text.substr(text.length() - 3, 3), out]
		text = text.substr(0, text.length() - 3)
	out = text + out
	if value < 0:
		out = "-" + out
	return out


func _badge(text: String, color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color.r, color.g, color.b, 0.14)
	style.border_color = Color(color.r, color.g, color.b, 0.45)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	panel.add_theme_stylebox_override("panel", style)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", color)
	lbl.uppercase = true
	panel.add_child(lbl)
	return panel


func _refresh_start() -> void:
	if _world == null or _name_edit == null or _start_btn == null:
		return
	var has_name: bool = not _name_edit.text.strip_edges().is_empty()
	var has_club: bool = _selected_club_id != "" and _world.clubs.has(_selected_club_id)
	_start_btn.disabled = not (has_name and has_club)

	if _selection_summary != null:
		if has_club:
			var club = _world.clubs[_selected_club_id]
			var league = _world.leagues.get(club.league_id, null)
			var league_name := str(league.name) if league != null else ""
			if league_name != "":
				_selection_summary.text = I18N.tr2("Selected: %s (%s)", "Seçilen: %s (%s)") % [club.name, league_name]
			else:
				_selection_summary.text = I18N.tr2("Selected: %s", "Seçilen: %s") % club.name
			_selection_summary.add_theme_color_override("font_color", UI.TEXT)
		else:
			_selection_summary.text = I18N.t("Select a club to continue.")
			_selection_summary.add_theme_color_override("font_color", UI.MUTED)

	if _start_hint != null:
		if not has_name and not has_club:
			_start_hint.text = I18N.tr2("Enter your manager name and choose a club to start.", "Adını gir ve başlamak için bir kulüp seç.")
			_start_hint.add_theme_color_override("font_color", UI.MUTED)
		elif not has_name:
			_start_hint.text = I18N.tr2("Enter your manager name to continue.", "Devam etmek için adını gir.")
			_start_hint.add_theme_color_override("font_color", Color("E6A23C"))
		elif not has_club:
			_start_hint.text = I18N.tr2("Choose a club from the list to continue.", "Devam etmek için listeden bir kulüp seç.")
			_start_hint.add_theme_color_override("font_color", Color("E6A23C"))
		else:
			_start_hint.text = I18N.tr2("Ready! You can start your career now.", "Hazır! Kariyerine şimdi başlayabilirsin.")
			_start_hint.add_theme_color_override("font_color", Color("53B36A"))


func _on_start() -> void:
	if _start_btn == null or _start_btn.disabled:
		return
	if _app == null or _world == null:
		return
	_app.start_new_career(_name_edit.text.strip_edges(), _selected_club_id)


func _show_missing_world_state() -> void:
	var backdrop = PitchBackdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(center)

	var panel := UI.panel(UI.PANEL, 20, 24, UI.OUTLINE)
	panel.custom_minimum_size = Vector2(420, 0)
	center.add_child(panel)

	var box := UI.vbox(12)
	panel.add_child(box)
	box.add_child(UI.label(I18N.t("NEW CAREER"), 24, UI.PRIMARY, true))
	box.add_child(UI.wrapped_label(I18N.tr2("World data is not available right now.", "Dünya verisi şu anda kullanılamıyor."), 16, UI.TEXT))
	box.add_child(UI.wrapped_label(I18N.tr2("Please go back to the main menu and try again.", "Lütfen ana menüye dönüp tekrar dene."), 14, UI.MUTED))
	if _app != null and _app.has_method("show_menu"):
		box.add_child(UI.button(I18N.t("BACK"), Callable(self, "_on_back"), true, 44))


func _on_back() -> void:
	if _app == null:
		return
	_app.show_menu()
