extends Control
## Career shell: top bar, side navigation and the Dashboard / Squad / Table tabs.

const UI = preload("res://scripts/ui/ui.gd")
const I18N = preload("res://scripts/ui/i18n.gd")
const MatchEngine = preload("res://scripts/sim/match_engine.gd")
const Transfers = preload("res://scripts/core/transfers.gd")
const Loans = preload("res://scripts/core/loans.gd")
const FreeAgents = preload("res://scripts/core/free_agents.gd")
const ClubData = preload("res://scripts/data/club.gd")
const PlayerData = preload("res://scripts/data/player.gd")
const Scouting = preload("res://scripts/core/scouting.gd")
const Youth = preload("res://scripts/core/youth.gd")
const Media = preload("res://scripts/core/media.gd")
const Boardroom = preload("res://scripts/core/boardroom.gd")
const Talks = preload("res://scripts/core/talks.gd")
const Cup = preload("res://scripts/core/cup.gd")
const Continental = preload("res://scripts/core/continental.gd")
const DbEditor = preload("res://scripts/core/db_editor.gd")
const ModManager = preload("res://scripts/core/mod_manager.gd")
const Medical = preload("res://scripts/core/medical.gd")
const ClubHistory = preload("res://scripts/core/club_history.gd")
const StatsHistory = preload("res://scripts/core/stats_history.gd")
const ClubManagement = preload("res://scripts/core/club_management.gd")
const Staff = preload("res://scripts/core/staff.gd")
const Instructions = preload("res://scripts/core/instructions.gd")
const PlayerRealism = preload("res://scripts/core/player_realism.gd")
const YouthCompetitions = preload("res://scripts/core/youth_competitions.gd")
const Fans = preload("res://scripts/core/fans.gd")
const StadiumCommercial = preload("res://scripts/core/stadium_commercial.gd")
const PartnerClubs = preload("res://scripts/core/partner_clubs.gd")
const SpecialEvents = preload("res://scripts/core/special_events.gd")
const Responsive = preload("res://scripts/ui/responsive.gd")
const ClubCrest = preload("res://scripts/ui/club_crest.gd")

var _app
var _career
var _content: VBoxContainer
var _tab := "dashboard"
var _nav_buttons := {}
var _continue_btn: Button
var _status_lbl: Label
var _toast: Label
var _toast_time := 0.0
var _pos_filter := "ALL"
var _sort_mode := 0
var _affordable_only := false
var _transfer_notice := ""
var _bid_player_id := ""
var _bid_fee := 0
var _bid_wage := 0
var _bid_notice := ""
var _press_picks := []
var _press_picks_round := -2
var _media_notice := ""
var _board_notice := ""
var _staff_notice := ""
var _player_notice := ""
var _player_notice_pid := ""
var _current_player_id := ""
var _sidebar_panel: PanelContainer
var _pad: MarginContainer
var _nav_toggle: Button
var _layout_mode := "wide"
var _editor_section := "players"
var _editor_search := ""
var _editor_selected := ""
var _editor_notice := ""
var _editor_fields := {}
var _mods_notice := ""
var _club_notice := ""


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
	var top_stack := UI.vbox(8)
	top_panel.add_child(top_stack)

	var top := UI.hbox(12)
	top_stack.add_child(top)
	var club = _career.current_club()
	var swatch := ColorRect.new()
	swatch.color = UI.hex_color(club.primary_color)
	swatch.custom_minimum_size = Vector2(5, 44)
	top.add_child(swatch)
	var logo_added := false
	var logo_tex = UI.club_logo_tex(club.id)
	if logo_tex == null and _career.mod_logos.has(club.id):
		logo_tex = _load_logo(str(_career.mod_logos[club.id]))
	if logo_tex != null:
		var logo := TextureRect.new()
		logo.texture = logo_tex
		logo.custom_minimum_size = Vector2(44, 44)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top.add_child(logo)
		logo_added = true
	if not logo_added:
		var crest = ClubCrest.new().setup(club)
		crest.custom_minimum_size = Vector2(36, 42)
		crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(crest)
	var title_box := UI.vbox(0)
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_box)
	title_box.add_child(UI.label(club.name, 22, UI.TEXT, true))
	var country_code := ""
	for ctry in _career.world.countries:
		if str(ctry.get("code", "")) == str(_career.current_league().country_code):
			country_code = str(ctry.get("code", ""))
			break
	var sub_row := UI.hbox(6)
	title_box.add_child(sub_row)
	var cflag := UI.flag_tex(country_code)
	if cflag != null:
		var fi := TextureRect.new()
		fi.texture = cflag
		fi.custom_minimum_size = Vector2(20, 14)
		fi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sub_row.add_child(fi)
	sub_row.add_child(UI.label("%s  ·  %s" % [_career.current_league().name, _career.manager_name], 13, UI.MUTED))
	_toast = UI.label("", 13, UI.GREEN_LIGHT)
	_toast.size_flags_horizontal = Control.SIZE_SHRINK_END
	top.add_child(_toast)
	_nav_toggle = UI.small_button(I18N.tr2("SECTIONS", "BÖLÜMLER"), Callable(self, "_on_toggle_nav"))
	top.add_child(_nav_toggle)

	var meta_row := HFlowContainer.new()
	meta_row.add_theme_constant_override("h_separation", 14)
	meta_row.add_theme_constant_override("v_separation", 8)
	meta_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_stack.add_child(meta_row)
	var date_box := UI.vbox(0)
	date_box.custom_minimum_size = Vector2(150, 0)
	meta_row.add_child(date_box)
	date_box.add_child(UI.label(_career.date_string(), 15, UI.TEXT, true))
	date_box.add_child(UI.label("%s %s" % [I18N.tr2("Season", "Sezon"), _career.season_label()], 12, UI.MUTED))
	var money_box := UI.vbox(0)
	money_box.custom_minimum_size = Vector2(150, 0)
	meta_row.add_child(money_box)
	money_box.add_child(UI.label("%s %s" % [I18N.tr2("Budget", "Bütçe"), UI.money(club.budget)], 15, UI.GOLD, true))
	money_box.add_child(UI.label("%s %s" % [I18N.tr2("Bank", "Kasa"), UI.money(int(_career.personal.get("bank", 0)))], 12, UI.MUTED))
	var rep_box := UI.vbox(0)
	rep_box.custom_minimum_size = Vector2(140, 0)
	meta_row.add_child(rep_box)
	rep_box.add_child(UI.label("%s %d" % [I18N.tr2("Reputation", "İtibar"), int(_career.manager_reputation)], 15, UI.TEXT, true))
	rep_box.add_child(UI.label(I18N.tr2("Manager profile", "Teknik direktör profili"), 12, UI.MUTED))
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 6)
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(actions)
	actions.add_child(UI.small_button(I18N.tr2("Inbox", "Gelen Kutusu"), Callable(self, "_on_phone")))
	actions.add_child(UI.small_button(I18N.t("SAVE"), Callable(self, "_on_save")))
	actions.add_child(UI.small_button(I18N.t("MAIN MENU"), Callable(self, "_on_menu")))

	# ---------- Body ----------
	var body := UI.hbox(0)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var nav_panel := UI.panel(UI.SURFACE, 0, 14)
	nav_panel.custom_minimum_size = Vector2(230, 0)
	body.add_child(nav_panel)
	_sidebar_panel = nav_panel
	var nav := UI.vbox(4)
	nav_panel.add_child(nav)
	nav.add_child(UI.label(I18N.tr2("CLUB HUB", "KULÜP MERKEZİ"), 12, UI.MUTED, true))
	_add_nav(nav, "dashboard", "Dashboard")
	_add_nav(nav, "squad", "Squad")
	_add_nav(nav, "tactics", "Tactics")
	_add_nav(nav, "transfers", "Transfers")
	_add_nav(nav, "youth", "Youth Academy")
	_add_nav(nav, "training", "Training")
	_add_nav(nav, "finances", "Finances")
	_add_nav(nav, "boardroom", "Boardroom")
	_add_nav(nav, "commercial", "Club & Fans")
	_add_nav(nav, "staff", "Staff")
	_add_nav(nav, "table", "League Table")
	_add_nav(nav, "media", "Media & Press")
	_add_nav(nav, "analytics", "Match Analytics")
	_add_nav(nav, "editor", "Database Editor")
	_add_nav(nav, "personal_life", "Personal Life")
	nav.add_child(UI.divider())
	nav.add_child(UI.label(I18N.tr2("NEXT ACTION", "SIRADAKİ AKSİYON"), 11, UI.MUTED, true))
	_status_lbl = UI.wrapped_label("", 13, UI.TEXT)
	nav.add_child(_status_lbl)
	nav.add_child(UI.spacer())
	_continue_btn = UI.button(I18N.t("CONTINUE"), Callable(self, "_on_continue"), true, 54)
	nav.add_child(_continue_btn)
	var adv_btn := UI.button(I18N.t("ADVANCE DAY"), Callable(self, "_on_advance_day"), false, 42)
	nav.add_child(adv_btn)
	nav.add_child(UI.label(I18N.tr2("Offline career  ·  Autosaves after matches", "Çevrimdışı kariyer  ·  Maç sonrası otomatik kayıt"), 11, UI.MUTED))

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
	_pad = pad
	_content = UI.vbox(14)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(_content)

	_refresh_nav()
	_show_tab("dashboard")
	_apply_layout(get_viewport_rect().size.x)


func _apply_layout(width: float) -> void:
	## Phone-width pass: margins shrink, the sidebar narrows and collapses
	## behind the NAV button on phones.
	_layout_mode = Responsive.mode_for(width)
	if _sidebar_panel != null:
		_sidebar_panel.custom_minimum_size = Vector2(Responsive.sidebar_width(width), 0)
		_sidebar_panel.visible = _layout_mode != "phone"
	if _nav_toggle != null:
		_nav_toggle.visible = _layout_mode != "wide"
	if _pad != null:
		var m: int = Responsive.content_margin(width)
		_pad.add_theme_constant_override("margin_left", m)
		_pad.add_theme_constant_override("margin_right", m)


func _on_toggle_nav() -> void:
	if _sidebar_panel != null:
		_sidebar_panel.visible = not _sidebar_panel.visible


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.text = ""


func _add_nav(nav: VBoxContainer, key: String, text: String) -> void:
	var label_text := I18N.t(text.to_upper()) if I18N.lang == "tr" else text
	var b := UI.button(label_text, Callable(self, "_show_tab").bind(key), false, 40)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nav.add_child(b)
	_nav_buttons[key] = b


func _refresh_sidebar() -> void:
	_refresh_nav()


func _refresh_nav() -> void:
	for key in _nav_buttons.keys():
		var b: Button = _nav_buttons[key]
		b.add_theme_color_override("font_color", UI.GOLD if key == _tab else UI.TEXT)
		b.add_theme_color_override("font_hover_color", UI.GOLD if key == _tab else UI.TEXT)
	if _career.season_over():
		var pos: int = _career.user_position()
		_status_lbl.text = I18N.tr2("Season complete  ·  finished %s" % _ordinal(pos), "Sezon tamamlandı  ·  bitiriş %s" % _ordinal(pos))
		_continue_btn.text = I18N.tr2("START NEW SEASON", "YENİ SEZONA BAŞLA")
		_continue_btn.disabled = false
	else:
		var fx = _career.next_match()
		if fx == null or not (fx is Dictionary) or fx.is_empty():
			_status_lbl.text = I18N.tr2("No fixtures scheduled.", "Planlanmış fikstür yok.")
			_continue_btn.text = I18N.tr2("NO FIXTURE", "FİKSTÜR YOK")
			_continue_btn.disabled = true
		else:
			var home = fx.get("home", null)
			var away = fx.get("away", null)
			if home == null or away == null:
				_status_lbl.text = I18N.tr2("Next fixture is unavailable.", "Sıradaki fikstür kullanılamıyor.")
				_continue_btn.text = I18N.tr2("NO FIXTURE", "FİKSTÜR YOK")
				_continue_btn.disabled = true
			else:
				var comp: String = str(_career.current_league().name)
				var kind: String = str(fx.get("kind", "league"))
				if kind == "cup":
					comp = I18N.tr2("Cup", "Kupa")
				elif kind == "continental":
					comp = str(Continental.user_comp_name(_career))
				var home_id := str(home.id)
				var is_home := home_id == str(_career.club_id)
				var venue := I18N.tr2("Home", "İç saha") if is_home else I18N.tr2("Away", "Deplasman")
				var opp_obj = away if is_home else home
				var opp = str(opp_obj.short_name) if opp_obj != null else "-"
				var round_num := int(fx.get("round", 0)) + 1
				if kind == "league":
					_status_lbl.text = I18N.tr2("Next: %s (%s)  ·  %s  ·  Round %d" % [opp, venue, comp, round_num], "Sıradaki: %s (%s)  ·  %s  ·  Hafta %d" % [opp, venue, comp, round_num])
				else:
					_status_lbl.text = I18N.tr2("Next: %s (%s)  ·  %s" % [opp, venue, comp], "Sıradaki: %s (%s)  ·  %s" % [opp, venue, comp])
				_continue_btn.text = I18N.tr2("PLAY NEXT MATCH", "SONRAKİ MAÇI OYNA")
				_continue_btn.disabled = false


func _show_tab(key: String) -> void:
	if _tab != key:
		_player_notice = ""
		_player_notice_pid = ""
		_transfer_notice = ""
		if key != "boardroom" and _tab == "boardroom":
			_board_notice = ""
		if key != "staff" and _tab == "staff":
			_staff_notice = ""
		if key != "commercial" and _tab == "commercial":
			_club_notice = ""
	_tab = key
	_refresh_nav()
	if _layout_mode == "phone" and _sidebar_panel != null:
		_sidebar_panel.visible = false
	for c in _content.get_children():
		c.queue_free()
	match key:
		"squad":
			_build_squad()
		"tactics":
			_build_tactics()
		"transfers":
			_build_transfers()
		"youth":
			_build_youth()
		"training":
			_build_training()
		"finances":
			_build_finances()
		"boardroom":
			_build_board()
		"commercial":
			_build_commercial()
		"staff":
			_build_staff()
		"table":
			_build_table()
		"media":
			_build_media()
		"analytics":
			_build_analytics()
		"editor":
			_build_editor()
		"personal_life":
			_build_personal_life()
		_:
			_build_dashboard()


func _on_continue() -> void:
	if _career.season_over():
		_app.start_next_season()
		return
	var fx = _career.next_match()
	if fx == null or not (fx is Dictionary) or fx.is_empty():
		_toast.text = I18N.tr2("No fixtures scheduled.", "Planlanmış fikstür yok.")
		_toast.add_theme_color_override("font_color", UI.GOLD)
		_toast_time = 2.0
		_refresh_nav()
		return
	_app.play_next_match()


func _on_advance_day() -> void:
	if _career.season_over():
		_toast.text = I18N.tr2("Season over - continue to next season.", "Sezon bitti - yeni sezona devam et.")
		_toast.add_theme_color_override("font_color", UI.GOLD)
		_toast_time = 2.0
		return
	_career.advance_calendar_days(1)
	_toast.text = I18N.tr2("Day advanced: %s" % _career.date_string(), "Gün ilerletildi: %s" % _career.date_string())
	_toast.add_theme_color_override("font_color", UI.TEXT)
	_toast_time = 1.5
	_refresh_nav()
	_show_tab(_tab)


func _on_save() -> void:
	var ok: bool = _app.save_career(1)
	_toast.text = I18N.tr2("Saved", "Kaydedildi") if ok else I18N.tr2("Save failed", "Kayıt başarısız")
	_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT if ok else UI.RED)
	_toast_time = 2.5


func _on_menu() -> void:
	_app.show_menu()


func _on_phone() -> void:
	_app.show_phone()


