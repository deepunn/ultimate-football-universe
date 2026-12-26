extends Control
## Main menu: New Career, Load Career, Quit — set over a night stadium key art.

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
	var left := UI.vbox(12)
	if not narrow:
		left.custom_minimum_size = Vector2(430, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(left)

	var brand_tag := UI.label("FOOTBALL MANAGEMENT  ·  MATCH ENGINE  ·  CAREER", 13, UI.GOLD, true)
	left.add_child(brand_tag)
	var title := UI.label("ULTIMATE", 62 if narrow else 82, UI.TEXT, true)
	title.add_theme_font_override("font", UI.display_black_font())
	title.add_theme_constant_override("line_spacing", -8)
	left.add_child(title)
	var title2 := UI.label("FOOTBALL UNIVERSE", 34 if narrow else 46, UI.GOLD, true)
	title2.add_theme_font_override("font", UI.display_font())
	title2.add_theme_constant_override("line_spacing", -6)
	left.add_child(title2)
	var rule := ColorRect.new()
	rule.color = UI.GOLD
	rule.custom_minimum_size = Vector2(96, 3)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(rule)
	left.add_child(UI.label(I18N.t("TAKE CHARGE. BUILD A LEGACY.") if I18N.lang == "en" else "TAKIMI DEVRAL. MIRAS BIRAK.", 15, Color(UI.TEXT.r, UI.TEXT.g, UI.TEXT.b, 0.86), true))
	left.add_child(UI.spacer())

	var menu := UI.vbox(12)
	menu.custom_minimum_size = Vector2(330, 0)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(menu)

	var has_save := false
	for slot in SaveSystem.list_slots(8):
		if slot["exists"]:
			has_save = true
			break
	if has_save:
		menu.add_child(UI.button(I18N.t("CONTINUE CAREER"), Callable(self, "_on_continue"), true, 58))
	var new_btn := UI.button(I18N.t("NEW CAREER"), Callable(self, "_on_new_career"), not has_save, 58)
	menu.add_child(new_btn)
	var load_btn := UI.button(I18N.t("LOAD CAREER"), Callable(self, "_on_toggle_load"), false, 58)
	menu.add_child(load_btn)
	var settings_btn := UI.button(I18N.t("SETTINGS & CREDITS"), Callable(self, "_on_settings"), false, 58)
	menu.add_child(settings_btn)
	var quit_btn := UI.button(I18N.t("QUIT"), Callable(self, "_on_quit"), false, 58)
	menu.add_child(quit_btn)
	var lang_btn := UI.small_button(("DİL: TÜRKÇE" if I18N.lang == "tr" else "LANG: ENGLISH"), Callable(self, "_on_toggle_lang"))
	menu.add_child(lang_btn)

	_load_box = UI.vbox(8)
	_load_box.visible = false
	menu.add_child(_load_box)

	left.add_child(UI.spacer())
	left.add_child(UI.label("%s  ·  Godot 4.8  ·  Offline single-player" % _version_text(), 13, Color(UI.MUTED.r, UI.MUTED.g, UI.MUTED.b, 0.9)))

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
		cv.add_child(UI.label("YOUR CLUB. YOUR CAREER.", 22, UI.GOLD, true))
		cv.add_child(UI.wrapped_label("Take charge of a club in a living football world. Build the squad, set the tactics, manage the board and the fans, and watch your matches unfold in a premium 2.5D broadcast view.", 16, UI.TEXT))
		cv.add_child(UI.divider())
		if WorldGenerator.real_world_available():
			var rs: Dictionary = WorldGenerator.real_summary()
			cv.add_child(UI.label("%d countries  ·  %d leagues  ·  %d clubs  ·  %s players" % [int(rs["countries"]), int(rs["leagues"]), int(rs["clubs"]), _thousands(int(rs["players"]))], 15, UI.MUTED))
			cv.add_child(UI.label("Real clubs, squads and stadiums  ·  Deterministic simulation", 15, UI.MUTED))
		else:
			cv.add_child(UI.label("6 countries  ·  12 leagues  ·  192 clubs  ·  4,608 players", 15, UI.MUTED))
			cv.add_child(UI.label("Deterministic simulation  ·  Full season cycle  ·  Save slots", 15, UI.MUTED))


func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return out


func _on_new_career() -> void:
	_app.show_new_career()


func _on_continue() -> void:
	_app.load_career(1)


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
	var slots: Array = SaveSystem.list_slots(8)
	var any := false
	for s in slots:
		if not s["exists"]:
			continue
		any = true
		var meta: Dictionary = s["meta"]
		var text := "Slot %d  ·  %s  ·  %s  ·  %s" % [int(s["slot"]), str(meta.get("manager", "?")), str(meta.get("club", "?")), str(meta.get("date", ""))]
		_load_box.add_child(UI.small_button(text, Callable(self, "_on_load_slot").bind(int(s["slot"]))))
	if not any:
		_load_box.add_child(UI.label("No saved careers yet.", 14, UI.MUTED))
	_load_box.visible = true


func _on_load_slot(slot: int) -> void:
	if not _app.load_career(slot):
		var lbl := UI.label("That save could not be loaded.", 14, UI.RED)
		_load_box.add_child(lbl)


func _on_quit() -> void:
	get_tree().quit()
