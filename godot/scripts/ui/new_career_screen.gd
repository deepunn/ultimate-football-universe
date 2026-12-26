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
var _start_btn: Button
var _selected_club_id := ""
var _leagues_for_country: Array = []
var _clubs: Array = []


func build(app) -> Control:
	_app = app
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return self


func _ready() -> void:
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
	margin.add_theme_constant_override("margin_top", 16 if narrow else 24)
	margin.add_theme_constant_override("margin_bottom", 16 if narrow else 24)
	add_child(margin)

	var outer := ScrollContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(outer)

	var root := UI.vbox(16)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(root)

	var header := UI.hbox(12)
	root.add_child(header)
	header.add_child(UI.button(I18N.t("BACK"), Callable(self, "_on_back"), false, 44))
	var title := UI.label(I18N.t("NEW CAREER"), 26 if narrow else 30, UI.GOLD, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	if not narrow:
		header.add_child(UI.spacer())
		var src_label := "Real-world database" if _world.source == "real" else "Fictional world"
		header.add_child(UI.label("%s  |  Seed %d" % [src_label, int(_world.seed_value)], 14, UI.MUTED))

	var body: BoxContainer = UI.vbox(16) if narrow else UI.hbox(20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	# Left/top: manager identity + choices
	var left := UI.vbox(12)
	left.custom_minimum_size = Vector2(0 if narrow else 360, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)

	var id_card := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	left.add_child(id_card)
	var id_box := UI.vbox(8)
	id_card.add_child(id_box)
	id_box.add_child(UI.label(I18N.t("MANAGER"), 13, UI.MUTED, true))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = I18N.t("Your name")
	_name_edit.custom_minimum_size = Vector2(0, 48)
	_name_edit.add_theme_font_size_override("font_size", 18)
	_name_edit.text_changed.connect(func(_t): _refresh_start())
	id_box.add_child(_name_edit)

	id_box.add_child(UI.label(I18N.t("COUNTRY"), 13, UI.MUTED, true))
	_country_opt = OptionButton.new()
	_country_opt.custom_minimum_size = Vector2(0, 46)
	_country_opt.add_theme_font_size_override("font_size", 16)
	_country_opt.item_selected.connect(Callable(self, "_on_country_selected"))
	id_box.add_child(_country_opt)

	id_box.add_child(UI.label(I18N.t("LEAGUE"), 13, UI.MUTED, true))
	_league_opt = OptionButton.new()
	_league_opt.custom_minimum_size = Vector2(0, 46)
	_league_opt.add_theme_font_size_override("font_size", 16)
	_league_opt.item_selected.connect(Callable(self, "_on_league_selected"))
	id_box.add_child(_league_opt)

	var start_panel := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
	left.add_child(start_panel)
	var sp := UI.vbox(8)
	start_panel.add_child(sp)
	_start_btn = UI.button(I18N.t("START CAREER"), Callable(self, "_on_start"), true, 56)
	_start_btn.disabled = true
	sp.add_child(_start_btn)
	sp.add_child(UI.label(I18N.t("Everything is generated offline from a seed."), 13, UI.MUTED))

	# Middle: club list
	var mid := UI.vbox(8)
	mid.custom_minimum_size = Vector2(0 if narrow else 360, 260 if narrow else 0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(mid)
	mid.add_child(UI.label(I18N.t("CHOOSE YOUR CLUB"), 13, UI.MUTED, true))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 260 if narrow else 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid.add_child(scroll)
	_club_list = UI.vbox(8)
	_club_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_club_list)

	# Right/bottom: club details
	var right := UI.vbox(8)
	right.custom_minimum_size = Vector2(0 if narrow else 300, 0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(UI.label(I18N.t("CLUB PROFILE"), 13, UI.MUTED, true))
	var info_panel := UI.panel(UI.SURFACE, 14, 18, UI.OUTLINE)
	info_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(info_panel)
	_club_info = UI.vbox(10)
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


func _on_country_selected(idx: int) -> void:
	_leagues_for_country.clear()
	_league_opt.clear()
	var code: String = _world.countries[idx]["code"]
	for lid in _world.league_order:
		var l = _world.leagues[lid]
		if l.country_code == code:
			_leagues_for_country.append(l)
			_league_opt.add_item("%s  (Tier %d)" % [l.name, l.tier])
	if _league_opt.item_count > 0:
		_league_opt.select(0)
		_on_league_selected(0)


func _on_league_selected(idx: int) -> void:
	if idx < 0 or idx >= _leagues_for_country.size():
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
	for club in _clubs:
		var selected: bool = club.id == _selected_club_id
		var card := UI.panel(UI.SURFACE2 if selected else UI.SURFACE, 10, 12, UI.GOLD if selected else UI.OUTLINE)
		var h := UI.hbox(12)
		card.add_child(h)
		var swatch := ColorRect.new()
		swatch.color = UI.hex_color(club.primary_color)
		swatch.custom_minimum_size = Vector2(8, 40)
		h.add_child(swatch)
		var v := UI.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		var name_lbl := UI.label(club.name, 17, UI.TEXT, true)
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(name_lbl)
		var meta := UI.label("%s  |  Rep %d" % [club.city, club.reputation], 13, UI.MUTED)
		meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(meta)
		var rep_lbl := UI.label(_stars(club.reputation), 15, UI.GOLD)
		h.add_child(rep_lbl)
		var btn := Button.new()
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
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
	if _selected_club_id == "":
		_club_info.add_child(UI.wrapped_label(I18N.t("Select a club from the list to see its profile."), 15, UI.MUTED))
		return
	var club = _world.clubs[_selected_club_id]
	var name_lbl := UI.label(club.name, 24, UI.TEXT, true)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_club_info.add_child(name_lbl)
	_club_info.add_child(UI.wrapped_label("%s  |  %s" % [club.city, club.country], 14, UI.MUTED))
	_club_info.add_child(UI.divider())
	_club_info.add_child(_info_row(I18N.t("League"), _world.leagues[club.league_id].name))
	_club_info.add_child(_info_row(I18N.t("Reputation"), "%d / 100" % club.reputation))
	_club_info.add_child(_info_row(I18N.t("Stadium"), "%s" % club.stadium_name))
	_club_info.add_child(_info_row(I18N.t("Capacity"), "%d" % club.stadium_capacity))
	_club_info.add_child(_info_row(I18N.t("Transfer budget"), UI.money(club.budget)))
	_club_info.add_child(_info_row(I18N.t("Wage budget"), UI.money(club.wage_budget) + " / week"))
	_club_info.add_child(_info_row(I18N.t("Formation"), club.formation))
	_club_info.add_child(UI.divider())
	_club_info.add_child(UI.label(I18N.t("Squad (%d players)") % club.player_ids.size(), 13, UI.MUTED, true))
	var best = null
	for pid in club.player_ids:
		var p = _world.players[pid]
		if best == null or p.overall > best.overall:
			best = p
	if best != null:
		_club_info.add_child(_info_row(I18N.t("Star player"), "%s  (%s, %d)" % [best.full_name(), best.position, best.overall]))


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


func _refresh_start() -> void:
	_start_btn.disabled = _name_edit.text.strip_edges().is_empty() or _selected_club_id == ""


func _on_start() -> void:
	if _start_btn.disabled:
		return
	_app.start_new_career(_name_edit.text.strip_edges(), _selected_club_id)


func _on_back() -> void:
	_app.show_menu()