func _ordinal(n: int) -> String:
	if n <= 0:
		return "-"
	if I18N.lang == "tr":
		return "%d." % n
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
	var board_exp: Dictionary = Media.board_expectation(_career)
	var press_can: Dictionary = Media.can_hold(_career)
	var table = _career.league_table()
	var pos: int = _career.user_position()

	# Next match / season state card
	var hero := UI.panel(UI.PANEL, 14, 20, UI.OUTLINE)
	_content.add_child(hero)
	var hero_v := UI.vbox(10)
	hero.add_child(hero_v)
	var hero_top := HFlowContainer.new()
	hero_top.add_theme_constant_override("h_separation", 10)
	hero_top.add_theme_constant_override("v_separation", 4)
	hero_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_v.add_child(hero_top)
	hero_top.add_child(UI.label(I18N.tr2("MATCH CENTER", "MAÇ MERKEZİ"), 12, UI.PRIMARY_MUTED, true))
	hero_top.add_child(UI.label("·", 12, UI.TEXT_MUTED))
	hero_top.add_child(UI.label("%s  ·  %s %s" % [_career.date_string(), I18N.tr2("Season", "Sezon"), _career.season_label()], 12, UI.TEXT_MUTED, false))

	if _career.season_over():
		hero_v.add_child(UI.label(I18N.tr2("SEASON COMPLETE", "SEZON TAMAMLANDI"), 13, UI.TEXT_MUTED, true))
		hero_v.add_child(UI.label("%s %s %s" % [club.name, I18N.tr2("finished", "sıralaması"), _ordinal(pos)], 28, UI.TEXT, true))
		hero_v.add_child(UI.label("%s  ·  %s" % [_career.current_league().name, _form_summary()], 14, UI.TEXT_MUTED))
		hero_v.add_child(UI.wrapped_label(I18N.tr2("Review the final table, settle the board review, then start the new season.", "Son puan durumunu incele, yönetim değerlendirmesini gör ve yeni sezona başla."), 15, UI.TEXT_MUTED))
		var season_actions := HFlowContainer.new()
		season_actions.add_theme_constant_override("h_separation", 10)
		season_actions.add_theme_constant_override("v_separation", 8)
		hero_v.add_child(season_actions)
		season_actions.add_child(UI.button(I18N.tr2("START NEW SEASON", "YENİ SEZONA BAŞLA"), Callable(self, "_on_continue"), true, 52))
		season_actions.add_child(UI.button(I18N.tr2("VIEW TABLE", "PUAN DURUMU"), Callable(self, "_show_tab").bind("table"), false, 44))
		season_actions.add_child(UI.button(I18N.tr2("BOARD REVIEW", "YÖNETİM RAPORU"), Callable(self, "_show_tab").bind("boardroom"), false, 44))
	else:
		var fx = _career.next_match()
		var home = null
		var away = null
		if fx != null and fx is Dictionary and not fx.is_empty():
			home = fx.get("home", null)
			away = fx.get("away", null)
		if fx == null or not (fx is Dictionary) or fx.is_empty() or home == null or away == null:
			hero_v.add_child(UI.label(I18N.tr2("No fixtures scheduled", "Planlanmış fikstür yok"), 24, UI.TEXT, true))
			hero_v.add_child(UI.wrapped_label(I18N.tr2("The calendar is clear. Use the time to check your squad, training and transfer plans.", "Takvim boş. Bu zamanı kadronu, antrenmanı ve transfer planlarını kontrol etmek için kullan."), 14, UI.MUTED))
		else:
			var comp_name: String = str(_career.current_league().name)
			var round_num := int(fx.get("round", 0)) + 1
			var round_text: String = I18N.tr2("Round %d" % round_num, "Hafta %d" % round_num)
			var kind: String = str(fx.get("kind", "league"))
			if kind == "cup":
				comp_name = str(_career.cup.get("name", "National Cup"))
				round_text = I18N.tr2("Cup round %d" % round_num, "Kupa turu %d" % round_num)
			elif kind == "continental":
				comp_name = Continental.user_comp_name(_career)
				round_text = I18N.tr2("Matchday %d" % round_num, "Maç günü %d" % round_num)

			var is_home := str(home.id) == str(_career.club_id)
			var venue_text := I18N.tr2("Home", "İç saha") if is_home else I18N.tr2("Away", "Deplasman")
			var opp = away if is_home else home
			var opp_pos := _position_label(str(opp.id))

			var context := HFlowContainer.new()
			context.add_theme_constant_override("h_separation", 8)
			context.add_theme_constant_override("v_separation", 6)
			hero_v.add_child(context)
			context.add_child(_pill_label(comp_name, UI.PRIMARY))
			context.add_child(_pill_label(round_text, UI.TEXT))
			context.add_child(_pill_label(venue_text, UI.GREEN_LIGHT if is_home else UI.TEXT_MUTED))

			var name_font := 28 if _layout_mode != "phone" else 20
			var crest_size := Vector2(42, 46) if _layout_mode != "phone" else Vector2(34, 38)
			var matchup := UI.hbox(10)
			hero_v.add_child(matchup)
			var home_lbl := UI.label(str(home.name), name_font, UI.TEXT, true)
			home_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			home_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			home_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			home_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			matchup.add_child(home_lbl)
			var home_crest = ClubCrest.new().setup(home)
			home_crest.custom_minimum_size = crest_size
			home_crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			matchup.add_child(home_crest)
			var vs_lbl := UI.label("VS", 16, UI.PRIMARY, true)
			vs_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			matchup.add_child(vs_lbl)
			var away_crest = ClubCrest.new().setup(away)
			away_crest.custom_minimum_size = crest_size
			away_crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			matchup.add_child(away_crest)
			var away_lbl := UI.label(str(away.name), name_font, UI.TEXT, true)
			away_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			away_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			away_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			matchup.add_child(away_lbl)

			var detail_text := "%s %s  ·  %s %s  ·  %s %s" % [
				I18N.tr2("Opponent position", "Rakip sırası"), opp_pos,
				I18N.tr2("Your position", "Sıralaman"), _ordinal(pos),
				I18N.tr2("Board target", "Yönetim hedefi"), I18N.tr2("Top %d" % int(board_exp["target_pos"]), "İlk %d" % int(board_exp["target_pos"]))
			]
			hero_v.add_child(UI.wrapped_label(detail_text, 14, UI.TEXT_MUTED))

			var hero_actions := HFlowContainer.new()
			hero_actions.add_theme_constant_override("h_separation", 10)
			hero_actions.add_theme_constant_override("v_separation", 8)
			hero_v.add_child(hero_actions)
			hero_actions.add_child(UI.button(I18N.t("PLAY MATCH"), Callable(self, "_on_continue"), true, 52, true, "accent"))
			hero_actions.add_child(UI.button(I18N.tr2("SET TACTICS", "TAKTİĞİ AYARLA"), Callable(self, "_show_tab").bind("tactics"), false, 44))
			hero_actions.add_child(UI.button(I18N.t("SQUAD"), Callable(self, "_show_tab").bind("squad"), false, 44))

	# Quick actions (mobile-friendly)
	var quick_panel := UI.panel(UI.PANEL, 12, 14, UI.OUTLINE)
	_content.add_child(quick_panel)
	var qv := UI.vbox(8)
	quick_panel.add_child(qv)
	qv.add_child(UI.label(I18N.tr2("QUICK ACTIONS", "HIZLI İŞLEMLER"), 12, UI.TEXT_MUTED, true))
	var quick_row := HFlowContainer.new()
	quick_row.add_theme_constant_override("h_separation", 8)
	quick_row.add_theme_constant_override("v_separation", 8)
	quick_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qv.add_child(quick_row)
	quick_row.add_child(UI.small_button(I18N.tr2("Inbox", "Gelen Kutusu"), Callable(self, "_on_phone")))
	quick_row.add_child(UI.small_button(I18N.tr2("Training", "Antrenman"), Callable(self, "_show_tab").bind("training")))
	quick_row.add_child(UI.small_button(I18N.tr2("Transfers", "Transferler"), Callable(self, "_show_tab").bind("transfers")))
	quick_row.add_child(UI.small_button(I18N.tr2("League Table", "Puan Durumu"), Callable(self, "_show_tab").bind("table")))
	quick_row.add_child(UI.small_button(I18N.tr2("Finances", "Finans"), Callable(self, "_show_tab").bind("finances")))

	# Status cards
	var grid := GridContainer.new()
	grid.columns = 2 if _layout_mode == "phone" else 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(grid)

	var pos_sub := "%s %d  ·  %s %s" % [I18N.tr2("Points", "Puan"), _user_points(), I18N.tr2("Target", "Hedef"), I18N.tr2("Top %d" % int(board_exp["target_pos"]), "İlk %d" % int(board_exp["target_pos"]))]
	grid.add_child(_stat_card(I18N.tr2("LEAGUE POSITION", "LİG SIRASI"), "%s / %d" % [_ordinal(pos), table.size()], pos_sub))
	grid.add_child(_stat_card(I18N.tr2("FORM", "FORM DURUMU"), _form_summary(), "%s: %d-%d-%d" % [I18N.tr2("Manager record", "Teknik direktör kaydı"), _career.wins, _career.draws, _career.losses]))
	grid.add_child(_stat_card(I18N.tr2("SQUAD", "KADRO"), I18N.tr2("%d players" % club.player_ids.size(), "%d oyuncu" % club.player_ids.size()), "%s: %d" % [I18N.tr2("Average overall", "Ortalama güç"), _squad_avg(club)]))

	var board_card := _stat_card(I18N.tr2("BOARD CONFIDENCE", "YÖNETİM GÜVENİ"), "%d%%" % club.board_confidence, "%s: %s  ·  %s" % [I18N.tr2("Now", "Şu an"), _ordinal(int(board_exp["current_pos"])), I18N.tr2("Target top %d" % int(board_exp["target_pos"]), "Hedef ilk %d" % int(board_exp["target_pos"]))])
	(board_card.get_child(0) as VBoxContainer).add_child(UI.progress(club.board_confidence, UI.PRIMARY))
	grid.add_child(board_card)

	var fan_card := _stat_card(I18N.tr2("FAN CONFIDENCE", "TARAFTAR GÜVENİ"), "%d%%" % club.fan_confidence, I18N.tr2("Match results and performances drive support.", "Maç sonuçları ve performanslar desteği etkiler."))
	(fan_card.get_child(0) as VBoxContainer).add_child(UI.progress(club.fan_confidence, UI.GREEN_LIGHT))
	grid.add_child(fan_card)

	grid.add_child(_stat_card(I18N.tr2("TRANSFER BUDGET", "TRANSFER BÜTÇESİ"), UI.money(club.budget), "%s %s/wk" % [I18N.tr2("Wage budget", "Maaş bütçesi"), UI.money(club.wage_budget)]))

	# Media / inbox prompt
	var media_panel := UI.panel(UI.PANEL, 12, 14, UI.OUTLINE)
	_content.add_child(media_panel)
	var mh := UI.vbox(8)
	media_panel.add_child(mh)
	var media_head := HFlowContainer.new()
	media_head.add_theme_constant_override("h_separation", 8)
	media_head.add_theme_constant_override("v_separation", 6)
	media_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mh.add_child(media_head)
	media_head.add_child(UI.label(I18N.tr2("INBOX & MEDIA", "GELEN KUTUSU & MEDYA"), 12, UI.TEXT_MUTED, true))
	var media_text := I18N.tr2("Season complete — no pre-match press conference.", "Sezon tamamlandı — maç önü basın toplantısı yok.")
	if not _career.season_over():
		var fx_m = _career.next_fixture()
		var fxm_home = null
		var fxm_away = null
		if fx_m != null and fx_m is Dictionary and not fx_m.is_empty():
			fxm_home = fx_m.get("home", null)
			fxm_away = fx_m.get("away", null)
		if fx_m == null or not (fx_m is Dictionary) or fx_m.is_empty() or fxm_home == null or fxm_away == null:
			media_text = I18N.tr2("No upcoming fixture.", "Yaklaşan fikstür yok.")
		elif press_can["ok"]:
			media_text = I18N.tr2("Press conference available before %s vs %s. Board target: top %d." % [str(fxm_home.short_name), str(fxm_away.short_name), int(board_exp["target_pos"])], "%s - %s öncesi basın toplantısı hazır. Yönetim hedefi: ilk %d." % [str(fxm_home.short_name), str(fxm_away.short_name), int(board_exp["target_pos"])])
		else:
			media_text = I18N.tr2("Press duties handled for now. Check back before the next fixture.", "Basın işleri şimdilik tamam. Bir sonraki fikstürden önce tekrar kontrol et.")
	var media_lbl := UI.wrapped_label(media_text, 14, UI.TEXT)
	media_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mh.add_child(media_lbl)
	var media_actions := HFlowContainer.new()
	media_actions.add_theme_constant_override("h_separation", 8)
	media_actions.add_theme_constant_override("v_separation", 8)
	mh.add_child(media_actions)
	media_actions.add_child(UI.small_button(I18N.tr2("Open Inbox", "Gelen Kutusunu Aç"), Callable(self, "_on_phone")))
	media_actions.add_child(UI.small_button(I18N.tr2("Open Media", "Medyayı Aç"), Callable(self, "_show_tab").bind("media")))

	# News
	var news_panel := UI.panel(UI.SURFACE, 14, 18, UI.OUTLINE)
	_content.add_child(news_panel)
	var nv := UI.vbox(8)
	news_panel.add_child(nv)
	var news_head := HFlowContainer.new()
	news_head.add_theme_constant_override("h_separation", 8)
	news_head.add_theme_constant_override("v_separation", 6)
	nv.add_child(news_head)
	news_head.add_child(UI.label(I18N.tr2("LATEST CLUB NEWS", "SON KULÜP HABERLERİ"), 12, UI.MUTED, true))
	news_head.add_child(UI.label("·", 12, UI.MUTED))
	news_head.add_child(UI.label(I18N.tr2("%d updates" % mini(_career.news.size(), 8), "%d güncelleme" % mini(_career.news.size(), 8)), 12, UI.MUTED))

	var shown_news: int = mini(_career.news.size(), 8)
	for i in range(shown_news):
		var item = _career.news[i]
		if item == null or not (item is Dictionary):
			continue
		var row := UI.panel(UI.SURFACE2, 8, 10)
		nv.add_child(row)
		var rh := UI.hbox(10)
		row.add_child(rh)
		var d := UI.label(str(item.get("date", "")), 12, UI.GOLD, true)
		d.custom_minimum_size = Vector2(110, 0)
		rh.add_child(d)
		var t := UI.wrapped_label(str(item.get("text", "")), 14, UI.TEXT)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rh.add_child(t)
	if shown_news == 0:
		nv.add_child(UI.wrapped_label(I18N.tr2("No news yet. Your season story will appear here.", "Henüz haber yok. Sezon hikayen burada görünecek."), 14, UI.MUTED))


func _position_label(club_id: String) -> String:
	var pos: int = _career.current_league().position_of(club_id)
	return _ordinal(pos) if pos > 0 else "-"


func _user_points() -> int:
	for row in _career.league_table():
		if row["is_user"]:
			return int(row["pts"])
	return 0


func _user_record() -> Dictionary:
	for row in _career.league_table():
		if bool(row.get("is_user", false)):
			return row
	return {}


func _form_summary() -> String:
	var row := _user_record()
	if row.is_empty():
		return "-"
	var played := int(row.get("played", 0))
	var won := int(row.get("won", 0))
	var drawn := int(row.get("drawn", 0))
	var lost := int(row.get("lost", 0))
	var gf := int(row.get("gf", 0))
	var ga := int(row.get("ga", 0))
	var gd := gf - ga
	var gd_text := "+%d" % gd if gd > 0 else str(gd)
	var ppg := 0.0
	if played > 0:
		ppg = float(row.get("pts", 0)) / float(played)
	if I18N.lang == "tr":
		return "G%d B%d M%d  ·  Av %s  ·  %.2f MBP" % [won, drawn, lost, gd_text, ppg]
	return "W%d D%d L%d  ·  GD %s  ·  %.2f PPG" % [won, drawn, lost, gd_text, ppg]


func _squad_avg(club) -> int:
	if club.player_ids.is_empty():
		return 0
	var total := 0
	for pid in club.player_ids:
		total += _career.world.players[pid].overall
	return int(round(float(total) / float(club.player_ids.size())))


func _press_person_card(person_name: String, role: String, accent: Color) -> PanelContainer:
	## Broadcast-style speaker badge (no drawn face/model).
	var card := UI.panel(UI.SURFACE2, 10, 10, UI.OUTLINE)
	card.custom_minimum_size = Vector2(170, 0)
	var v := UI.vbox(4)
	card.add_child(v)
	var bar := ColorRect.new()
	bar.color = accent
	bar.custom_minimum_size = Vector2(0, 3)
	v.add_child(bar)
	var role_lbl := UI.label(role.to_upper(), 10, accent, true)
	v.add_child(role_lbl)
	var name_lbl := UI.label(person_name, 14, UI.TEXT, true)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name_lbl)
	return card


func _pill_label(text: String, color: Color) -> PanelContainer:
	var pill := UI.panel(UI.SURFACE2, 8, 4, UI.OUTLINE)
	var l := UI.label(text, 11, color, true)
	pill.add_child(l)
	return pill


func _stat_card(title: String, value: String, sub: String) -> PanelContainer:
	var card := UI.panel(UI.PANEL, 12, 16, UI.OUTLINE)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(4)
	card.add_child(v)
	v.add_child(UI.label(title, 12, UI.TEXT_MUTED, true))
	v.add_child(UI.label(value, 22, UI.TEXT, true))
	if sub != "":
		var sub_lbl := UI.wrapped_label(sub, 13, UI.TEXT_MUTED)
		sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(sub_lbl)
	return card


# ---------------------------------------------------------------- Squad

func _squad_columns() -> Array:
	## Phone-width layouts drop the secondary columns so a row fits.
	if _layout_mode == "wide":
		return [
			["#", 40],
			[I18N.tr2("NAME", "İSİM"), 0],
			[I18N.tr2("POS", "MEV"), 56],
			[I18N.tr2("AGE", "YAŞ"), 48],
			[I18N.tr2("OVR", "GÜÇ"), 52],
			[I18N.tr2("VALUE", "DEĞER"), 90],
			[I18N.tr2("MORALE", "MORAL"), 70],
			[I18N.tr2("CONF", "GÜVEN"), 60],
			["", 64],
		]
	return [
		[I18N.tr2("NAME", "İSİM"), 0],
		[I18N.tr2("POS", "MEV"), 56],
		[I18N.tr2("OVR", "GÜÇ"), 52],
		["", 64],
	]


func _build_squad() -> void:
	var club = _career.current_club()
	var players: Array = _career.world.squad_of(club.id)
	players.sort_custom(func(a, b): return a.overall > b.overall)
	var head := HFlowContainer.new()
	head.add_theme_constant_override("h_separation", 10)
	head.add_theme_constant_override("v_separation", 4)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(head)
	head.add_child(UI.label(I18N.t("SQUAD"), 26, UI.GOLD, true))
	head.add_child(UI.label(I18N.tr2("%d players  ·  formation %s" % [players.size(), club.formation], "%d oyuncu  ·  diziliş %s" % [players.size(), club.formation]), 14, UI.MUTED))
	head.add_child(UI.label("·", 14, UI.MUTED))
	head.add_child(UI.label(I18N.tr2("Sorted by overall", "Güce göre sıralı"), 13, UI.MUTED))

	var header := UI.panel(UI.SURFACE2, 8, 10)
	_content.add_child(header)
	var hh := UI.hbox(10)
	header.add_child(hh)
	var cols := _squad_columns()
	for col in cols:
		var l := UI.label(col[0], 12, UI.MUTED, true)
		if col[1] == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			l.custom_minimum_size = Vector2(col[1], 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if col[0] != "" else HORIZONTAL_ALIGNMENT_RIGHT
		hh.add_child(l)

	var cap = PlayerRealism.captain(_career.world, club)
	for p in players:
		var row_panel := UI.panel(UI.SURFACE, 8, 10)
		_content.add_child(row_panel)
		var h := UI.hbox(10)
		row_panel.add_child(h)
		if _layout_mode == "wide":
			var num := UI.label(str(p.squad_number), 14, UI.MUTED)
			num.custom_minimum_size = Vector2(40, 0)
			h.add_child(num)
		var name_v := UI.vbox(1)
		name_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(name_v)
		var name_text: String = p.full_name()
		if cap != null and cap.id == p.id:
			name_text = "© " + name_text
		var name_lbl := UI.label(name_text, 16, UI.TEXT, true)
		name_lbl.clip_text = true
		name_v.add_child(name_lbl)
		if _career.loans.has(p.id):
			var loan_parent = _career.world.clubs.get(Loans.parent_of(_career, p.id))
			var loan_name: String = loan_parent.name if loan_parent != null else "-"
			name_v.add_child(UI.label(I18N.tr2("ON LOAN from %s · returns at season end" % loan_name, "%s kulübünden KİRALIK · sezon sonu döner" % loan_name), 11, UI.GOLD))
		var pos := UI.label(p.position, 14, UI.GOLD, true)
		pos.custom_minimum_size = Vector2(56, 0)
		pos.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(pos)
		if _layout_mode == "wide":
			var age := UI.label(str(p.age), 14, UI.MUTED)
			age.custom_minimum_size = Vector2(48, 0)
			age.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			h.add_child(age)
		var ovr := UI.label(str(p.overall), 16, _ovr_color(p.overall), true)
		ovr.custom_minimum_size = Vector2(52, 0)
		ovr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(ovr)
		if _layout_mode == "wide":
			var val := UI.label(UI.money(p.value), 14, UI.MUTED)
			val.custom_minimum_size = Vector2(90, 0)
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			h.add_child(val)
			var mor := UI.label(str(p.morale), 14, UI.MUTED)
			mor.custom_minimum_size = Vector2(70, 0)
			mor.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			h.add_child(mor)
			var conf_col: Color = UI.GREEN_LIGHT if int(p.confidence) >= 65 else (UI.TEXT if int(p.confidence) >= 45 else Color("E07A5F"))
			var cf := UI.label(str(p.confidence), 14, conf_col)
			cf.custom_minimum_size = Vector2(60, 0)
			cf.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cf.tooltip_text = I18N.tr2("Confidence: carries between matches and affects execution", "Güven: maçlar arasında taşınır ve performansı etkiler")
			h.add_child(cf)
		var view := UI.small_button(I18N.tr2("VIEW", "GÖR"), Callable(self, "_show_player").bind(p.id))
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
	_current_player_id = player_id
	if _player_notice_pid != player_id:
		_player_notice = ""
		_player_notice_pid = player_id
	for c in _content.get_children():
		c.queue_free()
	var p = _career.world.players[player_id]
	var top := UI.hbox(12)
	_content.add_child(top)
	top.add_child(UI.button(I18N.tr2("BACK TO SQUAD", "KADROYA DÖN"), Callable(self, "_show_tab").bind("squad"), false, 42))
	top.add_child(UI.label(I18N.tr2("PLAYER PROFILE", "OYUNCU PROFİLİ"), 22, UI.GOLD, true))
	top.add_child(UI.spacer())
	if p.club_id == _career.club_id:
		var sell_info: Dictionary = Transfers.can_sell(_career.world, _career.current_club(), p.id, _career)
		var sell_fee: int = int(sell_info.get("fee", Transfers.sell_fee(p)))
		var sell_btn := UI.button(I18N.tr2("SELL · %s" % UI.money(sell_fee), "SAT · %s" % UI.money(sell_fee)), Callable(self, "_on_sell_player").bind(p.id), false, 42)
		var sell_reason := ""
		if _career.loans.has(p.id):
			sell_reason = I18N.tr2("On loan: player returns at the end of the season and cannot be sold.", "Kiralık: oyuncu sezon sonunda döner ve satılamaz.")
		elif not Transfers.window_open(_career.date_month):
			sell_reason = I18N.tr2("Transfer window is closed.", "Transfer penceresi kapalı.")
		elif not bool(sell_info.get("ok", false)):
			sell_reason = str(sell_info.get("reason", I18N.tr2("Cannot sell this player right now.", "Bu oyuncu şu anda satılamaz.")))
		sell_btn.disabled = sell_reason != ""
		if sell_reason != "":
			sell_btn.tooltip_text = sell_reason
		top.add_child(sell_btn)

	var head_panel := UI.panel(UI.SURFACE, 14, 20, UI.OUTLINE)
	_content.add_child(head_panel)
	var hv := UI.hbox(24)
	head_panel.add_child(hv)
	var portrait := UI.portrait_tex(p.id)
	if portrait == null:
		portrait = UI.portrait_tex(UI.portrait_key(p.full_name(), p.club_id))
	if portrait == null:
		portrait = UI.portrait_tex(UI.portrait_key(p.full_name(), ""))
	if portrait != null:
		var pimg := TextureRect.new()
		pimg.texture = portrait
		pimg.custom_minimum_size = Vector2(96, 96)
		pimg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pimg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pimg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hv.add_child(pimg)
	else:
		var pbox := UI.panel(Color("1A2230"), 0, 0)
		pbox.custom_minimum_size = Vector2(96, 96)
		pbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var pcenter := CenterContainer.new()
		pcenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pbox.add_child(pcenter)
		pcenter.add_child(UI.label(p.position, 22, UI.MUTED, true))
		hv.add_child(pbox)
	var name_v := UI.vbox(2)
	name_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(name_v)
	var name_text: String = p.full_name()
	var my_cap = PlayerRealism.captain(_career.world, _career.world.clubs.get(p.club_id))
	if my_cap != null and my_cap.id == p.id:
		name_text = "© " + name_text + "  ·  " + I18N.tr2("CLUB CAPTAIN", "KAPTAN")
	name_v.add_child(UI.label(name_text, 30, UI.TEXT, true))
	name_v.add_child(UI.label("%s  ·  %s  ·  %s  ·  #%d  ·  %s" % [p.position, I18N.tr2("%d years" % p.age, "%d yaş" % p.age), p.country, p.squad_number, I18N.tr2("%s foot" % p.foot, "%s ayak" % p.foot)], 15, UI.MUTED))
	name_v.add_child(UI.label(I18N.tr2("Club: %s" % _career.world.clubs.get(p.club_id, _career.current_club()).name, "Kulüp: %s" % _career.world.clubs.get(p.club_id, _career.current_club()).name), 14, UI.MUTED))
	if _career.loans.has(p.id):
		var loan_parent = _career.world.clubs.get(Loans.parent_of(_career, p.id))
		var loan_name: String = loan_parent.name if loan_parent != null else "-"
		name_v.add_child(UI.label(I18N.tr2("ON LOAN from %s · returns at the end of the season" % loan_name, "%s kulübünden KİRALIK · sezon sonunda döner" % loan_name), 14, UI.GOLD, true))
	var ovr_v := UI.vbox(0)
	hv.add_child(ovr_v)
	ovr_v.add_child(UI.label(I18N.tr2("OVERALL", "GENEL"), 11, UI.MUTED, true))
	ovr_v.add_child(UI.label(str(p.overall), 38, _ovr_color(p.overall), true))
	var pot_v := UI.vbox(0)
	hv.add_child(pot_v)
	pot_v.add_child(UI.label(I18N.tr2("POTENTIAL", "POTANSİYEL"), 11, UI.MUTED, true))
	pot_v.add_child(UI.label(str(p.potential), 38, UI.TEXT, true))

	var cond_panel := UI.panel(UI.SURFACE, 14, 18, UI.OUTLINE)
	_content.add_child(cond_panel)
	var cg := GridContainer.new()
	cg.columns = 3
	cg.add_theme_constant_override("h_separation", 28)
	cg.add_theme_constant_override("v_separation", 12)
	cond_panel.add_child(cg)
	cg.add_child(_bar_block(I18N.tr2("MORALE", "MORAL"), p.morale, UI.GREEN_LIGHT))
	cg.add_child(_bar_block(I18N.tr2("FORM", "FORM"), p.form, UI.GOLD))
	cg.add_child(_bar_block(I18N.tr2("FITNESS", "KONDİSYON"), p.fitness, UI.GREEN_LIGHT))
	cg.add_child(_bar_block(I18N.tr2("CONFIDENCE", "GÜVEN"), p.confidence, UI.GREEN_LIGHT if int(p.confidence) >= 60 else (UI.GOLD if int(p.confidence) >= 40 else Color("E07A5F"))))
	cg.add_child(_bar_block(I18N.tr2("LEADERSHIP", "LİDERLİK"), p.leadership, UI.GOLD))
	var club_for_chem = _career.world.clubs.get(p.club_id)
	cg.add_child(_text_block(I18N.tr2("SQUAD CHEMISTRY", "KADRO UYUMU"), "%.0f%%" % PlayerRealism.squad_chemistry(_career.world, club_for_chem if club_for_chem != null else _career.current_club())))
	cg.add_child(_text_block(I18N.tr2("MARKET VALUE", "PİYASA DEĞERİ"), UI.money(p.value)))
	cg.add_child(_text_block(I18N.tr2("WAGE", "MAAŞ"), UI.money(p.wage) + I18N.tr2(" / week", " / hafta")))
	cg.add_child(_text_block(I18N.tr2("CONTRACT", "SÖZLEŞME"), I18N.tr2("%d year(s) left" % p.contract_years, "%d yıl kaldı" % p.contract_years)))
	cg.add_child(_text_block(I18N.tr2("SEASON", "SEZON"), I18N.tr2("%d apps  ·  %d goals  ·  %d assists" % [int(p.season_stats.get("apps", 0)), int(p.season_stats.get("goals", 0)), int(p.season_stats.get("assists", 0))], "%d maç  ·  %d gol  ·  %d asist" % [int(p.season_stats.get("apps", 0)), int(p.season_stats.get("goals", 0)), int(p.season_stats.get("assists", 0))])))
	cg.add_child(_text_block(I18N.tr2("CAREER", "KARİYER"), I18N.tr2("%d apps  ·  %d goals  ·  %d assists" % [int(p.career_stats.get("apps", 0)), int(p.career_stats.get("goals", 0)), int(p.career_stats.get("assists", 0))], "%d maç  ·  %d gol  ·  %d asist" % [int(p.career_stats.get("apps", 0)), int(p.career_stats.get("goals", 0)), int(p.career_stats.get("assists", 0))])))
	cg.add_child(_text_block(I18N.tr2("PERSONALITY", "KİŞİLİK"), I18N.tr2("Ambition %d · Loyalty %d · Professionalism %d" % [int(p.personality.get("ambition", 50)), int(p.personality.get("loyalty", 50)), int(p.personality.get("professionalism", 50))], "Hırs %d · Sadakat %d · Profesyonellik %d" % [int(p.personality.get("ambition", 50)), int(p.personality.get("loyalty", 50)), int(p.personality.get("professionalism", 50))])))

	if p.club_id == _career.club_id and _career.current_club().player_ids.has(p.id):
		_content.add_child(_build_talk_panel(p))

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
		var attr_list: Array = _attrs_in_group(g[0])
		for key in attr_list:
			var row := UI.hbox(8)
			var k := UI.label(_attr_name(key), 14, UI.TEXT)
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(k)
			var val: int = int(p.attr(key))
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


# ---------------------------------------------------------------- Tactics

func _on_formation_selected(formation: String) -> void:
	_career.current_club().formation = formation
	_show_tab("tactics")


func _on_toggle_auto_subs() -> void:
	_career.auto_subs = not _career.auto_subs
	_show_tab("tactics")


func _on_cycle_instruction(player_id: String) -> void:
	## Cycles one player through the instruction catalogue. Every entry has a
	## measured engine effect (see Instructions.CATALOG).
	var cur: String = _career.get_instruction(player_id)
	_career.set_instruction(player_id, Instructions.next(cur))
	_show_tab("tactics")


func _update_tactics_summary(lbl: Label, tac: Dictionary) -> void:
	var pv: Dictionary = MatchEngine.tactics_preview(tac)
	lbl.text = "Attack ×%.2f   ·   Defense ×%.2f   ·   Chance volume ×%.2f" % [float(pv["attack"]), float(pv["defense"]), float(pv["chances"])]


func _build_tactics() -> void:
	var club = _career.current_club()
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label("TACTICS", 26, UI.GOLD, true))
	head.add_child(UI.label("Changes apply immediately and are saved with your career.", 14, UI.MUTED))

	# Formation selector
	var form_panel := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	_content.add_child(form_panel)
	var fv := UI.vbox(10)
	form_panel.add_child(fv)
	fv.add_child(UI.label("FORMATION", 12, UI.MUTED, true))
	var fh := UI.hbox(10)
	fv.add_child(fh)
	for f in ClubData.FORMATIONS:
		var b := UI.button(f, Callable(self, "_on_formation_selected").bind(f), f == club.formation, 44)
		b.custom_minimum_size = Vector2(120, 44)
		fh.add_child(b)

	# Projected XI for the current formation
	var xi_panel := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	_content.add_child(xi_panel)
	var xv := UI.vbox(8)
	xi_panel.add_child(xv)
	xv.add_child(UI.label("PROJECTED STARTING XI", 12, UI.MUTED, true))
	var slots: Array = club.slot_list()
	var xi: Array = club.best_xi(_career.world.players)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 6)
	xv.add_child(grid)
	for i in range(xi.size()):
		var slot: String = str(slots[i]) if i < slots.size() else ""
		var p = _career.world.players[xi[i]]
		var row := UI.hbox(10)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var slot_lbl := UI.label(slot, 13, UI.GOLD, true)
		slot_lbl.custom_minimum_size = Vector2(46, 0)
		row.add_child(slot_lbl)
		var n := UI.label(p.full_name(), 15, UI.TEXT, true)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		row.add_child(n)
		var fit := int(round(p.fit_for(slot) * 100.0))
		row.add_child(UI.label("%s · %d · fit %d%%" % [p.position, p.overall, fit], 13, UI.MUTED if fit >= 90 else UI.RED))
		grid.add_child(row)

	# Individual instructions: one per starting player, cycling through the
	# catalogue. The engine reads these every tick (movement, chasing, shot vs
	# pass, tackling, marking, stamina), so they are real instructions.
	var ins_panel := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	_content.add_child(ins_panel)
	var iv := UI.vbox(8)
	ins_panel.add_child(iv)
	iv.add_child(UI.label("INDIVIDUAL INSTRUCTIONS", 12, UI.MUTED, true))
	var ins_grid := GridContainer.new()
	ins_grid.columns = 2
	ins_grid.add_theme_constant_override("h_separation", 28)
	ins_grid.add_theme_constant_override("v_separation", 6)
	iv.add_child(ins_grid)
	for i in range(xi.size()):
		var ins_row := UI.hbox(10)
		ins_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ins_name := UI.label(_career.world.players[xi[i]].short_name(), 14, UI.TEXT, true)
		ins_name.custom_minimum_size = Vector2(150, 0)
		ins_name.clip_text = true
		ins_row.add_child(ins_name)
		var iid: String = _career.get_instruction(xi[i])
		var ib := UI.small_button(Instructions.label(iid), Callable(self, "_on_cycle_instruction").bind(xi[i]))
		ib.custom_minimum_size = Vector2(150, 34)
		ib.tooltip_text = Instructions.desc(iid)
		ins_row.add_child(ib)
		ins_grid.add_child(ins_row)
	iv.add_child(UI.wrapped_label("Tap an instruction to cycle it. Each one changes that player's real behaviour in the match engine: movement, chasing the ball, shooting vs passing, tackling, marking tightness and stamina cost.", 13, UI.MUTED))

	# Team instructions
	var tac_panel := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	_content.add_child(tac_panel)
	var tv := UI.vbox(12)
	tac_panel.add_child(tv)
	tv.add_child(UI.label("TEAM INSTRUCTIONS", 12, UI.MUTED, true))
	var defs := [
		["mentality", "Mentality", ["Very defensive", "Defensive", "Balanced", "Attacking", "Very attacking"]],
		["pressing", "Pressing", ["Very low", "Low", "Standard", "High", "Very high"]],
		["tempo", "Tempo", ["Very slow", "Slow", "Standard", "Fast", "Very fast"]],
		["width", "Width", ["Very narrow", "Narrow", "Standard", "Wide", "Very wide"]],
		["passing_risk", "Passing risk", ["Very safe", "Safe", "Standard", "Risky", "Very risky"]],
	]
	var summary_lbl := UI.label("", 14, UI.TEXT, true)
	for d in defs:
		var row := UI.hbox(14)
		var name_lbl := UI.label(d[1], 15, UI.TEXT, true)
		name_lbl.custom_minimum_size = Vector2(150, 0)
		row.add_child(name_lbl)
		var key: String = d[0]
		var labels: Array = d[2]
		var s := HSlider.new()
		s.min_value = 1
		s.max_value = 5
		s.step = 1
		s.value = clampi(int(club.tactics.get(key, 3)), 1, 5)
		s.custom_minimum_size = Vector2(260, 32)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.focus_mode = Control.FOCUS_NONE
		row.add_child(s)
		var vl := UI.label(labels[int(s.value) - 1], 15, UI.GOLD, true)
		vl.custom_minimum_size = Vector2(170, 0)
		row.add_child(vl)
		s.value_changed.connect(func(v: float) -> void:
			club.tactics[key] = int(v)
			vl.text = labels[int(v) - 1]
			_update_tactics_summary(summary_lbl, club.tactics)
		)
		tv.add_child(row)
	tv.add_child(UI.divider())
	_update_tactics_summary(summary_lbl, club.tactics)
	tv.add_child(summary_lbl)
	tv.add_child(UI.wrapped_label("Mentality shifts players between attack and defense. Pressing adds aggression in both phases. Tempo and width increase the number of chances (for both teams). Passing risk trades pass accuracy for penetration.", 13, UI.MUTED))
	tv.add_child(UI.divider())
	var subs_row := UI.hbox(12)
	tv.add_child(subs_row)
	subs_row.add_child(UI.label("Assistant auto-subs & in-match changes", 15, UI.TEXT, true))
	subs_row.add_child(UI.spacer())
	subs_row.add_child(UI.small_button("ON" if _career.auto_subs else "OFF", Callable(self, "_on_toggle_auto_subs")))
	tv.add_child(UI.wrapped_label("When ON, your assistant plans substitutions for tired players and changes formation and mentality at half time when your team is chasing or protecting a result. When OFF, no changes are made for your team. Every team is limited to five substitutions; half-time changes switch to a more attacking or more conservative shape depending on the score.", 13, UI.MUTED))


