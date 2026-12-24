extends Control
## Main menu: New Career, Load Career, Quit.

const UI = preload("res://scripts/ui/ui.gd")
const Responsive = preload("res://scripts/ui/responsive.gd")
const PitchBackdrop = preload("res://scripts/ui/pitch_backdrop.gd")
const SaveSystem = preload("res://scripts/core/save_system.gd")
const WorldGenerator = preload("res://scripts/data/world_generator.gd")

var _app
var _load_box: VBoxContainer


func build(app) -> Control:
	_app = app
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return self


func _ready() -> void:
	var backdrop = PitchBackdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var width: float = get_viewport_rect().size.x
	var narrow: bool = Responsive.is_narrow(width)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", Responsive.page_margin(width))
	margin.add_theme_constant_override("margin_right", Responsive.page_margin(width))
	margin.add_theme_constant_override("margin_top", 20 if narrow else 36)
	margin.add_theme_constant_override("margin_bottom", 20 if narrow else 28)
	add_child(margin)

	var root: BoxContainer = UI.vbox(20) if narrow else UI.hbox(48)
	margin.add_child(root)

	# Left column: brand + menu actions
	var left := UI.vbox(14)
	if not narrow:
		left.custom_minimum_size = Vector2(420, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(left)

	left.add_child(UI.label("ULTIMATE", 40 if narrow else 54, UI.TEXT, true))
	left.add_child(UI.label("FOOTBALL UNIVERSE", 30 if narrow else 42, UI.GOLD, true))
	left.add_child(UI.label("FOOTBALL MANAGEMENT  ·  MATCH ENGINE  ·  CAREER", 14, UI.MUTED, true))
	left.add_child(UI.spacer())

	var menu := UI.vbox(12)
	menu.custom_minimum_size = Vector2(320, 0)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(menu)

	var has_save := false
	for slot in SaveSystem.list_slots(8):
		if slot["exists"]:
			has_save = true
			break
	if has_save:
		menu.add_child(UI.button("CONTINUE CAREER", Callable(self, "_on_continue"), true, 56))
	var new_btn := UI.button("NEW CAREER", Callable(self, "_on_new_career"), not has_save, 56)
	menu.add_child(new_btn)
	var load_btn := UI.button("LOAD CAREER", Callable(self, "_on_toggle_load"), false, 56)
	menu.add_child(load_btn)
	var settings_btn := UI.button("SETTINGS & CREDITS", Callable(self, "_on_settings"), false, 56)
	menu.add_child(settings_btn)
	var quit_btn := UI.button("QUIT", Callable(self, "_on_quit"), false, 56)
	menu.add_child(quit_btn)

	_load_box = UI.vbox(8)
	_load_box.visible = false
	menu.add_child(_load_box)

	left.add_child(UI.spacer())
	left.add_child(UI.label("v1.0.0-rc2  ·  Godot 4.8  ·  Offline single-player", 13, UI.MUTED))

	# Right column: feature panel
	var right := UI.vbox(16)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(right)
	right.add_child(UI.spacer())
	var card := UI.panel(UI.SURFACE, 18, 24, UI.OUTLINE)
	right.add_child(card)
	var cv := UI.vbox(10)
	card.add_child(cv)
	cv.add_child(UI.label("YOUR CLUB. YOUR CAREER.", 22, UI.GOLD, true))
	cv.add_child(UI.wrapped_label("Take charge of a club in a living football world. Build the squad, set the tactics, manage the board and the fans, and watch your matches unfold in 2D and 3D.", 16, UI.TEXT))
	cv.add_child(UI.divider())
	if WorldGenerator.real_world_available():
		var rs: Dictionary = WorldGenerator.real_summary()
		cv.add_child(UI.label("%d countries  ·  %d leagues  ·  %d clubs  ·  %s players" % [int(rs["countries"]), int(rs["leagues"]), int(rs["clubs"]), _thousands(int(rs["players"]))], 15, UI.MUTED))
		cv.add_child(UI.label("Real clubs, squads and stadiums  ·  Deterministic simulation", 15, UI.MUTED))
	else:
		cv.add_child(UI.label("6 countries  ·  12 leagues  ·  192 clubs  ·  4,608 players", 15, UI.MUTED))
		cv.add_child(UI.label("Deterministic simulation  ·  Full season cycle  ·  Save slots", 15, UI.MUTED))
	right.add_child(UI.spacer())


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
