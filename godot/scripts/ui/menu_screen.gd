extends Control
## Main menu: clean career entry point.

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

	# Soft dark overlay for readability (keeps art, removes visual noise).
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.04, 0.06, 0.08, 0.42)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	var width: float = get_viewport_rect().size.x
	var narrow: bool = Responsive.is_narrow(width)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", Responsive.page_margin(width))
	margin.add_theme_constant_override("margin_right", Responsive.page_margin(width))
	margin.add_theme_constant_override("margin_top", 18 if narrow else 34)
	margin.add_theme_constant_override("margin_bottom", 16 if narrow else 24)
	add_child(margin)

	var root := UI.vbox(0)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(root)

	# Top bar
	var top := UI.hbox(12)
	root.add_child(top)
	var brand := UI.label("UFU", 16, UI.PRIMARY, true)
	brand.add_theme_constant_override("letter_spacing", 2)
	top.add_child(brand)
	var brand_sub := UI.label(I18N.tr2("Football Manager", "Futbol Menajeri"), 12, UI.TEXT_MUTED)
	brand_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(brand_sub)
	top.add_child(UI.label(_version_text(), 11, UI.TEXT_MUTED))

	root.add_child(UI.spacer())

	# Main content
	var content: BoxContainer = UI.vbox(18) if narrow else UI.hbox(40)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(content)

	var left := UI.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not narrow:
		left.custom_minimum_size = Vector2(460, 0)
	content.add_child(left)

	var kicker := UI.label(I18N.tr2("CAREER MODE", "KARİYER MODU"), 11, UI.PRIMARY_MUTED, true)
	kicker.add_theme_constant_override("letter_spacing", 3)
	left.add_child(kicker)

	var title := UI.label("ULTIMATE\nFOOTBALL\nUNIVERSE", 54 if narrow else 74, UI.TEXT, true)
	title.add_theme_font_override("font", UI.display_black_font())
	title.add_theme_constant_override("line_spacing", -10)
	left.add_child(title)

	var line := ColorRect.new()
	line.color = Color(UI.PRIMARY.r, UI.PRIMARY.g, UI.PRIMARY.b, 0.9)
	line.custom_minimum_size = Vector2(84, 3)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(line)

	left.add_child(UI.wrapped_label(I18N.tr2(
		"Build your squad, control matchday, and take your club through a full season.",
		"Kadronu kur, maç gününü yönet ve kulübünü bir sezon boyunca taşı."
	), 14, UI.TEXT_MUTED))

	# Actions card
	var card := UI.panel(UI.PANEL, 18, 18, UI.OUTLINE)
	card.custom_minimum_size = Vector2(320 if narrow else 360, 0)
	card.size_flags_horizontal = Control.SIZE_FILL if narrow else Control.SIZE_SHRINK_END
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(card)

	var menu := UI.vbox(10)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(menu)

	_continue_slot = _latest_save_slot()
	var has_save := _continue_slot > 0

	menu.add_child(UI.label(I18N.tr2("START", "BAŞLA"), 11, UI.TEXT_MUTED, true))

	var primary_btn: Button = null
	if has_save:
		var meta := SaveSystem.read_meta(_continue_slot)
		var club := str(meta.get("club", ""))
		var continue_text := I18N.tr2("Continue Career", "Kariyere Devam Et")
		if club != "":
			continue_text = I18N.tr2("Continue · %s", "Devam Et · %s") % club
		primary_btn = UI.button(continue_text, Callable(self, "_on_continue"), true, 54, true, "accent")
		primary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		menu.add_child(primary_btn)

		var meta_line := I18N.tr2("Slot %d", "Yuva %d") % _continue_slot
		var manager := str(meta.get("manager", ""))
		var date := str(meta.get("date", ""))
		if manager != "":
			meta_line += "  ·  " + manager
		if date != "":
			meta_line += "  ·  " + date
		menu.add_child(UI.label(meta_line, 11, UI.TEXT_MUTED))

	var new_btn := UI.button(I18N.t("NEW CAREER"), Callable(self, "_on_new_career"), not has_save, 52, not has_save, "solid")
	new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_child(new_btn)
	if primary_btn == null:
		primary_btn = new_btn

	var load_btn := UI.button(I18N.t("LOAD CAREER"), Callable(self, "_on_toggle_load"), false, 48, false, "outline")
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_child(load_btn)

	_load_box = UI.vbox(8)
	_load_box.visible = false
	menu.add_child(_load_box)

	menu.add_child(UI.divider())
	menu.add_child(UI.label(I18N.tr2("OPTIONS", "SEÇENEKLER"), 11, UI.TEXT_MUTED, true))

	var settings_btn := UI.button(I18N.t("SETTINGS & CREDITS"), Callable(self, "_on_settings"), false, 46, false, "solid")
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_child(settings_btn)

	var lang_btn := UI.ghost_button(("DİL: TÜRKÇE" if I18N.lang == "tr" else "LANG: ENGLISH"), Callable(self, "_on_toggle_lang"))
	lang_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_child(lang_btn)

	if not OS.has_feature("web"):
		var quit_btn := UI.ghost_button(I18N.t("QUIT"), Callable(self, "_on_quit"))
		quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		menu.add_child(quit_btn)

	root.add_child(UI.spacer())

	# Footer
	var footer := UI.hbox(12)
	root.add_child(footer)
	var footer_left := UI.label(I18N.tr2("Offline career mode", "Çevrimdışı kariyer modu"), 11, UI.TEXT_MUTED)
	footer_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_left)
	if WorldGenerator.real_world_available():
		var rs: Dictionary = WorldGenerator.real_summary()
		footer.add_child(UI.label(I18N.tr2("%d leagues · %s players", "%d lig · %s oyuncu") % [int(rs.get("leagues", 0)), _thousands(int(rs.get("players", 0)))], 11, UI.TEXT_MUTED))

	primary_btn.call_deferred("grab_focus")