# ---------------------------------------------------------------- Transfers

func _on_buy_player(player_id: String) -> void:
	var club = _career.current_club()
	var p = _career.world.players.get(player_id)
	if p == null:
		return
	if not Transfers.window_open(_career.date_month):
		_transfer_notice = "The transfer window is closed. It opens again in January (and July-August in summer)."
		_show_tab("transfers")
		return
	var seller = _career.world.clubs.get(p.club_id)
	var seller_name: String = seller.name if seller != null else "Free agent"
	var res: Dictionary = Transfers.buy_player(_career.world, club, player_id, _career)
	if res["ok"]:
		_transfer_notice = "Signed %s from %s for %s." % [p.full_name(), seller_name, UI.money(int(res["fee"]))]
		_career.add_news("Transfer: %s signed from %s for %s." % [p.full_name(), seller_name, UI.money(int(res["fee"]))])
		_toast.text = I18N.tr2("Transfer completed", "Transfer tamamlandı")
		_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT)
		_toast_time = 2.5
	else:
		_transfer_notice = "Bid rejected: %s" % str(res["reason"])
	_show_tab("transfers")


func _on_loan_player(player_id: String) -> void:
	var p = _career.world.players.get(player_id)
	if p == null:
		return
	var res: Dictionary = Loans.take(_career.world, _career, player_id)
	if res["ok"]:
		var parent = res["parent"]
		_transfer_notice = "Loaned %s from %s until the end of the season (wage %s/wk, no fee)." % [
			p.full_name(), parent.name, UI.money(int(res["wage"]))]
		_career.add_news("Loan: %s joins %s from %s until the end of the season." % [p.full_name(), _career.current_club().name, parent.name])
		_toast.text = I18N.tr2("Loan completed", "Kiralama tamamlandı")
		_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT)
		_toast_time = 2.5
	else:
		_transfer_notice = "Loan rejected: %s" % str(res["reason"])
	_show_tab("transfers")


func _on_sign_free_agent(player_id: String) -> void:
	var p = _career.world.players.get(player_id)
	if p == null:
		return
	var res: Dictionary = FreeAgents.sign(_career.world, _career, player_id)
	if res["ok"]:
		_transfer_notice = "Signed free agent %s on %s per week (no transfer fee)." % [p.full_name(), UI.money(int(res["wage"]))]
		_career.add_news("Free agent: %s signs for %s." % [p.full_name(), _career.current_club().name])
		_toast.text = I18N.tr2("Free agent signed", "Serbest oyuncu imzalandı")
		_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT)
		_toast_time = 2.5
	else:
		_transfer_notice = "Cannot sign free agent: %s" % str(res["reason"])
	_show_tab("transfers")


func _on_sell_player(player_id: String) -> void:
	var club = _career.current_club()
	var p = _career.world.players.get(player_id)
	if p == null:
		return
	if _career.loans.has(player_id):
		_transfer_notice = "On loan: %s returns to his parent club at the end of the season and cannot be sold." % p.full_name()
		_toast.text = _transfer_notice
		_toast.add_theme_color_override("font_color", UI.GOLD)
		_toast_time = 2.5
		_refresh_sidebar()
		_show_tab("squad")
		return
	if not Transfers.window_open(_career.date_month):
		_transfer_notice = "The transfer window is closed. It opens again in January (and July-August in summer)."
		_toast.text = _transfer_notice
		_toast.add_theme_color_override("font_color", UI.GOLD)
		_toast_time = 2.5
		_refresh_sidebar()
		_show_tab("squad")
		return
	var res: Dictionary = Transfers.sell_player(_career.world, club, player_id, _career)
	if res["ok"]:
		_transfer_notice = "Sold %s to %s for %s." % [p.full_name(), res["buyer"].name, UI.money(int(res["fee"]))]
		_career.add_news("Transfer: %s sold to %s for %s." % [p.full_name(), res["buyer"].name, UI.money(int(res["fee"]))])
		_toast.text = I18N.tr2("Player sold", "Oyuncu satıldı")
		_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT)
		_toast_time = 2.5
	else:
		_transfer_notice = "Sale failed: %s" % str(res.get("reason", "unknown reason"))
		_toast.text = _transfer_notice
		_toast.add_theme_color_override("font_color", UI.GOLD)
		_toast_time = 2.5
	_refresh_sidebar()
	_show_tab("squad")


func _on_start_bid(player_id: String) -> void:
	if not Transfers.window_open(_career.date_month):
		_transfer_notice = "The transfer window is closed. It opens again in January."
		_show_tab("transfers")
		return
	var p = _career.world.players.get(player_id)
	if p == null:
		return
	_bid_player_id = player_id
	var asking: int = Transfers.asking_price(_career.world, p)
	_bid_fee = maxi(1000, int(asking / 1000) * 1000)
	_bid_wage = Transfers.wage_demand(p, _career.current_club())
	_bid_notice = ""
	_show_tab("transfers")


func _on_cancel_bid() -> void:
	_bid_player_id = ""
	_bid_notice = ""
	_show_tab("transfers")


func _on_submit_bid() -> void:
	var club = _career.current_club()
	if not Transfers.window_open(_career.date_month):
		_bid_notice = "The transfer window is closed."
		_show_tab("transfers")
		return
	var p = _career.world.players.get(_bid_player_id)
	if p == null:
		_bid_player_id = ""
		_show_tab("transfers")
		return
	var seller = _career.world.clubs.get(p.club_id)
	var seller_name: String = seller.name if seller != null else "Free agent"
	var res: Dictionary = Transfers.submit_bid(_career.world, club, _bid_player_id, _bid_fee, _bid_wage, _career)
	match str(res.get("status", "rejected")):
		"accepted":
			var fee: int = int(res["fee"])
			var wage: int = int(res["wage"])
			_transfer_notice = "Signed %s from %s for %s on %s per week." % [p.full_name(), seller_name, UI.money(fee), UI.money(wage)]
			_career.add_news("Transfer: %s signed from %s for %s." % [p.full_name(), seller_name, UI.money(fee)])
			_bid_player_id = ""
			_bid_notice = ""
			_toast.text = I18N.tr2("Transfer completed", "Transfer tamamlandı")
			_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT)
			_toast_time = 2.5
		"counter":
			_bid_fee = int(res.get("counter_fee", _bid_fee))
			_bid_notice = str(res.get("reason", "The selling club want a higher fee."))
		_:
			_bid_notice = str(res.get("reason", "Bid rejected."))
	_show_tab("transfers")


func _on_scout_player(player_id: String) -> void:
	var p = _career.world.players.get(player_id)
	if p == null:
		return
	var res: Dictionary = Scouting.start(_career.world, _career, player_id)
	if res["ok"]:
		_transfer_notice = "Scout assigned to watch %s. Report due in %d match weeks (cost %s)." % [p.full_name(), Scouting.DURATION, UI.money(Scouting.COST)]
		_career.add_news("Scouting: %s assigned to watch %s." % [_career.manager_name, p.full_name()])
		_toast.text = I18N.tr2("Scout assigned", "Scout görevlendirildi")
		_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT)
		_toast_time = 2.5
	else:
		_transfer_notice = "Scout unavailable: %s" % str(res["reason"])
	_show_tab("transfers")


func _on_promote_youth(player_id: String) -> void:
	var p = _career.world.players.get(player_id)
	var res: Dictionary = Youth.promote(_career.world, _career, player_id)
	if res["ok"]:
		_transfer_notice = "%s promoted to the first team (squad #%d)." % [p.full_name(), int(p.squad_number)]
		_career.add_news("Academy: %s promoted to the first team." % p.full_name())
		_toast.text = I18N.tr2("Prospect promoted", "Aday A takıma alındı")
		_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT)
		_toast_time = 2.5
	else:
		_transfer_notice = "Cannot promote: %s" % str(res["reason"])
	_show_tab("youth")


func _on_release_youth(player_id: String) -> void:
	var p = _career.world.players.get(player_id)
	var res: Dictionary = Youth.release(_career.world, _career, player_id)
	if res["ok"]:
		_transfer_notice = "%s released from the academy." % str(res.get("name", "Prospect"))
	_show_tab("youth")


func _on_pos_filter_selected(idx: int) -> void:
	_pos_filter = "ALL" if idx <= 0 else str(PlayerData.POSITIONS[idx - 1])
	_show_tab("transfers")


func _on_sort_selected(idx: int) -> void:
	_sort_mode = idx
	_show_tab("transfers")


func _on_affordable_toggled(on: bool) -> void:
	_affordable_only = on
	_show_tab("transfers")


