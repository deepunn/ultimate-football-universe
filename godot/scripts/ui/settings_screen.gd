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
	header.add_child(UI.button(I18N.tr2("BACK", "GERİ"), Callable(self, "_on_back"), false, 44))
	var title_box := UI.vbox(2)
	header.add_child(title_box)
	title_box.add_child(UI.label(I18N.tr2("SETTINGS", "AYARLAR"), 30, UI.GOLD, true))
	title_box.add_child(UI.label(I18N.tr2("Presentation, accessibility and save data", "Görünüm, erişilebilirlik ve kayıt verileri"), 13, UI.MUTED))
	header.add_child(UI.spacer())
	header.add_child(UI.label("v" + str(ProjectSettings.get_setting("application/config/version", "1.2.6")) + "  ·  Godot 4.8", 14, UI.MUTED))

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
	pv.add_child(UI.label(I18N.tr2("MATCH PRESENTATION", "MAÇ GÖRÜNÜMÜ"), 12, UI.MUTED, true))
	pv.add_child(UI.label(I18N.tr2("Default match view", "Varsayılan maç görünümü"), 14, UI.TEXT, true))
	_view_opt = OptionButton.new()
	_view_opt.add_item(I18N.tr2("2.5D Broadcast", "2.5D Yayın"))
	_view_opt.select(0)
	_view_opt.custom_minimum_size = Vector2(0, 46)
	_view_opt.item_selected.connect(Callable(self, "_on_view_selected"))
	pv.add_child(_view_opt)
	pv.add_child(UI.wrapped_label(I18N.tr2("Matches play out in the 2.5D broadcast view, driven by the match simulation. Camera modes can be switched during a match.", "Maçlar, maç simülasyonuna bağlı 2.5D yayın görünümünde oynar. Kamera modları maç sırasında değiştirilebilir."), 13, UI.MUTED))

	var acc := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	left.add_child(acc)
	var av := UI.vbox(10)
	acc.add_child(av)
	av.add_child(UI.label(I18N.tr2("DISPLAY & ACCESSIBILITY", "GÖRÜNÜM VE ERİŞİLEBİLİRLİK"), 12, UI.MUTED, true))

	var lang_row := UI.hbox(10)
	av.add_child(lang_row)
	lang_row.add_child(UI.label(I18N.tr2("Language", "Dil"), 14, UI.TEXT, true))
	lang_row.add_child(UI.spacer())
	var lang_btn := UI.button(("Türkçe" if I18N.lang == "tr" else "English"), Callable(self, "_on_toggle_language"), false, 42)
	lang_btn.custom_minimum_size = Vector2(140, 42)
	lang_row.add_child(lang_btn)

	var scale_row := UI.hbox(10)
	av.add_child(scale_row)
	scale_row.add_child(UI.label(I18N.tr2("Interface scale", "Arayüz ölçeği"), 14, UI.TEXT, true))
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

	var color_row := UI.hbox(10)
	av.add_child(color_row)
	color_row.add_child(UI.label(I18N.tr2("Colour mode", "Renk modu"), 14, UI.TEXT, true))
	color_row.add_child(UI.spacer())
	var color_opt := OptionButton.new()
	var color_labels := [I18N.tr2("Default", "Varsayılan"), I18N.tr2("Colour-blind safe", "Renk körlüğü dostu"), I18N.tr2("High contrast", "Yüksek karşıtlık")]
	for i in range(AppSettings.COLOR_MODES.size()):
		color_opt.add_item(color_labels[i])
	color_opt.select(maxi(0, AppSettings.COLOR_MODES.find(str(_app.color_mode))))
	color_opt.custom_minimum_size = Vector2(190, 42)
	color_opt.item_selected.connect(Callable(self, "_on_color_mode"))
	color_row.add_child(color_opt)

	var audio_row := UI.hbox(10)
	av.add_child(audio_row)
	audio_row.add_child(UI.label(I18N.tr2("Match audio", "Maç sesi"), 14, UI.TEXT, true))
	audio_row.add_child(UI.spacer())
	var audio_opt := OptionButton.new()
	var vols := [0.0, 0.25, 0.5, 0.75, 1.0]
	for v in vols:
		audio_opt.add_item(I18N.tr2("Off", "Kapalı") if v == 0.0 else "%d%%" % int(round(float(v) * 100.0)))
	var asel: int = 0
	for i in range(vols.size()):
		if is_equal_approx(float(vols[i]), float(_app.audio_volume)):
			asel = i
	audio_opt.select(asel)
	audio_opt.custom_minimum_size = Vector2(120, 42)
	audio_opt.item_selected.connect(Callable(self, "_on_audio_volume"))
	audio_row.add_child(audio_opt)

	_motion_btn = UI.button(_reduced_motion_text(), Callable(self, "_on_reduced_motion"), false, 42)
	av.add_child(_motion_btn)
	av.add_child(UI.wrapped_label(I18N.tr2("Reduced motion turns off non-essential match effects such as goal flashes, weather animation and celebrations.", "Azaltılmış hareket; gol flaşları, hava animasyonu ve kutlamalar gibi zorunlu olmayan maç efektlerini kapatır."), 13, UI.MUTED))

	var saves := UI.panel(UI.SURFACE, 14, 16, UI.OUTLINE)
	left.add_child(saves)
	var sv := UI.vbox(8)
	saves.add_child(sv)
	sv.add_child(UI.label(I18N.tr2("SAVE DATA", "KAYIT VERİLERİ"), 12, UI.MUTED, true))
	sv.add_child(UI.wrapped_label(I18N.tr2("Local career save slots stored on this device. Deleting a slot is permanent.", "Bu cihazda tutulan yerel kariyer kayıt yuvaları. Silinen yuva kalıcı olarak kaldırılır."), 13, UI.MUTED))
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


