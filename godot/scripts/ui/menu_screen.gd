extends Control
## Main menu: career entry points over a night stadium key art.

const UI = preload("res://scripts/ui/ui.gd")
const Responsive = preload("res://scripts/ui/responsive.gd")
const HeroBackdrop = preload("res://scripts/ui/hero_backdrop.gd")
const SaveSystem = preload("res://scripts/core/save_system.gd")
const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const I18N = preload("res://scripts/ui/i18n.gd")

static func _version_text() -> String:
	return "v" + str(ProjectSettings.get_setting("application/config/version", "1.2.6"))

var _app
var _load_box: VBoxContainer
var _continue_slot: int = 1
var _load_error_label: Label = null


func build(app) -> Control:
	_app = app
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return self


func _ready() -> void:
	var backdrop = HeroBackdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var width: float = get_viewport_rect().size.x
	var narrow: bool = Responsive.is_narrow(width)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", Responsive.page_margin(width))
	margin.add_theme_constant_override("margin_right", Responsive.page_margin(width))
	margin.add_theme_constant_override("margin_top", 18 if narrow else 34)
	margin.add_theme_constant_override("margin_bottom", 16 if narrow else 24)
	add_child(margin)

	var root: BoxContainer = UI.vbox(20) if narrow else UI.hbox(48)
	margin.add_child(root)

	# Left column: brand + menu actions
	var left := UI.vbox(10)
	if not narrow:
		left.custom_minimum_size = Vector2(430, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(left)

	var brand_tag := UI.label(I18N.tr2("CAREER FOOTBALL MANAGEMENT", "KARİYER FUTBOL MENAJERLİĞİ"), 13, UI.GOLD, true)
	brand_tag.add_theme_constant_override("letter_spacing", 2)
	left.add_child(brand_tag)
	var title := UI.label("ULTIMATE", 62 if narrow else 90, UI.TEXT, true)
	title.add_theme_font_override("font", UI.display_black_font())
	title.add_theme_constant_override("line_spacing", -10)
	left.add_child(title)
	var title2 := UI.label("FOOTBALL UNIVERSE", 38 if narrow else 52, UI.GOLD, true)
	title2.add_theme_font_override("font", UI.display_font())
	title2.add_theme_constant_override("line_spacing", -8)
	left.add_child(title2)
	var rule := ColorRect.new()
	rule.color = UI.GOLD
	rule.custom_minimum_size = Vector2(120, 4)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(rule)
	left.add_child(UI.label(I18N.tr2("Pick a club. Shape the season.", "Bir kulüp seç. Sezonu şekillendir."), 16, Color(UI.TEXT.r, UI.TEXT.g, UI.TEXT.b, 0.9)))
	left.add_child(UI.spacer())

	var menu := UI.vbox(10)
	menu.custom_minimum_size = Vector2(330, 0)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(menu)
	menu.add_child(UI.label(I18N.tr2("CAREER", "KARİYER"), 12, UI.MUTED, true))

	_continue_slot = 0
	var latest_saved_at := ""
	for slot in SaveSystem.list_slots(8):
		if not bool(slot.get("exists", false)):
			continue
		var slot_id := int(slot.get("slot", 0))
		var meta: Dictionary = slot.get("meta", {})
		var saved_at := str(meta.get("saved_at", ""))
		if _continue_slot == 0 or saved_at > latest_saved_at or (saved_at == latest_saved_at and slot_id < _continue_slot):
			_continue_slot = slot_id
			latest_saved_at = saved_at
	var has_save := _continue_slot > 0
	var primary_btn: Button = null
	if has_save:
		var continue_text := I18N.tr2("CONTINUE CAREER  ·  SLOT %d", "KARİYERE DEVAM ET  ·  YUVA %d") % _continue_slot
		primary_btn = UI.button(continue_text, Callable(self, "_on_continue"), true, 58, true, "accent")
		primary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		menu.add_child(primary_btn)
	var new_btn := UI.button(I18N.t("NEW CAREER"), Callable(self, "_on_new_career"), not has_save, 58, not has_save, "solid")
	new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_child(new_btn)
	if primary_btn == null:
		primary_btn = new_btn
	var load_btn := UI.button(I18N.t("LOAD CAREER"), Callable(self, "_on_toggle_load"), false, 58, false, "outline")
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_child(load_btn)

	_load_box = UI.vbox(8)
	_load_box.visible = false
	menu.add_child(_load_box)

	# Season status strip: quick context for the latest save before you resume.
	if has_save:
		var latest_slot = SaveSystem.list_slots(8)
		var latest_meta: Dictionary = {}
		var latest_id := 0
		var latest_at := ""
		for s in latest_slot:
			if not bool(s.get("exists", false)):
				continue
			var sid := int(s.get("slot", 0))
			var meta: Dictionary = s.get("meta", {})
			var sat := str(meta.get("saved_at", ""))
			if latest_at == "" or sat > latest_at or (sat == latest_at and sid < latest_id):
				latest_id = sid
				latest_at = sat
				latest_meta = meta
		if not latest_meta.is_empty():
			var strip := UI.panel(Color(UI.SURFACE.r, UI.SURFACE.g, UI.SURFACE.b, 0.5), 8, 10, Color.TRANSPARENT)
			strip.custom_minimum_size = Vector2(0, 56)
			var strip_row := UI.hbox(12)
			strip.add_child(strip_row)
			var club_lbl := UI.label(str(latest_meta.get("club", "—")), 15, UI.TEXT, true)
			club_lbl.custom_minimum_size = Vector2(0, 0)
			club_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			strip_row.add_child(club_lbl)
			var mgr_lbl := UI.label(I18N.tr2("Manager: %s", "Yönetici: %s") % str(latest_meta.get("manager", "—")), 13, UI.MUTED)
			strip_row.add_child(mgr_lbl)
			var date_lbl := UI.label(str(latest_meta.get("date", "")), 12, Color(UI.MUTED.r, UI.MUTED.g, UI.MUTED.b, 0.8))
			strip_row.add_child(date_lbl)
			menu.add_child(strip)
			menu.add_child(UI.spacer())

	menu.add_child(UI.divider())
	menu.add_child(UI.label(I18N.tr2("OPTIONS", "SEÇENEKLER"), 12, UI.MUTED, true))
	var settings_btn := UI.button(I18N.t("SETTINGS & CREDITS"), Callable(self, "_on_settings"), false, 58, false, "solid")
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_child(settings_btn)
	var lang_btn := UI.ghost_button(("DİL: TÜRKÇE" if I18N.lang == "tr" else "LANG: ENGLISH"), Callable(self, "_on_toggle_lang"))
	lang_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_child(lang_btn)
	if not OS.has_feature("web"):
		var quit_btn := UI.ghost_button(I18N.t("QUIT"), Callable(self, "_on_quit"))
		quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		menu.add_child(quit_btn)

	primary_btn.call_deferred("grab_focus")

	left.add_child(UI.spacer())
	left.add_child(UI.label("%s  ·  %s" % [_version_text(), I18N.tr2("Offline career mode", "Çevrimdışı kariyer modu")], 13, Color(UI.MUTED.r, UI.MUTED.g, UI.MUTED.b, 0.9)))

	# Right column: feature card (hidden on narrow phones where art fills the screen)
	if not narrow:
		var right := UI.vbox(16)
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		root.add_child(right)
		right.add_child(UI.spacer())
		var glass := Color(UI.SURFACE.r, UI.SURFACE.g, UI.SURFACE.b, 0.86)
		var border := Color(UI.OUTLINE.r, UI.OUTLINE.g, UI.OUTLINE.b, 0.75)
		var card := UI.panel(glass, 18, 24, border)
		right.add_child(card)
		var cv := UI.vbox(10)
		card.add_child(cv)
		cv.add_child(UI.label(I18N.tr2("THE MANAGER'S OFFICE", "TEKNİK DİREKTÖR ODASI"), 13, UI.GOLD, true))
		cv.add_child(UI.label(I18N.tr2("Take control on matchday.", "Maç gününde kontrol sende."), 24, UI.TEXT, true))
		cv.add_child(UI.wrapped_label(I18N.tr2("Run a real club through the season: set your squad, make the calls on tactics, and follow every fixture in the live 2.5D match engine.", "Gerçek bir kulübü sezon boyunca yönet: kadronu kur, taktik kararlarını ver ve her maçı canlı 2.5D maç motorunda takip et."), 15, Color(UI.TEXT.r, UI.TEXT.g, UI.TEXT.b, 0.92)))
		cv.add_child(UI.divider())
		cv.add_child(UI.label(I18N.tr2("DATABASE", "VERİ TABANI"), 12, UI.MUTED, true))
		if WorldGenerator.real_world_available():
			var rs: Dictionary = WorldGenerator.real_summary()
			cv.add_child(UI.label(I18N.tr2("%d countries  ·  %d leagues  ·  %d clubs  ·  %s players", "%d ülke  ·  %d lig  ·  %d kulüp  ·  %s oyuncu") % [int(rs["countries"]), int(rs["leagues"]), int(rs["clubs"]), _thousands(int(rs["players"]))], 15, UI.TEXT))
			cv.add_child(UI.label(I18N.tr2("Real clubs, squads and stadiums. Deterministic match simulation.", "Gerçek kulüpler, kadrolar ve stadyumlar. Belirleyici maç simülasyonu."), 14, UI.MUTED))
		else:
			cv.add_child(UI.label(I18N.tr2("6 countries  ·  12 leagues  ·  192 clubs  ·  4,608 players", "6 ülke  ·  12 lig  ·  192 kulüp  ·  4.608 oyuncu"), 15, UI.TEXT))
			cv.add_child(UI.label(I18N.tr2("Full season cycle with local save slots. Deterministic match simulation.", "Yerel kayıt yuvalarıyla tam sezon döngüsü. Belirleyici maç simülasyonu."), 14, UI.MUTED))


func _thousands(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	var c := 0
	var sep := "." if I18N.lang == "tr" else ","
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = sep + out
	if n < 0:
		out = "-" + out
	return out


func _on_new_career() -> void:
	_app.show_new_career()


func _on_continue() -> void:
	var slot := _continue_slot
	if slot <= 0:
		for s in SaveSystem.list_slots(8):
			if bool(s.get("exists", false)):
				slot = int(s.get("slot", 0))
				break
	if slot > 0:
		_app.load_career(slot)


func _on_settings() -> void:
	_app.show_settings()


func _on_toggle_lang() -> void:
	I18N.toggle()
	if _app != null and _app.has_method("save_app_settings"):
		_app.save_app_settings()
	_app.show_menu()


func _on_toggle_load() -> void:
	if _load_box.visible:
		_load_box.visible = false
		return
	for c in _load_box.get_children():
		c.queue_free()
	_load_error_label = null

	var slots: Array = SaveSystem.list_slots(8)
	var existing: Array = []
	for s in slots:
		if bool(s.get("exists", false)):
			existing.append(s)

	if existing.is_empty():
		_load_box.add_child(UI.label(I18N.tr2("No saved careers yet.", "Henüz kayıtlı kariyer yok."), 14, UI.MUTED))
		_load_box.visible = true
		return

	var list := UI.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var first_slot_btn: Button = null
	for s in existing:
		var meta: Dictionary = s.get("meta", {})
		var text := I18N.tr2("Slot %d  ·  %s  ·  %s  ·  %s", "Yuva %d  ·  %s  ·  %s  ·  %s") % [int(s.get("slot", 0)), str(meta.get("manager", "?")), str(meta.get("club", "?")), str(meta.get("date", ""))]
		var slot_btn := UI.small_button(text, Callable(self, "_on_load_slot").bind(int(s.get("slot", 0))))
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if first_slot_btn == null:
			first_slot_btn = slot_btn
		list.add_child(slot_btn)

	if existing.size() > 4:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0, 220)
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.add_child(list)
		_load_box.add_child(scroll)
	else:
		_load_box.add_child(list)

	_load_box.visible = true
	if first_slot_btn != null and is_instance_valid(first_slot_btn):
		first_slot_btn.call_deferred("grab_focus")


func _show_load_error(msg: String) -> void:
	if _load_error_label != null and is_instance_valid(_load_error_label):
		_load_error_label.text = msg
		_load_error_label.visible = true
		return
	_load_error_label = UI.label(msg, 14, UI.RED)
	_load_box.add_child(_load_error_label)


func _on_load_slot(slot: int) -> void:
	if not _app.load_career(slot):
		_show_load_error(I18N.tr2("That save could not be loaded.", "Bu kayıt yüklenemedi."))


func _on_quit() -> void:
	if OS.has_feature("web"):
		return
	get_tree().quit()