func _build_transfers() -> void:
	var club = _career.current_club()
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label("TRANSFER MARKET", 26, UI.GOLD, true))
	var summary := "Budget %s  ·  Wage bill %s / %s per week  ·  Squad %d / %d" % [
		UI.money(club.budget), UI.money(Transfers.wage_bill(_career.world, club)), UI.money(club.wage_budget),
		club.player_ids.size(), Transfers.MAX_SQUAD]
	head.add_child(UI.label(summary, 14, UI.MUTED))

	var window_open: bool = Transfers.window_open(_career.date_month)
	var window_lbl := UI.label("TRANSFER WINDOW OPEN — deals and loans allowed this month." if window_open else "TRANSFER WINDOW CLOSED — opens in January. Free agents, scouting and the academy still run.", 14, UI.GREEN_LIGHT if window_open else UI.RED, true)
	_content.add_child(window_lbl)

	if _transfer_notice != "":
		var notice_panel := UI.panel(UI.SURFACE2, 10, 12, UI.OUTLINE)
		_content.add_child(notice_panel)
		notice_panel.add_child(UI.wrapped_label(_transfer_notice, 15, UI.GOLD))

	# Active loans: they play for you but belong to the parent club.
	if not _career.loans.is_empty():
		var loans_panel := UI.panel(UI.SURFACE, 12, 12, UI.OUTLINE)
		_content.add_child(loans_panel)
		var lv := UI.vbox(6)
		loans_panel.add_child(lv)
		lv.add_child(UI.label("LOANS THIS SEASON  ·  %d / %d" % [_career.loans.size(), Loans.MAX_LOANS], 12, UI.MUTED, true))
		for lpid in _career.loans.keys():
			var lp = _career.world.players.get(lpid)
			if lp == null:
				continue
			var lparent = _career.world.clubs.get(Loans.parent_of(_career, lpid))
			lv.add_child(UI.label("%s  ·  %s  ·  on loan from %s  ·  wage %s/wk  ·  returns at season end" % [
				lp.full_name(), lp.position, lparent.name if lparent != null else "-", UI.money(int(lp.wage))], 14, UI.GOLD))

	# Free agents: wage only, no fee, and no transfer window needed.
	var fa_pool: Array = FreeAgents.pool_of(_career.world, _career)
	var fa_head := UI.hbox(12)
	_content.add_child(fa_head)
	fa_head.add_child(UI.label("FREE AGENTS", 20, UI.GOLD, true))
	fa_head.add_child(UI.label("%d available  ·  wage only, no fee  ·  can be signed outside the window" % fa_pool.size(), 13, UI.MUTED))
	if fa_pool.is_empty():
		_content.add_child(UI.label("No free agents available right now. More arrive when contracts expire at the end of the season.", 14, UI.MUTED))
	for i in range(mini(fa_pool.size(), 10)):
		var fp = fa_pool[i]
		var frow := UI.panel(UI.SURFACE, 8, 10)
		_content.add_child(frow)
		var fh := UI.hbox(10)
		frow.add_child(fh)
		var fname := UI.label(fp.full_name(), 15, UI.TEXT, true)
		fname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fname.clip_text = true
		fh.add_child(fname)
		var fpos := UI.label(fp.position, 14, UI.GOLD, true)
		fpos.custom_minimum_size = Vector2(56, 0)
		fpos.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fh.add_child(fpos)
		var fage := UI.label(str(fp.age), 14, UI.MUTED)
		fage.custom_minimum_size = Vector2(48, 0)
		fage.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fh.add_child(fage)
		var fovr := UI.label(str(fp.overall), 16, _ovr_color(fp.overall), true)
		fovr.custom_minimum_size = Vector2(52, 0)
		fovr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fh.add_child(fovr)
		var fwage := UI.label(UI.money(fp.wage) + "/wk", 14, UI.TEXT, true)
		fwage.custom_minimum_size = Vector2(110, 0)
		fwage.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fh.add_child(fwage)
		var fcheck: Dictionary = FreeAgents.can_sign(_career.world, _career, fp.id)
		var sign_btn := UI.small_button("SIGN", Callable(self, "_on_sign_free_agent").bind(fp.id))
		sign_btn.custom_minimum_size = Vector2(62, 36)
		sign_btn.disabled = not fcheck["ok"]
		if not fcheck["ok"]:
			sign_btn.tooltip_text = str(fcheck["reason"])
		fh.add_child(sign_btn)

	if _bid_player_id != "":
		var target = _career.world.players.get(_bid_player_id)
		if target != null and str(target.club_id) != club.id:
			var seller_c = _career.world.clubs.get(target.club_id)
			var seller_n: String = seller_c.name if seller_c != null else "Free agent"
			var asking: int = Transfers.asking_price(_career.world, target)
			var demand: int = Transfers.wage_demand(target, club)
			var wage_room: int = maxi(0, int(club.wage_budget) - Transfers.wage_bill(_career.world, club))
			var nego := UI.panel(UI.SURFACE2, 12, 14, UI.GOLD)
			_content.add_child(nego)
			var ng := UI.vbox(8)
			nego.add_child(ng)
			var nh := UI.hbox(12)
			ng.add_child(nh)
			nh.add_child(UI.label("NEGOTIATING — %s" % target.full_name(), 20, UI.GOLD, true))
			nh.add_child(UI.label("from %s  ·  %s, age %d" % [seller_n, target.position, int(target.age)], 14, UI.MUTED))
			nh.add_child(UI.spacer())
			nh.add_child(UI.small_button("CANCEL", Callable(self, "_on_cancel_bid")))
			ng.add_child(UI.label("Asking price %s  ·  Wage demand %s/wk  ·  Your budget %s  ·  Wage room %s/wk" % [
				UI.money(asking), UI.money(demand), UI.money(int(club.budget)), UI.money(wage_room)], 14, UI.TEXT))

			var fee_row := UI.hbox(12)
			ng.add_child(fee_row)
			var fee_name := UI.label("TRANSFER FEE", 14, UI.TEXT, true)
			fee_name.custom_minimum_size = Vector2(130, 0)
			fee_row.add_child(fee_name)
			var fee_slider := HSlider.new()
			fee_slider.min_value = 0
			fee_slider.max_value = maxi(asking * 2 / 1000 * 1000, int(club.budget))
			fee_slider.step = 1000
			fee_slider.value = clampf(float(_bid_fee), 0.0, fee_slider.max_value)
			fee_slider.custom_minimum_size = Vector2(320, 32)
			fee_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			fee_slider.focus_mode = Control.FOCUS_NONE
			fee_row.add_child(fee_slider)
			var fee_val := UI.label(UI.money(_bid_fee), 15, UI.GOLD, true)
			fee_val.custom_minimum_size = Vector2(120, 0)
			fee_row.add_child(fee_val)
			fee_slider.value_changed.connect(func(v: float) -> void:
				_bid_fee = int(v)
				fee_val.text = UI.money(_bid_fee)
			)

			var wage_row := UI.hbox(12)
			ng.add_child(wage_row)
			var wage_name := UI.label("WAGE OFFER", 14, UI.TEXT, true)
			wage_name.custom_minimum_size = Vector2(130, 0)
			wage_row.add_child(wage_name)
			var w_min: int = maxi(100, int(float(demand) * 0.5 / 100.0) * 100)
			var w_max: int = maxi(w_min + 100, int(float(demand) * 1.5 / 100.0) * 100)
			var wage_slider := HSlider.new()
			wage_slider.min_value = w_min
			wage_slider.max_value = w_max
			wage_slider.step = 100
			wage_slider.value = clampf(float(_bid_wage), float(w_min), float(w_max))
			wage_slider.custom_minimum_size = Vector2(320, 32)
			wage_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			wage_slider.focus_mode = Control.FOCUS_NONE
			wage_row.add_child(wage_slider)
			var wage_val := UI.label(UI.money(_bid_wage) + "/wk", 15, UI.GOLD, true)
			wage_val.custom_minimum_size = Vector2(120, 0)
			wage_row.add_child(wage_val)
			wage_slider.value_changed.connect(func(v: float) -> void:
				_bid_wage = int(v)
				wage_val.text = UI.money(_bid_wage) + "/wk"
			)
			if _bid_notice != "":
				ng.add_child(UI.label(_bid_notice, 14, UI.RED, true))
			var submit_btn := UI.button("SUBMIT BID", Callable(self, "_on_submit_bid"), true, 44)
			submit_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			submit_btn.custom_minimum_size = Vector2(200, 44)
			ng.add_child(submit_btn)

	# Filters
	var filter_panel := UI.panel(UI.SURFACE, 12, 12, UI.OUTLINE)
	_content.add_child(filter_panel)
	var fh := UI.hbox(12)
	filter_panel.add_child(fh)
	var pos_opt := OptionButton.new()
	pos_opt.custom_minimum_size = Vector2(190, 42)
	pos_opt.add_theme_font_size_override("font_size", 15)
	pos_opt.add_item("All positions")
	for pos in PlayerData.POSITIONS:
		pos_opt.add_item(pos)
	var pos_idx := 0 if _pos_filter == "ALL" else PlayerData.POSITIONS.find(_pos_filter) + 1
	pos_opt.select(pos_idx)
	pos_opt.item_selected.connect(Callable(self, "_on_pos_filter_selected"))
	fh.add_child(pos_opt)
	var sort_opt := OptionButton.new()
	sort_opt.custom_minimum_size = Vector2(250, 42)
	sort_opt.add_theme_font_size_override("font_size", 15)
	for label_text in ["Sort: Overall (high to low)", "Sort: Asking price (low to high)", "Sort: Age (young first)", "Sort: Potential (high to low)"]:
		sort_opt.add_item(label_text)
	sort_opt.select(_sort_mode)
	sort_opt.item_selected.connect(Callable(self, "_on_sort_selected"))
	fh.add_child(sort_opt)
	var chk := CheckBox.new()
	chk.text = "Affordable only"
	chk.button_pressed = _affordable_only
	chk.focus_mode = Control.FOCUS_NONE
	chk.add_theme_font_size_override("font_size", 15)
	chk.toggled.connect(Callable(self, "_on_affordable_toggled"))
	fh.add_child(chk)

	# Candidates
	var candidates: Array = []
	for pid in _career.world.players.keys():
		var p = _career.world.players[pid]
		if p.club_id == club.id:
			continue
		# Unattached players (free agents, academy prospects) are handled by
		# their own sections, not the transfer market.
		if str(p.club_id) == "":
			continue
		if _pos_filter != "ALL" and p.position != _pos_filter:
			continue
		var fee: int = Transfers.asking_price(_career.world, p)
		if _affordable_only and fee > club.budget:
			continue
		candidates.append({"player": p, "fee": fee})
	match _sort_mode:
		1:
			candidates.sort_custom(func(a, b): return int(a["fee"]) < int(b["fee"]))
		2:
			candidates.sort_custom(func(a, b):
				if int(a["player"].age) != int(b["player"].age):
					return int(a["player"].age) < int(b["player"].age)
				return int(a["player"].overall) > int(b["player"].overall))
		3:
			candidates.sort_custom(func(a, b): return int(a["player"].potential) > int(b["player"].potential))
		_:
			candidates.sort_custom(func(a, b):
				if int(a["player"].overall) != int(b["player"].overall):
					return int(a["player"].overall) > int(b["player"].overall)
				return int(a["fee"]) < int(b["fee"]))
	var shown: int = mini(candidates.size(), 40)
	_content.add_child(UI.label("%d players match the filter  ·  showing top %d" % [candidates.size(), shown], 13, UI.MUTED))

	# Column header
	var header := UI.panel(UI.SURFACE2, 8, 10)
	_content.add_child(header)
	var hh := UI.hbox(10)
	header.add_child(hh)
	var col_name := UI.label("PLAYER", 12, UI.MUTED, true)
	col_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(col_name)
	for col_text in ["POS", "AGE", "CLUB", "OVR", "ASKING PRICE", "", "", ""]:
		var l := UI.label(col_text, 12, UI.MUTED, true)
		match col_text:
			"POS":
				l.custom_minimum_size = Vector2(56, 0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			"AGE":
				l.custom_minimum_size = Vector2(48, 0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			"CLUB":
				l.custom_minimum_size = Vector2(190, 0)
				l.clip_text = true
			"OVR":
				l.custom_minimum_size = Vector2(52, 0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			"ASKING PRICE":
				l.custom_minimum_size = Vector2(110, 0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_:
				l.custom_minimum_size = Vector2(62, 0)
		hh.add_child(l)

	for i in range(shown):
		var entry: Dictionary = candidates[i]
		var p = entry["player"]
		var fee: int = int(entry["fee"])
		var seller = _career.world.clubs.get(p.club_id)
		var check: Dictionary = Transfers.can_buy(_career.world, club, p, _career)
		var row_panel := UI.panel(UI.SURFACE, 8, 10)
		_content.add_child(row_panel)
		var h := UI.hbox(10)
		row_panel.add_child(h)
		var name_v := UI.vbox(1)
		name_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(name_v)
		var name_lbl := UI.label(p.full_name(), 15, UI.TEXT, true)
		name_lbl.clip_text = true
		name_v.add_child(name_lbl)
		var report: Dictionary = Scouting.report_for(_career, p.id)
		var assignment: Dictionary = Scouting.assignment_for(_career, p.id)
		if not report.is_empty():
			name_v.add_child(UI.label("Scout: OVR %d-%d · POT %d-%d · %s confidence" % [
				int(report["overall_lo"]), int(report["overall_hi"]), int(report["potential_lo"]),
				int(report["potential_hi"]), str(report["confidence"])], 11, UI.GREEN_LIGHT))
		elif not assignment.is_empty():
			name_v.add_child(UI.label("Scout watching · report in %d week(s)" % int(assignment.get("rounds_left", 1)), 11, UI.GOLD))
		elif not check["ok"]:
			var reason_lbl := UI.label(str(check["reason"]), 11, UI.MUTED)
			reason_lbl.clip_text = true
			name_v.add_child(reason_lbl)
		var pos_lbl := UI.label(p.position, 14, UI.GOLD, true)
		pos_lbl.custom_minimum_size = Vector2(56, 0)
		pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(pos_lbl)
		var age_lbl := UI.label(str(p.age), 14, UI.MUTED)
		age_lbl.custom_minimum_size = Vector2(48, 0)
		age_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(age_lbl)
		var club_lbl := UI.label(seller.name if seller != null else "-", 13, UI.MUTED)
		club_lbl.custom_minimum_size = Vector2(190, 0)
		club_lbl.clip_text = true
		h.add_child(club_lbl)
		var ovr_lbl := UI.label(str(p.overall), 16, _ovr_color(p.overall), true)
		ovr_lbl.custom_minimum_size = Vector2(52, 0)
		ovr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(ovr_lbl)
		var fee_lbl := UI.label(UI.money(fee), 14, UI.TEXT, true)
		fee_lbl.custom_minimum_size = Vector2(110, 0)
		fee_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(fee_lbl)
		var buy_btn := UI.small_button("BUY", Callable(self, "_on_buy_player").bind(p.id))
		buy_btn.custom_minimum_size = Vector2(62, 36)
		buy_btn.disabled = not check["ok"] or not window_open
		h.add_child(buy_btn)
		var bid_btn := UI.small_button("BID", Callable(self, "_on_start_bid").bind(p.id))
		bid_btn.custom_minimum_size = Vector2(62, 36)
		bid_btn.disabled = not check["ok"] or not window_open
		h.add_child(bid_btn)
		var loan_check: Dictionary = Loans.can_loan(_career.world, _career, p.id)
		var loan_btn := UI.small_button("LOAN", Callable(self, "_on_loan_player").bind(p.id))
		loan_btn.custom_minimum_size = Vector2(62, 36)
		loan_btn.disabled = not loan_check["ok"]
		if not loan_check["ok"]:
			loan_btn.tooltip_text = str(loan_check["reason"])
		h.add_child(loan_btn)
		var scout_check: Dictionary = Scouting.can_scout(_career.world, _career, p.id)
		var scout_btn := UI.small_button("SCOUT", Callable(self, "_on_scout_player").bind(p.id))
		scout_btn.custom_minimum_size = Vector2(62, 36)
		scout_btn.disabled = not scout_check["ok"]
		h.add_child(scout_btn)


# ---------------------------------------------------------------- Media & press

func _on_press_pick(question_index: int, option_index: int) -> void:
	if question_index < 0 or question_index >= _press_picks.size():
		return
	_press_picks[question_index] = option_index
	_show_tab("media")


func _on_press_submit() -> void:
	var res: Dictionary = Media.hold(_career, _press_picks)
	if res["ok"]:
		_media_notice = str(res["summary"])
		_press_picks = []
		_press_picks_round = -2
		_toast.text = I18N.tr2("Press conference held", "Basın toplantısı yapıldı")
		_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT)
		_toast_time = 2.5
	else:
		_media_notice = str(res["reason"])
	_show_tab("media")


func _build_media() -> void:
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label("MEDIA & PRESS", 26, UI.GOLD, true))
	head.add_child(UI.label("Press conferences shape morale, fan mood, board confidence and your reputation.", 14, UI.MUTED))

	var exp: Dictionary = Media.board_expectation(_career)
	var obj_panel := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
	_content.add_child(obj_panel)
	var ov := UI.vbox(6)
	obj_panel.add_child(ov)
	var oh := UI.hbox(10)
	ov.add_child(oh)
	oh.add_child(UI.label("BOARD EXPECTATION", 12, UI.MUTED, true))
	oh.add_child(UI.spacer())
	oh.add_child(UI.label("On track" if bool(exp["on_track"]) else "Below expectations", 14, UI.GREEN_LIGHT if bool(exp["on_track"]) else UI.RED, true))
	ov.add_child(UI.label(str(exp["label"]), 17, UI.TEXT, true))
	ov.add_child(UI.label("Current position: %s of %d  ·  Board confidence %d%%  ·  Fan confidence %d%%  ·  Manager reputation %d" % [
		_ordinal(int(exp["current_pos"])), int(exp["club_count"]), int(_career.current_club().board_confidence),
		int(_career.current_club().fan_confidence), int(_career.manager_reputation)], 14, UI.MUTED))

	if _media_notice != "":
		var notice_panel := UI.panel(UI.SURFACE2, 10, 12, UI.OUTLINE)
		_content.add_child(notice_panel)
		notice_panel.add_child(UI.wrapped_label(_media_notice, 15, UI.GOLD))

	var can: Dictionary = Media.can_hold(_career)
	if not can["ok"]:
		var msg := str(can["reason"])
		if _career.season_over():
			msg = "The season is complete. The board review has been filed; a new press cycle starts next season."
		_content.add_child(UI.label(msg, 15, UI.MUTED))
	else:
		var conf: Dictionary = Media.conference(_career)
		if not conf.is_empty():
			var round_key: int = int(conf["round"])
			if _press_picks_round != round_key or _press_picks.size() != conf["questions"].size():
				_press_picks = []
				for i in range(conf["questions"].size()):
					_press_picks.append(-1)
				_press_picks_round = round_key
			var venue_text := "at home" if bool(conf["is_home"]) else "away"
			_content.add_child(UI.wrapped_label("PRE-MATCH PRESS CONFERENCE  ·  Round %d  ·  vs %s (%s)" % [
				round_key + 1, str(conf["opponent"]), venue_text], 13, UI.MUTED))
			# Press room: broadcast backdrop (no drawn character models).
			var room := UI.panel(Color(0.08, 0.11, 0.16, 1.0), 14, 14, UI.OUTLINE)
			_content.add_child(room)
			var rv := UI.vbox(10)
			room.add_child(rv)
			var room_head := UI.hbox(10)
			rv.add_child(room_head)
			room_head.add_child(UI.label("PRESS ROOM", 12, UI.GOLD, true))
			room_head.add_child(UI.spacer())
			var live_dot := ColorRect.new()
			live_dot.color = Color("E74C3C")
			live_dot.custom_minimum_size = Vector2(8, 8)
			live_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			room_head.add_child(live_dot)
			room_head.add_child(UI.label("LIVE  ·  %s" % str(conf.get("opponent", "Matchday")), 12, UI.TEXT, true))
			var banner := ColorRect.new()
			banner.color = UI.hex_color(_career.current_club().primary_color)
			banner.custom_minimum_size = Vector2(0, 3)
			rv.add_child(banner)
			var backdrop := UI.panel(Color(0.05, 0.08, 0.13, 1.0), 10, 10)
			backdrop.custom_minimum_size = Vector2(0, 96)
			rv.add_child(backdrop)
			var bv := UI.vbox(6)
			backdrop.add_child(bv)
			var silhouettes := UI.hbox(18)
			silhouettes.alignment = BoxContainer.ALIGNMENT_CENTER
			bv.add_child(silhouettes)
			# Silhouette crowd (no facial features) + camera/mic props.
			var roles: Array[String] = ["REPORTER", "CAMERA", "REPORTER", "PRESS", "CAMERA", "REPORTER"]
			for i in range(roles.size()):
				var person := UI.vbox(2)
				person.alignment = BoxContainer.ALIGNMENT_CENTER
				person.custom_minimum_size = Vector2(72, 0)
				silhouettes.add_child(person)
				var sil_head := PanelContainer.new()
				var hs := StyleBoxFlat.new()
				hs.bg_color = Color(0.22, 0.26, 0.32, 1.0)
				hs.set_corner_radius_all(18)
				sil_head.add_theme_stylebox_override("panel", hs)
				sil_head.custom_minimum_size = Vector2(28, 28)
				sil_head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				person.add_child(sil_head)
				var sil_shoulders := PanelContainer.new()
				var ss := StyleBoxFlat.new()
				ss.bg_color = Color(0.18, 0.22, 0.28, 1.0)
				ss.corner_radius_top_left = 16
				ss.corner_radius_top_right = 16
				ss.corner_radius_bottom_left = 4
				ss.corner_radius_bottom_right = 4
				sil_shoulders.add_theme_stylebox_override("panel", ss)
				sil_shoulders.custom_minimum_size = Vector2(52, 24)
				sil_shoulders.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				person.add_child(sil_shoulders)
				var role_txt: String = roles[i]
				var role_col: Color = UI.MUTED
				if role_txt == "CAMERA":
					role_col = UI.GOLD
				person.add_child(UI.label(role_txt, 9, role_col, true))
			var mic_row := UI.hbox(8)
			mic_row.alignment = BoxContainer.ALIGNMENT_CENTER
			bv.add_child(mic_row)
			for m in range(5):
				var mic_stem := ColorRect.new()
				mic_stem.color = Color(0.35, 0.38, 0.44, 1.0)
				mic_stem.custom_minimum_size = Vector2(6, 18)
				mic_row.add_child(mic_stem)
				var mic_top := ColorRect.new()
				mic_top.color = Color(0.55, 0.58, 0.64, 1.0)
				mic_top.custom_minimum_size = Vector2(10, 6)
				mic_top.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
				mic_row.add_child(mic_top)
				var gap := Control.new()
				gap.custom_minimum_size = Vector2(18, 0)
				mic_row.add_child(gap)
			var podium := UI.panel(Color(0.14, 0.16, 0.20, 1.0), 10, 10, Color(0.45, 0.38, 0.18, 1.0))
			rv.add_child(podium)
			var podium_v := UI.vbox(4)
			podium.add_child(podium_v)
			podium_v.add_child(UI.label(str(_career.manager_name), 18, UI.TEXT, true))
			podium_v.add_child(UI.label("Manager  ·  %s" % str(conf.get("competition", _career.current_competition_name())), 12, UI.MUTED))
			podium_v.add_child(UI.label("Club microphones ready. Questions come from the press room.", 12, UI.GOLD))
			var people := UI.hbox(10)
			rv.add_child(people)
			var asked: Array = []
			for qj in conf["questions"]:
				var j: Dictionary = qj.get("journalist", {})
				var jname: String = str(j.get("name", "Journalist"))
				if not asked.has(jname):
					asked.append(jname)
					people.add_child(_press_person_card(jname, str(j.get("outlet", "Press")), Color(0.45, 0.70, 1.0, 1.0)))
			var all_picked := true
			for qi in range(conf["questions"].size()):
				var q: Dictionary = conf["questions"][qi]
				var qp := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
				_content.add_child(qp)
				var qv := UI.vbox(8)
				qp.add_child(qv)
				var j: Dictionary = q.get("journalist", {})
				var jname: String = str(j.get("name", "Journalist"))
				var jout: String = str(j.get("outlet", "Press"))
				qv.add_child(UI.label("%s  ·  %s" % [jname, jout], 12, Color(0.45, 0.70, 1.0, 1.0), true))
				qv.add_child(UI.label("Q%d.  %s" % [qi + 1, str(q["q"])], 16, UI.TEXT, true))
				var chosen: int = int(_press_picks[qi])
				if chosen < 0:
					all_picked = false
				for oi in range(q["options"].size()):
					var opt: Dictionary = q["options"][oi]
					var selected: bool = oi == chosen
					var opt_row := UI.hbox(10)
					qv.add_child(opt_row)
					var pick_btn := UI.small_button(("● " if selected else "○ ") + str(opt["text"]), Callable(self, "_on_press_pick").bind(qi, oi))
					pick_btn.custom_minimum_size = Vector2(620, 38)
					pick_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
					pick_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
					opt_row.add_child(pick_btn)
					opt_row.add_child(UI.label(str(opt["effect_text"]), 12, UI.GOLD if selected else UI.MUTED, selected))
			var submit := UI.button("HOLD PRESS CONFERENCE", Callable(self, "_on_press_submit"), true, 48)
			submit.disabled = not all_picked
			submit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			submit.custom_minimum_size = Vector2(280, 48)
			_content.add_child(submit)

	if not _career.press_history.is_empty():
		_content.add_child(UI.label("PRESS HISTORY", 12, UI.MUTED, true))
		for entry in _career.press_history.slice(0, 6):
			var ep := UI.panel(UI.SURFACE, 10, 12, UI.OUTLINE)
			_content.add_child(ep)
			var ev := UI.vbox(4)
			ep.add_child(ev)
			ev.add_child(UI.label("%s  ·  before %s (Round %d)" % [str(entry.get("date", "")), str(entry.get("opponent", "")), int(entry.get("round", 0)) + 1], 14, UI.GOLD, true))
			for a in entry.get("answers", []):
				ev.add_child(UI.wrapped_label("%s — '%s'" % [str(a.get("q", "")), str(a.get("answer", ""))], 13, UI.TEXT))
			var eff: Dictionary = entry.get("effects", {})
			ev.add_child(UI.label("Effects: morale %+d · fans %+d · board %+d · reputation %+d" % [
				int(eff.get("morale", 0)), int(eff.get("fans", 0)), int(eff.get("board", 0)), int(eff.get("rep", 0))], 12, UI.MUTED))




# ---------------------------------------------------------------- Match Analytics

func _build_analytics() -> void:
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label("MATCH ANALYTICS", 26, UI.GOLD, true))
	head.add_child(UI.label("All figures are computed from the real match simulation — no fabricated data.", 14, UI.MUTED))

	var analytics: Dictionary = _career.get_match_analytics()
	if analytics.is_empty():
		_content.add_child(UI.label("No match data yet. Play a match to unlock match analytics (heatmaps, passing network, xG/xA, PPDA).", 15, UI.MUTED))
		return

	var home: Dictionary = analytics.get("home", {})
	var away: Dictionary = analytics.get("away", {})
	var home_weak: Dictionary = analytics.get("weaknesses_home", {})
	var away_weak: Dictionary = analytics.get("weaknesses_away", {})

	# Team summary cards side by side.
	var cards := UI.hbox(14)
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(cards)
	cards.add_child(_analytics_team_card("HOME", home, UI.GOLD))
	cards.add_child(_analytics_team_card("AWAY", away, UI.RED))

	# Report text.
	var report_panel := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
	_content.add_child(report_panel)
	var rp := UI.vbox(8)
	report_panel.add_child(rp)
	rp.add_child(UI.label("MATCH REPORT", 12, UI.MUTED, true))
	for line in analytics.get("report", {}).get("summary", []):
		rp.add_child(UI.wrapped_label(line, 15, UI.TEXT))

	# xG / xA / PPDA row.
	var stats_row := UI.hbox(14)
	stats_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(stats_row)
	stats_row.add_child(_analytics_stat("EXPECTED GOALS (xG)", "%s vs %s" % [fmt_num(home.get("xg", 0.0)), fmt_num(away.get("xg", 0.0))], "Quality of chances created."))
	stats_row.add_child(_analytics_stat("EXPECTED ASSISTS (xA)", "%s vs %s" % [fmt_num(home.get("xa", 0.0)), fmt_num(away.get("xa", 0.0))], "Assist quality from real passes."))
	stats_row.add_child(_analytics_stat("PPDA", "%s vs %s" % [fmt_num(home.get("ppda", 0.0)), fmt_num(away.get("ppda", 0.0))], "Defensive actions per opponent pass (lower = higher press)."))

	# Passing network summary.
	var net_panel := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
	_content.add_child(net_panel)
	var np := UI.vbox(8)
	net_panel.add_child(np)
	np.add_child(UI.label("PASSING NETWORK (completed passes)", 12, UI.MUTED, true))
	var net_row := UI.hbox(14)
	net_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	np.add_child(net_row)
	net_row.add_child(_analytics_stat("HOME PASSES", "%d / %d (%.0f%%)" % [home.get("completed", 0), home.get("passes", 0), home.get("accuracy", 0.0)], "Completed vs attempted."))
	net_row.add_child(_analytics_stat("AWAY PASSES", "%d / %d (%.0f%%)" % [away.get("completed", 0), away.get("passes", 0), away.get("accuracy", 0.0)], "Completed vs attempted."))
	net_row.add_child(_analytics_stat("THIRD-MAN PASSES", "%d vs %d" % [home.get("third_man", 0), away.get("third_man", 0)], "Third-man combination passes."))

	# Shot map / xG locations.
	var shot_panel := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
	_content.add_child(shot_panel)
	var sp := UI.vbox(8)
	shot_panel.add_child(sp)
	sp.add_child(UI.label("SHOT MAP (xG by location)", 12, UI.MUTED, true))
	var shot_text := ""
	var hshots: Array = analytics.get("shots_home", {}).get("shots", [])
	var ashots: Array = analytics.get("shots_away", {}).get("shots", [])
	for s in hshots:
		shot_text += "· Home %s %.2f xG at (%.0f, %.0f) %s\n" % [s["player"], float(s["xg"]), float(s["x"]), float(s["z"]), s["type"]]
	for s in ashots:
		shot_text += "· Away %s %.2f xG at (%.0f, %.0f) %s\n" % [s["player"], float(s["xg"]), float(s["x"]), float(s["z"]), s["type"]]
	if shot_text == "":
		shot_text = "No shot events recorded."
	sp.add_child(UI.wrapped_label(shot_text, 13, UI.MUTED))

	# Opponent weaknesses.
	var weak_panel := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
	_content.add_child(weak_panel)
	var wp := UI.vbox(8)
	weak_panel.add_child(wp)
	wp.add_child(UI.label("OPPONENT WEAKNESS AREAS (shot locations)", 12, UI.MUTED, true))
	var weak_text := ""
	for s in home_weak.get("shots", []):
		weak_text += "· vs Away %.2f xG shot at (%.0f, %.0f)\n" % [float(s["xg"]), float(s["x"]), float(s["z"])]
	for s in away_weak.get("shots", []):
		weak_text += "· vs Home %.2f xG shot at (%.0f, %.0f)\n" % [float(s["xg"]), float(s["x"]), float(s["z"])]
	if weak_text == "":
		weak_text = "No zone data available yet."
	wp.add_child(UI.wrapped_label(weak_text, 13, UI.MUTED))

	# Heatmap grids (numeric, small).
	var hm_panel := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
	_content.add_child(hm_panel)
	var hmp := UI.vbox(8)
	hm_panel.add_child(hmp)
	hmp.add_child(UI.label("POSSESSION HEATMAP (visit counts, 12×12 grid)", 12, UI.MUTED, true))
	var hm_row := UI.hbox(14)
	hm_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hmp.add_child(hm_row)
	hm_row.add_child(_analytics_heatmap("HOME", analytics.get("heatmap_home", [])))
	hm_row.add_child(_analytics_heatmap("AWAY", analytics.get("heatmap_away", [])))


func _analytics_team_card(title: String, st: Dictionary, accent: Color) -> PanelContainer:
	var card := UI.panel(UI.SURFACE2, 14, 14, UI.OUTLINE)
	card.custom_minimum_size = Vector2(320, 220)
	var v := UI.vbox(10)
	card.add_child(v)
	v.add_child(UI.label(title, 13, accent, true))
	v.add_child(UI.label("Pos %d%%  ·  Shots %d  ·  On target %d" % [st.get("possession", 50), st.get("shots", 0), st.get("on_target", 0)], 14, UI.TEXT, true))
	v.add_child(UI.label("xG %.2f  ·  xA %.2f" % [float(st.get("xg", 0.0)), float(st.get("xa", 0.0))], 14, UI.TEXT, true))
	v.add_child(UI.label("Passes %d/%d (%.0f%%)" % [st.get("completed", 0), st.get("passes", 0), st.get("accuracy", 0.0)], 14, UI.TEXT, true))
	v.add_child(UI.label("Fouls %d  ·  Corners %d  ·  Tackles %d" % [st.get("fouls", 0), st.get("corners", 0), st.get("tackles", 0)], 13, UI.MUTED, true))
	v.add_child(UI.label("PPDA %.2f" % float(st.get("ppda", 0.0)), 13, UI.MUTED, true))
	v.add_child(UI.spacer())
	v.add_child(UI.label("3rd-man passes: %d" % int(st.get("third_man", 0)), 12, UI.MUTED, true))
	return card


func _analytics_stat(title: String, value: String, note: String) -> PanelContainer:
	var card := UI.panel(UI.SURFACE2, 10, 10, UI.OUTLINE)
	card.custom_minimum_size = Vector2(200, 110)
	var v := UI.vbox(8)
	card.add_child(v)
	v.add_child(UI.label(title, 12, UI.MUTED, true))
	v.add_child(UI.label(value, 20, UI.GOLD, true))
	v.add_child(UI.label(note, 11, UI.MUTED, true))
	v.add_child(UI.spacer())
	return card


func _analytics_heatmap(title: String, grid: Array) -> PanelContainer:
	var card := UI.panel(UI.SURFACE2, 8, 8, UI.OUTLINE)
	card.custom_minimum_size = Vector2(150, 160)
	var v := UI.vbox(6)
	card.add_child(v)
	v.add_child(UI.label(title, 11, UI.MUTED, true))
	var maxv := 1
	for row in grid:
		for c in row:
			if int(c) > maxv:
				maxv = int(c)
	var cells := GridContainer.new()
	cells.columns = 12
	cells.add_theme_constant_override("h_separation", 1)
	cells.add_theme_constant_override("v_separation", 1)
	for row in grid:
		for c in row:
			var cell := ColorRect.new()
			var intensity: float = float(int(c)) / float(maxv) if maxv > 0 else 0.0
			cell.color = Color(0.15, 0.35, 0.6, 0.35 + intensity * 0.65)
			cell.custom_minimum_size = Vector2(10, 10)
			cells.add_child(cell)
	v.add_child(cells)
	v.add_child(UI.label("max %d visits" % maxv, 10, UI.MUTED, true))
	return card


func fmt_num(v: float) -> String:
	return "%.2f" % float(v)
# ---------------------------------------------------------------- Club & Fans

func _build_commercial() -> void:
	var club = _career.current_club()
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label(I18N.tr2("CLUB & FANS", "KULÜP VE TARAFTAR"), 26, UI.GOLD, true))
	head.add_child(UI.label(I18N.tr2("Stadium commercial operations, supporter groups and partner clubs.", "Stadyum gelirleri, taraftar grupları ve iş ortağı kulüpler."), 14, UI.MUTED))
	if _club_notice != "":
		var notice_panel := UI.panel(UI.SURFACE2, 10, 12, UI.OUTLINE)
		_content.add_child(notice_panel)
		notice_panel.add_child(UI.wrapped_label(_club_notice, 15, UI.GOLD))

	var bd: Dictionary = StadiumCommercial.matchday_breakdown(_career)
	var sat: int = Fans.satisfaction(_career)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_content.add_child(grid)
	var fc := _stat_card(I18N.tr2("FAN SATISFACTION", "TARAFTAR MEMNUNİYETİ"), "%d%%" % sat, I18N.tr2("Fan confidence %d%%" % int(club.fan_confidence), "Taraftar güveni %%%d" % int(club.fan_confidence)))
	(fc.get_child(0) as VBoxContainer).add_child(UI.progress(sat, UI.GREEN_LIGHT))
	grid.add_child(fc)
	grid.add_child(_stat_card(I18N.tr2("HOME ATTENDANCE", "İÇ SAHA SEYİRCİSİ"), "%d / %d" % [int(bd["attendance"]), int(bd["capacity"])], I18N.tr2("Ticket price €%d  ·  demand %d%%" % [int(bd["ticket_price"]), int(round(float(bd["occupancy"]) * 100.0))], "Bilet fiyatı €%d  ·  talep %%%d" % [int(bd["ticket_price"]), int(round(float(bd["occupancy"]) * 100.0))])))
	grid.add_child(_stat_card(I18N.tr2("MATCHDAY REVENUE", "MAÇ GÜNÜ GELİRİ"), UI.money(int(bd["total"])), I18N.tr2("Gate %s + VIP %s + shop %s" % [UI.money(int(bd["gate"])), UI.money(int(bd["vip"])), UI.money(int(bd["shop"]))], "Gişe %s + VIP %s + mağaza %s" % [UI.money(int(bd["gate"])), UI.money(int(bd["vip"])), UI.money(int(bd["shop"]))])))

	# Supporter groups and tifo.
	_content.add_child(UI.label(I18N.tr2("SUPPORTER GROUPS", "TARAFTAR GRUPLARI"), 12, UI.MUTED, true))
	var fan_panel := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
	_content.add_child(fan_panel)
	var fv := UI.vbox(8)
	fan_panel.add_child(fv)
	var fstate: Dictionary = Fans.ensure(_career)
	for g in fstate.get("groups", []):
		if not (g is Dictionary):
			continue
		var grow := UI.hbox(10)
		fv.add_child(grow)
		var gl := UI.label(str(g.get("name", "")), 14, UI.TEXT, true)
		gl.custom_minimum_size = Vector2(200, 0)
		grow.add_child(gl)
		var mood: int = clampi(int(g.get("mood", 50)), 0, 100)
		var gbar := UI.progress(mood, UI.GOLD if mood >= 50 else UI.RED)
		gbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grow.add_child(gbar)
		var gv := UI.label("%d%%  ·  %s %d" % [mood, I18N.tr2("influence", "etki"), int(g.get("influence", 0))], 12, UI.MUTED)
		gv.custom_minimum_size = Vector2(130, 0)
		gv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grow.add_child(gv)
	var protests: Array = Fans.active_protests(_career)
	if not protests.is_empty():
		fv.add_child(UI.wrapped_label(I18N.tr2("Active protest: %s  ·  %d week(s) remaining" % [str(protests[0].get("reason", "Supporter protest")), int(protests[0].get("weeks_left", 0))], "Aktif protesto: %s  ·  %d hafta kaldı" % [str(protests[0].get("reason", "Taraf protestosu")), int(protests[0].get("weeks_left", 0))]), 13, UI.RED))
	var tifo: Dictionary = Fans.active_tifo(_career)
	if not tifo.is_empty():
		fv.add_child(UI.label(I18N.tr2("Prepared display: %s (next home match)" % str(tifo.get("label", "Tifo")), "Hazırlanan gösteri: %s (sıradaki iç saha maçı)" % str(tifo.get("label", "Tifo"))), 13, UI.GOLD))
	var tifo_row := UI.hbox(8)
	fv.add_child(tifo_row)
	for style in Fans.TIFO_STYLES.keys():
		var tifodef: Dictionary = Fans.TIFO_STYLES[style]
		var tbtn := UI.small_button("%s  ·  %s" % [str(tifodef["label"]), UI.money(int(tifodef["cost"]))], Callable(self, "_on_organize_tifo").bind(str(style)))
		tbtn.disabled = not Fans.active_tifo(_career).is_empty() or sat < 50 or int(club.budget) < int(tifodef["cost"])
		tifo_row.add_child(tbtn)

	# Commercial facilities and ticket pricing.
	_content.add_child(UI.label(I18N.tr2("STADIUM COMMERCIAL", "STADYUM TİCARİ ALANLARI"), 12, UI.MUTED, true))
	var price_panel := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
	_content.add_child(price_panel)
	var pv := UI.vbox(8)
	price_panel.add_child(pv)
	var ph := UI.hbox(10)
	pv.add_child(ph)
	ph.add_child(UI.label(I18N.tr2("TICKET PRICE", "BİLET FİYATI"), 12, UI.MUTED, true))
	ph.add_child(UI.spacer())
	ph.add_child(UI.label("€%d  ·  %s %d%%" % [StadiumCommercial.ticket_price(_career), I18N.tr2("demand", "talep"), int(round(StadiumCommercial.attendance_factor(_career) * 100.0))], 14, UI.GOLD, true))
	var p_row := UI.hbox(8)
	pv.add_child(p_row)
	for price in [10, 20, 30, 50]:
		var pb := UI.small_button("€%d" % price, Callable(self, "_on_set_ticket_price").bind(price))
		pb.disabled = StadiumCommercial.ticket_price(_career) == price
		p_row.add_child(pb)
	var mem_on: bool = StadiumCommercial.memberships_enabled(_career)
	p_row.add_child(UI.small_button(I18N.tr2("MEMBERSHIPS: ON", "ÜYELİK: AÇIK") if mem_on else I18N.tr2("MEMBERSHIPS: OFF", "ÜYELİK: KAPALI"), Callable(self, "_on_toggle_memberships")))
	pv.add_child(UI.label(I18N.tr2("Membership income %s per home match  ·  operating costs %s per week" % [UI.money(int(bd["membership"])), UI.money(StadiumCommercial.operating_costs(_career))], "Üyelik geliri maç başına %s  ·  işletme gideri haftada %s" % [UI.money(int(bd["membership"])), UI.money(StadiumCommercial.operating_costs(_career))]), 12, UI.MUTED))

	for key in StadiumCommercial.FACILITIES.keys():
		var def: Dictionary = StadiumCommercial.FACILITIES[key]
		var lv: int = StadiumCommercial.level(_career, key)
		var check: Dictionary = StadiumCommercial.can_upgrade(_career, key)
		var cost: int = int(check.get("cost", StadiumCommercial.upgrade_cost(_career, key)))
		var fpanel := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
		_content.add_child(fpanel)
		var frow := UI.hbox(14)
		fpanel.add_child(frow)
		var fcol := UI.vbox(4)
		fcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frow.add_child(fcol)
		var trow := UI.hbox(10)
		fcol.add_child(trow)
		trow.add_child(UI.label(str(def["label"]), 17, UI.TEXT, true))
		trow.add_child(UI.label("Lv %d / %d" % [lv, StadiumCommercial.MAX_LEVEL], 13, UI.GOLD if lv > 0 else UI.MUTED, true))
		fcol.add_child(UI.label(str(def["desc"]), 13, UI.MUTED))
		if lv >= StadiumCommercial.MAX_LEVEL:
			fcol.add_child(UI.label(I18N.tr2("Fully upgraded", "Tam geliştirildi"), 12, UI.GREEN_LIGHT))
		elif not bool(check["ok"]):
			fcol.add_child(UI.label(str(check["reason"]), 12, UI.RED))
		else:
			fcol.add_child(UI.label(I18N.tr2("Next level: %s  ·  +%s / week" % [UI.money(cost), UI.money(int(def.get("weekly_cost", 0)))], "Sonraki seviye: %s  ·  +%s / hafta" % [UI.money(cost), UI.money(int(def.get("weekly_cost", 0)))]), 12, UI.GREEN_LIGHT))
		var ubtn := UI.button(I18N.tr2("UPGRADE  ·  %s" % UI.money(cost), "GELİŞTİR  ·  %s" % UI.money(cost)) if lv < StadiumCommercial.MAX_LEVEL else I18N.tr2("MAX LEVEL", "MAKS SEVİYE"), Callable(self, "_on_upgrade_commercial").bind(str(key)), false, 44)
		ubtn.custom_minimum_size = Vector2(200, 44)
		ubtn.disabled = not bool(check["ok"])
		frow.add_child(ubtn)

	# Partner clubs.
	_content.add_child(UI.label(I18N.tr2("PARTNER CLUBS", "İŞ ORTAĞI KULÜPLER"), 12, UI.MUTED, true))
	var active_partners: Array = PartnerClubs.active_partners(_career)
	var ppanel := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
	_content.add_child(ppanel)
	var ppv := UI.vbox(8)
	ppanel.add_child(ppv)
	if active_partners.is_empty():
		ppv.add_child(UI.label(I18N.tr2("No active partnership agreements.", "Aktif ortaklık anlaşması yok."), 13, UI.MUTED))
	else:
		for item in active_partners:
			var prow := UI.hbox(10)
			ppv.add_child(prow)
			var pcol := UI.vbox(2)
			pcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			prow.add_child(pcol)
			pcol.add_child(UI.label("%s  ·  %s" % [str(item.get("club_name", "")), str(item.get("kind_label", item.get("kind", "")))], 14, UI.TEXT, true))
			pcol.add_child(UI.label(I18N.tr2("%d season(s) left  ·  %s / week" % [PartnerClubs.seasons_left(_career, item), UI.money(int(item.get("weekly_income", 0)))], "%d sezon kaldı  ·  %s / hafta" % [PartnerClubs.seasons_left(_career, item), UI.money(int(item.get("weekly_income", 0)))]), 12, UI.MUTED))
			prow.add_child(UI.small_button(I18N.tr2("RENEW", "YENİLE"), Callable(self, "_on_partner_renew").bind(str(item.get("club_id", "")))))
			prow.add_child(UI.small_button(I18N.tr2("END", "BİTİR"), Callable(self, "_on_partner_terminate").bind(str(item.get("club_id", "")))))
	var cands: Array = PartnerClubs.candidates(_career.world, _career, 3)
	if not cands.is_empty():
		ppv.add_child(UI.divider())
		ppv.add_child(UI.label(I18N.tr2("SHORTLISTED CLUBS", "KISA LİSTE"), 12, UI.MUTED, true))
		for cand in cands:
			var crow := UI.vbox(3)
			ppv.add_child(crow)
			crow.add_child(UI.label("%s  ·  %s %d" % [str(cand.get("club_name", "")), I18N.tr2("reputation", "itibar"), int(cand.get("reputation", 0))], 14, UI.TEXT, true))
			var btns := UI.hbox(6)
			crow.add_child(btns)
			for kind in PartnerClubs.KINDS.keys():
				var kdef: Dictionary = PartnerClubs.KINDS[kind]
				var fee: int = int(cand.get("fees", {}).get(kind, PartnerClubs.setup_fee(_career, str(cand.get("club_id", "")), str(kind))))
				var pbtn := UI.small_button("%s  %s" % [str(kdef["label"]), UI.money(fee)], Callable(self, "_on_partner_propose").bind(str(cand.get("club_id", "")), str(kind)))
				pbtn.disabled = active_partners.size() >= PartnerClubs.MAX_ACTIVE or int(club.budget) < fee or int(club.board_confidence) < PartnerClubs.MIN_BOARD_CONFIDENCE
				btns.add_child(pbtn)

	if not _career.special_events.is_empty():
		var epanel := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
		_content.add_child(epanel)
		var ev := UI.vbox(6)
		epanel.add_child(ev)
		ev.add_child(UI.label(I18N.tr2("RECENT CLUB EVENTS", "SON KULÜP OLAYLARI"), 12, UI.MUTED, true))
		for entry in _career.special_events.slice(0, 8):
			if entry is Dictionary:
				ev.add_child(UI.wrapped_label("%s  ·  %s" % [str(entry.get("date", "")), str(entry.get("text", ""))], 12, UI.MUTED))

	# ---------------------------------------------------------------- Medical centre (workload & rehab)
	_content.add_child(UI.label(I18N.tr2("MEDICAL CENTRE", "TIBBI MERKEZ"), 12, UI.MUTED, true))
	var mpanel := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
	_content.add_child(mpanel)
	var mv := UI.vbox(6)
	mpanel.add_child(mv)
	var msum: Dictionary = Medical.summary(_career.world, _career)
	mv.add_child(UI.label(I18N.tr2("Injured %d  ·  High workload risk %d  ·  Active treatments %d" % [
		int(msum.get("injured", 0)), int(msum.get("high_risk", 0)), int(msum.get("treatments", 0))], "Yaralı %d  ·  Yüksek iş yükü riski %d  ·  Aktif tedavi %d" % [
		int(msum.get("injured", 0)), int(msum.get("high_risk", 0)), int(msum.get("treatments", 0))]), 13, UI.MUTED))
	var wl: Array = Medical.workload_report(_career.world, _career)
	for row in wl.slice(0, 4):
		if row is Dictionary:
			var mrow := UI.hbox(8)
			mv.add_child(mrow)
			mrow.add_child(UI.label(str(row.get("name", "-")), 13, UI.TEXT, true))
			mrow.add_child(UI.spacer())
			mrow.add_child(UI.label(I18N.tr2("fitness %d  ·  risk %d%%" % [int(row.get("fitness", 0)), int(round(float(row.get("risk", 0)) * 100.0))], "form %d  ·  risk %%%d" % [int(row.get("fitness", 0)), int(round(float(row.get("risk", 0)) * 100.0))]), 12, UI.MUTED))

	# ---------------------------------------------------------------- Club history (rivals & records)
	_content.add_child(UI.label(I18N.tr2("CLUB HISTORY", "KULÜP TARİHÇESİ"), 12, UI.MUTED, true))
	var hpanel := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
	_content.add_child(hpanel)
	var hv := UI.vbox(6)
	hpanel.add_child(hv)
	var rivals: Array = ClubHistory.rivals(_career.world, _career)
	var rival_names: Array = []
	for r in rivals:
		if r is Dictionary:
			rival_names.append(str(r.get("club_name", "")))
	hv.add_child(UI.label(I18N.tr2("Rivals: %s" % ", ".join(rival_names), "Rakip(ler): %s" % ", ".join(rival_names)), 13, UI.MUTED))
	var rec: Dictionary = ClubHistory.records(_career)
	hv.add_child(UI.label(I18N.tr2("Best finish %d  ·  Titles %d  ·  Highest points %d" % [
		int(rec.get("best_finish", 0)), int(rec.get("titles", 0)), int(rec.get("highest_points", 0))], "En iyi sıralama %d  ·  Şampiyonluk %d  ·  En yüksek puan %d" % [
		int(rec.get("best_finish", 0)), int(rec.get("titles", 0)), int(rec.get("highest_points", 0))]), 13, UI.MUTED))

	# ---------------------------------------------------------------- Stats history (archived seasons)
	_content.add_child(UI.label(I18N.tr2("STATS HISTORY", "İSTATİSTİK TARİHÇESİ"), 12, UI.MUTED, true))
	var spanel := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
	_content.add_child(spanel)
	var sv := UI.vbox(6)
	spanel.add_child(sv)
	var ssum: Dictionary = StatsHistory.summary(_career)
	sv.add_child(UI.label(I18N.tr2("Seasons archived %d  ·  Best finish %d  ·  Titles %d" % [
		int(ssum.get("seasons_archived", 0)), int(ssum.get("best_finish", 0)), int(ssum.get("titles", 0))], "Arşivlenen sezon %d  ·  En iyi sıralama %d  ·  Şampiyonluk %d" % [
		int(ssum.get("seasons_archived", 0)), int(ssum.get("best_finish", 0)), int(ssum.get("titles", 0))]), 13, UI.MUTED))

	# ---------------------------------------------------------------- Club management (chairman, board, TD)
	_content.add_child(UI.label(I18N.tr2("CLUB MANAGEMENT", "KULÜP YÖNETİMİ"), 12, UI.MUTED, true))
	var cpanel := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
	_content.add_child(cpanel)
	var cv := UI.vbox(6)
	cpanel.add_child(cv)
	var chairman: Dictionary = ClubManagement.chairman(_career)
	cv.add_child(UI.label(I18N.tr2("Chairman: %s" % str(chairman.get("name", "-")), "Başkan: %s" % str(chairman.get("name", "-"))), 13, UI.MUTED))
	var members: Array = ClubManagement.board_members(_career)
	cv.add_child(UI.label(I18N.tr2("Board members: %d" % members.size(), "Yönetim üyesi: %d" % members.size()), 13, UI.MUTED))
	var has_td: bool = ClubManagement.has_td(_career)
	cv.add_child(UI.label(I18N.tr2("Technical director: %s" % (I18N.tr2("appointed", "atadı") if has_td else I18N.tr2("none", "yok")), "Teknik direktör: %s" % (I18N.tr2("atadı", "atadı") if has_td else I18N.tr2("yok", "yok"))), 13, UI.MUTED))