func _latest_save_slot() -> int:
	var best := 0
	var best_at := ""
	for slot in SaveSystem.list_slots(8):
		if not bool(slot.get("exists", false)):
			continue
		var slot_id := int(slot.get("slot", 0))
		var meta: Dictionary = slot.get("meta", {})
		var saved_at := str(meta.get("saved_at", ""))
		if best == 0 or saved_at > best_at or (saved_at == best_at and slot_id < best):
			best = slot_id
			best_at = saved_at
	return best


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
		slot = _latest_save_slot()
	if slot <= 0:
		return
	if not _app.load_career(slot):
		_show_load_error(I18N.tr2("Could not load saved career.", "Kayıtlı kariyer yüklenemedi."))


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
		_load_box.add_child(UI.label(I18N.tr2("No saved careers yet.", "Henüz kayıtlı kariyer yok."), 13, UI.TEXT_MUTED))
		_load_box.visible = true
		return

	for s in existing:
		var meta: Dictionary = s.get("meta", {})
		var text := I18N.tr2("Slot %d  ·  %s  ·  %s  ·  %s", "Yuva %d  ·  %s  ·  %s  ·  %s") % [int(s.get("slot", 0)), str(meta.get("manager", "?")), str(meta.get("club", "?")), str(meta.get("date", ""))]
		var slot_btn := UI.button(text, Callable(self, "_on_load_slot").bind(int(s.get("slot", 0))), false, 42, false, "solid")
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_load_box.add_child(slot_btn)
	_load_box.visible = true


func _on_load_slot(slot: int) -> void:
	if not _app.load_career(slot):
		_show_load_error(I18N.tr2("This save could not be loaded.", "Bu kayıt yüklenemedi."))


func _show_load_error(msg: String) -> void:
	if _load_error_label == null:
		_load_error_label = UI.label("", 12, UI.RED)
		_load_box.add_child(_load_error_label)
		_load_box.visible = true
	_load_error_label.text = msg


func _on_quit() -> void:
	get_tree().quit()
