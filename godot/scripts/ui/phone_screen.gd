extends Control
## In-game smartphone: a working phone interface for the manager.
## Apps read and write real career state (news, bank, calendar, contacts,
## social media, league table, settings shortcuts).

const UI = preload("res://scripts/ui/ui.gd")
const SaveSystem = preload("res://scripts/core/save_system.gd")
const I18N = preload("res://scripts/ui/i18n.gd")
const Casino = preload("res://scripts/core/casino.gd")
const ManagerCareer = preload("res://scripts/core/manager_career.gd")
const Rng = preload("res://scripts/core/rng.gd")

const APPS := [
	{"id": "messages", "label": "Messages", "color": "43A047", "icon": "✉"},
	{"id": "news", "label": "News", "color": "E53935", "icon": "≡"},
	{"id": "bank", "label": "Bank", "color": "F9A825", "icon": "€"},
	{"id": "calendar", "label": "Calendar", "color": "1E88E5", "icon": "▦"},
	{"id": "contacts", "label": "Contacts", "color": "8E24AA", "icon": "◉"},
	{"id": "social", "label": "Social", "color": "0288D1", "icon": "@"},
	{"id": "table", "label": "League Table", "color": "546E7A", "icon": "#"},
	{"id": "settings", "label": "Settings", "color": "616161", "icon": "⚙"},
	{"id": "casino", "label": "Casino", "color": "6A1B9A", "icon": "♠"},
	{"id": "manager", "label": "Manager", "color": "00838F", "icon": "★"},
]

var _app
var _career
var _body: VBoxContainer
var _title: Label
var _current := "home"
var _thread_from := ""
var _read_threads: Dictionary = {}
var _pending_delete_slot: int = -1
var _casino_notice := ""
var _manager_notice := ""
var _resign_armed := false


func build(app) -> Control:
	_app = app
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return self


