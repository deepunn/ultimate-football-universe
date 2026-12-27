extends Control
## In-game smartphone: a working phone interface for the manager.
## Apps read and write real career state (news, bank, calendar, contacts,
## social media, league table, settings shortcuts).

const UI = preload("res://scripts/ui/ui.gd")
const SaveSystem = preload("res://scripts/core/save_system.gd")

const APPS := [
	{"id": "messages", "label": "Messages", "color": "43A047", "icon": "✉"},
	{"id": "news", "label": "News", "color": "E53935", "icon": "≡"},
	{"id": "bank", "label": "Bank", "color": "F9A825", "icon": "₺"},
	{"id": "calendar", "label": "Calendar", "color": "1E88E5", "icon": "▦"},
	{"id": "contacts", "label": "Contacts", "color": "8E24AA", "icon": "◉"},
	{"id": "social", "label": "Social", "color": "0288D1", "icon": "@"},
	{"id": "table", "label": "Table", "color": "546E7A", "icon": "#"},
	{"id": "settings", "label": "Settings", "color": "616161", "icon": "⚙"},
]

var _app
var _career
var _body: VBoxContainer
var _title: Label
var _current := "home"
var _thread_from := ""
var _read_threads: Dictionary = {}


func build(app) -> Control:
	_app = app
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return self