func _on_organize_tifo(style: String) -> void:
	var res: Dictionary = Fans.organize_tifo(_career, style)
	_club_notice = str(res.get("text", "")) if bool(res.get("ok", false)) else str(res.get("reason", "Could not organise display."))
	_show_tab("commercial")


func _on_set_ticket_price(price: int) -> void:
	var res: Dictionary = StadiumCommercial.set_ticket_price(_career, price)
	_club_notice = I18N.tr2("Ticket price set to €%d." % price, "Bilet fiyatı €%d olarak ayarlandı." % price) if bool(res.get("ok", false)) else str(res.get("reason", "Ticket price rejected."))
	_show_tab("commercial")


func _on_toggle_memberships() -> void:
	var enable: bool = not StadiumCommercial.memberships_enabled(_career)
	var res: Dictionary = StadiumCommercial.set_memberships_enabled(_career, enable)
	_club_notice = (I18N.tr2("Membership programme launched.", "Üyelik programı başlatıldı.") if enable else I18N.tr2("Membership programme closed.", "Üyelik programı kapatıldı.")) if bool(res.get("ok", false)) else str(res.get("reason", "Could not change memberships."))
	_show_tab("commercial")


func _on_upgrade_commercial(key: String) -> void:
	var res: Dictionary = StadiumCommercial.upgrade_facility(_career, key)
	_club_notice = str(res.get("text", "")) if bool(res.get("ok", false)) else str(res.get("reason", "Upgrade rejected."))
	_show_tab("commercial")