func _ready() -> void:
	_career = _app.career if _app != null else null
	var bg := ColorRect.new()
	bg.color = Color("07090D")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var phone := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0E1116")
	style.set_corner_radius_all(28)
	style.border_color = Color("2A303C")
	style.set_border_width_all(2)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 12
	phone.add_theme_stylebox_override("panel", style)
	phone.custom_minimum_size = Vector2(430, 760)
	center.add_child(phone)
	var v := UI.vbox(8)
	phone.add_child(v)
	# Status bar.
	var status := UI.hbox(8)
	v.add_child(status)
	var date_text: String = str(_career.date_string()) if _career != null else ""
	status.add_child(UI.label(date_text, 12, UI.MUTED, true))
	status.add_child(UI.spacer())
	status.add_child(UI.label("UFU", 12, UI.PRIMARY, true))
	status.add_child(UI.label("▮▮▮", 12, UI.MUTED))
	# Header with back button.
	var header := UI.hbox(8)
	v.add_child(header)
	var back := UI.small_button("‹ %s" % I18N.t("HOME"), Callable(self, "_go_home"))
	back.custom_minimum_size = Vector2(92, 34)
	header.add_child(back)
	_title = UI.label(I18N.t("HOME"), 16, UI.TEXT, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	header.add_child(UI.small_button(I18N.t("Exit"), Callable(self, "_on_exit")))
	# Body.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_body = UI.vbox(8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	_go_home()


func _clear() -> void:
	if _body == null:
		return
	for c in _body.get_children():
		c.queue_free()


func _go_home() -> void:
	_current = "home"
	_pending_delete_slot = -1
	if _title != null:
		_title.text = I18N.t("HOME")
	_clear()
	if _body == null or _career == null:
		return
	_body.add_child(UI.label(_career.date_string(), 12, UI.MUTED))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_body.add_child(grid)
	for app in APPS:
		var card := UI.panel(UI.SURFACE, 14, 10, UI.OUTLINE)
		card.custom_minimum_size = Vector2(118, 108)
		grid.add_child(card)
		var cv := UI.vbox(6)
		card.add_child(cv)

		var icon_wrap := CenterContainer.new()
		cv.add_child(icon_wrap)
		var icon_bg := PanelContainer.new()
		var icon_style := StyleBoxFlat.new()
		icon_style.bg_color = Color(app["color"])
		icon_style.bg_color.a = 0.18
		icon_style.set_corner_radius_all(14)
		icon_style.border_color = Color(app["color"])
		icon_style.border_color.a = 0.35
		icon_style.set_border_width_all(1)
		icon_style.content_margin_left = 10
		icon_style.content_margin_right = 10
		icon_style.content_margin_top = 6
		icon_style.content_margin_bottom = 6
		icon_bg.add_theme_stylebox_override("panel", icon_style)
		icon_bg.custom_minimum_size = Vector2(52, 44)
		icon_wrap.add_child(icon_bg)
		var icon := UI.label(app["icon"], 26, Color(app["color"]), true)
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_bg.add_child(icon)

		var lbl := UI.label(I18N.t(str(app["label"])), 13, UI.TEXT, true)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(lbl)

		if str(app["id"]) == "messages":
			var unread := _unread_count()
			if unread > 0:
				var badge := UI.label(I18N.tr2("%d new" % unread, "%d yeni" % unread), 10, UI.GOLD, true)
				badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				cv.add_child(badge)

		var btn := Button.new()
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card.add_child(btn)
		btn.pressed.connect(Callable(self, "_open_app").bind(app["id"]))
	_body.add_child(UI.spacer())
	var tip_panel := UI.panel(UI.SURFACE, 12, 10, UI.OUTLINE)
	_body.add_child(tip_panel)
	var tip_v := UI.vbox(4)
	tip_panel.add_child(tip_v)
	tip_v.add_child(UI.label(I18N.tr2("MANAGER PHONE", "MENAJER TELEFONU"), 10, UI.MUTED, true))
	tip_v.add_child(UI.wrapped_label(I18N.tr2("Live career data: messages and news from your season, bank from your salary, calendar from your fixtures.", "Canlı kariyer verileri: sezonundan mesajlar ve haberler, maaşından banka bakiyesi, fikstüründen takvim."), 12, UI.MUTED))


func _open_thread(sender: String) -> void:
	_thread_from = sender
	_current = "messages"
	_clear()
	if _title == null or _body == null or _career == null:
		return
	_title.text = I18N.t("MESSAGES")
	_build_messages()


func _open_app(id: String) -> void:
	_current = id
	_thread_from = ""
	if id != "settings":
		_pending_delete_slot = -1
	_clear()
	if _title == null or _body == null or _career == null:
		return
	match id:
		"messages":
			_title.text = I18N.t("MESSAGES")
			_build_messages()
		"news":
			_title.text = I18N.t("NEWS")
			_build_news()
		"bank":
			_title.text = I18N.t("BANK")
			_build_bank()
		"calendar":
			_title.text = I18N.t("CALENDAR")
			_build_calendar()
		"contacts":
			_title.text = I18N.t("CONTACTS")
			_build_contacts()
		"social":
			_title.text = I18N.t("SOCIAL")
			_build_social()
		"table":
			_title.text = I18N.t("LEAGUE TABLE")
			_build_table()
		"settings":
			_title.text = I18N.t("SETTINGS")
			_build_settings()
		"casino":
			_title.text = I18N.tr2("CASINO", "KUMARHANE")
			_build_casino()
		"manager":
			_title.text = I18N.tr2("MANAGER CAREER", "MENAJER KARİYERİ")
			_build_manager_career()


func _on_exit() -> void:
	if _app != null and _app.has_method("show_career"):
		_app.show_career()


# ------------------------------------------------------------------ apps

func _sender_display_name(sender: String) -> String:
	match sender:
		"Agent":
			return I18N.tr2("Agent", "Menajer")
		"Coaching staff":
			return I18N.tr2("Coaching staff", "Teknik ekip")
		"Board":
			return I18N.tr2("Board", "Yönetim")
		"Media":
			return I18N.tr2("Media", "Medya")
		"Club":
			return I18N.tr2("Club", "Kulüp")
		_:
			return sender


func _sender_meta(sender: String) -> Dictionary:
	match sender:
		"Agent":
			return {"icon": "A", "color": "F9A825", "subtitle": I18N.tr2("Transfers & contracts", "Transferler ve sözleşmeler")}
		"Coaching staff":
			return {"icon": "C", "color": "43A047", "subtitle": I18N.tr2("Training & squad", "Antrenman ve kadro")}
		"Board":
			return {"icon": "B", "color": "8E24AA", "subtitle": I18N.tr2("Club leadership", "Kulüp yönetimi")}
		"Media":
			return {"icon": "M", "color": "E53935", "subtitle": I18N.tr2("Press & coverage", "Basın ve haberler")}
		_:
			return {"icon": "C", "color": "1E88E5", "subtitle": I18N.tr2("Club updates", "Kulüp güncellemeleri")}


func _thread_message_count(sender: String, threads: Dictionary = {}) -> int:
	var t: Dictionary = threads if not threads.is_empty() else _message_threads()
	var msgs: Array = t.get(sender, [])
	return msgs.size()


func _is_thread_unread(sender: String, threads: Dictionary = {}) -> bool:
	var t: Dictionary = threads if not threads.is_empty() else _message_threads()
	var count := _thread_message_count(sender, t)
	var seen := int(_read_threads.get(sender, -1))
	# Never opened before: treat as unread when there are messages.
	if seen < 0:
		return count > 0
	# New messages arrived since last open.
	return count > seen


func _mark_thread_read(sender: String, threads: Dictionary = {}) -> void:
	var t: Dictionary = threads if not threads.is_empty() else _message_threads()
	_read_threads[sender] = _thread_message_count(sender, t)


func _unread_count() -> int:
	var threads := _message_threads()
	var n := 0
	for sender in threads.keys():
		if _is_thread_unread(str(sender), threads):
			n += 1
	return n


func _make_avatar(initial: String, color: Color, size: int = 40) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.bg_color.a = 0.18
	style.border_color = color
	style.border_color.a = 0.45
	style.set_border_width_all(1)
	var radius := int(size / 2)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(size, size)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var center := CenterContainer.new()
	center.custom_minimum_size = Vector2(size, size)
	panel.add_child(center)

	var lbl := UI.label(initial.substr(0, 1).to_upper(), 16 if size >= 40 else 14, color, true)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	center.add_child(lbl)
	return panel


func _make_unread_badge() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = UI.GOLD
	style.bg_color.a = 0.18
	style.border_color = UI.GOLD
	style.border_color.a = 0.45
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", style)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.add_child(UI.label(I18N.tr2("NEW", "YENİ"), 9, UI.GOLD, true))
	return panel


func _empty_state(title: String, body: String, icon_text: String = "✉") -> PanelContainer:
	var panel := UI.panel(UI.SURFACE, 18, 18, UI.OUTLINE)
	var v := UI.vbox(8)
	panel.add_child(v)
	var icon := UI.label(icon_text, 28, UI.MUTED, true)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(icon)
	var t := UI.label(title, 16, UI.TEXT, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var b := UI.wrapped_label(body, 13, UI.MUTED)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	return panel


func _message_threads() -> Dictionary:
	## Threads derived from the career news feed, grouped by a sender category.
	var threads := {}
	var news: Array = []
	if _career != null and _career.news is Array:
		news = _career.news
	for item in news:
		if not (item is Dictionary):
			continue
		var text: String = str(item.get("text", ""))
		var sender := "Club"
		if text.begins_with("Transfer"):
			sender = "Agent"
		elif text.contains("Training"):
			sender = "Coaching staff"
		elif text.contains("Board") or text.contains("Season") or text.contains("Round"):
			sender = "Board"
		elif text.contains("Matchday") or text.contains("Champion"):
			sender = "Media"
		if not threads.has(sender):
			threads[sender] = []
		threads[sender].append({"date": str(item.get("date", "")), "text": text})
	return threads


func _build_messages() -> void:
	var threads := _message_threads()

	if _thread_from != "":
		var meta := _sender_meta(_thread_from)
		_mark_thread_read(_thread_from, threads)

		var top := UI.hbox(8)
		_body.add_child(top)
		var back_btn := UI.small_button(I18N.tr2("‹ Back to Inbox", "‹ Gelen Kutusuna Dön"), Callable(self, "_open_app").bind("messages"))
		back_btn.custom_minimum_size = Vector2(140, 34)
		top.add_child(back_btn)
		top.add_child(UI.spacer())

		var header := UI.panel(UI.SURFACE2, 14, 12, UI.OUTLINE)
		_body.add_child(header)
		var hv := UI.hbox(12)
		header.add_child(hv)
		var avatar := _make_avatar(str(meta["icon"]), Color(str(meta["color"])), 44)
		hv.add_child(avatar)
		var hcol := UI.vbox(2)
		hcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hv.add_child(hcol)
		hcol.add_child(UI.label(_sender_display_name(_thread_from), 18, UI.TEXT, true))
		hcol.add_child(UI.label(str(meta["subtitle"]), 12, UI.MUTED))

		var msgs: Array = threads.get(_thread_from, [])
		var msg_count_text := I18N.tr2("%d message" % msgs.size(), "%d mesaj" % msgs.size())
		if msgs.size() != 1:
			# EN plural already handled by not adding 's' in TR; add 's' only for EN plural.
			if I18N.lang != "tr":
				msg_count_text = "%d messages" % msgs.size()
		_body.add_child(UI.label(msg_count_text, 11, UI.MUTED, true))

		if msgs.is_empty():
			_body.add_child(_empty_state(I18N.tr2("No messages in this conversation yet.", "Bu sohbette henüz mesaj yok."), I18N.tr2("New updates from this contact will appear here.", "Bu kişiden yeni güncellemeler burada görünecek.")))
		else:
			for i in range(msgs.size()):
				var msg: Dictionary = msgs[i]
				var is_latest := i == msgs.size() - 1
				var panel := UI.panel(UI.SURFACE2 if is_latest else UI.SURFACE, 14, 12, UI.GOLD if is_latest else UI.OUTLINE)
				_body.add_child(panel)
				var pv := UI.vbox(6)
				panel.add_child(pv)

				var meta_row := UI.hbox(8)
				pv.add_child(meta_row)
				var from_lbl := UI.label(_sender_display_name(_thread_from), 11, Color(str(meta["color"])), true)
				meta_row.add_child(from_lbl)
				meta_row.add_child(UI.spacer())
				meta_row.add_child(UI.label(str(msg.get("date", "")), 11, UI.MUTED))

				pv.add_child(UI.wrapped_label(str(msg.get("text", "")), 14, UI.TEXT))

				if is_latest:
					var tag := UI.label(I18N.tr2("LATEST", "SON"), 10, UI.GOLD, true)
					pv.add_child(tag)
		return

	# Inbox list
	var unread := _unread_count()
	var title_row := UI.hbox(8)
	_body.add_child(title_row)
	title_row.add_child(UI.label(I18N.t("INBOX"), 12, UI.MUTED, true))
	title_row.add_child(UI.spacer())
	if unread > 0:
		title_row.add_child(UI.label(I18N.tr2("%d unread" % unread, "%d okunmadı" % unread), 12, UI.GOLD, true))
	else:
		title_row.add_child(UI.label(I18N.tr2("All caught up", "Hepsi okundu"), 12, UI.MUTED))

	if threads.is_empty():
		_body.add_child(_empty_state(I18N.tr2("No messages yet", "Henüz mesaj yok"), I18N.tr2("When your season starts, messages from the board, staff, media, and agents will show up here.", "Sezon başladığında yönetim, ekip, medya ve menajerlerden mesajlar burada görünecek.")))
		return

	# Show unread threads first, then read; preserve original order within groups.
	var senders: Array = threads.keys()
	var ordered: Array = []
	for s in senders:
		if _is_thread_unread(str(s), threads):
			ordered.append(s)
	for s in senders:
		if not _is_thread_unread(str(s), threads):
			ordered.append(s)

	for sender in ordered:
		var sender_name := str(sender)
		var meta := _sender_meta(sender_name)
		var msgs: Array = threads[sender_name]
		var last: Dictionary = msgs[msgs.size() - 1]
		var unread_thread := _is_thread_unread(sender_name, threads)

		var row := UI.panel(UI.SURFACE2 if unread_thread else UI.SURFACE, 12, 10, UI.GOLD if unread_thread else UI.OUTLINE)
		row.custom_minimum_size = Vector2(0, 74)
		_body.add_child(row)

		var rv := UI.hbox(10)
		row.add_child(rv)

		var avatar := _make_avatar(str(meta["icon"]), Color(str(meta["color"])), 42)
		rv.add_child(avatar)

		var col := UI.vbox(3)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rv.add_child(col)

		var top_line := UI.hbox(6)
		col.add_child(top_line)
		var name_lbl := UI.label(_sender_display_name(sender_name), 15, UI.TEXT, true)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		top_line.add_child(name_lbl)
		top_line.add_child(UI.label(str(last.get("date", "")), 10, UI.MUTED))

		var preview: String = str(last.get("text", ""))
		preview = preview.replace("\n", " ")
		if preview.length() > 52:
			preview = preview.substr(0, 52) + "…"
		var preview_lbl := UI.label(preview, 12, UI.MUTED if not unread_thread else UI.TEXT)
		preview_lbl.clip_text = true
		col.add_child(preview_lbl)

		var bottom_line := UI.hbox(6)
		col.add_child(bottom_line)
		bottom_line.add_child(UI.label(str(meta["subtitle"]), 10, UI.MUTED))
		bottom_line.add_child(UI.spacer())
		if unread_thread:
			bottom_line.add_child(_make_unread_badge())
		bottom_line.add_child(UI.label("%d" % msgs.size(), 11, UI.GOLD if unread_thread else UI.MUTED, true))

		var open_btn := Button.new()
		open_btn.text = ""
		open_btn.flat = true
		open_btn.focus_mode = Control.FOCUS_NONE
		open_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		open_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.add_child(open_btn)
		open_btn.pressed.connect(func(): _open_thread(sender_name))


func _build_news() -> void:
	_body.add_child(UI.label(I18N.tr2("LATEST UPDATES", "SON GÜNCELLEMELER"), 12, UI.MUTED, true))
	var news: Array = _career.news if _career.news is Array else []
	if news.is_empty():
		_body.add_child(_empty_state(I18N.tr2("No news yet", "Henüz haber yok"), I18N.tr2("Match reports, board updates, and season headlines will appear here.", "Maç raporları, yönetim güncellemeleri ve sezon manşetleri burada görünecek."), "≡"))
		return
	for i in range(mini(40, news.size())):
		var item = news[i]
		if not (item is Dictionary):
			continue
		var panel := UI.panel(UI.SURFACE2 if i == 0 else UI.SURFACE, 14, 10, UI.OUTLINE)
		_body.add_child(panel)
		var v := UI.vbox(4)
		panel.add_child(v)
		var top := UI.hbox(8)
		v.add_child(top)
		top.add_child(UI.label(str(item.get("date", "")), 11, UI.GOLD, true))
		if i == 0:
			top.add_child(UI.spacer())
			top.add_child(UI.label(I18N.tr2("LATEST", "SON"), 10, UI.MUTED, true))
		v.add_child(UI.wrapped_label(str(item.get("text", "")), 14, UI.TEXT))


func _build_bank() -> void:
	var personal: Dictionary = _career.personal if _career.personal is Dictionary else {}
	var history: Array = _career.personal_history if _career.personal_history is Array else []
	var bank := int(personal.get("bank", 0))
	var salary := int(personal.get("salary", 0))
	var card := UI.panel(UI.SURFACE2, 16, 16, UI.GOLD)
	_body.add_child(card)
	var cv := UI.vbox(4)
	card.add_child(cv)
	cv.add_child(UI.label(I18N.t("PERSONAL BALANCE"), 11, UI.MUTED, true))
	cv.add_child(UI.label(UI.money(bank), 30, UI.GOLD, true))
	cv.add_child(UI.label(I18N.tr2("Salary %s / week" % UI.money(salary), "Maaş %s / hafta" % UI.money(salary)), 13, UI.MUTED))
	_body.add_child(UI.label(I18N.t("TRANSACTIONS"), 12, UI.MUTED, true))
	if history.is_empty():
		_body.add_child(UI.label(I18N.tr2("No transactions yet.", "Henüz işlem yok."), 14, UI.MUTED))
	for entry in history.slice(0, 15):
		if not (entry is Dictionary):
			continue
		var row := UI.hbox(8)
		row.add_child(UI.label(str(entry.get("date", "")), 12, UI.MUTED))
		var amt := int(entry.get("amount", 0))
		row.add_child(UI.label(UI.money(amt), 14, UI.GREEN_LIGHT if amt >= 0 else UI.RED, true))
		row.add_child(UI.label(str(entry.get("text", "")), 12, UI.MUTED))
		_body.add_child(row)


func _build_calendar() -> void:
	var league = _career.current_league() if _career != null else null
	if league == null:
		_body.add_child(_empty_state(I18N.tr2("Calendar not available", "Takvim mevcut değil"), I18N.tr2("Fixture information is not available right now.", "Fikstür bilgisi şu anda mevcut değil."), "▦"))
		return
	var shown := 0
	var league_name := str(league.name)
	_body.add_child(UI.label(I18N.tr2("NEXT FIXTURES  ·  %s" % league_name, "SIRADAKİ MAÇLAR  ·  %s" % league_name), 12, UI.MUTED, true))
	var round_index: int = int(league.round_index)
	var fixtures: Array = league.fixtures if league.fixtures is Array else []
	for r in range(round_index, fixtures.size()):
		if shown >= 10:
			break
		var round_pairs = fixtures[r]
		if not (round_pairs is Array):
			continue
		for pair in round_pairs:
			if not (pair is Array) or pair.size() < 2:
				continue
			if pair[0] != _career.club_id and pair[1] != _career.club_id:
				continue
			var home = _career.world.clubs.get(pair[0])
			var away = _career.world.clubs.get(pair[1])
			if home == null or away == null:
				continue
			var panel := UI.panel(UI.SURFACE, 10, 8, UI.OUTLINE)
			_body.add_child(panel)
			var row := UI.hbox(8)
			panel.add_child(row)
			row.add_child(UI.label(I18N.tr2("R%d" % (r + 1), "H%d" % (r + 1)), 12, UI.GOLD, true))
			row.add_child(UI.label("%s vs %s" % [home.short_name, away.short_name], 14, UI.TEXT, true))
			row.add_child(UI.spacer())
			row.add_child(UI.label(home.name if pair[0] == _career.club_id else away.name, 11, UI.MUTED))
			shown += 1
			break
	if shown == 0:
		_body.add_child(UI.label(I18N.tr2("No upcoming fixtures.", "Yaklaşan maç yok."), 14, UI.MUTED))
	_body.add_child(UI.divider())
	_body.add_child(UI.label(I18N.tr2("Today: %s" % _career.date_string(), "Bugün: %s" % _career.date_string()), 14, UI.TEXT))


func _contacts() -> Array:
	var club = _career.current_club() if _career != null and _career.has_method("current_club") else null
	var club_id := str(club.id) if club != null else "club"
	var seed_v: int = absi(hash(club_id))
	var firsts := ["Mehmet", "Ayşe", "John", "Elif", "Carlos", "Sofia", "Emre", "Lena"]
	var lasts := ["Yılmaz", "Demir", "Smith", "Kaya", "García", "Rossi", "Şahin", "Müller"]
	var manager_name := str(_career.manager_name) if _career != null else ""
	return [
		{"role": I18N.tr2("Club president", "Kulüp başkanı"), "name": "%s %s" % [firsts[seed_v % 8], lasts[(seed_v / 8) % 8]]},
		{"role": I18N.tr2("Sporting director", "Sportif direktör"), "name": "%s %s" % [firsts[(seed_v / 3) % 8], lasts[(seed_v / 11) % 8]]},
		{"role": I18N.tr2("Head coach", "Teknik direktör"), "name": manager_name},
		{"role": I18N.tr2("Player agent", "Oyuncu menajeri"), "name": "%s %s" % [firsts[(seed_v / 5) % 8], lasts[(seed_v / 7) % 8]]},
		{"role": I18N.tr2("Journalist", "Gazeteci"), "name": "%s %s" % [firsts[(seed_v / 13) % 8], lasts[(seed_v / 17) % 8]]},
		{"role": I18N.tr2("Supporter club leader", "Taraftar grubu lideri"), "name": "%s %s" % [firsts[(seed_v / 19) % 8], lasts[(seed_v / 23) % 8]]},
	]


func _build_contacts() -> void:
	for c in _contacts():
		var panel := UI.panel(UI.SURFACE, 10, 8, UI.OUTLINE)
		_body.add_child(panel)
		var row := UI.hbox(8)
		panel.add_child(row)
		var av := UI.label(str(c["name"]).substr(0, 1), 18, UI.GOLD, true)
		av.custom_minimum_size = Vector2(28, 0)
		row.add_child(av)
		var v := UI.vbox(0)
		row.add_child(v)
		v.add_child(UI.label(str(c["name"]), 15, UI.TEXT, true))
		v.add_child(UI.label(str(c["role"]), 12, UI.MUTED))


func _build_social() -> void:
	if int(_career.followers) <= 0:
		_career.followers = maxi(120, int(_career.manager_reputation) * 950)
	var posts: Array = _career.social_posts if _career.social_posts is Array else []
	var news: Array = _career.news if _career.news is Array else []
	var manager_name := str(_career.manager_name)
	var card := UI.panel(UI.SURFACE2, 14, 12, UI.OUTLINE)
	_body.add_child(card)
	var cv := UI.vbox(2)
	card.add_child(cv)
	cv.add_child(UI.label("@%s" % manager_name.to_lower().replace(" ", "_"), 16, UI.TEXT, true))
	cv.add_child(UI.label(I18N.tr2("%s followers  ·  %d posts" % [_fmt(int(_career.followers)), posts.size()], "%s takipçi  ·  %d gönderi" % [_fmt(int(_career.followers)), posts.size()]), 12, UI.MUTED))
	_body.add_child(UI.label(I18N.tr2("POST AN UPDATE", "GÜNCELLEME PAYLAŞ"), 12, UI.MUTED, true))
	var options := [
		["fans", I18N.tr2("Proud of the support from our fans today.", "Bugün taraftarlarımızın desteğinden gurur duyuyorum.")],
		["referee", I18N.tr2("We have to focus on our performance, not the decisions.", "Kararlara değil, performansımıza odaklanmalıyız.")],
		["signing", I18N.tr2("Welcome to the club. Time to get to work.", "Kulübe hoş geldin. Çalışma zamanı.")],
	]
	for opt in options:
		var b := UI.small_button("“%s”" % opt[1], Callable(self, "_on_post").bind(opt[0]))
		b.custom_minimum_size = Vector2(0, 38)
		_body.add_child(b)
	_body.add_child(UI.divider())
	for post in posts.slice(0, 8):
		if not (post is Dictionary):
			continue
		var panel := UI.panel(UI.SURFACE, 12, 10, UI.OUTLINE)
		_body.add_child(panel)
		var pv := UI.vbox(2)
		panel.add_child(pv)
		pv.add_child(UI.label(I18N.tr2("@you  ·  %s" % str(post.get("date", "")), "@siz  ·  %s" % str(post.get("date", ""))), 11, UI.GOLD))
		pv.add_child(UI.wrapped_label(str(post.get("text", "")), 14, UI.TEXT))
		pv.add_child(UI.label("♥ %d    ↻ %d" % [int(post.get("likes", 0)), int(post.get("shares", 0))], 12, UI.MUTED))
	_body.add_child(UI.label(I18N.t("CLUB FEED"), 12, UI.MUTED, true))
	for item in news.slice(0, 8):
		if not (item is Dictionary):
			continue
		var p2 := UI.panel(UI.SURFACE, 10, 8, UI.OUTLINE)
		_body.add_child(p2)
		var v2 := UI.vbox(1)
		p2.add_child(v2)
		v2.add_child(UI.label("@ufu_official  ·  %s" % str(item.get("date", "")), 11, UI.MUTED))
		v2.add_child(UI.wrapped_label(str(item.get("text", "")), 13, UI.TEXT))


func _on_post(kind: String) -> void:
	if _career == null:
		return
	var club = _career.current_club() if _career.has_method("current_club") else null
	var text := ""
	match kind:
		"fans":
			text = I18N.tr2("Proud of the support from our fans today.", "Bugün taraftarlarımızın desteğinden gurur duyuyorum.")
			if club != null:
				club.fan_confidence = mini(100, int(club.fan_confidence) + 2)
		"referee":
			text = I18N.tr2("We have to focus on our performance, not the decisions.", "Kararlara değil, performansımıza odaklanmalıyız.")
			if club != null:
				club.fan_confidence = mini(100, int(club.fan_confidence) + 1)
				club.board_confidence = maxi(0, int(club.board_confidence) - 1)
			_career.manager_reputation = clampi(int(_career.manager_reputation) - 1, 1, 100)
		"signing":
			text = I18N.tr2("Welcome to the club. Time to get to work.", "Kulübe hoş geldin. Çalışma zamanı.")
			if club != null:
				club.board_confidence = mini(100, int(club.board_confidence) + 1)
				club.fan_confidence = mini(100, int(club.fan_confidence) + 1)
	_career.followers = int(_career.followers) + _rand_i(20, 400)
	if not (_career.social_posts is Array):
		_career.social_posts = []
	_career.social_posts.push_front({
		"date": _career.date_string(), "text": text,
		"likes": _rand_i(int(_career.followers * 0.02), int(_career.followers * 0.12)),
		"shares": _rand_i(3, 90),
	})
	if _career.social_posts.size() > 20:
		_career.social_posts.resize(20)
	if _app != null and _app.has_method("save_career"):
		_app.save_career(1)
	_open_app("social")


func _rand_i(a: int, b: int) -> int:
	var posts_size := 0
	if _career != null and _career.social_posts is Array:
		posts_size = _career.social_posts.size()
	var date_str: String = str(_career.date_string()) if _career != null else ""
	var h: int = absi(hash("%d|%s" % [posts_size, date_str]))
	if b <= a:
		return a
	return a + h % (b - a)


func _fmt(n: int) -> String:
	if n >= 1_000_000:
		return "%.1fM" % (float(n) / 1_000_000.0)
	if n >= 1_000:
		return "%.1fK" % (float(n) / 1_000.0)
	return str(n)


func _build_table() -> void:
	var rows: Array = _career.league_table() if _career != null and _career.has_method("league_table") else []
	if rows.is_empty():
		_body.add_child(_empty_state(I18N.tr2("Table not available", "Tablo mevcut değil"), I18N.tr2("League table is not available on the phone right now.", "Puan durumu şu anda telefonda görüntülenemiyor."), "#"))
		return
	for row in rows:
		if not (row is Dictionary):
			continue
		var is_user := bool(row.get("is_user", false))
		var panel := UI.panel(UI.SURFACE2 if is_user else UI.SURFACE, 8, 6, UI.GOLD if is_user else UI.OUTLINE)
		_body.add_child(panel)
		var h := UI.hbox(8)
		panel.add_child(h)
		var pos := UI.label(str(row.get("pos", "")), 13, UI.GOLD if is_user else UI.MUTED, true)
		pos.custom_minimum_size = Vector2(26, 0)
		h.add_child(pos)
		var name_lbl := UI.label(str(row.get("club_name", "")), 14, UI.TEXT, true)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		h.add_child(name_lbl)
		h.add_child(UI.label(I18N.tr2("%d pts" % int(row.get("pts", 0)), "%d puan" % int(row.get("pts", 0))), 14, UI.GOLD, true))
		h.add_child(UI.label("%d-%d" % [int(row.get("gf", 0)), int(row.get("ga", 0))], 12, UI.MUTED))


func _build_settings() -> void:
	_body.add_child(UI.label(I18N.t("GAME SETTINGS"), 12, UI.MUTED, true))
	var view_opt := OptionButton.new()
	var view_options := [
		{"value": "2d", "label": I18N.tr2("Match view: 2.5D broadcast", "Maç görünümü: 2.5D yayın")},
	]
	var selected_view := str(_app.default_match_view) if _app != null else "2d"
	if selected_view == "2.5d" or selected_view == "broadcast":
		selected_view = "2d"
	var view_selected_idx := 0
	for i in range(view_options.size()):
		view_opt.add_item(str(view_options[i]["label"]))
		if str(view_options[i]["value"]) == selected_view:
			view_selected_idx = i
	view_opt.select(view_selected_idx)
	view_opt.custom_minimum_size = Vector2(0, 42)
	view_opt.item_selected.connect(func(idx: int) -> void:
		if _app == null:
			return
		var safe_idx: int = clampi(idx, 0, view_options.size() - 1)
		_app.default_match_view = str(view_options[safe_idx]["value"])
		_app.save_app_settings()
	)
	_body.add_child(view_opt)
	_body.add_child(UI.divider())
	_body.add_child(UI.label(I18N.t("SAVE MANAGEMENT"), 12, UI.MUTED, true))
	for slot in SaveSystem.list_slots(8):
		var row := UI.hbox(8)
		_body.add_child(row)
		if slot["exists"]:
			var meta: Dictionary = slot["meta"]
			var slot_id: int = int(slot["slot"])
			row.add_child(UI.label(I18N.tr2("Slot %d  ·  %s  ·  %s" % [slot_id, str(meta.get("manager", "?")), str(meta.get("date", ""))], "Slot %d  ·  %s  ·  %s" % [slot_id, str(meta.get("manager", "?")), str(meta.get("date", ""))]), 12, UI.TEXT))
			row.add_child(UI.spacer())
			var is_pending: bool = _pending_delete_slot == slot_id
			var del_text: String = I18N.tr2("CONFIRM DELETE", "SİLMEYİ ONAYLA") if is_pending else I18N.t("DELETE")
			var del_btn := UI.small_button(del_text, Callable(self, "_on_delete_slot").bind(slot_id))
			if is_pending:
				del_btn.modulate = UI.RED
			row.add_child(del_btn)
			if is_pending:
				row.add_child(UI.small_button(I18N.tr2("CANCEL", "VAZGEÇ"), Callable(self, "_on_cancel_delete_slot")))
		else:
			row.add_child(UI.label(I18N.tr2("Slot %d  ·  empty" % int(slot["slot"]), "Slot %d  ·  boş" % int(slot["slot"])), 12, UI.MUTED))
	_body.add_child(UI.divider())
	var version_text := "v" + str(ProjectSettings.get_setting("application/config/version", "1.3"))
	_body.add_child(UI.label("Ultimate Football World · %s · Godot 4.8" % version_text, 12, UI.MUTED))
	_body.add_child(UI.wrapped_label(I18N.tr2("Data attribution: club and squad data derived from Wikipedia (CC BY-SA 4.0). No API keys or secrets are shipped with the game.", "Veri atfı: kulüp ve kadro verileri Wikipedia'dan türetilmiştir (CC BY-SA 4.0). Oyunla birlikte herhangi bir API anahtarı veya gizli bilgi gönderilmez."), 12, UI.MUTED))


# ------------------------------------------------------------------ casino app

func _ui_rng(tag: String) -> Rng:
	var date_s: String = str(_career.date_string()) if _career != null else ""
	var seed_v: int = absi(int(Time.get_ticks_usec())) + absi(hash(tag + date_s))
	return Rng.new(seed_v)


func _build_casino() -> void:
	var bank := int(_career.personal.get("bank", 0))
	var lim: Dictionary = Casino.limits(_career)
	var card := UI.panel(UI.SURFACE2, 14, 12, UI.GOLD)
	_body.add_child(card)
	var cv := UI.vbox(4)
	card.add_child(cv)
	cv.add_child(UI.label(I18N.tr2("PERSONAL BANK", "KİŞİSEL BANKA"), 11, UI.MUTED, true))
	cv.add_child(UI.label(UI.money(bank), 26, UI.GOLD, true))
	cv.add_child(UI.label(I18N.tr2("Daily stake €%d / €%d  ·  remaining €%d" % [int(lim["staked_today"]), int(lim["daily_limit"]), int(lim["remaining"])], "Günlük bahis €%d / €%d  ·  kalan €%d" % [int(lim["staked_today"]), int(lim["daily_limit"]), int(lim["remaining"])]), 12, UI.MUTED))
	if _casino_notice != "":
		_body.add_child(UI.wrapped_label(_casino_notice, 13, UI.GOLD))
	var stake: int = clampi(1000, Casino.MIN_STAKE, mini(Casino.MAX_STAKE, mini(bank, int(lim["remaining"]))))
	var can_stake: bool = bank >= Casino.MIN_STAKE and int(lim["remaining"]) >= Casino.MIN_STAKE

	# Sports betting on the next fixture.
	_body.add_child(UI.label(I18N.tr2("MATCH BETTING  ·  STAKE €%d" % stake, "MAÇ BAHİSİ  ·  MİKTAR €%d" % stake), 12, UI.MUTED, true))
	var fx: Dictionary = Casino.next_bet_fixture(_career)
	if fx.is_empty():
		_body.add_child(UI.label(I18N.tr2("No upcoming fixture to bet on.", "Bahis yapılacak maç yok."), 13, UI.MUTED))
	else:
		var matchup := UI.label("%s vs %s" % [str(fx["home_name"]), str(fx["away_name"])], 15, UI.TEXT, true)
		_body.add_child(matchup)
		var odds_map: Dictionary = fx.get("odds", {})
		for market in ["home", "draw", "away"]:
			var label_text := str(fx["home_name"]) if market == "home" else (I18N.tr2("Draw", "Beraberlik") if market == "draw" else str(fx["away_name"]))
			var btn := UI.small_button("%s  @ %.2f" % [label_text, float(odds_map.get(market, 0.0))], Callable(self, "_on_casino_bet").bind(market, stake))
			btn.disabled = not can_stake
			btn.custom_minimum_size = Vector2(0, 38)
			_body.add_child(btn)
	var pending_state := Casino.ensure(_career)
	var pending: Array = pending_state.get("pending_bets", [])
	if not pending.is_empty():
		_body.add_child(UI.label(I18N.tr2("PENDING BETS", "BEKLEYEN BAHİSLER"), 12, UI.MUTED, true))
		for b in pending.slice(0, 5):
			if b is Dictionary:
				_body.add_child(UI.wrapped_label("%s vs %s  ·  %s  ·  €%d @ %.2f" % [str(b.get("home_name", "")), str(b.get("away_name", "")), str(b.get("market", "")), int(b.get("stake", 0)), float(b.get("odds", 0.0))], 13, UI.TEXT))

	# Slots and blackjack.
	_body.add_child(UI.divider())
	_body.add_child(UI.label(I18N.tr2("CASINO FLOOR", "KUMARHANE SALONU"), 12, UI.MUTED, true))
	var slots_btn := UI.small_button(I18N.tr2("SPIN SLOTS  ·  €%d" % stake, "SLOT ÇEVİR  ·  €%d" % stake), Callable(self, "_on_casino_slots").bind(stake))
	slots_btn.disabled = not can_stake
	_body.add_child(slots_btn)
	var hand: Dictionary = Casino.active_blackjack(_career)
	if hand.is_empty():
		var bj_btn := UI.small_button(I18N.tr2("DEAL BLACKJACK  ·  €%d" % stake, "BLACKJACK DAĞIT  ·  €%d" % stake), Callable(self, "_on_casino_blackjack_start").bind(stake))
		bj_btn.disabled = not can_stake
		_body.add_child(bj_btn)
	else:
		_body.add_child(UI.label(I18N.tr2("Blackjack hand in progress  ·  stake €%d" % int(hand.get("bet", 0)), "Blackjack eli devam ediyor  ·  €%d" % int(hand.get("bet", 0))), 13, UI.GOLD, true))
		var acts := UI.hbox(6)
		_body.add_child(acts)
		acts.add_child(UI.small_button(I18N.tr2("HIT", "KART AL"), Callable(self, "_on_casino_blackjack_action").bind("hit")))
		acts.add_child(UI.small_button(I18N.tr2("STAND", "DUR"), Callable(self, "_on_casino_blackjack_action").bind("stand")))
		acts.add_child(UI.small_button(I18N.tr2("DOUBLE", "KATLA"), Callable(self, "_on_casino_blackjack_action").bind("double")))

	var history: Array = pending_state.get("history", []) if pending_state.get("history") is Array else []
	if not history.is_empty():
		_body.add_child(UI.divider())
		_body.add_child(UI.label(I18N.tr2("RECENT CASINO HISTORY", "SON KUMARHANE GEÇMİŞİ"), 12, UI.MUTED, true))
		for h in history.slice(0, 8):
			if h is Dictionary:
				_body.add_child(UI.label("%s  ·  %s" % [str(h.get("date", "")), str(h.get("detail", ""))], 12, UI.MUTED))


func _on_casino_bet(market: String, stake: int) -> void:
	var res: Dictionary = Casino.place_match_bet(_career, market, stake)
	if bool(res.get("ok", false)):
		_casino_notice = I18N.tr2("Bet placed: €%d at %.2f." % [stake, float(res.get("odds", 0.0))], "Bahis oynandı: €%d @ %.2f." % [stake, float(res.get("odds", 0.0))])
	else:
		_casino_notice = str(res.get("reason", "Bet rejected."))
	_open_app("casino")


func _on_casino_slots(stake: int) -> void:
	var res: Dictionary = Casino.spin_slots(_career, _ui_rng("slots"), stake)
	_casino_notice = str(res.get("detail", res.get("reason", "")))
	if bool(res.get("ok", false)) and int(res.get("payout", 0)) > 0:
		_career.add_news("Casino: %s" % str(res.get("detail", "")))
	_open_app("casino")


func _on_casino_blackjack_start(stake: int) -> void:
	var res: Dictionary = Casino.blackjack_start(_career, _ui_rng("blackjack"), stake)
	_casino_notice = str(res.get("detail", res.get("reason", "")))
	if bool(res.get("ok", false)) and str(res.get("status", "player_turn")) != "player_turn":
		_career.add_news("Casino: %s" % str(res.get("detail", "")))
	_open_app("casino")


func _on_casino_blackjack_action(action: String) -> void:
	var res: Dictionary = Casino.blackjack_action(_career, action)
	_casino_notice = str(res.get("detail", res.get("reason", "")))
	if bool(res.get("ok", false)) and str(res.get("status", "player_turn")) != "player_turn":
		_career.add_news("Casino: %s" % str(res.get("detail", "")))
	_open_app("casino")


# ------------------------------------------------------------------ manager career app

func _build_manager_career() -> void:
	var st: Dictionary = ManagerCareer.ensure(_career)
	var status: String = str(st.get("status", "employed"))
	var con: Dictionary = ManagerCareer.contract(_career)
	var sec: Dictionary = ManagerCareer.security(_career)
	var head_card := UI.panel(UI.SURFACE2, 14, 12, UI.GOLD)
	_body.add_child(head_card)
	var hv := UI.vbox(4)
	head_card.add_child(hv)
	hv.add_child(UI.label(I18N.tr2("MANAGER STATUS", "MENAJER DURUMU"), 11, UI.MUTED, true))
	hv.add_child(UI.label((I18N.tr2("EMPLOYED", "ÇALIŞIYOR") if status != "unemployed" else I18N.tr2("UNEMPLOYED", "İŞSİZ")), 18, UI.GREEN_LIGHT if status != "unemployed" else UI.GOLD, true))
	hv.add_child(UI.label("%s  ·  %s" % [str(con.get("club_name", "")), str(sec.get("label", ""))], 13, UI.TEXT))
	hv.add_child(UI.label(I18N.tr2("Salary %s / week  ·  contract expires season %d" % [UI.money(int(con.get("weekly_salary", 0))), int(con.get("expires_season", 0))], "Maaş %s / hafta  ·  sözleşme sezon %d" % [UI.money(int(con.get("weekly_salary", 0))), int(con.get("expires_season", 0))]), 12, UI.MUTED))
	if _manager_notice != "":
		_body.add_child(UI.wrapped_label(_manager_notice, 13, UI.GOLD))
	var actions := UI.hbox(6)
	_body.add_child(actions)
	actions.add_child(UI.small_button(I18N.tr2("FIND OFFERS", "TEKLİF ARA"), Callable(self, "_on_manager_find_offers")))
	actions.add_child(UI.small_button(I18N.tr2("RENEW", "YENİLE"), Callable(self, "_on_manager_renew")))
	if status != "unemployed":
		actions.add_child(UI.small_button(I18N.tr2("CONFIRM RESIGN" if _resign_armed else "RESIGN", "İSTİFAYI ONAYLA" if _resign_armed else "İSTİFA"), Callable(self, "_on_manager_resign")))

	_body.add_child(UI.label(I18N.tr2("CAREER GOALS", "KARİYER HEDEFLERİ"), 12, UI.MUTED, true))
	for goal in ManagerCareer.goals(_career):
		if goal is Dictionary:
			_body.add_child(UI.label("• %s  ·  %s" % [str(goal.get("label", "")), str(goal.get("status", ""))], 14, UI.TEXT))

	_body.add_child(UI.label(I18N.tr2("JOB OFFERS", "İŞ TEKLİFLERİ"), 12, UI.MUTED, true))
	var offers: Array = ManagerCareer.offers(_career)
	if offers.is_empty():
		_body.add_child(UI.label(I18N.tr2("No offers on the table.", "Masada teklif yok."), 13, UI.MUTED))
	for offer in offers:
		if not (offer is Dictionary):
			continue
		var row := UI.panel(UI.SURFACE, 10, 8, UI.OUTLINE)
		_body.add_child(row)
		var rv := UI.vbox(3)
		row.add_child(rv)
		rv.add_child(UI.label(str(offer.get("club_name", "")), 15, UI.TEXT, true))
		rv.add_child(UI.label(I18N.tr2("Reputation %d  ·  %s/week  ·  %d seasons" % [int(offer.get("reputation", 0)), UI.money(int(offer.get("weekly_salary", 0))), int(offer.get("seasons", 2))], "İtibar %d  ·  %s/hafta  ·  %d sezon" % [int(offer.get("reputation", 0)), UI.money(int(offer.get("weekly_salary", 0))), int(offer.get("seasons", 2))]), 12, UI.MUTED))
		rv.add_child(UI.small_button(I18N.tr2("ACCEPT OFFER", "TEKLİFİ KABUL ET"), Callable(self, "_on_manager_accept").bind(offer.get("id", 0))))

	_body.add_child(UI.label(I18N.tr2("CONNECTIONS", "BAĞLANTILAR"), 12, UI.MUTED, true))
	for conn in ManagerCareer.connections(_career):
		if conn is Dictionary:
			_body.add_child(UI.label("%s  ·  %s  (trust %d)" % [str(conn.get("role", "")), str(conn.get("name", "")), int(conn.get("trust", 0))], 13, UI.MUTED))

	var hist: Array = ManagerCareer.history(_career)
	if not hist.is_empty():
		_body.add_child(UI.divider())
		_body.add_child(UI.label(I18N.tr2("CAREER HISTORY", "KARİYER GEÇMİŞİ"), 12, UI.MUTED, true))
		for entry in hist.slice(0, 8):
			if entry is Dictionary:
				_body.add_child(UI.wrapped_label("%s  ·  %s  ·  %s" % [str(entry.get("date", "")), str(entry.get("event", "")).replace("_", " "), str(entry.get("club_name", ""))], 12, UI.MUTED))
	var evs: Array = _career.special_events if _career.special_events is Array else []
	if not evs.is_empty():
		_body.add_child(UI.divider())
		_body.add_child(UI.label(I18N.tr2("CLUB & CAREER EVENTS", "KULÜP VE KARİYER OLAYLARI"), 12, UI.MUTED, true))
		for ev in evs.slice(0, 6):
			if ev is Dictionary:
				_body.add_child(UI.wrapped_label(str(ev.get("text", "")), 12, UI.MUTED))


func _on_manager_find_offers() -> void:
	var added: Array = ManagerCareer.generate_offers(_career.world, _career, _ui_rng("offers"), 3)
	_manager_notice = I18N.tr2("%d new offer(s) received." % added.size(), "%d yeni teklif alındı." % added.size()) if not added.is_empty() else I18N.tr2("No new offers right now.", "Şu anda yeni teklif yok.")
	_resign_armed = false
	_open_app("manager")


func _on_manager_renew() -> void:
	var res: Dictionary = ManagerCareer.renew_contract(_career, 2)
	_manager_notice = I18N.tr2("Contract renewed.", "Sözleşme yenilendi.") if bool(res.get("ok", false)) else str(res.get("reason", "Renewal rejected."))
	_resign_armed = false
	_open_app("manager")


func _on_manager_resign() -> void:
	if not _resign_armed:
		_resign_armed = true
		_manager_notice = I18N.tr2("Press resign again to confirm leaving your club.", "Kulübünden ayrılmayı onaylamak için tekrar istifa düğmesine bas.")
		_open_app("manager")
		return
	_resign_armed = false
	var res: Dictionary = ManagerCareer.resign(_career, _ui_rng("resign"))
	_manager_notice = str(res.get("text", res.get("reason", "")))
	_open_app("manager")


func _on_manager_accept(offer_id) -> void:
	var res: Dictionary = ManagerCareer.accept_offer(_career, offer_id)
	if bool(res.get("ok", false)):
		_manager_notice = I18N.tr2("New job accepted.", "Yeni iş kabul edildi.")
	else:
		_manager_notice = str(res.get("reason", "Offer unavailable."))
	_resign_armed = false
	_open_app("manager")


func _on_delete_slot(slot: int) -> void:
	if _pending_delete_slot != slot:
		_pending_delete_slot = slot
		_open_app("settings")
		return
	_pending_delete_slot = -1
	SaveSystem.delete_slot(slot)
	_open_app("settings")


func _on_cancel_delete_slot() -> void:
	_pending_delete_slot = -1
	_open_app("settings")