func _on_view_selected(_idx: int) -> void:
	# Match presentation is always 2.5D.
	_app.default_match_view = "2d"
	_app.save_app_settings()


func _on_text_scale(idx: int) -> void:
	var scales := [0.9, 1.0, 1.15, 1.3]
	_app.apply_text_scale(float(scales[clampi(idx, 0, scales.size() - 1)]))
	_app.save_app_settings()


func _reduced_motion_text() -> String:
	var on: bool = bool(_app.reduced_motion)
	if I18N.lang == "tr":
		return "Azaltılmış hareket: Açık" if on else "Azaltılmış hareket: Kapalı"
	return "Reduced motion: On" if on else "Reduced motion: Off"


func _on_reduced_motion() -> void:
	var on: bool = bool(_app.toggle_reduced_motion())
	if _motion_btn != null:
		_motion_btn.text = _reduced_motion_text()


func _on_toggle_language() -> void:
	I18N.toggle()
	if _app != null and _app.has_method("save_app_settings"):
		_app.save_app_settings()
	# Rebuild settings screen so all labels refresh in the selected language.
	_app.show_settings()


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
		var text := I18N.tr2("Slot %d  ·  %s  ·  %s  ·  %s", "Yuva %d  ·  %s  ·  %s  ·  %s") % [int(slot["slot"]), str(meta.get("manager", "?")), str(meta.get("club", "?")), str(meta.get("date", ""))]
		var lbl := UI.label(text, 14, UI.TEXT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)
		row.add_child(UI.small_button(I18N.tr2("DELETE", "SİL"), Callable(self, "_on_delete").bind(int(slot["slot"]))))
	if not any:
		_slots_box.add_child(UI.label(I18N.tr2("No saved careers yet.", "Henüz kayıtlı kariyer yok."), 14, UI.MUTED))


func _on_delete(slot: int) -> void:
	SaveSystem.delete_slot(slot)
	_refresh_slots()


func _on_back() -> void:
	_app.show_menu()
