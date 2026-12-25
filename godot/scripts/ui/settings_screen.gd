extends Control
## Settings screen available from the main menu: match presentation default,
## save management and credits / attribution.

const UI = preload("res://scripts/ui/ui.gd")
const SaveSystem = preload("res://scripts/core/save_system.gd")
const AppSettings = preload("res://scripts/core/app_settings.gd")
const PitchBackdrop = preload("res://scripts/ui/pitch_backdrop.gd")
const Responsive = preload("res://scripts/ui/responsive.gd")

var _app
var _view_opt: OptionButton
var _slots_box: VBoxContainer
var _motion_btn: Button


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
	margin.add_theme_constant_override("margin_top", 16 if narrow else 32)
	margin.add_theme_constant_override("margin_bottom", 16 if narrow else 28)
	add_child(margin)
	var root := UI.vbox(16)
	margin.add_child(root)
	var header := UI.hbox(16)
	root.add_child(header)
	header.add_child(UI.button("BACK", Callable(self, "_on_back"), false, 44))
	header.add_child(UI.label("SETTINGS", 30, UI.GOLD, true))
	header.add_child(UI.spacer())
	header.add_child(UI.label("v1.1.0  ·  Godot 4.8  ·  Offline single-player", 14, UI.MUTED))

	var body: BoxContainer = UI.vbox(20) if narrow else UI.hbox(20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	# Left: presentation + saves.
	var left := UI.vbox(14)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var pres := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	left.add_child(pres)
	var pv := UI.vbox(10)
	pres.add_child(pv)
	pv.add_child(UI.label("MATCH PRESENTATION", 12, UI.MUTED, true))
	_view_opt = OptionButton.new()
	_view_opt.add_item("2D broadcast (recommended)")
	_view_opt.add_item("3D stadium")
	_view_opt.select(0)
	_view_opt.custom_minimum_size = Vector2(0, 46)
	_view_opt.item_selected.connect(Callable(self, "_on_view_selected"))
	pv.add_child(_view_opt)
	pv.add_child(UI.wrapped_label("The 2D view is a full broadcast presentation drawn from the match simulation. The 3D stadium view is still available inside every match.", 13, UI.MUTED))

	var acc := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	left.add_child(acc)
	var av := UI.vbox(10)
	acc.add_child(av)
	av.add_child(UI.label("ACCESSIBILITY", 12, UI.MUTED, true))
	var scale_row := UI.hbox(10)
	av.add_child(scale_row)
	scale_row.add_child(UI.label("Interface & text scale", 14, UI.TEXT, true))
	scale_row.add_child(UI.spacer())
	var scale_opt := OptionButton.new()
	var scales := [0.9, 1.0, 1.15, 1.3]
	for v in scales:
		scale_opt.add_item("%d%%" % int(round(float(v) * 100.0)))
	var sel: int = 0
	for i in range(scales.size()):
		if is_equal_approx(float(scales[i]), float(_app.text_scale)):
			sel = i
	scale_opt.select(sel)
	scale_opt.custom_minimum_size = Vector2(120, 42)
	scale_opt.item_selected.connect(Callable(self, "_on_text_scale"))
	scale_row.add_child(scale_opt)
	_motion_btn = UI.button("Reduced motion: ON" if _app.reduced_motion else "Reduced motion: OFF", Callable(self, "_on_reduced_motion"), false, 42)
	av.add_child(_motion_btn)
	var color_row := UI.hbox(10)
	av.add_child(color_row)
	color_row.add_child(UI.label("Colour mode", 14, UI.TEXT, true))
	color_row.add_child(UI.spacer())
	var color_opt := OptionButton.new()
	var color_labels := ["Default", "Colour-blind safe", "High contrast"]
	for i in range(AppSettings.COLOR_MODES.size()):
		color_opt.add_item(color_labels[i])
	color_opt.select(maxi(0, AppSettings.COLOR_MODES.find(str(_app.color_mode))))
	color_opt.custom_minimum_size = Vector2(190, 42)
	color_opt.item_selected.connect(Callable(self, "_on_color_mode"))
	color_row.add_child(color_opt)
	av.add_child(UI.wrapped_label("Scales the whole interface for readability, disables non-essential match motion (goal flash, weather animation, celebrations) and switches the palette to a colour-blind-safe (blue/orange) or high-contrast theme.", 13, UI.MUTED))
	var audio_row := UI.hbox(10)
	av.add_child(audio_row)
	audio_row.add_child(UI.label("Sound volume", 14, UI.TEXT, true))
	audio_row.add_child(UI.spacer())
	var audio_opt := OptionButton.new()
	var vols := [0.0, 0.25, 0.5, 0.75, 1.0]
	for v in vols:
		audio_opt.add_item("Off" if v == 0.0 else "%d%%" % int(round(float(v) * 100.0)))
	var asel: int = 0
	for i in range(vols.size()):
		if is_equal_approx(float(vols[i]), float(_app.audio_volume)):
			asel = i
	audio_opt.select(asel)
	audio_opt.custom_minimum_size = Vector2(120, 42)
	audio_opt.item_selected.connect(Callable(self, "_on_audio_volume"))
	audio_row.add_child(audio_opt)

	var saves := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	left.add_child(saves)
	var sv := UI.vbox(8)
	saves.add_child(sv)
	sv.add_child(UI.label("SAVE MANAGEMENT", 12, UI.MUTED, true))
	_slots_box = UI.vbox(6)
	sv.add_child(_slots_box)
	_refresh_slots()

	# Right: credits.
	var right := UI.vbox(14)
	if not narrow:
		right.custom_minimum_size = Vector2(420, 0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var credits := UI.panel(UI.SURFACE, 14, 18, UI.OUTLINE)
	credits.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(credits)
	var cv := UI.vbox(8)
	credits.add_child(cv)
	cv.add_child(UI.label("CREDITS", 12, UI.MUTED, true))
	cv.add_child(UI.label("Ultimate Football Universe", 22, UI.TEXT, true))
	cv.add_child(UI.label("A football management and match simulation game.", 14, UI.MUTED))
	cv.add_child(UI.divider())
	cv.add_child(UI.label("Engine", 12, UI.MUTED, true))
	cv.add_child(UI.label("Godot Engine 4.8 (MIT license)", 14, UI.TEXT))
	cv.add_child(UI.label("Language", 12, UI.MUTED, true))
	cv.add_child(UI.label("GDScript", 14, UI.TEXT))
	cv.add_child(UI.label("Football data", 12, UI.MUTED, true))
	cv.add_child(UI.wrapped_label("Club, league, squad, stadium and player identity data derived from English Wikipedia 2026-27 season pages (CC BY-SA 4.0) and Wikidata. Ratings, values, wages and all match results are generated by the game, not real data.", 14, UI.TEXT))
	cv.add_child(UI.label("3D and 2D graphics", 12, UI.MUTED, true))
	cv.add_child(UI.wrapped_label("All stadium, pitch, player and broadcast visuals are generated procedurally in GDScript at runtime. No third-party 3D models or copyrighted broadcast graphics are included.", 14, UI.TEXT))
	cv.add_child(UI.label("Privacy", 12, UI.MUTED, true))
	cv.add_child(UI.wrapped_label("The game works offline. It requests no permissions, contains no analytics and ships no API keys or credentials.", 14, UI.TEXT))


func _on_view_selected(idx: int) -> void:
	# 3D mode removed by product direction; both options use the 2.5D broadcast.
	_app.default_match_view = "2d"
	_app.save_app_settings()


func _on_text_scale(idx: int) -> void:
	var scales := [0.9, 1.0, 1.15, 1.3]
	_app.apply_text_scale(float(scales[clampi(idx, 0, scales.size() - 1)]))
	_app.save_app_settings()


func _on_reduced_motion() -> void:
	var on: bool = bool(_app.toggle_reduced_motion())
	if _motion_btn != null:
		_motion_btn.text = "Reduced motion: ON" if on else "Reduced motion: OFF"


func _on_color_mode(idx: int) -> void:
	var mode: String = AppSettings.COLOR_MODES[clampi(idx, 0, AppSettings.COLOR_MODES.size() - 1)]
	_app.apply_color_mode(mode)
	# Rebuild so every control on this screen uses the new palette.
	_app.show_settings()


func _on_audio_volume(idx: int) -> void:
	var vols := [0.0, 0.25, 0.5, 0.75, 1.0]
	_app.apply_audio_volume(float(vols[clampi(idx, 0, vols.size() - 1)]))


func _refresh_slots() -> void:
	for c in _slots_box.get_children():
		c.queue_free()
	var any := false
	for slot in SaveSystem.list_slots(8):
		if not slot["exists"]:
			continue
		any = true
		var meta: Dictionary = slot["meta"]
		var row := UI.hbox(8)
		_slots_box.add_child(row)
		var text := "Slot %d  ·  %s  ·  %s  ·  %s" % [int(slot["slot"]), str(meta.get("manager", "?")), str(meta.get("club", "?")), str(meta.get("date", ""))]
		row.add_child(UI.label(text, 14, UI.TEXT))
		row.add_child(UI.spacer())
		row.add_child(UI.small_button("DELETE", Callable(self, "_on_delete").bind(int(slot["slot"]))))
	if not any:
		_slots_box.add_child(UI.label("No saved careers yet.", 14, UI.MUTED))


func _on_delete(slot: int) -> void:
	SaveSystem.delete_slot(slot)
	_refresh_slots()


func _on_back() -> void:
	_app.show_menu()