func _on_partner_propose(club_id: String, kind: String) -> void:
	var res: Dictionary = PartnerClubs.propose(_career, club_id, kind, 2)
	_club_notice = str(res.get("text", "")) if bool(res.get("ok", false)) else str(res.get("reason", "Partnership rejected."))
	_show_tab("commercial")


func _on_partner_renew(club_id: String) -> void:
	var res: Dictionary = PartnerClubs.renew(_career, club_id, 2)
	_club_notice = str(res.get("text", "")) if bool(res.get("ok", false)) else str(res.get("reason", "Renewal rejected."))
	_show_tab("commercial")


func _on_partner_terminate(club_id: String) -> void:
	var res: Dictionary = PartnerClubs.terminate(_career, club_id)
	_club_notice = str(res.get("text", "")) if bool(res.get("ok", false)) else str(res.get("reason", "Termination rejected."))
	_show_tab("commercial")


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
		if row == null or not (row is Dictionary):
			continue
		var is_user: bool = bool(row.get("is_user", false))
		var color: Color = UI.GOLD if is_user else UI.TEXT
		var club_cell: String = str(row.get("club_name", "-")) + ("   ◀" if is_user else "")
		var gd_val := int(row.get("gd", 0))
		var cells := [
			str(row.get("pos", "-")),
			club_cell,
			str(row.get("played", 0)),
			str(row.get("won", 0)),
			str(row.get("drawn", 0)),
			str(row.get("lost", 0)),
			str(row.get("gf", 0)),
			str(row.get("ga", 0)),
			("+%d" % gd_val) if gd_val >= 0 else str(gd_val),
			str(row.get("pts", 0)),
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

	# ---------------- National cup
	var cup: Dictionary = _career.cup
	if not cup.is_empty():
		var cp := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
		_content.add_child(cp)
		var cv := UI.vbox(6)
		cp.add_child(cv)
		var ch := UI.hbox(12)
		cv.add_child(ch)
		ch.add_child(UI.label("NATIONAL CUP", 12, UI.MUTED, true))
		ch.add_child(UI.label(str(cup.get("name", "Cup")), 17, UI.GOLD, true))
		ch.add_child(UI.spacer())
		ch.add_child(UI.label(Cup.user_status(_career), 14, UI.TEXT, true))
		cv.add_child(UI.label("Round %d of %d  ·  Prize earned %s  ·  %s" % [
			int(cup.get("round_index", 0)), int(cup.get("rounds_total", 0)), UI.money(int(cup.get("prize_earned", 0))),
			"Knocked out." if bool(cup.get("user_out", false)) else "Still in the cup."], 13, UI.MUTED))
		if str(cup.get("notice", "")) != "":
			cv.add_child(UI.label(str(cup["notice"]), 14, UI.GOLD))
		var shown_ties := 0
		for tie in cup.get("ties", []):
			if shown_ties >= 8:
				break
			if tie == null or not (tie is Array) or tie.size() < 2:
				continue
			var home_id := str(tie[0])
			var away_id := str(tie[1])
			var th = _career.world.clubs.get(home_id)
			var ta = _career.world.clubs.get(away_id)
			if th == null and ta == null:
				continue
			var is_user: bool = home_id == _career.club_id or away_id == _career.club_id
			cv.add_child(UI.label("%s  vs  %s" % [th.name if th != null else "BYE", ta.name if ta != null else "BYE"], 14, UI.GOLD if is_user else UI.TEXT, is_user))
			shown_ties += 1
		if not _career.cup_history.is_empty():
			var last: Dictionary = _career.cup_history[_career.cup_history.size() - 1]
			cv.add_child(UI.label("Last season's cup: %s (%d)" % [str(last.get("winner", "-")), int(last.get("season", 0))], 13, UI.MUTED))

	# ---------------- Continental competitions
	var cont: Dictionary = _career.continental
	if not cont.is_empty():
		var ep := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
		_content.add_child(ep)
		var ev := UI.vbox(6)
		ep.add_child(ev)
		var eh := UI.hbox(12)
		ev.add_child(eh)
		eh.add_child(UI.label("CONTINENTAL", 12, UI.MUTED, true))
		var uck := str(cont.get("user_comp", ""))
		eh.add_child(UI.label(Continental.user_comp_name(_career), 17, UI.GOLD, true))
		eh.add_child(UI.spacer())
		eh.add_child(UI.label(Continental.user_status(_career), 14, UI.TEXT, true))
		var ucomp: Dictionary = Continental.user_competition(_career).get("comp", {})
		ev.add_child(UI.label("Matchday %d of %d  ·  Prize earned %s" % [
			int(cont.get("matchday", 0)), Continental.total_matchdays(cont), UI.money(int(ucomp.get("prize_earned", 0)))], 13, UI.MUTED))
		var user_cc := str(_career.current_league().country_code)
		ev.add_child(UI.label("Country coefficient: %s  ·  rank #%d  ·  %d pts" % [user_cc,
			Continental.country_rank(_career, user_cc), Continental.country_coefficient(_career, user_cc)], 13, UI.MUTED))
		var gi: int = Continental.user_group_index(_career)
		if gi >= 0:
			var gtable: Array = Continental.group_table(_career, uck, gi)
			for row in gtable:
				if row == null or not (row is Dictionary):
					continue
				var club_id := str(row.get("club_id", ""))
				var gcl = _career.world.clubs.get(club_id)
				var is_user: bool = club_id != "" and club_id == _career.club_id
				var gf := int(row.get("gf", 0))
				var ga := int(row.get("ga", 0))
				ev.add_child(UI.label("%d. %s  P%d  GD %+d  %d pts" % [
					int(row.get("pos", 0)),
					gcl.short_name if gcl != null else club_id,
					int(row.get("played", 0)),
					gf - ga,
					int(row.get("pts", 0))
				], 14, UI.GOLD if is_user else UI.TEXT, is_user))
		if not _career.continental_history.is_empty():
			var lastc: Dictionary = _career.continental_history[_career.continental_history.size() - 1]
			var parts: Array = []
			for key in lastc.keys():
				if key == "season":
					continue
				var entry: Dictionary = lastc.get(key, {})
				if typeof(entry) == TYPE_DICTIONARY and str(entry.get("winner", "")) != "":
					parts.append("%s: %s" % [str(entry.get("name", key)), str(entry["winner"])])
			if not parts.is_empty():
				ev.add_child(UI.label("Last season (%d) - %s" % [int(lastc.get("season", 0)), ", ".join(parts)], 13, UI.MUTED))


# ---------------------------------------------------------------- Training

func _on_training_focus(focus: String) -> void:
	_career.training_focus = focus
	_show_tab("training")


func _build_training() -> void:
	const Training = preload("res://scripts/core/training.gd")
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label("TRAINING", 26, UI.GOLD, true))
	head.add_child(UI.label("Weekly focus. Applied after every match; affects attributes, fitness, injuries and morale.", 14, UI.MUTED))

	var focus_panel := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	_content.add_child(focus_panel)
	var fv := UI.vbox(10)
	focus_panel.add_child(fv)
	fv.add_child(UI.label("WEEKLY FOCUS", 12, UI.MUTED, true))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	fv.add_child(grid)
	for focus in Training.FOCUS_ORDER:
		var active: bool = focus == _career.training_focus
		var b := UI.button(Training.label_of(focus), Callable(self, "_on_training_focus").bind(focus), active, 46)
		b.custom_minimum_size = Vector2(170, 46)
		grid.add_child(b)

	var rep: Dictionary = _career.last_training
	var report_panel := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	_content.add_child(report_panel)
	var rv := UI.vbox(8)
	report_panel.add_child(rv)
	rv.add_child(UI.label("LAST WEEK REPORT", 12, UI.MUTED, true))
	if rep.is_empty():
		rv.add_child(UI.label("No training week has been played yet. Play a match to advance the week.", 14, UI.MUTED))
		return
	rv.add_child(UI.label("Focus: %s   ·   %d improvements   ·   %d injuries" % [Training.label_of(str(rep.get("focus", "balanced"))), rep.get("improved", []).size(), rep.get("injuries", []).size()], 15, UI.TEXT, true))
	var list := UI.vbox(4)
	rv.add_child(list)
	for entry in rep.get("improved", []).slice(0, 12):
		var p = _career.world.players.get(str(entry[0]))
		if p == null:
			continue
		var row := UI.hbox(10)
		var name_lbl := UI.label(p.full_name(), 14, UI.TEXT, true)
		name_lbl.custom_minimum_size = Vector2(240, 0)
		row.add_child(name_lbl)
		row.add_child(UI.label("%s  %d → %d" % [str(entry[1]).capitalize(), int(entry[2]), int(entry[3])], 14, UI.GREEN_LIGHT))
		list.add_child(row)
	for pid in rep.get("injuries", []):
		var p2 = _career.world.players.get(str(pid))
		if p2 != null:
			list.add_child(UI.label("Injury: %s" % p2.full_name(), 14, UI.RED))


func _build_talk_panel(p) -> PanelContainer:
	var talk_panel := UI.panel(UI.SURFACE, 14, 18, UI.OUTLINE)
	var tv := UI.vbox(8)
	talk_panel.add_child(tv)
	var th := UI.hbox(12)
	tv.add_child(th)
	th.add_child(UI.label("MANAGER & PLAYER TALKS", 12, UI.MUTED, true))
	th.add_child(UI.spacer())
	var rel: int = Talks.relation(_career, p.id)
	th.add_child(UI.label("Relationship %d / 100" % rel, 14, UI.GREEN_LIGHT if rel >= 60 else (UI.RED if rel < 40 else UI.TEXT), true))
	tv.add_child(UI.progress(rel, UI.GREEN_LIGHT if rel >= 60 else (UI.RED if rel < 40 else UI.GOLD)))
	if _career.transfer_requests.has(p.id):
		tv.add_child(UI.label("TRANSFER REQUEST  ·  %s" % str(_career.transfer_requests[p.id].get("reason", "Wants to leave")), 14, UI.RED, true))
	var promise: Dictionary = Talks.active_promise(_career, p.id)
	if not promise.is_empty():
		tv.add_child(UI.label("Playing-time promise: %d / %d appearances needed by round %d" % [
			int(promise.get("kept", 0)), int(promise.get("needed", 3)), int(promise.get("due_round", 0)) + 1], 13, UI.GOLD, true))
	if _player_notice != "":
		tv.add_child(UI.wrapped_label(_player_notice, 14, UI.GOLD))
	var can: Dictionary = Talks.can_talk(_career, p.id)
	if not can["ok"]:
		tv.add_child(UI.label(str(can["reason"]), 13, UI.MUTED))
	else:
		for opt in Talks.options(_career, p.id):
			var orow := UI.hbox(12)
			tv.add_child(orow)
			var tbtn := UI.small_button(str(opt["label"]), Callable(self, "_on_player_talk").bind(str(opt["kind"])))
			tbtn.custom_minimum_size = Vector2(320, 38)
			tbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			orow.add_child(tbtn)
			var hint := UI.wrapped_label(str(opt["hint"]), 12, UI.MUTED)
			hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			orow.add_child(hint)
	var hist: Array = _career.player_talks.get(p.id, [])
	if not hist.is_empty():
		tv.add_child(UI.divider())
		tv.add_child(UI.label("RECENT TALKS", 12, UI.MUTED, true))
		for entry in hist.slice(0, 3):
			var eff: Dictionary = entry.get("effects", {})
			tv.add_child(UI.wrapped_label("%s — %s  (morale %+d · form %+d · relationship %+d)" % [
				str(entry.get("date", "")), str(entry.get("outcome", "")),
				int(eff.get("morale", 0)), int(eff.get("form", 0)), int(eff.get("relation", 0))], 13, UI.TEXT))
	return talk_panel


func _on_player_talk(kind: String) -> void:
	var pid: String = _current_player_id
	var res: Dictionary = Talks.talk(_career, pid, kind)
	if bool(res.get("ok", false)):
		_player_notice = str(res["text"])
		_toast.text = I18N.tr2("Talk held", "Görüşme yapıldı")
		_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT)
	else:
		_player_notice = str(res.get("reason", "Not possible."))
		_toast.text = I18N.tr2("No message sent", "Mesaj gönderilmedi")
		_toast.add_theme_color_override("font_color", UI.GOLD)
	_toast_time = 2.5
	_player_notice_pid = pid
	_show_player(pid)


# ---------------------------------------------------------------- Staff

func _on_hire_staff(candidate_id: String) -> void:
	var res: Dictionary = Staff.hire(_career, candidate_id)
	_staff_notice = ("Hired %s." % str(res.get("name", ""))) if bool(res.get("ok", false)) else ("Cannot hire: %s" % str(res.get("reason", "")))
	_show_tab("staff")


func _on_fire_staff(role: String) -> void:
	var res: Dictionary = Staff.fire(_career, role)
	_staff_notice = ("%s dismissed." % str(res.get("name", ""))) if bool(res.get("ok", false)) else str(res.get("reason", ""))
	_show_tab("staff")


func _build_staff() -> void:
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label("STAFF", 26, UI.GOLD, true))
	head.add_child(UI.label("Weekly wages %s  ·  %s" % [UI.money(Staff.weekly_wage(_career)), _career.date_string()], 14, UI.MUTED))
	_content.add_child(UI.wrapped_label("Specialists improve the systems they own: coaching speeds development, fitness restores condition, the scout sharpens reports and the physio shortens injuries. Wages are paid every week from the club budget.", 13, UI.MUTED))
	if _staff_notice != "":
		var np := UI.panel(UI.SURFACE2, 10, 12, UI.OUTLINE)
		_content.add_child(np)
		np.add_child(UI.wrapped_label(_staff_notice, 15, UI.GOLD))
	_content.add_child(UI.label("YOUR STAFF", 16, UI.TEXT, true))
	for role in Staff.ROLES:
		var row := UI.panel(UI.SURFACE, 8, 10)
		_content.add_child(row)
		var h := UI.hbox(10)
		row.add_child(h)
		var v := UI.vbox(1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UI.label(str(Staff.ROLE_LABELS[role]), 15, UI.TEXT, true))
		if _career.staff.has(role):
			var m: Dictionary = _career.staff[role]
			v.add_child(UI.label("%s  ·  quality %d  ·  %s/wk  ·  %d yr" % [str(m["name"]), int(m["quality"]), UI.money(int(m["wage"])), int(m["years"])], 13, UI.MUTED))
			h.add_child(UI.button("DISMISS", Callable(self, "_on_fire_staff").bind(role), false, 40))
		else:
			v.add_child(UI.label("Vacant - " + str(Staff.ROLE_EFFECT[role]), 13, UI.MUTED))
	_content.add_child(UI.label("CANDIDATES", 16, UI.TEXT, true))
	if _career.staff_pool.is_empty():
		_content.add_child(UI.label("No candidates available right now.", 14, UI.MUTED))
	for cand in _career.staff_pool:
		var role2: String = str(cand["role"])
		var row2 := UI.panel(UI.SURFACE, 8, 10)
		_content.add_child(row2)
		var h2 := UI.hbox(10)
		row2.add_child(h2)
		var v2 := UI.vbox(1)
		v2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h2.add_child(v2)
		v2.add_child(UI.label("%s  ·  %s" % [str(cand["name"]), str(Staff.ROLE_LABELS[role2])], 15, UI.TEXT, true))
		v2.add_child(UI.label("Quality %d  ·  %s/wk  ·  %d seasons" % [int(cand["quality"]), UI.money(int(cand["wage"])), int(cand["years"])], 13, UI.MUTED))
		var can: bool = not _career.staff.has(role2)
		var b := UI.button("HIRE", Callable(self, "_on_hire_staff").bind(str(cand["id"])), can, 40)
		b.disabled = not can
		h2.add_child(b)

# ---------------------------------------------------------------- Boardroom

func _on_request_funds(kind: String) -> void:
	var res: Dictionary = Boardroom.request_funds(_career, kind)
	var text: String = str(res.get("text", ""))
	if text == "":
		text = "Boardroom: " + str(res.get("reason", "Request not possible."))
	_board_notice = text
	_toast.text = I18N.tr2("Request approved", "Talep onaylandı") if bool(res.get("ok", false)) else I18N.tr2("Request reviewed", "Talep değerlendirildi")
	_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT if bool(res.get("ok", false)) else UI.GOLD)
	_toast_time = 2.5
	_show_tab("boardroom")


func _on_upgrade_facility(key: String) -> void:
	var res: Dictionary = Boardroom.upgrade_facility(_career, key)
	if bool(res.get("ok", false)):
		_board_notice = str(res.get("text", ""))
		_toast.text = I18N.tr2("Facility upgraded", "Tesis yükseltildi")
		_toast.add_theme_color_override("font_color", UI.GREEN_LIGHT)
	else:
		_board_notice = "Boardroom: " + str(res.get("reason", "Upgrade not possible."))
		_toast.text = I18N.tr2("Upgrade unavailable", "Yükseltme yapılamıyor")
		_toast.add_theme_color_override("font_color", UI.GOLD)
	_toast_time = 2.5
	_show_tab("boardroom")


