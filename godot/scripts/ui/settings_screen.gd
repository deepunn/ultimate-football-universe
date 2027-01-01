extends Control
## Settings screen: match presentation, accessibility, saves, and credits.

const UI = preload("res://scripts/ui/ui.gd")
const SaveSystem = preload("res://scripts/core/save_system.gd")
const AppSettings = preload("res://scripts/core/app_settings.gd")
const PitchBackdrop = preload("res://scripts/ui/pitch_backdrop.gd")
const Responsive = preload("res://scripts/ui/responsive.gd")
const I18N = preload("res://scripts/ui/i18n.gd")

var _app
var _view_opt: OptionButton
var _slots_box: VBoxContainer
var _motion_btn: Button
var _save_status_label: Label
var _pending_delete_slot: int = -1


func build(app) -> Control:
	_app = app
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return self


func _is_narrow() -> bool:
	var w := 1280.0
	if is_inside_tree():
		w = get_viewport_rect().size.x
	return Responsive.is_narrow(w)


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
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	margin.add_child(scroll)
	var root := UI.vbox(16)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)
	scroll.resized.connect(func() -> void:
		if is_instance_valid(root) and is_instance_valid(scroll):
			root.custom_minimum_size.x = maxf(0.0, scroll.size.x)
	)
	var version_text := "v" + str(ProjectSettings.get_setting("application/config/version", "1.2.6")) + "  ·  Godot 4.8"
	if narrow:
		var top_row := UI.hbox(8)
		root.add_child(top_row)
		var back_btn := UI.button(I18N.tr2("BACK", "GERİ"), Callable(self, "_on_back"), false, 44)
		back_btn.focus_mode = Control.FOCUS_ALL
		top_row.add_child(back_btn)
		top_row.add_child(UI.spacer())
		var ver_lbl := UI.label(version_text, 13, UI.MUTED)
		ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ver_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ver_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_row.add_child(ver_lbl)
		var title_box := UI.vbox(2)
		root.add_child(title_box)
		title_box.add_child(UI.label(I18N.tr2("SETTINGS", "AYARLAR"), 28, UI.PRIMARY, true))
		var subtitle := UI.label(I18N.tr2("Presentation, accessibility and save data", "Görünüm, erişilebilirlik ve kayıt verileri"), 13, UI.TEXT_MUTED)
		subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_box.add_child(subtitle)
	else:
		var header := UI.hbox(16)
		root.add_child(header)
		var back_btn := UI.button(I18N.tr2("BACK", "GERİ"), Callable(self, "_on_back"), false, 44)
		back_btn.focus_mode = Control.FOCUS_ALL
		header.add_child(back_btn)
		var title_box := UI.vbox(2)
		header.add_child(title_box)
		title_box.add_child(UI.label(I18N.tr2("SETTINGS", "AYARLAR"), 30, UI.PRIMARY, true))
		title_box.add_child(UI.label(I18N.tr2("Presentation, accessibility and save data", "Görünüm, erişilebilirlik ve kayıt verileri"), 13, UI.TEXT_MUTED))
		header.add_child(UI.spacer())
		header.add_child(UI.label(version_text, 14, UI.MUTED))

	var body: BoxContainer = UI.vbox(20) if narrow else UI.hbox(20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	# Left: presentation + saves.
	var left := UI.vbox(14)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var pres := UI.panel(UI.PANEL, 14, 16, UI.OUTLINE)
	left.add_child(pres)
	var pv := UI.vbox(10)
	pres.add_child(pv)
	pv.add_child(UI.label(I18N.tr2("MATCH PRESENTATION", "MAÇ GÖRÜNÜMÜ"), 12, UI.MUTED, true))
	pv.add_child(UI.label(I18N.tr2("Match view", "Maç görünümü"), 14, UI.TEXT, true))
	_view_opt = OptionButton.new()
	var view_options := _match_view_options()
	var selected_view := _normalize_match_view(str(_app.default_match_view)) if _app != null else "2d"
	var view_selected_idx := 0
	for i in range(view_options.size()):
		_view_opt.add_item(str(view_options[i]["label"]))
		if str(view_options[i]["value"]) == selected_view:
			view_selected_idx = i
	_view_opt.select(view_selected_idx)
	_view_opt.custom_minimum_size = Vector2(0, 46)
	_view_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view_opt.focus_mode = Control.FOCUS_ALL
	_view_opt.item_selected.connect(Callable(self, "_on_view_selected"))
	pv.add_child(_view_opt)
	pv.add_child(UI.wrapped_label(I18N.tr2("Matches play out in the 2.5D broadcast view, driven by the match simulation. Camera modes can be switched during a match.", "Maçlar, maç simülasyonuna bağlı 2.5D yayın görünümünde oynar. Kamera modları maç sırasında değiştirilebilir."), 13, UI.MUTED))

	var acc := UI.panel(UI.PANEL, 14, 16, UI.OUTLINE)
	left.add_child(acc)
	var av := UI.vbox(10)
	acc.add_child(av)
	av.add_child(UI.label(I18N.tr2("DISPLAY & ACCESSIBILITY", "GÖRÜNÜM VE ERİŞİLEBİLİRLİK"), 12, UI.MUTED, true))

	var lang_row: BoxContainer = UI.vbox(6) if narrow else UI.hbox(10)
	av.add_child(lang_row)
	var lang_label := UI.label(I18N.tr2("Language", "Dil"), 14, UI.TEXT, true)
	lang_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_row.add_child(lang_label)
	if not narrow:
		lang_row.add_child(UI.spacer())
	var lang_opt := OptionButton.new()
	var lang_options := [
		{"value": "en", "label": "English"},
		{"value": "tr", "label": "Türkçe"},
	]
	var lang_selected := 0
	for i in range(lang_options.size()):
		lang_opt.add_item(str(lang_options[i]["label"]))
		if str(lang_options[i]["value"]) == str(I18N.lang):
			lang_selected = i
	lang_opt.select(lang_selected)
	lang_opt.custom_minimum_size = Vector2(0 if narrow else 160, 42)
	lang_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_END
	lang_opt.focus_mode = Control.FOCUS_ALL
	lang_opt.item_selected.connect(Callable(self, "_on_language_selected"))
	lang_row.add_child(lang_opt)

	var scale_row: BoxContainer = UI.vbox(6) if narrow else UI.hbox(10)
	av.add_child(scale_row)
	var scale_label := UI.label(I18N.tr2("Interface scale", "Arayüz ölçeği"), 14, UI.TEXT, true)
	scale_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_row.add_child(scale_label)
	if not narrow:
		scale_row.add_child(UI.spacer())
	var scale_opt := OptionButton.new()
	var scales := [0.9, 1.0, 1.15, 1.3]
	for v in scales:
		scale_opt.add_item("%d%%" % int(round(float(v) * 100.0)))
	var sel: int = 0
	var current_scale := float(_app.text_scale) if _app != null else 1.0
	for i in range(scales.size()):
		if is_equal_approx(float(scales[i]), current_scale):
			sel = i
	scale_opt.select(sel)
	scale_opt.custom_minimum_size = Vector2(0 if narrow else 140, 42)
	scale_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_END
	scale_opt.focus_mode = Control.FOCUS_ALL
	scale_opt.item_selected.connect(Callable(self, "_on_text_scale"))
	scale_row.add_child(scale_opt)

	var color_row: BoxContainer = UI.vbox(6) if narrow else UI.hbox(10)
	av.add_child(color_row)
	var color_label := UI.label(I18N.tr2("Colour mode", "Renk modu"), 14, UI.TEXT, true)
	color_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_row.add_child(color_label)
	if not narrow:
		color_row.add_child(UI.spacer())
	var color_opt := OptionButton.new()
	var color_labels := [I18N.tr2("Default", "Varsayılan"), I18N.tr2("Colour-blind safe", "Renk körlüğü dostu"), I18N.tr2("High contrast", "Yüksek karşıtlık")]
	var color_count: int = mini(AppSettings.COLOR_MODES.size(), color_labels.size())
	for i in range(color_count):
		color_opt.add_item(color_labels[i])
	var selected_color_mode := str(_app.color_mode) if _app != null else "default"
	color_opt.select(maxi(0, AppSettings.COLOR_MODES.find(selected_color_mode)))
	color_opt.custom_minimum_size = Vector2(0 if narrow else 220, 42)
	color_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_END
	color_opt.focus_mode = Control.FOCUS_ALL
	color_opt.item_selected.connect(Callable(self, "_on_color_mode"))
	color_row.add_child(color_opt)

	var audio_row: BoxContainer = UI.vbox(6) if narrow else UI.hbox(10)
	av.add_child(audio_row)
	var audio_label := UI.label(I18N.tr2("Match audio", "Maç sesi"), 14, UI.TEXT, true)
	audio_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	audio_row.add_child(audio_label)
	if not narrow:
		audio_row.add_child(UI.spacer())
	var audio_opt := OptionButton.new()
	var vols := [0.0, 0.25, 0.5, 0.75, 1.0]
	for v in vols:
		audio_opt.add_item(I18N.tr2("Off", "Kapalı") if v == 0.0 else "%d%%" % int(round(float(v) * 100.0)))
	var asel: int = 0
	var current_audio := float(_app.audio_volume) if _app != null else 0.7
	for i in range(vols.size()):
		if is_equal_approx(float(vols[i]), current_audio):
			asel = i
	audio_opt.select(asel)
	audio_opt.custom_minimum_size = Vector2(0 if narrow else 140, 42)
	audio_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_END
	audio_opt.focus_mode = Control.FOCUS_ALL
	audio_opt.item_selected.connect(Callable(self, "_on_audio_volume"))
	audio_row.add_child(audio_opt)

	_motion_btn = UI.button(_reduced_motion_text(), Callable(self, "_on_reduced_motion"), false, 44)
	_motion_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_motion_btn.focus_mode = Control.FOCUS_ALL
	av.add_child(_motion_btn)
	av.add_child(UI.wrapped_label(I18N.tr2("Reduced motion turns off non-essential match effects such as goal flashes, weather animation and celebrations.", "Azaltılmış hareket; gol flaşları, hava animasyonu ve kutlamalar gibi zorunlu olmayan maç efektlerini kapatır."), 13, UI.MUTED))

	var saves := UI.panel(UI.PANEL, 14, 16, UI.OUTLINE)
	left.add_child(saves)
	var sv := UI.vbox(8)
	saves.add_child(sv)
	sv.add_child(UI.label(I18N.tr2("SAVE DATA", "KAYIT VERİLERİ"), 12, UI.MUTED, true))
	sv.add_child(UI.wrapped_label(I18N.tr2("Local career save slots stored on this device. Deleting a slot is permanent.", "Bu cihazda tutulan yerel kariyer kayıt yuvaları. Silinen yuva kalıcı olarak kaldırılır."), 13, UI.MUTED))
	_save_status_label = UI.label("", 13, UI.MUTED)
	_save_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_save_status_label.visible = false
	sv.add_child(_save_status_label)
	_slots_box = UI.vbox(6)
	sv.add_child(_slots_box)
	_refresh_slots()

	# Right: credits.
	var right := UI.vbox(14)
	if not narrow:
		right.custom_minimum_size = Vector2(420, 0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var credits := UI.panel(UI.PANEL, 14, 18, UI.OUTLINE)
	credits.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(credits)
	var cv := UI.vbox(8)
	credits.add_child(cv)
	cv.add_child(UI.label(I18N.tr2("CREDITS & INFO", "EMEĞİ GEÇENLER VE BİLGİ"), 12, UI.MUTED, true))
	cv.add_child(UI.label("Ultimate Football Universe", 22, UI.TEXT, true))
	cv.add_child(UI.label(I18N.tr2("Career football management and match simulation.", "Kariyer futbol menajerliği ve maç simülasyonu."), 14, UI.MUTED))
	cv.add_child(UI.divider())
	cv.add_child(UI.label(I18N.tr2("Engine", "Motor"), 12, UI.MUTED, true))
	cv.add_child(UI.label("Godot Engine 4.8  ·  MIT License", 14, UI.TEXT))
	cv.add_child(UI.label(I18N.tr2("Code", "Kod"), 12, UI.MUTED, true))
	cv.add_child(UI.label("GDScript", 14, UI.TEXT))
	cv.add_child(UI.label(I18N.tr2("Football data", "Futbol verileri"), 12, UI.MUTED, true))
	cv.add_child(UI.wrapped_label(I18N.tr2("Club, league, squad, stadium and player identity data is derived from English Wikipedia 2026-27 season pages (CC BY-SA 4.0) and Wikidata. Ratings, values, wages and match results are generated in-game and are not real-world data.", "Kulüp, lig, kadro, stadyum ve oyuncu kimlik verileri İngilizce Wikipedia 2026-27 sezon sayfaları (CC BY-SA 4.0) ve Wikidata kaynaklarından türetilmiştir. Reytingler, değerler, maaşlar ve maç sonuçları oyun içinde üretilir; gerçek dünya verisi değildir."), 14, UI.TEXT))
	cv.add_child(UI.label(I18N.tr2("Visuals", "Görseller"), 12, UI.MUTED, true))
	cv.add_child(UI.wrapped_label(I18N.tr2("Match and broadcast visuals are generated procedurally at runtime in GDScript. No third-party 3D models or licensed broadcast graphics are bundled.", "Maç ve yayın görselleri çalışma zamanında GDScript ile prosedürel olarak üretilir. Üçüncü taraf 3D model veya lisanslı yayın grafiği paketlenmez."), 14, UI.TEXT))
	cv.add_child(UI.label(I18N.tr2("Privacy", "Gizlilik"), 12, UI.MUTED, true))
	cv.add_child(UI.wrapped_label(I18N.tr2("Offline by default. No permissions, no analytics, no API keys or credentials.", "Varsayılan olarak çevrimdışı. İzin yok, analitik yok, API anahtarı veya kimlik bilgisi yok."), 14, UI.TEXT))


func _match_view_options() -> Array:
	return [
		{"value": "2d", "label": I18N.tr2("2.5D Broadcast", "2.5D Yayın")},
	]


func _normalize_match_view(value: String) -> String:
	var v := value.strip_edges().to_lower()
	# Legacy/alias values map to the single supported broadcast view.
	if v == "2.5d" or v == "broadcast" or v == "2d":
		return "2d"
	return "2d"


func _on_view_selected(idx: int) -> void:
	if _app == null:
		return
	var options := _match_view_options()
	var safe_idx: int = clampi(idx, 0, options.size() - 1)
	_app.default_match_view = str(options[safe_idx]["value"])
	_app.save_app_settings()


func _on_text_scale(idx: int) -> void:
	if _app == null:
		return
	var scales := [0.9, 1.0, 1.15, 1.3]
	_app.apply_text_scale(float(scales[clampi(idx, 0, scales.size() - 1)]))
	_app.save_app_settings()


func _reduced_motion_text() -> String:
	var on: bool = bool(_app != null and _app.reduced_motion)
	if on:
		return I18N.tr2("Reduced motion: On", "Azaltılmış hareket: Açık")
	return I18N.tr2("Reduced motion: Off", "Azaltılmış hareket: Kapalı")


func _on_reduced_motion() -> void:
	if _app == null:
		return
	var on: bool = bool(_app.toggle_reduced_motion())
	if _motion_btn != null:
		_motion_btn.text = _reduced_motion_text()


func _on_language_selected(idx: int) -> void:
	var lang_options := ["en", "tr"]
	var selected: String = lang_options[clampi(idx, 0, lang_options.size() - 1)]
	if str(I18N.lang) == selected:
		return
	I18N.lang = selected
	if _app != null and _app.has_method("save_app_settings"):
		_app.save_app_settings()
	# Rebuild settings screen so all labels refresh in the selected language.
	if _app != null and _app.has_method("show_settings"):
		_app.show_settings()


func _on_color_mode(idx: int) -> void:
	if _app == null:
		return
	var mode: String = AppSettings.COLOR_MODES[clampi(idx, 0, AppSettings.COLOR_MODES.size() - 1)]
	_app.apply_color_mode(mode)
	# Rebuild so every control on this screen uses the new palette.
	_app.show_settings()


func _on_audio_volume(idx: int) -> void:
	if _app == null:
		return
	var vols := [0.0, 0.25, 0.5, 0.75, 1.0]
	_app.apply_audio_volume(float(vols[clampi(idx, 0, vols.size() - 1)]))


func _set_save_status(message: String, color: Color = UI.MUTED) -> void:
	if _save_status_label == null:
		return
	_save_status_label.text = message
	_save_status_label.modulate = color
	_save_status_label.visible = not message.is_empty()


func _refresh_slots() -> void:
	for c in _slots_box.get_children():
		c.queue_free()
	var narrow := _is_narrow()
	var any := false
	for slot in SaveSystem.list_slots(8):
		if typeof(slot) != TYPE_DICTIONARY:
			continue
		if not bool(slot.get("exists", false)):
			continue
		var meta_val = slot.get("meta", {})
		var meta: Dictionary = meta_val if typeof(meta_val) == TYPE_DICTIONARY else {}
		var slot_id := int(slot.get("slot", 0))
		if slot_id <= 0:
			continue
		any = true
		var row: BoxContainer = UI.vbox(6) if narrow else UI.hbox(8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_slots_box.add_child(row)
		var manager_name := str(meta.get("manager", "?")).strip_edges()
		var club_name := str(meta.get("club", "?")).strip_edges()
		var save_date := str(meta.get("date", "")).strip_edges()
		if manager_name.is_empty():
			manager_name = "?"
		if club_name.is_empty():
			club_name = "?"
		if save_date.is_empty():
			save_date = I18N.tr2("Unknown date", "Bilinmeyen tarih")
		var text := I18N.tr2("Slot %d  ·  %s  ·  %s  ·  %s", "Yuva %d  ·  %s  ·  %s  ·  %s") % [slot_id, manager_name, club_name, save_date]
		var lbl := UI.label(text, 14, UI.TEXT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)
		var actions: BoxContainer = UI.hbox(8)
		actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_END
		row.add_child(actions)
		var is_pending := _pending_delete_slot == slot_id
		var delete_text := I18N.tr2("CONFIRM DELETE", "SİLMEYİ ONAYLA") if is_pending else I18N.tr2("DELETE", "SİL")
		var delete_btn := UI.small_button(delete_text, Callable(self, "_on_delete").bind(slot_id))
		delete_btn.focus_mode = Control.FOCUS_ALL
		delete_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_CENTER
		if is_pending:
			delete_btn.modulate = UI.RED
		actions.add_child(delete_btn)
		if is_pending:
			var cancel_btn := UI.small_button(I18N.tr2("CANCEL", "VAZGEÇ"), Callable(self, "_on_cancel_delete"))
			cancel_btn.focus_mode = Control.FOCUS_ALL
			cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_CENTER
			actions.add_child(cancel_btn)
	if not any:
		_pending_delete_slot = -1
		_slots_box.add_child(UI.label(I18N.tr2("No saved careers yet.", "Henüz kayıtlı kariyer yok."), 14, UI.MUTED))


func _on_delete(slot: int) -> void:
	if _pending_delete_slot != slot:
		_pending_delete_slot = slot
		_set_save_status(I18N.tr2("Press Confirm delete to permanently remove slot %d.", "%d. yuvayı kalıcı olarak silmek için Silmeyi onayla'ya basın.") % slot, UI.GOLD)
		_refresh_slots()
		return
	_pending_delete_slot = -1
	SaveSystem.delete_slot(slot)
	if _app != null and int(_app.current_save_slot) == slot:
		_app.current_save_slot = 0
	_set_save_status(I18N.tr2("Slot %d deleted.", "%d. yuva silindi.") % slot, UI.GREEN_LIGHT)
	_refresh_slots()


func _on_cancel_delete() -> void:
	_pending_delete_slot = -1
	_set_save_status(I18N.tr2("Delete cancelled.", "Silme iptal edildi."), UI.MUTED)
	_refresh_slots()


func _on_back() -> void:
	if _app == null:
		return
	_app.show_menu()