func _ready() -> void:
	_career = _app.career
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
	status.add_child(UI.label(_career.date_string(), 12, UI.MUTED, true))
	status.add_child(UI.spacer())
	status.add_child(UI.label("UFU", 12, UI.GOLD, true))
	status.add_child(UI.label("▮▮▮", 12, UI.MUTED))
	# Header with back button.
	var header := UI.hbox(8)
	v.add_child(header)
	var back := UI.small_button("‹ HOME", Callable(self, "_go_home"))
	back.custom_minimum_size = Vector2(92, 34)
	header.add_child(back)
	_title = UI.label("HOME", 16, UI.TEXT, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	header.add_child(UI.small_button("EXIT", Callable(self, "_on_exit")))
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
	for c in _body.get_children():
		c.queue_free()


func _go_home() -> void:
	_current = "home"
	if _title != null:
		_title.text = "HOME"
	_clear()
	if _body == null:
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

		var lbl := UI.label(app["label"], 13, UI.TEXT, true)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(lbl)

		if str(app["id"]) == "messages":
			var unread := _unread_count()
			if unread > 0:
				var badge := UI.label("%d new" % unread, 10, UI.GOLD, true)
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
	tip_v.add_child(UI.label("MANAGER PHONE", 10, UI.MUTED, true))
	tip_v.add_child(UI.wrapped_label("Live career data: messages and news from your season, bank from your salary, calendar from your fixtures.", 12, UI.MUTED))


func _open_thread(sender: String) -> void:
	_thread_from = sender
	_current = "messages"
	_clear()
	if _title != null:
		_title.text = "MESSAGES"
	_build_messages()


func _open_app(id: String) -> void:
	_current = id
	_thread_from = ""
	_clear()
	match id:
		"messages":
			_title.text = "MESSAGES"
			_build_messages()
		"news":
			_title.text = "NEWS"
			_build_news()
		"bank":
			_title.text = "BANK"
			_build_bank()
		"calendar":
			_title.text = "CALENDAR"
			_build_calendar()
		"contacts":
			_title.text = "CONTACTS"
			_build_contacts()
		"social":
			_title.text = "SOCIAL"
			_build_social()
		"table":
			_title.text = "LEAGUE TABLE"
			_build_table()
		"settings":
			_title.text = "SETTINGS"
			_build_settings()


func _on_exit() -> void:
	_app.show_career()


# ------------------------------------------------------------------ apps

func _sender_meta(sender: String) -> Dictionary:
	match sender:
		"Agent":
			return {"icon": "A", "color": "F9A825", "subtitle": "Transfers & contracts"}
		"Coaching staff":
			return {"icon": "C", "color": "43A047", "subtitle": "Training & squad"}
		"Board":
			return {"icon": "B", "color": "8E24AA", "subtitle": "Club leadership"}
		"Media":
			return {"icon": "M", "color": "E53935", "subtitle": "Press & coverage"}
		_:
			return {"icon": "C", "color": "1E88E5", "subtitle": "Club updates"}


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
	panel.add_child(UI.label("NEW", 9, UI.GOLD, true))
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
	for item in _career.news:
		var text: String = str(item["text"])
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
		threads[sender].append({"date": str(item["date"]), "text": text})
	return threads


func _build_messages() -> void:
	var threads := _message_threads()

	if _thread_from != "":
		var meta := _sender_meta(_thread_from)
		_mark_thread_read(_thread_from, threads)

		var top := UI.hbox(8)
		_body.add_child(top)
		var back_btn := UI.small_button("‹ Back to Inbox", Callable(self, "_open_app").bind("messages"))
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
		hcol.add_child(UI.label(_thread_from, 18, UI.TEXT, true))
		hcol.add_child(UI.label(str(meta["subtitle"]), 12, UI.MUTED))

		var msgs: Array = threads.get(_thread_from, [])
		_body.add_child(UI.label("%d message%s" % [msgs.size(), "" if msgs.size() == 1 else "s"], 11, UI.MUTED, true))

		if msgs.is_empty():
			_body.add_child(_empty_state("No messages in this conversation yet.", "New updates from this contact will appear here."))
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
				var from_lbl := UI.label(_thread_from, 11, Color(str(meta["color"])), true)
				meta_row.add_child(from_lbl)
				meta_row.add_child(UI.spacer())
				meta_row.add_child(UI.label(str(msg.get("date", "")), 11, UI.MUTED))

				pv.add_child(UI.wrapped_label(str(msg.get("text", "")), 14, UI.TEXT))

				if is_latest:
					var tag := UI.label("LATEST", 10, UI.GOLD, true)
					pv.add_child(tag)
		return

	# Inbox list
	var unread := _unread_count()
	var title_row := UI.hbox(8)
	_body.add_child(title_row)
	title_row.add_child(UI.label("INBOX", 12, UI.MUTED, true))
	title_row.add_child(UI.spacer())
	if unread > 0:
		title_row.add_child(UI.label("%d unread" % unread, 12, UI.GOLD, true))
	else:
		title_row.add_child(UI.label("All caught up", 12, UI.MUTED))

	if threads.is_empty():
		_body.add_child(_empty_state("No messages yet", "When your season starts, messages from the board, staff, media, and agents will show up here."))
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
		var name_lbl := UI.label(sender_name, 15, UI.TEXT, true)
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
	_body.add_child(UI.label("LATEST UPDATES", 12, UI.MUTED, true))
	if _career.news.is_empty():
		_body.add_child(_empty_state("No news yet", "Match reports, board updates, and season headlines will appear here.", "≡"))
		return
	for i in range(mini(40, _career.news.size())):
		var item: Dictionary = _career.news[i]
		var panel := UI.panel(UI.SURFACE2 if i == 0 else UI.SURFACE, 14, 10, UI.OUTLINE)
		_body.add_child(panel)
		var v := UI.vbox(4)
		panel.add_child(v)
		var top := UI.hbox(8)
		v.add_child(top)
		top.add_child(UI.label(str(item.get("date", "")), 11, UI.GOLD, true))
		if i == 0:
			top.add_child(UI.spacer())
			top.add_child(UI.label("LATEST", 10, UI.MUTED, true))
		v.add_child(UI.wrapped_label(str(item.get("text", "")), 14, UI.TEXT))


func _build_bank() -> void:
	var bank := int(_career.personal.get("bank", 0))
	var salary := int(_career.personal.get("salary", 0))
	var card := UI.panel(UI.SURFACE2, 16, 16, UI.GOLD)
	_body.add_child(card)
	var cv := UI.vbox(4)
	card.add_child(cv)
	cv.add_child(UI.label("PERSONAL BALANCE", 11, UI.MUTED, true))
	cv.add_child(UI.label(UI.money(bank), 30, UI.GOLD, true))
	cv.add_child(UI.label("Salary %s / week" % UI.money(salary), 13, UI.MUTED))
	_body.add_child(UI.label("TRANSACTIONS", 12, UI.MUTED, true))
	if _career.personal_history.is_empty():
		_body.add_child(UI.label("No transactions yet.", 14, UI.MUTED))
	for entry in _career.personal_history.slice(0, 15):
		var row := UI.hbox(8)
		row.add_child(UI.label(str(entry["date"]), 12, UI.MUTED))
		var amt := int(entry["amount"])
		row.add_child(UI.label(UI.money(amt), 14, UI.GREEN_LIGHT if amt >= 0 else UI.RED, true))
		row.add_child(UI.label(str(entry["text"]), 12, UI.MUTED))
		_body.add_child(row)


func _build_calendar() -> void:
	var league = _career.current_league()
	var shown := 0
	_body.add_child(UI.label("NEXT FIXTURES  ·  %s" % league.name, 12, UI.MUTED, true))
	for r in range(league.round_index, league.fixtures.size()):
		if shown >= 10:
			break
		for pair in league.fixtures[r]:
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
			row.add_child(UI.label("R%d" % (r + 1), 12, UI.GOLD, true))
			row.add_child(UI.label("%s vs %s" % [home.short_name, away.short_name], 14, UI.TEXT, true))
			row.add_child(UI.spacer())
			row.add_child(UI.label(home.name if pair[0] == _career.club_id else away.name, 11, UI.MUTED))
			shown += 1
			break
	_body.add_child(UI.divider())
	_body.add_child(UI.label("Today: %s" % _career.date_string(), 14, UI.TEXT))


func _contacts() -> Array:
	var club = _career.current_club()
	var seed_v: int = absi(hash(club.id))
	var firsts := ["Mehmet", "Ayşe", "John", "Elif", "Carlos", "Sofia", "Emre", "Lena"]
	var lasts := ["Yılmaz", "Demir", "Smith", "Kaya", "García", "Rossi", "Şahin", "Müller"]
	return [
		{"role": "Club president", "name": "%s %s" % [firsts[seed_v % 8], lasts[(seed_v / 8) % 8]]},
		{"role": "Sporting director", "name": "%s %s" % [firsts[(seed_v / 3) % 8], lasts[(seed_v / 11) % 8]]},
		{"role": "Head coach", "name": _career.manager_name},
		{"role": "Player agent", "name": "%s %s" % [firsts[(seed_v / 5) % 8], lasts[(seed_v / 7) % 8]]},
		{"role": "Journalist", "name": "%s %s" % [firsts[(seed_v / 13) % 8], lasts[(seed_v / 17) % 8]]},
		{"role": "Supporter club leader", "name": "%s %s" % [firsts[(seed_v / 19) % 8], lasts[(seed_v / 23) % 8]]},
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
	if _career.followers <= 0:
		_career.followers = maxi(120, int(_career.manager_reputation) * 950)
	var card := UI.panel(UI.SURFACE2, 14, 12, UI.OUTLINE)
	_body.add_child(card)
	var cv := UI.vbox(2)
	card.add_child(cv)
	cv.add_child(UI.label("@%s" % _career.manager_name.to_lower().replace(" ", "_"), 16, UI.TEXT, true))
	cv.add_child(UI.label("%s followers  ·  %d posts" % [_fmt(_career.followers), _career.social_posts.size()], 12, UI.MUTED))
	_body.add_child(UI.label("POST SOMETHING", 12, UI.MUTED, true))
	var options := [
		["fans", "Bugün taraftarımız muhteşemdi!"],
		["referee", "Hakem kararları oyunu değiştirdi."],
		["signing", "Yeni transferimiz kulübümüze hayırlı olsun!"],
	]
	for opt in options:
		var b := UI.small_button("“%s”" % opt[1], Callable(self, "_on_post").bind(opt[0]))
		b.custom_minimum_size = Vector2(0, 38)
		_body.add_child(b)
	_body.add_child(UI.divider())
	for post in _career.social_posts.slice(0, 8):
		var panel := UI.panel(UI.SURFACE, 12, 10, UI.OUTLINE)
		_body.add_child(panel)
		var pv := UI.vbox(2)
		panel.add_child(pv)
		pv.add_child(UI.label("@you  ·  %s" % str(post["date"]), 11, UI.GOLD))
		pv.add_child(UI.wrapped_label(str(post["text"]), 14, UI.TEXT))
		pv.add_child(UI.label("♥ %d    ↻ %d" % [int(post.get("likes", 0)), int(post.get("shares", 0))], 12, UI.MUTED))
	_body.add_child(UI.label("CLUB FEED", 12, UI.MUTED, true))
	for item in _career.news.slice(0, 8):
		var p2 := UI.panel(UI.SURFACE, 10, 8, UI.OUTLINE)
		_body.add_child(p2)
		var v2 := UI.vbox(1)
		p2.add_child(v2)
		v2.add_child(UI.label("@ufu_official  ·  %s" % str(item["date"]), 11, UI.MUTED))
		v2.add_child(UI.wrapped_label(str(item["text"]), 13, UI.TEXT))


func _on_post(kind: String) -> void:
	var club = _career.current_club()
	var text := ""
	match kind:
		"fans":
			text = "Bugün taraftarımız muhteşemdi!"
			club.fan_confidence = mini(100, club.fan_confidence + 2)
		"referee":
			text = "Hakem kararları oyunu değiştirdi."
			club.fan_confidence = mini(100, club.fan_confidence + 1)
			club.board_confidence = maxi(0, club.board_confidence - 1)
			_career.manager_reputation = clampi(_career.manager_reputation - 1, 1, 100)
		"signing":
			text = "Yeni transferimiz kulübümüze hayırlı olsun!"
			club.board_confidence = mini(100, club.board_confidence + 1)
			club.fan_confidence = mini(100, club.fan_confidence + 1)
	_career.followers += _rand_i(20, 400)
	_career.social_posts.push_front({
		"date": _career.date_string(), "text": text,
		"likes": _rand_i(int(_career.followers * 0.02), int(_career.followers * 0.12)),
		"shares": _rand_i(3, 90),
	})
	if _career.social_posts.size() > 20:
		_career.social_posts.resize(20)
	_app.save_career(1)
	_open_app("social")


func _rand_i(a: int, b: int) -> int:
	var h: int = absi(hash("%d|%s" % [_career.social_posts.size(), _career.date_string()]))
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
	var rows: Array = _career.league_table()
	for row in rows:
		var panel := UI.panel(UI.SURFACE2 if row["is_user"] else UI.SURFACE, 8, 6, UI.GOLD if row["is_user"] else UI.OUTLINE)
		_body.add_child(panel)
		var h := UI.hbox(8)
		panel.add_child(h)
		var pos := UI.label(str(row["pos"]), 13, UI.GOLD if row["is_user"] else UI.MUTED, true)
		pos.custom_minimum_size = Vector2(26, 0)
		h.add_child(pos)
		var name_lbl := UI.label(str(row["club_name"]), 14, UI.TEXT, true)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		h.add_child(name_lbl)
		h.add_child(UI.label("%d pts" % int(row["pts"]), 14, UI.GOLD, true))
		h.add_child(UI.label("%d-%d" % [int(row["gf"]), int(row["ga"])], 12, UI.MUTED))


func _build_settings() -> void:
	_body.add_child(UI.label("GAME SETTINGS", 12, UI.MUTED, true))
	var view_opt := OptionButton.new()
	view_opt.add_item("Match view: 2.5D broadcast")
	view_opt.select(0)
	view_opt.custom_minimum_size = Vector2(0, 42)
	view_opt.item_selected.connect(func(_i: int): _app.default_match_view = "2d")
	_body.add_child(view_opt)
	_body.add_child(UI.divider())
	_body.add_child(UI.label("SAVE MANAGEMENT", 12, UI.MUTED, true))
	for slot in SaveSystem.list_slots(8):
		var row := UI.hbox(8)
		_body.add_child(row)
		if slot["exists"]:
			var meta: Dictionary = slot["meta"]
			row.add_child(UI.label("Slot %d  ·  %s  ·  %s" % [int(slot["slot"]), str(meta.get("manager", "?")), str(meta.get("date", ""))], 12, UI.TEXT))
			row.add_child(UI.spacer())
			row.add_child(UI.small_button("DELETE", Callable(self, "_on_delete_slot").bind(int(slot["slot"]))))
		else:
			row.add_child(UI.label("Slot %d  ·  empty" % int(slot["slot"]), 12, UI.MUTED))
	_body.add_child(UI.divider())
	_body.add_child(UI.label("Ultimate Football World · v0.8 · Godot 4.8", 12, UI.MUTED))
	_body.add_child(UI.wrapped_label("Data attribution: club and squad data derived from Wikipedia (CC BY-SA 4.0). No API keys or secrets are shipped with the game.", 12, UI.MUTED))


func _on_delete_slot(slot: int) -> void:
	SaveSystem.delete_slot(slot)
	_open_app("settings")