func _build_board() -> void:
	var club = _career.current_club()
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label("BOARDROOM", 26, UI.GOLD, true))
	head.add_child(UI.label("Board requests, club facilities and their effect on the season.", 14, UI.MUTED))

	if _board_notice != "":
		var np := UI.panel(UI.SURFACE2, 10, 12, UI.OUTLINE)
		_content.add_child(np)
		np.add_child(UI.wrapped_label(_board_notice, 15, UI.GOLD))

	var exp: Dictionary = Media.board_expectation(_career)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_content.add_child(grid)
	var bc := _stat_card("BOARD CONFIDENCE", "%d%%" % int(club.board_confidence), str(exp["label"]))
	(bc.get_child(0) as VBoxContainer).add_child(UI.progress(club.board_confidence, UI.GOLD))
	grid.add_child(bc)
	var fc := _stat_card("FAN CONFIDENCE", "%d%%" % int(club.fan_confidence), "Current position: %s" % _ordinal(int(exp["current_pos"])))
	(fc.get_child(0) as VBoxContainer).add_child(UI.progress(club.fan_confidence, UI.GREEN_LIGHT))
	grid.add_child(fc)
	grid.add_child(_stat_card("TRANSFER BUDGET", UI.money(club.budget), "Wage budget %s/wk" % UI.money(club.wage_budget)))

	var req_panel := UI.panel(UI.SURFACE, 12, 16, UI.OUTLINE)
	_content.add_child(req_panel)
	var rv := UI.vbox(10)
	req_panel.add_child(rv)
	var rh := UI.hbox(10)
	rv.add_child(rh)
	rh.add_child(UI.label("FUNDING REQUESTS", 12, UI.MUTED, true))
	rh.add_child(UI.spacer())
	var req_can: Dictionary = Boardroom.can_request_funds(_career)
	rh.add_child(UI.label("Available" if bool(req_can["ok"]) else str(req_can["reason"]), 13, UI.GREEN_LIGHT if bool(req_can["ok"]) else UI.MUTED, true))
	rv.add_child(UI.wrapped_label("The board approves requests based on its confidence in you: full approval at %d%%+, half at %d%%+, rejection below. One request every %d rounds; an approved request costs 2 points of board confidence." % [Boardroom.FUND_APPROVAL_CONFIDENCE, Boardroom.PARTIAL_APPROVAL_CONFIDENCE, Boardroom.FUND_COOLDOWN], 13, UI.MUTED))
	var amounts: Dictionary = Boardroom.request_amounts(_career)
	var btns := UI.hbox(10)
	rv.add_child(btns)
	var b1 := UI.button("REQUEST TRANSFER FUNDS  ·  +%s" % UI.money(int(amounts["transfer"])), Callable(self, "_on_request_funds").bind("transfer"), false, 44)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b1.disabled = not bool(req_can["ok"])
	btns.add_child(b1)
	var b2 := UI.button("REQUEST WAGE BUDGET  ·  +%s/wk" % UI.money(int(amounts["wage"])), Callable(self, "_on_request_funds").bind("wage"), false, 44)
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b2.disabled = not bool(req_can["ok"])
	btns.add_child(b2)

	_content.add_child(UI.label("CLUB FACILITIES", 12, UI.MUTED, true))
	for key in Boardroom.FACILITY_ORDER:
		var def: Dictionary = Boardroom.FACILITIES[key]
		var lv: int = Boardroom.level(_career, key)
		var check: Dictionary = Boardroom.can_upgrade(_career, key)
		var cost: int = int(check.get("cost", Boardroom.upgrade_cost(club, key, lv)))
		var fp := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
		_content.add_child(fp)
		var fh := UI.hbox(14)
		fp.add_child(fh)
		var fv := UI.vbox(4)
		fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fh.add_child(fv)
		var title_row := UI.hbox(10)
		fv.add_child(title_row)
		title_row.add_child(UI.label(str(def["label"]), 17, UI.TEXT, true))
		var pips := ""
		for i in range(Boardroom.MAX_LEVEL):
			pips += ("● " if i < lv else "○ ")
		title_row.add_child(UI.label("Lv %d / %d  %s" % [lv, Boardroom.MAX_LEVEL, pips.strip_edges()], 13, UI.GOLD if lv > 0 else UI.MUTED, true))
		fv.add_child(UI.label(str(def["desc"]), 13, UI.MUTED))
		if not bool(check["ok"]) and lv < Boardroom.MAX_LEVEL:
			fv.add_child(UI.label(str(check["reason"]), 12, UI.RED))
		elif lv < Boardroom.MAX_LEVEL:
			fv.add_child(UI.label("Next level: %s" % UI.money(cost), 12, UI.GREEN_LIGHT))
		else:
			fv.add_child(UI.label("Fully upgraded", 12, UI.GREEN_LIGHT))
		var up_btn := UI.button(("UPGRADE  ·  %s" % UI.money(cost)) if lv < Boardroom.MAX_LEVEL else "MAX LEVEL", Callable(self, "_on_upgrade_facility").bind(key), false, 44)
		up_btn.custom_minimum_size = Vector2(200, 44)
		up_btn.disabled = not bool(check["ok"])
		fh.add_child(up_btn)

	if not _career.board_history.is_empty():
		var hp := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
		_content.add_child(hp)
		var hv := UI.vbox(6)
		hp.add_child(hv)
		hv.add_child(UI.label("BOARDROOM LOG", 12, UI.MUTED, true))
		for entry in _career.board_history.slice(0, 8):
			var row := UI.hbox(10)
			hv.add_child(row)
			var dl := UI.label(str(entry.get("date", "")), 13, UI.GOLD)
			dl.custom_minimum_size = Vector2(120, 0)
			row.add_child(dl)
			var tl := UI.wrapped_label(str(entry.get("text", "")), 13, UI.TEXT)
			tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(tl)


# ---------------------------------------------------------------- Finances

func _build_finances() -> void:
	var club = _career.current_club()
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label("FINANCES", 26, UI.GOLD, true))
	head.add_child(UI.label("Weekly club economy and your personal money.", 14, UI.MUTED))

	var b: Dictionary = _career.weekly_finance_breakdown()
	var wages: int = int(b["wages"])
	var income: int = int(b["income"])
	var expenses: int = int(b["expenses"])
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_content.add_child(grid)
	grid.add_child(_stat_card("TRANSFER BUDGET", UI.money(club.budget), "Board confidence %d%%" % club.board_confidence))
	grid.add_child(_stat_card("WEEKLY INCOME", UI.money(income), "Sponsors %s + broadcast %s + home gate %s + deals %s" % [UI.money(int(b["sponsor_base"])), UI.money(int(b["broadcast"])), UI.money(int(b["matchday"])), UI.money(int(b["sponsorship_deals"]))]))
	grid.add_child(_stat_card("WEEKLY EXPENSES", UI.money(expenses), "Wages %s + staff %s + stadium %s + interest %s" % [UI.money(wages), UI.money(int(b["staff_wages"])), UI.money(int(b["stadium_upkeep"])), UI.money(int(b["debt_interest"]))]))
	grid.add_child(_stat_card("WEEKLY NET", UI.money(income - expenses), "Applied after every match"))
	grid.add_child(_stat_card("PERSONAL BANK", UI.money(int(_career.personal.get("bank", 0))), "Salary %s / week" % UI.money(int(_career.personal.get("salary", 0)))))
	grid.add_child(_stat_card("WAGE BUDGET", UI.money(club.wage_budget), "Wage bill %s" % UI.money(wages)))

	var panel := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
	_content.add_child(panel)
	var v := UI.vbox(6)
	panel.add_child(v)
	v.add_child(UI.label("CLUB LEDGER (latest weeks)", 12, UI.MUTED, true))
	var header := UI.hbox(10)
	v.add_child(header)
	for col in ["DATE", "INCOME", "EXPENSES", "NET", "BALANCE"]:
		var l := UI.label(col, 12, UI.MUTED, true)
		l.custom_minimum_size = Vector2(150 if col == "DATE" else 130, 0)
		header.add_child(l)
	if _career.finance_history.is_empty():
		v.add_child(UI.label("No ledger entries yet.", 14, UI.MUTED))
	for entry in _career.finance_history.slice(0, 12):
		var row := UI.hbox(10)
		for i in range(5):
			var text := str(entry["date"]) if i == 0 else UI.money(int([entry["income"], entry["expenses"], entry["net"], entry["balance"]][i - 1]))
			var color: Color = UI.TEXT
			if i == 3:
				color = UI.GREEN_LIGHT if int(entry["net"]) >= 0 else UI.RED
			var l2 := UI.label(text, 14, color)
			l2.custom_minimum_size = Vector2(150 if i == 0 else 130, 0)
			row.add_child(l2)
		v.add_child(row)

	var pp := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
	_content.add_child(pp)
	var pv := UI.vbox(6)
	pp.add_child(pv)
	pv.add_child(UI.label("PERSONAL ACCOUNT", 12, UI.MUTED, true))
	if _career.personal_history.is_empty():
		pv.add_child(UI.label("No transactions yet.", 14, UI.MUTED))
	for entry in _career.personal_history.slice(0, 10):
		pv.add_child(UI.label("%s   %s   %s" % [str(entry["date"]), UI.money(int(entry["amount"])), str(entry["text"])], 14, UI.GREEN_LIGHT if int(entry["amount"]) >= 0 else UI.RED))


	# Scouting summary section (appended to the transfer tab).
	if not _career.scout_assignments.is_empty() or not _career.scout_reports.is_empty():
		var scout_panel := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
		_content.add_child(scout_panel)
		var sv := UI.vbox(6)
		scout_panel.add_child(sv)
		sv.add_child(UI.label("SCOUTING DEPARTMENT  ·  Quality %d  ·  %d / %d scouts busy" % [
			int(_career.scout_quality), _career.scout_assignments.size(), Scouting.MAX_ACTIVE], 12, UI.MUTED, true))
		for a in _career.scout_assignments:
			var ap = _career.world.players.get(str(a.get("player_id", "")))
			if ap != null:
				sv.add_child(UI.label("Watching %s (%s) — report in %d match week(s)" % [ap.full_name(), ap.position, int(a.get("rounds_left", 1))], 14, UI.GOLD))
		var report_ids: Array = _career.scout_reports.keys()
		report_ids.sort()
		var shown_reports := 0
		for pid in report_ids:
			if shown_reports >= 8:
				break
			var srep: Dictionary = _career.scout_reports[pid]
			sv.add_child(UI.wrapped_label(str(srep.get("text", "")), 13, UI.TEXT))
			shown_reports += 1


# ---------------------------------------------------------------- Youth academy

func _build_youth() -> void:
	var club = _career.current_club()
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label("YOUTH ACADEMY", 26, UI.GOLD, true))
	head.add_child(UI.label("Prospects %d / %d  ·  Scout quality %d  ·  %s" % [
		_career.youth_ids.size(), Youth.MAX_ACADEMY, int(_career.scout_quality), _career.date_string()], 14, UI.MUTED))
	_content.add_child(UI.wrapped_label("Academy prospects train every week and are not part of the first-team squad until promoted. A new intake arrives before each season. Promoting a prospect adds them to the senior squad and their wage to the weekly bill.", 13, UI.MUTED))

	if _transfer_notice != "":
		var notice_panel := UI.panel(UI.SURFACE2, 10, 12, UI.OUTLINE)
		_content.add_child(notice_panel)
		notice_panel.add_child(UI.wrapped_label(_transfer_notice, 15, UI.GOLD))

	var yl: Dictionary = _career.youth_league if _career.youth_league is Dictionary else {}
	var yl_table: Array = yl.get("table", []) if yl.get("table", []) is Array else []
	var yl_results: Array = yl.get("results", []) if yl.get("results", []) is Array else []
	if not yl_table.is_empty() and int(yl.get("week", 0)) > 0:
		var yl_panel := UI.panel(UI.SURFACE, 12, 14, UI.OUTLINE)
		_content.add_child(yl_panel)
		var yl_v := UI.vbox(8)
		yl_panel.add_child(yl_v)
		yl_v.add_child(UI.label("U21 YOUTH LEAGUE  ·  Week %d" % int(yl.get("week", 0)), 12, UI.MUTED, true))
		var yl_head := UI.hbox(10)
		yl_v.add_child(yl_head)
		for col in ["#", "CLUB", "P", "GF", "GA", "GD", "PTS"]:
			var hl := UI.label(col, 11, UI.MUTED, true)
			hl.custom_minimum_size = Vector2(230 if col == "CLUB" else 46, 0)
			if col != "CLUB":
				hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			yl_head.add_child(hl)
		var sorted_yl: Array = yl_table.duplicate(true)
		sorted_yl.sort_custom(func(a, b):
			var da: Dictionary = a if a is Dictionary else {}
			var db: Dictionary = b if b is Dictionary else {}
			var pa := int(da.get("pts", 0))
			var pb := int(db.get("pts", 0))
			if pa != pb:
				return pa > pb
			var gda := int(da.get("gd", 0))
			var gdb := int(db.get("gd", 0))
			if gda != gdb:
				return gda > gdb
			return int(da.get("gf", 0)) > int(db.get("gf", 0))
		)
		var shown_rows := 0
		for row in sorted_yl:
			if shown_rows >= 8:
				break
			if not (row is Dictionary):
				continue
			shown_rows += 1
			var rc = _career.world.clubs.get(str(row["club_id"]))
			var rl := UI.hbox(10)
			var is_user_yl: bool = str(row["club_id"]) == str(_career.club_id)
			var vals: Array = [str(int(row.get("pos", shown_rows))), str(rc.name) if rc != null else str(row["club_id"]), str(int(row.get("played", 0))), str(int(row.get("gf", 0))), str(int(row.get("ga", 0))), "%+d" % int(row.get("gd", 0)), str(int(row.get("pts", 0)))]
			for i in range(vals.size()):
				var cl := UI.label(str(vals[i]), 13, UI.GOLD if is_user_yl else UI.TEXT, is_user_yl)
				cl.custom_minimum_size = Vector2(230 if i == 1 else 46, 0)
				if i != 1:
					cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				cl.clip_text = true
				rl.add_child(cl)
			yl_v.add_child(rl)
		if not yl_results.is_empty():
			yl_v.add_child(UI.label("RECENT YOUTH RESULTS", 11, UI.MUTED, true))
			for r in yl_results.slice(0, 5):
				var res_lbl := UI.label("W%d  %s %d-%d %s" % [int(r.get("week", 0)), str(r.get("home", "")), int(r.get("hg", 0)), int(r.get("ag", 0)), str(r.get("opponent", ""))], 13, UI.TEXT)
				yl_v.add_child(res_lbl)

	if _career.youth_ids.is_empty():
		_content.add_child(UI.label("No academy prospects right now. The next intake arrives before next season.", 15, UI.MUTED))
		return

	var header := UI.panel(UI.SURFACE2, 8, 10)
	_content.add_child(header)
	var hh := UI.hbox(10)
	header.add_child(hh)
	var col_name := UI.label("PROSPECT", 12, UI.MUTED, true)
	col_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(col_name)
	for col_text in ["POS", "AGE", "OVR", "POT", "WAGE", "VALUE", "", ""]:
		var l := UI.label(col_text, 12, UI.MUTED, true)
		match col_text:
			"POS":
				l.custom_minimum_size = Vector2(50, 0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			"AGE":
				l.custom_minimum_size = Vector2(40, 0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			"OVR", "POT":
				l.custom_minimum_size = Vector2(44, 0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			"WAGE":
				l.custom_minimum_size = Vector2(84, 0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			"VALUE":
				l.custom_minimum_size = Vector2(92, 0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_:
				l.custom_minimum_size = Vector2(88, 0)
		hh.add_child(l)

	for pid in _career.youth_ids.duplicate():
		var p = _career.world.players.get(pid)
		if p == null:
			continue
		var check: Dictionary = Youth.can_promote(_career.world, _career, pid)
		var row_panel := UI.panel(UI.SURFACE, 8, 10)
		_content.add_child(row_panel)
		var h := UI.hbox(10)
		row_panel.add_child(h)
		var name_v := UI.vbox(1)
		name_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(name_v)
		name_v.add_child(UI.label(p.full_name(), 15, UI.TEXT, true))
		if not check["ok"]:
			var reason_lbl := UI.label(str(check["reason"]), 11, UI.MUTED)
			reason_lbl.clip_text = true
			name_v.add_child(reason_lbl)
		else:
			name_v.add_child(UI.label("Ready for promotion", 11, UI.GREEN_LIGHT))
		var pos_lbl := UI.label(p.position, 14, UI.GOLD, true)
		pos_lbl.custom_minimum_size = Vector2(50, 0)
		pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(pos_lbl)
		var age_lbl := UI.label(str(p.age), 14, UI.MUTED)
		age_lbl.custom_minimum_size = Vector2(40, 0)
		age_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(age_lbl)
		var ovr_lbl := UI.label(str(p.overall), 16, _ovr_color(p.overall), true)
		ovr_lbl.custom_minimum_size = Vector2(44, 0)
		ovr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(ovr_lbl)
		var pot_lbl := UI.label(str(p.potential), 15, UI.TEXT, true)
		pot_lbl.custom_minimum_size = Vector2(44, 0)
		pot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(pot_lbl)
		var wage_lbl := UI.label(UI.money(p.wage), 13, UI.MUTED)
		wage_lbl.custom_minimum_size = Vector2(84, 0)
		wage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(wage_lbl)
		var val_lbl := UI.label(UI.money(p.value), 13, UI.MUTED)
		val_lbl.custom_minimum_size = Vector2(92, 0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(val_lbl)
		var promote_btn := UI.small_button("PROMOTE", Callable(self, "_on_promote_youth").bind(pid))
		promote_btn.custom_minimum_size = Vector2(88, 36)
		promote_btn.disabled = not check["ok"]
		h.add_child(promote_btn)
		var release_btn := UI.small_button("RELEASE", Callable(self, "_on_release_youth").bind(pid))
		release_btn.custom_minimum_size = Vector2(88, 36)
		h.add_child(release_btn)


# ---------------------------------------------------------------- Database editor

func _on_editor_section(section: String) -> void:
	_editor_section = section
	_editor_selected = ""
	_editor_notice = ""
	_editor_fields = {}
	_show_tab("editor")


func _on_editor_search_changed(text: String) -> void:
	_editor_search = text
	_show_tab("editor")


func _on_editor_select(id: String) -> void:
	_editor_selected = id
	_editor_notice = ""
	_editor_fields = {}
	_show_tab("editor")


func _editor_field_text(field: String) -> String:
	var value = DbEditor.current_value(_career.world, _editor_section, _editor_selected, field)
	if field == "attrs":
		return ""
	if value == null:
		return ""
	return str(value)


func _on_editor_apply() -> void:
	if _editor_selected == "":
		return
	var applied := 0
	var errors: Array = []
	for field in _editor_fields.keys():
		var le: LineEdit = _editor_fields[field]
		var text: String = le.text.strip_edges()
		if field == "attrs":
			if text == "":
				continue
			var attrs := {}
			var bad := false
			for part in text.split(",", false):
				var kv: PackedStringArray = part.split("=", false)
				if kv.size() != 2 or not str(kv[1]).strip_edges().is_valid_int():
					bad = true
					break
				attrs[str(kv[0]).strip_edges()] = int(str(kv[1]).strip_edges())
			if bad:
				errors.append("attrs must be key=value pairs, e.g. passing=88, shooting=76.")
				continue
			var res_a: Dictionary = DbEditor.edit(_career.world, _career.database_overrides, _career.database_originals, _editor_section, _editor_selected, field, attrs)
			if bool(res_a["ok"]):
				applied += 1
			else:
				errors.append(str(res_a["error"]))
			continue
		var res: Dictionary = DbEditor.edit(_career.world, _career.database_overrides, _career.database_originals, _editor_section, _editor_selected, field, text)
		if bool(res["ok"]):
			applied += 1
		else:
			errors.append(str(res["error"]))
	if errors.is_empty():
		_editor_notice = "Applied %d change(s). Saved with the career." % applied
	else:
		_editor_notice = " / ".join(errors)
	_show_tab("editor")


func _on_editor_revert() -> void:
	if _editor_selected == "":
		return
	var restored := 0
	for field in _editor_fields.keys():
		if DbEditor.revert(_career.world, _career.database_overrides, _career.database_originals, _editor_section, _editor_selected, str(field)):
			restored += 1
	_editor_notice = "Reverted %d field(s)." % restored
	_show_tab("editor")


func _on_editor_revert_all() -> void:
	var restored: int = DbEditor.revert_all(_career.world, _career.database_overrides, _career.database_originals)
	_editor_notice = "Reverted %d field(s); override layer cleared." % restored
	_show_tab("editor")


func _on_editor_export() -> void:
	var res: Dictionary = DbEditor.export_file(DbEditor.EXPORT_PATH, _career.database_overrides)
	if bool(res["ok"]):
		_editor_notice = "Exported %d override(s) to %s" % [DbEditor.count(_career.database_overrides), DbEditor.EXPORT_PATH]
	else:
		_editor_notice = str(res["error"])
	_show_tab("editor")


func _on_editor_import() -> void:
	var res: Dictionary = DbEditor.import_file(DbEditor.EXPORT_PATH)
	if not bool(res["ok"]):
		_editor_notice = "Import failed: " + " / ".join(res["errors"])
		_show_tab("editor")
		return
	var imported: Dictionary = res["overrides"]
	var errors: Array = DbEditor.validate(_career.world, imported)
	if not errors.is_empty():
		_editor_notice = "Import rejected: " + " / ".join(errors.slice(0, 3))
		_show_tab("editor")
		return
	DbEditor.revert_all(_career.world, _career.database_overrides, _career.database_originals)
	_career.database_overrides = imported
	var applied: int = DbEditor.apply_tracked(_career.world, _career.database_overrides, _career.database_originals)
	_editor_notice = "Imported and applied %d override(s)." % applied
	_show_tab("editor")


func _build_editor() -> void:
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label("DATABASE EDITOR", 26, UI.GOLD, true))
	head.add_child(UI.label("Override layer  ·  the shipped database is never modified", 14, UI.MUTED))
	head.add_child(UI.spacer())
	head.add_child(UI.label("%d override(s)" % DbEditor.count(_career.database_overrides), 14, UI.TEXT, true))

	# Section selector.
	var sections := UI.hbox(8)
	_content.add_child(sections)
	for section in DbEditor.SECTIONS:
		var b := UI.small_button(DbEditor.section_label(section).to_upper(), Callable(self, "_on_editor_section").bind(section))
		b.custom_minimum_size = Vector2(120, 40)
		if section == _editor_section:
			b.add_theme_color_override("font_color", UI.GOLD)
		sections.add_child(b)

	if _editor_notice != "":
		_content.add_child(UI.wrapped_label(_editor_notice, 14, UI.GOLD))

	# Entity list with search.
	var list_panel := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
	_content.add_child(list_panel)
	var lv := UI.vbox(6)
	list_panel.add_child(lv)
	var search_row := UI.hbox(10)
	lv.add_child(search_row)
	search_row.add_child(UI.label("FIND", 12, UI.MUTED, true))
	var search_edit := LineEdit.new()
	search_edit.placeholder_text = "Search %s by id or name..." % _editor_section
	search_edit.text = _editor_search
	search_edit.custom_minimum_size = Vector2(320, 38)
	search_edit.text_changed.connect(_on_editor_search_changed)
	search_row.add_child(search_edit)
	var rows := 0
	for id in DbEditor.search(_career.world, _editor_section, _editor_search, 12):
		var row := UI.hbox(10)
		lv.add_child(row)
		row.add_child(UI.label(id, 13, UI.MUTED))
		var name_lbl := UI.label(DbEditor.display_name(_career.world, _editor_section, id), 15, UI.GOLD if id == _editor_selected else UI.TEXT, id == _editor_selected)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)
		var sel := UI.small_button("SELECT", Callable(self, "_on_editor_select").bind(id))
		sel.custom_minimum_size = Vector2(88, 34)
		row.add_child(sel)
		rows += 1
	if rows == 0:
		lv.add_child(UI.label("No entries match.", 14, UI.MUTED))

	# Edit form for the selected entity.
	if _editor_selected != "":
		var form_panel := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
		_content.add_child(form_panel)
		var fv := UI.vbox(8)
		form_panel.add_child(fv)
		fv.add_child(UI.label("EDIT  %s  %s" % [_editor_section.trim_suffix("s").to_upper(), _editor_selected], 13, UI.MUTED, true))
		_editor_fields = {}
		for field in DbEditor.FIELDS[_editor_section].keys():
			var frow := UI.hbox(10)
			fv.add_child(frow)
			var fl := UI.label(DbEditor.field_label(str(field)), 14, UI.TEXT)
			fl.custom_minimum_size = Vector2(150, 0)
			frow.add_child(fl)
			var le := LineEdit.new()
			le.text = _editor_field_text(str(field))
			le.custom_minimum_size = Vector2(360, 38)
			le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if field == "attrs":
				le.placeholder_text = "e.g. passing=88, shooting=76 (leave empty to keep)"
			frow.add_child(le)
			_editor_fields[str(field)] = le
		var actions := UI.hbox(10)
		fv.add_child(actions)
		actions.add_child(UI.button("APPLY", Callable(self, "_on_editor_apply"), true, 44))
		actions.add_child(UI.button("REVERT FIELD EDITS", Callable(self, "_on_editor_revert"), false, 44))

	# JSON import / export.
	var json_panel := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
	_content.add_child(json_panel)
	var jv := UI.vbox(8)
	json_panel.add_child(jv)
	jv.add_child(UI.label("JSON OVERRIDE FILE", 12, UI.MUTED, true))
	jv.add_child(UI.wrapped_label("%s  ·  Import validates every entry before applying; the shipped database is never touched." % DbEditor.EXPORT_PATH, 13, UI.MUTED))
	var jrow := UI.hbox(10)
	jv.add_child(jrow)
	jrow.add_child(UI.button("EXPORT JSON", Callable(self, "_on_editor_export"), false, 44))
	jrow.add_child(UI.button("IMPORT JSON", Callable(self, "_on_editor_import"), false, 44))
	jrow.add_child(UI.button("REVERT ALL", Callable(self, "_on_editor_revert_all"), false, 44))

	# ---------------- Mods
	var mods: Array = ModManager.scan()
	var enabled: Array = ModManager.enabled_ids()
	var mp := UI.panel(UI.SURFACE, 14, 14, UI.OUTLINE)
	_content.add_child(mp)
	var mv := UI.vbox(8)
	mp.add_child(mv)
	var mh := UI.hbox(12)
	mv.add_child(mh)
	mh.add_child(UI.label("MODS", 12, UI.MUTED, true))
	mh.add_child(UI.label("%d found  ·  %d enabled" % [mods.size(), enabled.size()], 15, UI.TEXT, true))
	mh.add_child(UI.spacer())
	mh.add_child(UI.small_button("RESCAN", Callable(self, "_on_mods_rescan")))
	mh.add_child(UI.small_button("APPLY MODS", Callable(self, "_on_mods_apply")))
	mh.add_child(UI.small_button("BACKUP", Callable(self, "_on_mods_backup")))
	mh.add_child(UI.small_button("RESTORE", Callable(self, "_on_mods_restore")))
	mv.add_child(UI.wrapped_label("Mod folder: %s  ·  each mod is a folder with a mod.json manifest (id, name, optional overrides and logos)." % ModManager.DEFAULT_ROOT, 13, UI.MUTED))
	if _mods_notice != "":
		mv.add_child(UI.label(_mods_notice, 14, UI.GOLD))
	for mod in mods:
		var row := UI.hbox(10)
		mv.add_child(row)
		row.add_child(UI.label(str(mod["id"]), 13, UI.MUTED))
		row.add_child(UI.label(str(mod["name"]), 15, UI.TEXT, true))
		var meta := "v%s" % str(mod["version"])
		if str(mod["author"]) != "":
			meta += " by " + str(mod["author"])
		row.add_child(UI.label(meta, 13, UI.MUTED))
		row.add_child(UI.spacer())
		if mod["errors"].is_empty():
			row.add_child(UI.label("VALID", 12, UI.GREEN_LIGHT, true))
		else:
			row.add_child(UI.label(str(mod["errors"][0]), 12, UI.RED))
		var on: bool = enabled.has(str(mod["id"]))
		var btn := UI.small_button("DISABLE" if on else "ENABLE", Callable(self, "_on_mod_toggle").bind(str(mod["id"]), not on))
		btn.custom_minimum_size = Vector2(100, 36)
		btn.disabled = not mod["errors"].is_empty() and not on
		row.add_child(btn)
	var merged: Dictionary = ModManager.merge_enabled(mods, enabled)
	for conflict in merged["conflicts"]:
		mv.add_child(UI.label("CONFLICT %s/%s/%s: %s (winner: %s)" % [str(conflict["section"]), str(conflict["id"]),
			str(conflict["field"]), ", ".join(conflict["mods"]), str(conflict["winner"])], 12, UI.RED))
	if mods.is_empty():
		mv.add_child(UI.label("No mods installed. Add a folder with a mod.json under %s." % ModManager.DEFAULT_ROOT, 14, UI.MUTED))


# ----------------------------------------------------------------------- Personal life

func _build_personal_life() -> void:
	var pl: Dictionary = _career.get_personal_life()
	var personal: Dictionary = _career.personal

	# Header.
	var head := UI.hbox(12)
	_content.add_child(head)
	head.add_child(UI.label(I18N.tr2("PERSONAL LIFE", "KİŞİSEL YAŞAM"), 26, UI.GOLD, true))
	head.add_child(UI.label("Your life outside football.", 14, UI.MUTED))
	head.add_child(UI.spacer())

	# Money card.
	var money_card := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	_content.add_child(money_card)
	var mc := UI.vbox(10)
	money_card.add_child(mc)
	var mhead := UI.hbox(8)
	mhead.add_theme_constant_override("h_separation", 8)
	mc.add_child(mhead)
	mhead.add_child(UI.label(I18N.tr2("PERSONAL FINANCES", "KİŞİSEL FİNANS"), 13, UI.MUTED, true))
	mhead.add_child(UI.spacer())
	var bank_lbl := UI.label(UI.money(int(personal.get("bank", 0))), 24, UI.TEXT, true)
	mhead.add_child(bank_lbl)
	mc.add_child(UI.wrapped_label(I18N.tr2("Your personal salary and living costs are tracked separately from club money. A home adds a recurring weekly cost.", "Kişisel maaş ve yaşam masrafları kulük parısından ayrı tutulur. Bir ev haftalık ek maliyet ekler."), 13, UI.MUTED))

	# Home card.
	var home_card := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	_content.add_child(home_card)
	var hc := UI.vbox(10)
	home_card.add_child(hc)
	var hh := UI.hbox(8)
	hh.add_theme_constant_override("h_separation", 8)
	hc.add_child(hh)
	hh.add_child(UI.label(I18N.tr2("HOME & PROPERTY", "EV & MÜLK"), 13, UI.MUTED, true))
	hh.add_child(UI.spacer())
	var home: Dictionary = personal.get("home", {})
	if home == null or not (home is Dictionary):
		home = {}
	var home_name: String = str(home.get("name", ""))
	var home_type: String = str(home.get("type", ""))
	var home_cost: int = int(home.get("weekly_cost", 0))
	var home_owner := I18N.tr2("None", "Yok")
	if home_name != "":
		home_owner = "%s (%s)" % [home_name, I18N.tr2("rented", "kiralık") if home_type == "rent" else I18N.tr2("owned", "sahip")]
	var home_lbl := UI.label(home_owner, 20, UI.TEXT, true)
	hh.add_child(home_lbl)

	var home_actions := UI.hbox(8)
	home_actions.add_theme_constant_override("h_separation", 8)
	hc.add_child(home_actions)
	if home_name == "":
		home_actions.add_child(UI.button(I18N.tr2("RENT HOME", "EV KİRALA"), Callable(self, "_on_rent_home_dialog"), true, 44))
		home_actions.add_child(UI.button(I18N.tr2("BUY HOME", "EV SATIN AL"), Callable(self, "_on_buy_home_dialog"), true, 44))
	else:
		var cost_text := I18N.tr2("Weekly cost: %s" % UI.money(home_cost), "Haftalık maliyet: %s" % UI.money(home_cost))
		hc.add_child(UI.label(cost_text, 13, UI.MUTED))
		home_actions.add_child(UI.button(I18N.tr2("LEAVE HOME", "EVI TERK ET"), Callable(self, "_on_leave_home"), false, 44))

	# Relationships card.
	var rel_card := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	_content.add_child(rel_card)
	var rc := UI.vbox(10)
	rel_card.add_child(rc)
	var rh := UI.hbox(8)
	rh.add_theme_constant_override("h_separation", 8)
	rc.add_child(rh)
	rh.add_child(UI.label(I18N.tr2("RELATIONSHIPS", "İLİŞKİLER"), 13, UI.MUTED, true))
	rh.add_child(UI.spacer())
	var marital: String = str(pl.get("marital_status", "single"))
	var marital_lbl := UI.label(I18N.tr2("Marital status: %s" % marital.to_upper(), "Medeni durum: %s" % marital.to_upper()), 14, UI.TEXT, true)
	rh.add_child(marital_lbl)

	var partner: Dictionary = pl.get("partner", {})
	if partner != null and partner is Dictionary and str(partner.get("name", "")) != "":
		var partner_card := UI.panel(UI.SURFACE2, 10, 10, UI.OUTLINE)
		rc.add_child(partner_card)
		var pc := UI.hbox(10)
		partner_card.add_child(pc)
		pc.add_child(UI.label(I18N.tr2("Partner", "Eş"), 12, UI.MUTED, true))
		pc.add_child(UI.label(str(partner.get("name", "")), 15, UI.TEXT, true))
		pc.add_child(UI.spacer())
		pc.add_child(UI.label(I18N.tr2("Married", "Evli"), 13, UI.GREEN_LIGHT, true))

	var rels: Array = pl.get("relationships", [])
	var dating: Array = []
	var married: Array = []
	for r in rels:
		if str(r.get("status", "")) == "married":
			married.append(r)
		else:
			dating.append(r)

	var dating_box := UI.vbox(6)
	rc.add_child(dating_box)
	var dh := UI.hbox(8)
	dh.add_theme_constant_override("h_separation", 8)
	dating_box.add_child(dh)
	dh.add_child(UI.label(I18N.tr2("Dating", "Dişi/Erkiliş"), 12, UI.MUTED, true))
	dh.add_child(UI.spacer())
	if dating.is_empty():
		dating_box.add_child(UI.wrapped_label(I18N.tr2("No active relationships.", "Etkili ilişki yok."), 13, UI.MUTED))
	else:
		for r in dating:
			var row := UI.hbox(10)
			row.add_theme_constant_override("h_separation", 8)
			dating_box.add_child(row)
			row.add_child(UI.label(str(r.get("name", "")), 14, UI.TEXT, true))
			row.add_child(UI.spacer())
			row.add_child(UI.label(I18N.tr2("Dating", "Dişi/Erkiliş"), 12, UI.MUTED))
			row.add_child(UI.button(I18N.tr2("MARRY", "EVLEN"), Callable(self, "_on_marry_dialog").bind(str(r.get("name", ""))), false, 40))

	var married_box := UI.vbox(6)
	rc.add_child(married_box)
	var mh2 := UI.hbox(8)
	mh2.add_theme_constant_override("h_separation", 8)
	married_box.add_child(mh2)
	mh2.add_child(UI.label(I18N.tr2("Married", "Evli"), 12, UI.MUTED, true))
	mh2.add_child(UI.spacer())
	if married.is_empty():
		married_box.add_child(UI.wrapped_label(I18N.tr2("Not married.", "Evli değilsiniz."), 13, UI.MUTED))

	# Children card.
	var ch_card := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	_content.add_child(ch_card)
	var cc := UI.vbox(10)
	ch_card.add_child(cc)
	var chh := UI.hbox(8)
	chh.add_theme_constant_override("h_separation", 8)
	cc.add_child(chh)
	chh.add_child(UI.label(I18N.tr2("CHILDREN", "ÇOCUKLAR"), 13, UI.MUTED, true))
	chh.add_child(UI.spacer())
	var children: Array = pl.get("children", [])
	var child_count_lbl := UI.label("%d child%s" % [children.size(), "ren" if children.size() != 1 else ""], 14, UI.TEXT, true)
	chh.add_child(child_count_lbl)

	var children_box := UI.vbox(6)
	cc.add_child(children_box)
	if children.is_empty():
		children_box.add_child(UI.wrapped_label(I18N.tr2("No children yet.", "Henüz çocuk yok."), 13, UI.MUTED))
	else:
		for c in children:
			var row := UI.hbox(10)
			row.add_theme_constant_override("h_separation", 8)
			children_box.add_child(row)
			row.add_child(UI.label(str(c.get("name", "")), 14, UI.TEXT, true))
			row.add_child(UI.spacer())
			var age: int = int(c.get("age", 0))
			row.add_child(UI.label(I18N.tr2("Age %d" % age, "%d yaşında" % age), 13, UI.MUTED))
			var born_lbl := UI.label(str(c.get("born", "")), 12, UI.MUTED)
			born_lbl.clip_text = true
			row.add_child(born_lbl)

	# Actions: start relationship / have child.
	var act_card := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	_content.add_child(act_card)
	var ac := UI.vbox(10)
	act_card.add_child(ac)
	ac.add_child(UI.label(I18N.tr2("NEW LIFE EVENTS", "YENİ KİŞİSEL ETKİNLİKLER"), 13, UI.MUTED, true))
	var act_row := UI.hbox(8)
	act_row.add_theme_constant_override("h_separation", 8)
	ac.add_child(act_row)
	if marital != "married":
		act_row.add_child(UI.button(I18N.tr2("START RELATIONSHIP", "İLİŞKİ BAŞLAT"), Callable(self, "_on_start_relationship_dialog"), true, 44))
	if marital == "married":
		act_row.add_child(UI.button(I18N.tr2("HAVE CHILD", "ÇOCUK SAHİBİ OL"), Callable(self, "_on_have_child_dialog"), true, 44))
	if home_name == "":
		ac.add_child(UI.wrapped_label(I18N.tr2("Buy or rent a home to start building a life.", "Hayatınızı oluşturmak için bir ev kiralayın veya satın alın."), 13, UI.MUTED))
	else:
		ac.add_child(UI.wrapped_label(I18N.tr2("Manage your home above. Marriage and children require a stable home.", "Evinizi yukarıda yönetin. Evlilik ve çocuk istemek için stabil bir ev gereklidir."), 13, UI.MUTED))


func _on_rent_home_dialog() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = I18N.tr2("Rent a home", "Ev kiralayın")
	var opt := OptionButton.new()
	opt.add_item(I18N.tr2("Small apartment (€400/wk)", "Küçük daire (€400/hafta)"))
	opt.add_item(I18N.tr2("Family home (€700/wk)", "Aile evi (€700/hafta)"))
	opt.add_item(I18N.tr2("Luxury flat (€1,200/wk)", "Lüks flat (€1.200/hafta)"))
	dlg.add_child(opt)
	dlg.ok_button_text = I18N.t("RENT")
	dlg.cancel_button_text = I18N.t("CANCEL")
	dlg.confirmed.connect(func(): _on_rent_home_chosen(opt.selected))
	dlg.popup_centered()

func _on_rent_home_chosen(index: int) -> void:
	var names := ["Cosy Flat", "Family Home", "Luxury Flat"]
	var costs := [400, 700, 1200]
	if index < 0 or index >= names.size():
		return
	if _career.rent_home(names[index], costs[index]):
		_show_tab("personal_life")


func _on_buy_home_dialog() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = I18N.tr2("Buy a home", "Ev satın alın")
	var opt := OptionButton.new()
	opt.add_item(I18N.tr2("Starter house (€25,000, €300/wk)", "Başlangıç evi (€25.000, €300/hafta)"))
	opt.add_item(I18N.tr2("Town house (€60,000, €600/wk)", "Şehir evi (€60.000, €600/hafta)"))
	opt.add_item(I18N.tr2("Mansion (€150,000, €1,400/wk)", "Villa (€150.000, €1.400/hafta)"))
	dlg.add_child(opt)
	dlg.ok_button_text = I18N.t("BUY")
	dlg.cancel_button_text = I18N.t("CANCEL")
	dlg.confirmed.connect(func(): _on_buy_home_chosen(opt.selected))
	dlg.popup_centered()

func _on_buy_home_chosen(index: int) -> void:
	var names := ["Starter House", "Town House", "Mansion"]
	var prices := [25000, 60000, 150000]
	var costs := [300, 600, 1400]
	if index < 0 or index >= names.size():
		return
	if _career.buy_home(names[index], prices[index], costs[index]):
		_show_tab("personal_life")


func _on_leave_home() -> void:
	if _career.leave_home():
		_show_tab("personal_life")


func _on_start_relationship_dialog() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = I18N.tr2("Start a relationship", "İlişki başlatın")
	dlg.add_child(UI.label(I18N.tr2("Enter the person's name:", "İsim girin:"), 14, UI.TEXT))
	var edit := LineEdit.new()
	edit.placeholder_text = "Name"
	dlg.add_child(edit)
	dlg.ok_button_text = I18N.t("START")
	dlg.cancel_button_text = I18N.t("CANCEL")
	dlg.confirmed.connect(self._on_start_relationship_confirmed.bind(edit))
	dlg.popup_centered()

func _on_start_relationship_confirmed(edit: LineEdit, confirmed: bool) -> void:
	if not confirmed:
		return
	var name := str(edit.text).strip_edges()
	if name == "":
		return
	if _career.start_relationship(name):
		_show_tab("personal_life")


func _on_marry_dialog(name: String) -> void:
	var dlg := AcceptDialog.new()
	dlg.title = I18N.tr2("Marry %s" % name, "%s ile evlenin" % name)
	dlg.add_child(UI.label(I18N.tr2("Marry %s and make them your spouse?" % name, "%s ile evlenip eşiniz yapmak istiyor musunuz?" % name), 14, UI.TEXT))
	dlg.ok_button_text = I18N.t("MARRY")
	dlg.cancel_button_text = I18N.t("CANCEL")
	dlg.confirmed.connect(self._on_marry_confirmed.bind(name))
	dlg.popup_centered()

func _on_marry_confirmed(name: String, confirmed: bool) -> void:
	if confirmed and _career.marry(name):
		_show_tab("personal_life")


func _on_have_child_dialog() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = I18N.tr2("Have a child", "Çocuk sahibi olun")
	dlg.add_child(UI.label(I18N.tr2("Enter the child's name:", "Çocuğun ismini girin:"), 14, UI.TEXT))
	var edit := LineEdit.new()
	edit.placeholder_text = "Name"
	dlg.add_child(edit)
	dlg.ok_button_text = I18N.t("NAME")
	dlg.cancel_button_text = I18N.t("CANCEL")
	dlg.confirmed.connect(self._on_have_child_confirmed.bind(edit))
	dlg.popup_centered()

func _on_have_child_confirmed(edit: LineEdit, confirmed: bool) -> void:
	if not confirmed:
		return
	var name := str(edit.text).strip_edges()
	if name == "":
		return
	if _career.have_child(name):
		_show_tab("personal_life")

func _load_logo(path: String):
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


func _on_mods_rescan() -> void:
	_mods_notice = "Mod folder rescanned."
	_show_tab("editor")


func _on_mod_toggle(id: String, on: bool) -> void:
	ModManager.set_enabled(id, on)
	_mods_notice = "%s %s." % [id, "enabled" if on else "disabled"]
	_show_tab("editor")


func _on_mods_apply() -> void:
	var res: Dictionary = ModManager.apply_to_career(_career)
	_mods_notice = ModManager.summary(res)
	_show_tab("editor")


func _on_mods_backup() -> void:
	var res: Dictionary = ModManager.backup(_career)
	_mods_notice = ("Backup written to %s" % ModManager.BACKUP) if bool(res["ok"]) else str(res["error"])
	_show_tab("editor")


func _on_mods_restore() -> void:
	var res: Dictionary = ModManager.restore_backup(_career)
	_mods_notice = ("Restored %d field(s) from backup." % int(res.get("applied", 0))) if bool(res["ok"]) else str(res["error"])
	_show_tab("editor")
