extends Control
## Match screen: 2.5D broadcast view with a top-right scoreboard, live
## touchline controls (tactics / shout), a compact bottom own-XI strip with
## per-player actions (call out / substitute), interactive half time and a
## full-time summary. Live changes re-simulate the current half through the
## Career/PositionalMatch pipeline so timeline, score and stats stay real.

const UI = preload("res://scripts/ui/ui.gd")
const Match2D = preload("res://scripts/ui/match_2d.gd")
const TeamTalk = preload("res://scripts/core/team_talk.gd")
const ClubData = preload("res://scripts/data/club.gd")
const AudioLibrary = preload("res://scripts/core/audio_library.gd")
const I18N = preload("res://scripts/ui/i18n.gd")

const LIVE_TACTIC_KEYS := ["mentality", "pressing", "tempo", "width", "passing_risk"]
const TACTIC_LEVELS_EN := {
	"mentality": ["Very defensive", "Defensive", "Balanced", "Attacking", "Very attacking"],
	"pressing": ["Very low", "Low", "Standard", "High", "Very high"],
	"tempo": ["Very slow", "Slow", "Standard", "Fast", "Very fast"],
	"width": ["Very narrow", "Narrow", "Standard", "Wide", "Very wide"],
	"passing_risk": ["Very safe", "Safe", "Standard", "Risky", "Very risky"],
}
const TACTIC_LEVELS_TR := {
	"mentality": ["Çok defansif", "Defansif", "Dengeli", "Hücumcu", "Çok hücumcu"],
	"pressing": ["Çok düşük", "Düşük", "Standart", "Yüksek", "Çok yüksek"],
	"tempo": ["Çok yavaş", "Yavaş", "Standart", "Hızlı", "Çok hızlı"],
	"width": ["Çok dar", "Dar", "Standart", "Geniş", "Çok geniş"],
	"passing_risk": ["Çok güvenli", "Güvenli", "Standart", "Riskli", "Çok riskli"],
}
const SPEED_STEPS: Array[float] = [0.5, 1.0, 2.0, 4.0]

var _app
var _result: Dictionary
var _match
var _view_box: Control
var _view_mode := "2d" # kept for save/compat; match presentation is always 2.5D
var _minute_lbl: Label
var _score_lbl: Label
var _event_lbl: Label
var _continue_btn: Button
var _skip_btn: Button
var _home_lbl: Label
var _away_lbl: Label
var _stats_lbl: Label
var _cam_btn: Button
var _toggle_btn: Button
var _comp_lbl: Label
var _goal_banner: Label
var _goal_banner_time := 0.0
var _last_goal_count := 0
var _comp_name := ""
var _home_club
var _away_club
var _user_club
var _minute_at_switch := 0.0
var _ratings_btn: Button
var _replay_btn: Button
var _ratings_panel: Control
var _live_lbl: Label
var _weather_lbl: Label
var _accent := UI.GOLD
var _palette_bg := Color("12161D")
var _speed_btn: Button = null
var _pause_btn: Button = null
var _speed_mult := 1.0
var _resume_speed := 1.0

# Match/user state
var _user_side := "home"
var _match_interactive := false
var _match_finished := false
var _finalized := false
var _second_half_started := false

# Live touchline controls (top right)
var _live_tactics_btn: Button
var _live_shout_btn: Button
var _live_busy := false
var _live_notice_lbl: Label
var _live_notice_time := 0.0
var _sheet_paused_match := false
var _tactics_paused_match := false
var _score_last_minute := -1
var _score_dirty := false
var _xi_energy_bucket := {}
var _live_formation := ""
var _live_tactics := {}

# Bottom own-XI strip
var _xi_panel: PanelContainer
var _xi_row: HBoxContainer
var _xi_energy_bars := {}
var _xi_rating_lbls := {}
var _xi_last_minute := -1
var _xi_ht_stamina := {}
var _xi_end_stamina := {}

# Player action sheet / tactics modal
var _sheet: Control
var _sheet_holder: MarginContainer
var _sheet_pid := ""
var _sheet_mode := "actions"
var _sheet_notice := ""
var _tactics_modal: Control
var _tactics_holder: MarginContainer
var _tac_formation := ""
var _tac_tactics := {}
var _tac_notice := ""

# Interactive half time (kept API-compatible with tests)
var _ht_panel: Control
var _ht_holder: MarginContainer
var _ht_talk_id := "none"
var _ht_subs: Array = []
var _ht_sel_out := ""
var _ht_sel_in := ""
var _ht_lineup: Array = []
var _ht_bench: Array = []
var _ht_subs_used := 0
var _ht_max_subs := 5
var _ht_ratings := {}
var _ht_sent_off: Array = []
var _ht_injured: Array = []
var _ht_formation := ""
var _ht_tactics := {}
var _ht_side := "home"
var _ht_busy := false
var _ht_notice := ""
var _ht_status_lbl: Label
var _ht_start_btn: Button
var _ht_formation_lbl: Label

# Full time panel
var _ft_panel: Control
var _ft_assessment_lbl: Label
var _ft_next_lbl: Label
var _ft_key_box: VBoxContainer
var _ft_stats_box: VBoxContainer

# Audio (bundled procedural WAV pack via AudioLibrary, synth fallback)
var _ambience: AudioStreamPlayer
var _chant: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var _last_audio_text := ""


func build(app, result: Dictionary) -> Control:
	_app = app
	_result = result
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return self


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_view_box = Control.new()
	_view_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_view_box)
	_comp_name = _app.career.current_competition_name() if _app != null and _app.career != null else ""
	if _app != null:
		_view_mode = str(_app.default_match_view)
	_home_club = _app.career.world.clubs.get(_result.get("home_id", "")) if _app != null else null
	_away_club = _app.career.world.clubs.get(_result.get("away_id", "")) if _app != null else null
	_user_club = _app.career.current_club() if _app != null and _app.career != null else null
	_user_side = str(_result.get("halftime", {}).get("user_side", "home"))
	_match_interactive = bool(_result.get("interactive", false))
	if _user_club != null:
		_live_formation = str(_user_club.formation)
		if not ClubData.FORMATION_SLOTS.has(_live_formation):
			_live_formation = "4-3-3"
		_live_tactics = _user_club.tactics.duplicate()
	_make_view(_view_mode)
	_build_overlay()
	_setup_audio()
	_refresh_xi_strip()
	_last_goal_count = _score_at(0.0).x + _score_at(0.0).y
	_score_last_minute = -1
	_update_live_controls()


func _setup_audio() -> void:
	## Layered match sound: crowd bed, chant bed, weather layer and one-shots.
	var v: float = float(_app.audio_volume) if _app != null else 0.7
	var db: float = linear_to_db(maxf(v, 0.0001)) if v > 0.0 else -80.0
	_ambience = AudioStreamPlayer.new()
	_ambience.stream = AudioLibrary.stream("ambience")
	_ambience.volume_db = db - 13.0
	add_child(_ambience)
	_ambience.play()
	_chant = AudioStreamPlayer.new()
	_chant.stream = AudioLibrary.stream("chant")
	_chant.volume_db = db - 20.0
	add_child(_chant)
	_chant.play()
	var weather: Dictionary = _result.get("weather", {})
	var rain_amt: float = float(weather.get("rain", 0.0)) if not weather.is_empty() else 0.0
	if rain_amt > 0.12:
		_rain = AudioStreamPlayer.new()
		_rain.stream = AudioLibrary.stream("rain")
		_rain.volume_db = db - 16.0 + minf(6.0, rain_amt * 5.0)
		add_child(_rain)
		_rain.play()
	_sfx = AudioStreamPlayer.new()
	_sfx.volume_db = db - 2.0
	add_child(_sfx)
	_play_sfx("whistle")


func _play_sfx(kind: String) -> void:
	if _sfx == null:
		return
	var st: AudioStream = AudioLibrary.stream(kind)
	if st == null:
		return
	_sfx.stream = st
	_sfx.play()


func _stop_audio() -> void:
	for p in [_ambience, _chant, _rain, _sfx]:
		if p != null and p.playing:
			p.stop()


func _make_view(_mode: String = "2d") -> void:
	var old_minute := _minute_at_switch
	var was_finished := _match_finished
	for c in _view_box.get_children():
		c.queue_free()
	# Match presentation is always 2.5D.
	_view_mode = "2d"
	if _app != null:
		_app.default_match_view = "2d"
	_match = Match2D.new()
	_match.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view_box.add_child(_match)
	_match.setup(_app.career.world, _result)
	_match.finished.connect(Callable(self, "_on_finished"))
	_match.halted.connect(Callable(self, "_on_match_halted"))
	_match.event_applied.connect(Callable(self, "_on_match_event"))
	_match.reduced_motion = bool(_app.reduced_motion)
	if _match.has_method("set_speed"):
		_match.set_speed(0.0 if _match.get_speed() <= 0.01 or _resume_speed <= 0.01 else _speed_mult)
	if was_finished:
		_match.skip()
	elif old_minute > 0.0:
		_match._minute = old_minute
		if _match.has_method("refresh_result"):
			_match.refresh_result(_result, true)
	if _is_interactive():
		_match.pause_at(_halftime_pause_minute())
	if _cam_btn != null:
		_cam_btn.visible = false
		_cam_btn.text = _cam_label(_match.camera_mode())
	if _toggle_btn != null:
		_toggle_btn.text = _camera_label()


func _club_color(club, fallback: Color) -> Color:
	if club == null:
		return fallback
	var s: String = str(club.primary_color)
	return Color(s) if s.is_valid_html_color() else fallback


func _panel_style(bg: Color, radius: int, pad_h: int, pad_v: int, border: Color = Color.TRANSPARENT, border_bottom: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	if border_bottom > 0:
		sb.border_width_bottom = border_bottom
	elif border.a > 0.0:
		sb.set_border_width_all(1)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _styled_panel(bg: Color, radius: int, pad_h: int, pad_v: int, border: Color = Color.TRANSPARENT, border_bottom: int = 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_style(bg, radius, pad_h, pad_v, border, border_bottom))
	return p


func _hud_btn(text: String, cb: Callable, min_w: int = 0, font_size: int = 13, accent_border: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(min_w, 32)
	b.add_theme_font_override("font", UI.bold_font())
	b.add_theme_font_size_override("font_size", font_size)
	var base_bg := Color(0.07, 0.09, 0.12, 0.94)
	var border := UI.GOLD if accent_border else UI.OUTLINE
	b.add_theme_stylebox_override("normal", _panel_style(base_bg, 6, 9, 5, border))
	b.add_theme_stylebox_override("hover", _panel_style(UI.SURFACE3, 6, 9, 5, UI.GOLD if accent_border else UI.OUTLINE))
	b.add_theme_stylebox_override("pressed", _panel_style(Color("151920"), 6, 9, 5, UI.OUTLINE))
	b.add_theme_stylebox_override("disabled", _panel_style(Color(0.05, 0.06, 0.08, 0.75), 6, 9, 5, Color("262C36")))
	b.add_theme_color_override("font_color", UI.GOLD if accent_border else UI.TEXT)
	b.add_theme_color_override("font_hover_color", UI.GOLD if accent_border else Color.WHITE)
	b.add_theme_color_override("font_pressed_color", UI.MUTED)
	b.add_theme_color_override("font_disabled_color", Color("5D6673"))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _add_crest(row: HBoxContainer, club, fallback: Color, size_px: int = 28) -> void:
	var cid: String = str(club.id) if club != null else ""
	var tex: Texture2D = UI.club_logo_tex(cid) if cid != "" else null
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(size_px, size_px)
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tr)
	else:
		var chip := ColorRect.new()
		chip.color = fallback
		chip.custom_minimum_size = Vector2(5, size_px)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(chip)


func _build_overlay() -> void:
	var palette := _palette(_comp_name)
	var bg: Color = palette[0]
	var accent: Color = palette[1]
	_accent = accent
	_palette_bg = bg

	var overlay := Control.new()
	overlay.name = "MatchOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	# ---------- top left: competition, weather and view controls ----------
	var tl := MarginContainer.new()
	tl.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	tl.add_theme_constant_override("margin_left", 14)
	tl.add_theme_constant_override("margin_top", 100)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(tl)
	var tl_v := UI.vbox(4)
	tl_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(tl_v)
	var comp_panel := _styled_panel(Color(bg.r, bg.g, bg.b, 0.94), 8, 10, 5, UI.OUTLINE)
	comp_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	tl_v.add_child(comp_panel)
	var comp_row := UI.hbox(7)
	comp_panel.add_child(comp_row)
	var comp_bar := ColorRect.new()
	comp_bar.color = accent
	comp_bar.custom_minimum_size = Vector2(3, 18)
	comp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	comp_row.add_child(comp_bar)
	var comp_v := UI.vbox(0)
	comp_row.add_child(comp_v)
	var comp_kicker := UI.label(I18N.tr2("MATCHDAY", "MAÇ GÜNÜ"), 8, UI.MUTED, true)
	comp_v.add_child(comp_kicker)
	_comp_lbl = UI.label(_comp_name.to_upper(), 12, accent, true)
	comp_v.add_child(_comp_lbl)
	var weather: Dictionary = _result.get("weather", {})
	if not weather.is_empty():
		var w_sep := ColorRect.new()
		w_sep.color = Color(1, 1, 1, 0.10)
		w_sep.custom_minimum_size = Vector2(1, 18)
		w_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		comp_row.add_child(w_sep)
		_weather_lbl = UI.label("%s %d°" % [str(weather.get("label", "Clear")).to_upper(), int(weather.get("temp_c", 15))], 10, UI.MUTED, true)
		_weather_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		comp_row.add_child(_weather_lbl)
	var view_row := UI.hbox(5)
	view_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_v.add_child(view_row)
	_toggle_btn = _hud_btn(_camera_label(), Callable(self, "_on_toggle_view"), 0, 10)
	_toggle_btn.tooltip_text = I18N.tr2("Cycle camera preset", "Kamera açısını değiştir")
	view_row.add_child(_toggle_btn)
	_cam_btn = _hud_btn(I18N.t("CAM · BROADCAST"), Callable(self, "_on_camera"), 0, 10)
	_cam_btn.visible = false
	_cam_btn.tooltip_text = I18N.tr2("Cycle camera preset", "Kamera açısını değiştir")
	view_row.add_child(_cam_btn)

	# ---------- top right: broadcast scoreboard + touchline buttons ----------
	var top_right := HBoxContainer.new()
	top_right.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_right.offset_left = 14.0
	top_right.offset_right = -14.0
	top_right.offset_top = 10.0
	top_right.offset_bottom = 96.0
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 8)
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(top_right)
	top_right.add_child(UI.spacer())

	var sb := _styled_panel(Color(bg.r, bg.g, bg.b, 0.96), 10, 10, 7, accent, 3)
	sb.mouse_filter = Control.MOUSE_FILTER_STOP
	top_right.add_child(sb)
	var sbv := UI.vbox(4)
	sb.add_child(sbv)
	var meta_row := UI.hbox(6)
	meta_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sbv.add_child(meta_row)
	var live_dot := ColorRect.new()
	live_dot.color = accent
	live_dot.custom_minimum_size = Vector2(6, 6)
	live_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	live_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_child(live_dot)
	_live_lbl = UI.label(I18N.t("LIVE"), 9, accent, true)
	_live_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_row.add_child(_live_lbl)
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	sbv.add_child(row)
	_add_crest(row, _home_club, _club_color(_home_club, UI.GREEN), 30)
	_home_lbl = UI.label(str(_result.get("home_name", "Home")), 16, Color.WHITE, true)
	_home_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_home_lbl.custom_minimum_size = Vector2(92, 0)
	_home_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_home_lbl.clip_text = true
	_home_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_home_lbl)
	var score_col := UI.vbox(0)
	score_col.custom_minimum_size = Vector2(86, 0)
	row.add_child(score_col)
	_score_lbl = UI.label("0 - 0", 28, Color.WHITE, true)
	_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_col.add_child(_score_lbl)
	_minute_lbl = UI.label("0'", 13, accent, true)
	_minute_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_col.add_child(_minute_lbl)
	_away_lbl = UI.label(str(_result.get("away_name", "Away")), 16, Color.WHITE, true)
	_away_lbl.custom_minimum_size = Vector2(92, 0)
	_away_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_away_lbl.clip_text = true
	_away_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_away_lbl)
	_add_crest(row, _away_club, _club_color(_away_club, UI.RED), 30)

	var live_col := UI.vbox(4)
	live_col.alignment = BoxContainer.ALIGNMENT_CENTER
	live_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.add_child(live_col)
	_live_tactics_btn = _hud_btn(I18N.t("TACTICS"), Callable(self, "_open_tactics_modal"), 118, 11, true)
	_live_tactics_btn.tooltip_text = I18N.tr2("Adjust shape and instructions for this match", "Bu maç için diziliş ve talimatları ayarla")
	live_col.add_child(_live_tactics_btn)
	_live_shout_btn = _hud_btn(I18N.t("SHOUT"), Callable(self, "_on_shout_players"), 118, 11, true)
	_live_shout_btn.tooltip_text = I18N.tr2("Give a quick touchline message", "Kenardan hızlı bir mesaj ver")
	live_col.add_child(_live_shout_btn)

	# ---------- goal / action banner ----------
	_goal_banner = Label.new()
	_goal_banner.text = ""
	_goal_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_goal_banner.offset_top = 118
	_goal_banner.offset_left = 24
	_goal_banner.offset_right = -24
	_goal_banner.offset_bottom = 168
	_goal_banner.modulate.a = 0.0
	_goal_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_banner.add_theme_font_override("font", UI.bold_font())
	_goal_banner.add_theme_font_size_override("font_size", 28)
	_goal_banner.add_theme_color_override("font_color", Color.WHITE)
	_goal_banner.add_theme_stylebox_override("normal", _panel_style(Color(bg.r, bg.g, bg.b, 0.92), 10, 18, 8, accent, 2))
	_goal_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal_banner.visible = false
	overlay.add_child(_goal_banner)

	_live_notice_lbl = Label.new()
	_live_notice_lbl.text = ""
	_live_notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_live_notice_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_live_notice_lbl.offset_top = 172
	_live_notice_lbl.offset_left = 40
	_live_notice_lbl.offset_right = -40
	_live_notice_lbl.offset_bottom = 206
	_live_notice_lbl.modulate.a = 0.0
	_live_notice_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live_notice_lbl.add_theme_font_override("font", UI.bold_font())
	_live_notice_lbl.add_theme_font_size_override("font_size", 12)
	_live_notice_lbl.add_theme_color_override("font_color", UI.GOLD)
	_live_notice_lbl.add_theme_stylebox_override("normal", _panel_style(Color(0.06, 0.08, 0.10, 0.94), 8, 14, 6, UI.OUTLINE))
	_live_notice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live_notice_lbl.visible = false
	overlay.add_child(_live_notice_lbl)

	# ---------- bottom: own XI strip + ticker + controls ----------
	var bottom := UI.vbox(6)
	bottom.name = "BottomStack"
	bottom.anchor_left = 0.0
	bottom.anchor_right = 1.0
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_left = 14.0
	bottom.offset_right = -14.0
	bottom.offset_top = -10.0
	bottom.offset_bottom = -10.0
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(bottom)

	_xi_panel = _styled_panel(Color(0.04, 0.06, 0.08, 0.94), 10, 8, 6, UI.OUTLINE)
	_xi_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	bottom.add_child(_xi_panel)
	var xi_wrap := UI.vbox(4)
	_xi_panel.add_child(xi_wrap)
	var xi_head := UI.hbox(8)
	xi_wrap.add_child(xi_head)
	var xi_title := UI.label(I18N.tr2("YOUR XI", "İLK 11'İN"), 10, accent, true)
	xi_head.add_child(xi_title)
	var xi_hint := UI.label(I18N.tr2("Tap a player for shout or substitution", "Seslenmek veya oyuncu değiştirmek için dokun"), 10, UI.MUTED)
	xi_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xi_hint.clip_text = true
	xi_head.add_child(xi_hint)
	var xi_scroll := ScrollContainer.new()
	xi_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	xi_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	xi_scroll.custom_minimum_size = Vector2(0, 48)
	xi_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xi_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	xi_wrap.add_child(xi_scroll)
	_xi_row = UI.hbox(4)
	_xi_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xi_scroll.add_child(_xi_row)

	var ticker_panel := _styled_panel(Color(0.05, 0.07, 0.09, 0.94), 12, 10, 7, UI.OUTLINE)
	ticker_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	bottom.add_child(ticker_panel)
	var ticker_v := UI.vbox(5)
	ticker_panel.add_child(ticker_v)
	var ticker_h := UI.hbox(6)
	ticker_v.add_child(ticker_h)
	var feed_tag := PanelContainer.new()
	feed_tag.add_theme_stylebox_override("panel", _panel_style(Color(accent.r, accent.g, accent.b, 0.16), 6, 8, 4, Color(accent.r, accent.g, accent.b, 0.35)))
	feed_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ticker_h.add_child(feed_tag)
	var feed_tag_lbl := UI.label(I18N.tr2("LIVE FEED", "CANLI AKIŞ"), 9, accent, true)
	feed_tag.add_child(feed_tag_lbl)
	_event_lbl = UI.label(I18N.tr2("Kick-off", "Santra"), 14, UI.TEXT, true)
	_event_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_event_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_event_lbl.clip_text = true
	_event_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ticker_h.add_child(_event_lbl)
	_pause_btn = _hud_btn(I18N.t("PAUSE"), Callable(self, "_on_toggle_pause"), 0, 11)
	ticker_h.add_child(_pause_btn)
	_speed_btn = _hud_btn("%s 1x" % I18N.t("SPEED"), Callable(self, "_on_cycle_speed"), 0, 11)
	ticker_h.add_child(_speed_btn)
	_replay_btn = _hud_btn(I18N.t("REPLAY"), Callable(self, "_on_replay"), 0, 11)
	_replay_btn.disabled = true
	_replay_btn.tooltip_text = I18N.tr2("Replay the latest key moment", "Son önemli anı tekrar izle")
	ticker_h.add_child(_replay_btn)
	_ratings_btn = _hud_btn(I18N.t("RATINGS"), Callable(self, "_on_toggle_ratings"), 0, 11)
	_ratings_btn.visible = false
	ticker_h.add_child(_ratings_btn)
	_skip_btn = _hud_btn(I18N.t("SKIP"), Callable(self, "_on_skip"), 0, 11)
	_skip_btn.tooltip_text = I18N.tr2("Jump to the next break", "Sonraki duraklamaya atla")
	ticker_h.add_child(_skip_btn)
	_continue_btn = UI.button(I18N.t("CONTINUE"), Callable(self, "_on_continue"), true, 36)
	_continue_btn.add_theme_font_size_override("font_size", 14)
	_continue_btn.custom_minimum_size = Vector2(132, 36)
	_continue_btn.visible = false
	ticker_h.add_child(_continue_btn)
	_stats_lbl = UI.label("", 11, UI.MUTED)
	_stats_lbl.visible = false
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ticker_v.add_child(_stats_lbl)


func _palette(comp: String) -> Array:
	var c := comp.to_lower()
	if c.contains("süper") or c.contains("super lig"):
		return [Color("0B1220"), Color("F5821F")]
	if c.contains("premier"):
		return [Color("2B0B3F"), Color("00FF85")]
	if c.contains("la liga"):
		return [Color("1A0A0A"), Color("E63946")]
	if c.contains("bundesliga"):
		return [Color("0B0B0B"), Color("D20515")]
	if c.contains("serie a"):
		return [Color("0A1A2F"), Color("19A0FF")]
	if c.contains("ligue 1"):
		return [Color("06121F"), Color("CDFF00")]
	if c.contains("champions"):
		return [Color("050A2A"), Color("7DB2FF")]
	if c.contains("championship") or c.contains("league one") or c.contains("league two"):
		return [Color("0D1B2A"), Color("4FC3F7")]
	return [Color("12161D"), UI.GOLD]


func _halftime_pause_minute() -> float:
	var at1: int = int(_result.get("added_time_1", _result.get("halftime", {}).get("added_time", 0)))
	return 45.99 if at1 > 0 else 45.0


func _minute_text() -> String:
	if _match == null:
		return "0\'"
	var m: float = float(_match._minute)
	if not _second_half_started and m > 45.0 and m < 46.0:
		var at1: int = int(_result.get("added_time_1", _result.get("halftime", {}).get("added_time", 0)))
		var shown: int = clampi(int(ceil((m - 45.0) / 0.99 * float(maxi(1, at1)))), 1, maxi(1, at1))
		return "45+%d\'" % shown
	if _second_half_started and m < 46.0:
		return "46\'"
	if _second_half_started and m > 90.0:
		var at2: int = int(_result.get("added_time_2", _result.get("added_time", 0)))
		var shown2: int = clampi(int(ceil((m - 90.0) / 0.99 * float(maxi(1, at2)))), 1, maxi(1, at2))
		return "90+%d\'" % shown2
	return "%d\'" % _match.get_minute()


func _score_at(minute: float) -> Vector2i:
	var h := 0
	var a := 0
	for ev in _result.get("events", []):
		if float(ev.get("minute", 0)) > minute:
			break
		if str(ev.get("type", "")) == "goal":
			if str(ev.get("team", "home")) == "home":
				h += 1
			else:
				a += 1
	return Vector2i(h, a)


func _process(delta: float) -> void:
	if _match == null:
		return
	_minute_at_switch = float(_match._minute)
	var m_int: int = _match.get_minute()
	var m_txt: String = _minute_text()
	if _minute_lbl.text != m_txt:
		_minute_lbl.text = m_txt
		var in_stoppage: bool = ("+" in m_txt)
		_minute_lbl.add_theme_color_override("font_color", UI.GOLD if in_stoppage else _accent)
	if m_int != _score_last_minute:
		_score_last_minute = m_int
		var sc := _score_at(float(_match._minute))
		var s_txt: String = "%d - %d" % [sc.x, sc.y]
		if _score_lbl.text != s_txt:
			_score_lbl.text = s_txt
	var ev_txt: String = _match.last_event_text
	if _event_lbl.text != ev_txt:
		_event_lbl.text = ev_txt
	if _match.last_event_text != _last_audio_text:
		_last_audio_text = str(_match.last_event_text)
		var txt: String = _last_audio_text
		if txt.begins_with("GOAL"):
			_play_sfx("cheer")
		elif txt.contains("Save") or txt.contains("PENALTY") or txt.contains("Off target") or txt.contains("Corner") or txt.contains("Free kick"):
			_play_sfx("kick")
		elif txt.contains("Half time") or txt.contains("Full time"):
			_play_sfx("whistle")
	if _replay_btn != null and _match.has_method("has_replay"):
		_replay_btn.disabled = not bool(_match.has_replay())
	if _score_dirty:
		_score_dirty = false
		_refresh_score_now()
		var sc_now := _score_at(float(_match._minute))
		var goals := sc_now.x + sc_now.y
		if goals > _last_goal_count:
			_last_goal_count = goals
			_goal_banner_time = 2.6
			_goal_banner.text = _event_lbl.text
	if _goal_banner_time > 0.0:
		_goal_banner_time -= delta
		_goal_banner.visible = true
		_goal_banner.modulate.a = clampf(_goal_banner_time / 0.6, 0.0, 1.0)
	else:
		_goal_banner.modulate.a = 0.0
		_goal_banner.visible = false
	if _live_notice_time > 0.0:
		_live_notice_time -= delta
		_live_notice_lbl.visible = _live_notice_lbl.text != ""
		_live_notice_lbl.modulate.a = clampf(_live_notice_time / 0.5, 0.0, 1.0)
	else:
		_live_notice_lbl.modulate.a = 0.0
		_live_notice_lbl.visible = false
	if m_int != _xi_last_minute:
		_update_xi_energy()


func _refresh_score_now() -> void:
	var sc := _score_at(float(_match._minute) if _match != null else 0.0)
	var s_txt: String = "%d - %d" % [sc.x, sc.y]
	if _score_lbl != null and _score_lbl.text != s_txt:
		_score_lbl.text = s_txt
	_score_dirty = false


func _on_match_event(ev: Dictionary) -> void:
	if _match_finished:
		return
	var etype := str(ev.get("type", ""))
	if etype == "goal":
		_score_dirty = true
	if etype == "sub" and str(ev.get("team", "")) == _user_side:
		_refresh_xi_strip()
	elif etype == "red" and str(ev.get("team", "")) == _user_side:
		_refresh_xi_strip()


func _show_live_notice(text: String, color: Color = UI.GOLD) -> void:
	if _live_notice_lbl == null:
		return
	_live_notice_lbl.text = text
	_live_notice_lbl.add_theme_color_override("font_color", color)
	_live_notice_time = 2.4
	_live_notice_lbl.visible = text != ""
	_live_notice_lbl.modulate.a = 1.0


func _camera_label() -> String:
	var mode := "broadcast"
	if _match != null and _match.has_method("camera_mode"):
		mode = str(_match.camera_mode())
	match mode:
		"full": return I18N.t("CAM: FULL")
		"tactical": return I18N.t("CAM: TACTICAL")
		"ball": return I18N.t("CAM: BALL")
		"free": return I18N.t("CAM: FREE")
		"important": return I18N.t("CAM: KEY")
		_: return I18N.t("CAM: BROADCAST")

func _on_toggle_view() -> void:
	# Cycle real 2.5D camera presets (no fake 3D mode).
	if _match != null and _match.has_method("cycle_camera_mode"):
		_match.cycle_camera_mode()
		if _toggle_btn != null:
			_toggle_btn.text = _camera_label()


func _on_replay() -> void:
	if _match != null and _match.has_method("replay_last_goal"):
		_match.replay_last_goal()


func _on_camera() -> void:
	if _match == null:
		return
	var mode: String = _match.cycle_camera_mode()
	if _cam_btn != null:
		_cam_btn.text = _cam_label(mode)


func _cam_label(mode: String) -> String:
	return I18N.t("CAM · " + mode.to_upper())


func _is_interactive() -> bool:
	## True while the first half is still running (pauses at 45').
	return bool(_result.get("interactive", false)) and _result.has("halftime") and not _second_half_started


func _supports_live() -> bool:
	return _match_interactive and not _match_finished and not _live_busy and _match != null and not (_ht_panel != null and _ht_panel.visible)


func _on_toggle_pause() -> void:
	if _match_finished or (_ht_panel != null and _ht_panel.visible):
		return
	if _speed_mult <= 0.01:
		_speed_mult = _resume_speed if _resume_speed > 0.01 else 1.0
	else:
		_resume_speed = _speed_mult
		_speed_mult = 0.0
	if _match != null and _match.has_method("set_speed"):
		_match.set_speed(_speed_mult)
	if _pause_btn != null:
		_pause_btn.text = I18N.t("PLAY") if _speed_mult <= 0.01 else I18N.t("PAUSE")
	if _speed_btn != null:
		_speed_btn.text = "%s %sx" % [I18N.t("SPEED"), _speed_label(_speed_mult)]
	_sync_status_badge()


func _speed_label(v: float) -> String:
	if absf(v - round(v)) < 0.05:
		return str(int(round(v)))
	return str(v)


func _on_cycle_speed() -> void:
	if _match_finished or (_ht_panel != null and _ht_panel.visible):
		return
	var idx := 1
	if _speed_mult > 0.01:
		for i in range(SPEED_STEPS.size()):
			if absf(_speed_mult - SPEED_STEPS[i]) < 0.05:
				idx = (i + 1) % SPEED_STEPS.size()
				break
	_resume_speed = SPEED_STEPS[idx]
	_speed_mult = SPEED_STEPS[idx]
	if _match != null and _match.has_method("set_speed"):
		_match.set_speed(_speed_mult)
	if _speed_btn != null:
		_speed_btn.text = "%s %sx" % [I18N.t("SPEED"), _speed_label(_speed_mult)]
	if _pause_btn != null:
		_pause_btn.text = I18N.t("PAUSE")
	_sync_status_badge()


func _sync_status_badge() -> void:
	if _live_lbl == null:
		return
	if _match_finished:
		_live_lbl.text = "FT"
		_live_lbl.add_theme_color_override("font_color", UI.MUTED)
		return
	if _ht_panel != null and _ht_panel.visible:
		_live_lbl.text = "HT"
		_live_lbl.add_theme_color_override("font_color", UI.GOLD)
		return
	if _speed_mult <= 0.01:
		_live_lbl.text = I18N.tr2("PAUSED", "DURAKLATILDI")
		_live_lbl.add_theme_color_override("font_color", UI.GOLD)
		return
	_live_lbl.text = I18N.t("LIVE")
	_live_lbl.add_theme_color_override("font_color", _accent)


func _on_skip() -> void:
	if _match_finished or _match == null:
		return
	if _ht_panel != null and _ht_panel.visible:
		return
	if _ht_busy:
		return
	if _match.has_method("is_finished") and _match.is_finished():
		return
	_match.skip()


# ------------------------------------------------------------ live touchline

func _update_live_controls() -> void:
	var show_btns: bool = _match_interactive and not _match_finished
	var at_ht: bool = _ht_panel != null and _ht_panel.visible
	var live_ok: bool = _supports_live() and not at_ht
	if _live_tactics_btn != null:
		_live_tactics_btn.visible = show_btns
		_live_shout_btn.visible = show_btns
		_live_tactics_btn.disabled = not live_ok
		_live_shout_btn.disabled = not live_ok
		var why := ""
		if not live_ok:
			if _match_finished:
				why = I18N.tr2("Match finished", "Maç bitti")
			elif at_ht:
				why = I18N.tr2("Available after the second half starts", "İkinci yarı başlayınca kullanılabilir")
			elif _live_busy:
				why = I18N.tr2("Applying change...", "Değişiklik uygulanıyor...")
			else:
				why = I18N.tr2("Not available right now", "Şu anda kullanılamaz")
		_live_tactics_btn.tooltip_text = why if why != "" else I18N.tr2("Adjust shape and instructions for this match", "Bu maç için diziliş ve talimatları ayarla")
		_live_shout_btn.tooltip_text = why if why != "" else I18N.tr2("Give a quick touchline message", "Kenardan hızlı bir mesaj ver")


func _apply_live_change(changes: Array) -> bool:
	## Sends one batch of live interventions to Career, re-simulates the current
	## half once, then refreshes the 2.5D timeline and HUD in place.
	if not _supports_live() or changes.is_empty():
		return false
	if _app == null or not _app.has_method("apply_live_changes"):
		_show_live_notice(I18N.t("LIVE CHANGE FAILED"), UI.RED)
		return false
	_live_busy = true
	_update_live_controls()
	var payload: Dictionary = _app.apply_live_changes(changes)
	_live_busy = false
	if payload.is_empty():
		_update_live_controls()
		_show_live_notice(I18N.t("LIVE CHANGE FAILED"), UI.RED)
		return false
	_result = payload
	if _match != null and _match.has_method("refresh_result"):
		_match.refresh_result(_result, true)
		if not _second_half_started and _is_interactive():
			var new_pause := _halftime_pause_minute()
			_match.pause_at(new_pause)
			# If re-sim changed stoppage length, resume until the new pause point.
			if bool(_match._paused) and float(_match._minute) < new_pause and not bool(_match._finished):
				_match._paused = false
				_match._halted_sent = false
	# Resync audio/goal trackers to the refreshed timeline to avoid spurious SFX/banner drift.
	_last_audio_text = str(_match.last_event_text) if _match != null else _last_audio_text
	var _sc_now := _score_at(float(_match._minute) if _match != null else 0.0)
	_last_goal_count = _sc_now.x + _sc_now.y
	_score_dirty = true
	_refresh_score_now()
	if _result.has("stamina"):
		_xi_end_stamina = (_result.get("stamina", {}) as Dictionary).duplicate()
	_refresh_xi_strip()
	_update_live_controls()
	return true


func _current_user_lineup() -> Array:
	# Interactive halftime payload already carries the authoritative on-pitch lineup.
	if _result.has("halftime"):
		var ht: Dictionary = _result.get("halftime", {})
		var arr_ht: Array = (ht.get("lineup", []) as Array).duplicate()
		if not arr_ht.is_empty():
			return arr_ht
	var lu: Dictionary = _result.get("lineups", {})
	var arr: Array = []
	if lu.has(_user_side):
		arr = (lu[_user_side] as Array).duplicate()
	var cutoff: int = _live_cutoff()
	for ev in _result.get("events", []):
		if str(ev.get("type", "")) != "sub" or str(ev.get("team", "")) != _user_side:
			continue
		if int(ev.get("minute", 0)) > cutoff:
			continue
		var out_id := str(ev.get("out", ""))
		var in_id := str(ev.get("player", ""))
		var idx: int = arr.find(out_id)
		if idx >= 0 and in_id != "":
			arr[idx] = in_id
	return arr


func _live_cutoff() -> int:
	var cutoff: int = int(floor(float(_match._minute))) if _match != null else 0
	if _second_half_started:
		cutoff = maxi(cutoff, 46)
	return cutoff


func _is_player_sent_off(pid: String) -> bool:
	var cutoff: int = _live_cutoff()
	for ev in _result.get("events", []):
		if str(ev.get("type", "")) == "red" and str(ev.get("team", "")) == _user_side and str(ev.get("player", "")) == pid and int(ev.get("minute", 0)) <= cutoff:
			return true
	return false


func _bench_players() -> Array:
	## Eligible bench for a live substitution: the matchday squad minus the
	## starting XI, anyone already on the pitch or already used in a sub, and
	## unavailable/injured players.
	if _user_club == null or _app == null:
		return []
	var world = _app.career.world if _app != null and _app.career != null else null
	var initial: Array = []
	var lu: Dictionary = _result.get("lineups", {})
	if lu.has(_user_side):
		initial = lu[_user_side]
	var unavailable := {}
	for pid in initial:
		unavailable[str(pid)] = true
	for pid in _current_user_lineup():
		unavailable[str(pid)] = true
	var cutoff: int = _live_cutoff()
	for ev in _result.get("events", []):
		if int(ev.get("minute", 0)) > cutoff:
			continue
		var etype: String = str(ev.get("type", ""))
		if etype == "sub" and str(ev.get("team", "")) == _user_side:
			unavailable[str(ev.get("out", ""))] = true
			unavailable[str(ev.get("player", ""))] = true
		elif etype == "injury" and str(ev.get("team", "")) == _user_side:
			unavailable[str(ev.get("player", ""))] = true
	var out: Array = []
	for pid in _user_club.player_ids:
		var pid_s := str(pid)
		if unavailable.has(pid_s):
			continue
		var p = world.players.get(pid_s) if world != null else null
		if p == null or int(p.injury_days) > 0:
			continue
		out.append(pid_s)
	out.sort_custom(func(a, b):
		var pa = world.players[a]
		var pb = world.players[b]
		if int(pa.overall) != int(pb.overall):
			return int(pa.overall) > int(pb.overall)
		return a < b)
	return out


func _live_subs_used() -> int:
	if not _second_half_started and _result.has("halftime"):
		return int(_result["halftime"].get("subs_used", 0))
	var cutoff: int = _live_cutoff()
	var n := 0
	for ev in _result.get("events", []):
		if str(ev.get("type", "")) == "sub" and str(ev.get("team", "")) == _user_side and int(ev.get("minute", 0)) <= cutoff:
			n += 1
	return n


func _player_match_rating(pid: String) -> float:
	if _result.has("player_ratings"):
		for pr in _result.get("player_ratings", []):
			if str(pr.get("id", "")) == pid:
				return float(pr.get("rating", -1.0))
	if _result.has("halftime"):
		var rmap: Dictionary = _result["halftime"].get("ratings", {})
		if rmap.has(pid):
			return float(rmap[pid])
	return -1.0


func _energy_at(pid: String, minute_f: float) -> float:
	var end_s: float = float(_xi_end_stamina.get(pid, 1.0))
	if not _second_half_started:
		var frac: float = clampf(minute_f / 45.0, 0.0, 1.0)
		return clampf(1.0 - (1.0 - end_s) * frac, 0.25, 1.0)
	var start_s: float = float(_xi_ht_stamina.get(pid, 1.0))
	var frac2: float = clampf((minute_f - 45.0) / 45.0, 0.0, 1.0)
	return clampf(start_s + (end_s - start_s) * frac2, 0.25, 1.0)


# ------------------------------------------------------------- own XI strip

func _energy_color(v: float) -> Color:
	if v >= 0.62:
		return UI.GREEN_LIGHT
	if v >= 0.42:
		return UI.GOLD
	return UI.RED


func _refresh_xi_strip() -> void:
	if _xi_row == null:
		return
	for c in _xi_row.get_children():
		_xi_row.remove_child(c)
		c.queue_free()
	_xi_energy_bars.clear()
	_xi_rating_lbls.clear()
	if _app == null or _app.career == null or _user_club == null or _xi_panel == null:
		return
	_xi_panel.visible = not _match_finished
	_xi_end_stamina = (_result.get("stamina", {}) as Dictionary).duplicate()
	if _xi_end_stamina.is_empty() and _result.has("halftime"):
		_xi_end_stamina = (_result["halftime"].get("stamina", {}) as Dictionary).duplicate()
	var lineup: Array = _current_user_lineup()
	if lineup.is_empty() and _result.has("halftime"):
		lineup = (_result["halftime"].get("lineup", []) as Array).duplicate()
	var form_txt := _live_formation if _live_formation != "" else str(_user_club.formation)
	var subs_used_now: int = _live_subs_used()
	_xi_panel.tooltip_text = "%s: %s  ·  %s: %d/%d" % [I18N.t("FORMATION"), form_txt, I18N.tr2("Subs", "Değişiklik"), subs_used_now, _ht_max_subs]
	for pid in lineup:
		_xi_row.add_child(_build_xi_chip(str(pid)))
	_xi_last_minute = -1
	_update_xi_energy()


func _build_xi_chip(pid: String) -> Button:
	var world = _app.career.world if _app != null and _app.career != null else null
	var p = world.players.get(pid) if world != null else null
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(92, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	var sent_off: bool = _is_player_sent_off(pid)
	var bg: Color = Color("21151A") if sent_off else Color("10151C")
	b.add_theme_stylebox_override("normal", _ht_row_style(bg, UI.OUTLINE))
	b.add_theme_stylebox_override("hover", _ht_row_style(UI.SURFACE3, _accent))
	b.add_theme_stylebox_override("pressed", _ht_row_style(Color("151920"), UI.OUTLINE))
	if p == null:
		b.text = "?"
		return b
	var num: int = int(p.squad_number)
	var short: String = p.short_name()
	b.tooltip_text = "#%d %s (%s) — %s" % [num, p.full_name(), str(p.position), I18N.tr2("Tap for call out / substitute", "Seslen / oyuncu değiştir")]
	b.pressed.connect(Callable(self, "_on_xi_player").bind(pid))
	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_left", 5)
	mc.add_theme_constant_override("margin_right", 5)
	mc.add_theme_constant_override("margin_top", 2)
	mc.add_theme_constant_override("margin_bottom", 2)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(mc)
	var v := UI.vbox(1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_child(v)
	var top_row := UI.hbox(3)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top_row)
	var num_lbl := UI.label("#%d" % num, 9, UI.RED if sent_off else _accent, true)
	num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(num_lbl)
	var name_lbl := UI.label(short, 10, UI.RED if sent_off else UI.TEXT, true)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(name_lbl)
	var pos_lbl := UI.label(str(p.position), 9, UI.MUTED, true)
	pos_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(pos_lbl)
	var bot_row := UI.hbox(3)
	bot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bot_row)
	var rating: float = _player_match_rating(pid)
	var rtxt: String = ("%.1f" % rating) if rating > 0.0 else "–"
	var rcol: Color = _rating_color(rating) if rating > 0.0 else UI.MUTED
	var r_lbl := UI.label(rtxt, 9, rcol if rating >= 5.5 else UI.RED, true)
	r_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.add_child(r_lbl)
	_xi_rating_lbls[pid] = r_lbl
	var bar := UI.progress(100.0, UI.GREEN_LIGHT, 4)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.add_child(bar)
	_xi_energy_bars[pid] = bar
	return b


func _update_xi_energy() -> void:
	if _match == null:
		return
	_xi_last_minute = _match.get_minute()
	var minute_f: float = clampf(float(_match._minute), 0.0, 90.0)
	for pid in _xi_energy_bars.keys():
		var bar = _xi_energy_bars[pid]
		if bar == null or not is_instance_valid(bar):
			continue
		var e: float = _energy_at(str(pid), minute_f)
		bar.value = e * 100.0
		var fill := StyleBoxFlat.new()
		fill.bg_color = _energy_color(e)
		fill.set_corner_radius_all(2)
		bar.add_theme_stylebox_override("fill", fill)
		bar.tooltip_text = "%s %d%%" % [I18N.t("ENERGY"), int(round(e * 100.0))]


func _on_xi_player(pid: String) -> void:
	if not _supports_live():
		return
	if _ht_panel != null and _ht_panel.visible:
		return
	_open_sheet(pid, "actions")


func _on_shout_players() -> void:
	if not _supports_live():
		return
	_open_sheet("", "talk")


# ----------------------------------------------------------- player sheet

func _ensure_sheet() -> void:
	if _sheet != null:
		return
	_sheet = Control.new()
	_sheet.name = "PlayerSheet"
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.visible = false
	add_child(_sheet)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.04, 0.62)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.add_child(backdrop)
	_sheet_holder = MarginContainer.new()
	_sheet_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet_holder.add_theme_constant_override("margin_left", 230)
	_sheet_holder.add_theme_constant_override("margin_right", 230)
	_sheet_holder.add_theme_constant_override("margin_top", 104)
	_sheet_holder.add_theme_constant_override("margin_bottom", 104)
	_sheet.add_child(_sheet_holder)


func _freeze_for_overlay(which: String) -> void:
	if _match == null or _match_finished or _match.is_paused():
		return
	if _speed_mult <= 0.01 or _match.get_speed() <= 0.01:
		return
	if which == "sheet" and not _sheet_paused_match:
		_sheet_paused_match = true
		_match.set_speed(0.0)
	elif which == "tactics" and not _tactics_paused_match:
		_tactics_paused_match = true
		_match.set_speed(0.0)


func _unfreeze_overlay(which: String) -> void:
	if which == "sheet" and _sheet_paused_match:
		_sheet_paused_match = false
		if _match != null and not _match_finished and _speed_mult > 0.01:
			_match.set_speed(_speed_mult)
	elif which == "tactics" and _tactics_paused_match:
		_tactics_paused_match = false
		if _match != null and not _match_finished and _speed_mult > 0.01:
			_match.set_speed(_speed_mult)


func _open_sheet(pid: String, mode: String) -> void:
	_ensure_sheet()
	_freeze_for_overlay("sheet")
	_sheet_pid = pid
	_sheet_mode = mode
	_sheet_notice = ""
	_refresh_sheet()
	_sheet.visible = true


func _close_sheet() -> void:
	if _sheet != null:
		_sheet.visible = false
	_sheet_pid = ""
	_sheet_mode = "actions"
	_sheet_notice = ""
	_unfreeze_overlay("sheet")


func _sheet_btn(text: String, cb: Callable, accent: bool = false, min_h: int = 40) -> Button:
	var b := UI.button(text, cb, accent, min_h)
	b.add_theme_font_size_override("font_size", 14)
	return b


func _refresh_sheet() -> void:
	if _sheet_holder == null:
		return
	for c in _sheet_holder.get_children():
		_sheet_holder.remove_child(c)
		c.queue_free()
	var card := _styled_panel(Color(0.06, 0.08, 0.10, 0.98), 12, 18, 14, UI.OUTLINE)
	_sheet_holder.add_child(card)
	var root := UI.vbox(8)
	card.add_child(root)
	var world = _app.career.world if _app != null and _app.career != null else null
	match _sheet_mode:
		"talk":
			_sheet_build_talk(root)
		"sub":
			_sheet_build_sub(root, world)
		_:
			_sheet_build_actions(root, world)


func _sheet_header(root: VBoxContainer, title: String, subtitle: String = "") -> void:
	var head := UI.hbox(10)
	root.add_child(head)
	var htitle := I18N.t("PLAYER ACTIONS") if _sheet_mode == "actions" and _sheet_pid != "" else title
	head.add_child(UI.label(htitle, 21, UI.GOLD, true))
	if subtitle != "":
		var sub_lbl := UI.label(subtitle, 13, UI.MUTED, true)
		sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub_lbl.clip_text = true
		head.add_child(sub_lbl)
	else:
		head.add_child(UI.spacer())
	head.add_child(UI.small_button(I18N.t("CLOSE"), Callable(self, "_close_sheet")))
	root.add_child(UI.divider())


func _sheet_notice_row(root: VBoxContainer, fallback: String = "") -> void:
	var txt: String = _sheet_notice if _sheet_notice != "" else fallback
	if txt == "":
		return
	root.add_child(UI.wrapped_label(txt, 12, UI.GOLD if _sheet_notice == "" else UI.RED))


func _sheet_build_actions(root: VBoxContainer, world) -> void:
	var p = world.players.get(_sheet_pid) if world != null else null
	if p == null:
		_sheet_header(root, I18N.t("PLAYER ACTIONS"))
		root.add_child(UI.label("?", 16, UI.TEXT))
		return
	_sheet_header(root, I18N.t("PLAYER ACTIONS"))
	var prow := UI.hbox(12)
	root.add_child(prow)
	var portrait: Texture2D = UI.portrait_tex(str(p.id))
	if portrait == null:
		portrait = UI.portrait_tex(UI.portrait_key(p.full_name(), p.club_id))
	if portrait == null:
		portrait = UI.portrait_tex(UI.portrait_key(p.full_name(), ""))
	if portrait != null:
		var tr := TextureRect.new()
		tr.texture = portrait
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(64, 64)
		prow.add_child(tr)
	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(info)
	info.add_child(UI.label("#%d  %s" % [int(p.squad_number), p.full_name()], 18, UI.TEXT, true))
	var meta_parts: Array = [str(p.position), "%s %d" % ["OVR", int(p.overall)], "%s %d" % [I18N.tr2("Age", "Yaş"), int(p.age)]]
	var rating: float = _player_match_rating(_sheet_pid)
	if rating > 0.0:
		meta_parts.append("%s %.1f" % [I18N.tr2("Rating", "Puan"), rating])
	info.add_child(UI.label("  ·  ".join(PackedStringArray(meta_parts)), 12, UI.MUTED, true))
	var e: float = _energy_at(_sheet_pid, float(_match._minute) if _match != null else 0.0)
	var erow := UI.hbox(8)
	info.add_child(erow)
	erow.add_child(UI.label("%s %d%%" % [I18N.t("ENERGY"), int(round(e * 100.0))], 12, _energy_color(e), true))
	var bar := UI.progress(e * 100.0, _energy_color(e), 7)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(120, 7)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	erow.add_child(bar)
	var sent_off: bool = _is_player_sent_off(_sheet_pid)
	if sent_off:
		root.add_child(UI.wrapped_label(I18N.tr2("This player has been sent off and cannot be substituted.", "Bu oyuncu oyun dışı kaldı; değiştirilemez."), 12, UI.RED))
	else:
		root.add_child(UI.wrapped_label(I18N.t("TAP PLAYER HINT"), 12, UI.MUTED))
	_sheet_notice_row(root)
	var row := UI.hbox(10)
	root.add_child(row)
	var talk_btn := _sheet_btn(I18N.t("SHOUT AT PLAYERS"), Callable(self, "_on_sheet_talk"), false, 48)
	talk_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(talk_btn)
	var sub_btn := _sheet_btn(I18N.t("SUBSTITUTE"), Callable(self, "_on_sheet_sub"), true, 48)
	sub_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bench_now: Array = _bench_players()
	var subs_used_now: int = _live_subs_used()
	sub_btn.disabled = sent_off or bench_now.is_empty() or subs_used_now >= _ht_max_subs
	if sent_off:
		sub_btn.tooltip_text = I18N.tr2("Sent-off players cannot be substituted", "Atılan oyuncu değiştirilemez")
	elif subs_used_now >= _ht_max_subs:
		sub_btn.tooltip_text = I18N.tr2("No substitutions left", "Oyuncu değişikliği hakkı kalmadı")
	elif bench_now.is_empty():
		sub_btn.tooltip_text = I18N.t("NO BENCH")
	row.add_child(sub_btn)
	if subs_used_now > 0 or _ht_max_subs > 0:
		root.add_child(UI.label(I18N.tr2("Substitutions used: %d / %d", "Kullanılan değişiklik: %d / %d") % [subs_used_now, _ht_max_subs], 11, UI.MUTED))


func _sheet_build_talk(root: VBoxContainer) -> void:
	var subtitle := ""
	if _sheet_pid != "":
		var world = _app.career.world if _app != null and _app.career != null else null
		var p = world.players.get(_sheet_pid) if world != null else null
		if p != null:
			subtitle = p.short_name()
	_sheet_header(root, I18N.t("SHOUT AT PLAYERS"), subtitle)
	root.add_child(UI.label(I18N.t("CALL OUT TITLE"), 14, UI.TEXT, true))
	for opt in TeamTalk.options(I18N.lang):
		var oid: String = str(opt["id"])
		if oid == "none":
			continue
		var b := _sheet_btn(str(opt["label"]), Callable(self, "_sheet_apply_talk").bind(oid), false, 42)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		root.add_child(b)
		var hint := UI.wrapped_label(str(opt["hint"]), 11, UI.MUTED)
		root.add_child(hint)
	_sheet_notice_row(root)
	var foot := UI.hbox(8)
	root.add_child(foot)
	if _sheet_pid != "":
		foot.add_child(UI.small_button(I18N.tr2("BACK", "GERİ"), Callable(self, "_on_sheet_back")))
	foot.add_child(UI.spacer())
	foot.add_child(UI.small_button(I18N.t("CLOSE"), Callable(self, "_close_sheet")))


func _sheet_build_sub(root: VBoxContainer, world) -> void:
	var out_p = world.players.get(_sheet_pid) if world != null else null
	var out_name: String = out_p.short_name() if out_p != null else "?"
	_sheet_header(root, I18N.t("CHOOSE BENCH PLAYER"), "%s: #%d %s (%s)" % [I18N.tr2("OUT", "ÇIKAN"), int(out_p.squad_number) if out_p != null else 0, out_name, str(out_p.position) if out_p != null else ""])
	var used: int = _live_subs_used()
	if used >= _ht_max_subs:
		root.add_child(UI.wrapped_label("%s  (%d / %d)" % [I18N.t("NO SUBS LEFT"), used, _ht_max_subs], 13, UI.RED))
	var bench_now: Array = _bench_players()
	if bench_now.is_empty():
		root.add_child(UI.wrapped_label(I18N.t("NO BENCH"), 14, UI.MUTED))
	else:
		var sc := _ht_scroll()
		sc.custom_minimum_size = Vector2(0, 330)
		root.add_child(sc)
		var rows := UI.vbox(4)
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(rows)
		for pid in bench_now:
			var bp = world.players.get(pid) if world != null else null
			if bp == null:
				continue
			var gk_block: bool = out_p != null and str(out_p.position) == "GK" and str(bp.position) != "GK"
			var text := "#%d  %s  %s  ·  OVR %d" % [int(bp.squad_number), bp.short_name(), str(bp.position), int(bp.overall)]
			if used >= _ht_max_subs:
				text += "  ·  %s" % I18N.t("NO SUBS LEFT")
			elif gk_block:
				text += "  ·  GK"
			var b := Button.new()
			b.text = text
			b.focus_mode = Control.FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text = true
			b.custom_minimum_size = Vector2(0, 34)
			b.add_theme_font_size_override("font_size", 13)
			b.add_theme_font_override("font", UI.bold_font())
			b.add_theme_stylebox_override("normal", _ht_row_style(UI.SURFACE2, UI.OUTLINE))
			b.add_theme_stylebox_override("hover", _ht_row_style(UI.SURFACE3, _accent))
			b.add_theme_stylebox_override("pressed", _ht_row_style(Color("151920"), UI.OUTLINE))
			b.add_theme_color_override("font_color", UI.MUTED if gk_block else UI.TEXT)
			b.add_theme_color_override("font_hover_color", UI.TEXT)
			b.pressed.connect(Callable(self, "_sheet_apply_sub").bind(str(pid)))
			rows.add_child(b)
	_sheet_notice_row(root)
	var foot := UI.hbox(8)
	root.add_child(foot)
	foot.add_child(UI.small_button(I18N.tr2("BACK", "GERİ"), Callable(self, "_on_sheet_back")))
	foot.add_child(UI.spacer())
	foot.add_child(UI.small_button(I18N.t("CLOSE"), Callable(self, "_close_sheet")))


func _on_sheet_talk() -> void:
	if not _supports_live():
		return
	_sheet_mode = "talk"
	_sheet_notice = ""
	_refresh_sheet()


func _on_sheet_sub() -> void:
	if not _supports_live():
		return
	_sheet_mode = "sub"
	_sheet_notice = ""
	var world = _app.career.world if _app != null and _app.career != null else null
	var p = world.players.get(_sheet_pid) if world != null else null
	if p != null and _is_player_sent_off(_sheet_pid):
		_sheet_notice = I18N.tr2("Sent-off players cannot be substituted.", "Oyun dışı kalan oyuncu değiştirilemez.")
	_refresh_sheet()


func _on_sheet_back() -> void:
	_sheet_mode = "actions"
	_sheet_notice = ""
	_refresh_sheet()


func _sheet_apply_talk(talk_id: String) -> void:
	if not TeamTalk.TALKS.has(talk_id) or not _supports_live():
		return
	var minute: int = int(_match._minute) if _match != null else 0
	var ok: bool = _apply_live_change([{"kind": "talk", "minute": minute, "team_talk": talk_id}])
	if not ok:
		_sheet_notice = I18N.t("LIVE CHANGE FAILED")
		_refresh_sheet()
		return
	_close_sheet()
	_show_live_notice("%s · %s" % [I18N.t("LIVE CHANGE APPLIED"), TeamTalk.label_of(talk_id, I18N.lang)])


func _validate_live_sub(out_id: String, in_id: String) -> String:
	if out_id == "" or in_id == "":
		return I18N.tr2("That substitution is no longer available.", "Bu değişiklik artık kullanılamaz.")
	if _is_player_sent_off(out_id):
		return I18N.tr2("Sent-off players cannot be substituted.", "Oyun dışı kalan oyuncu değiştirilemez.")
	if not _current_user_lineup().has(out_id):
		return I18N.tr2("That player is no longer on the pitch.", "Bu oyuncu artık sahada değil.")
	if _live_subs_used() >= _ht_max_subs:
		return I18N.tr2("All %d substitutions have been used.", "Tüm oyuncu değişiklikleri kullanıldı.") % _ht_max_subs
	if not _bench_players().has(in_id):
		return I18N.tr2("That substitute is no longer available.", "Bu yedek oyuncu artık kullanılamaz.")
	var world = _app.career.world if _app != null and _app.career != null else null
	var out_p = world.players.get(out_id) if world != null else null
	var in_p = world.players.get(in_id) if world != null else null
	if out_p == null or in_p == null:
		return I18N.t("LIVE CHANGE FAILED")
	if str(out_p.position) == "GK" and str(in_p.position) != "GK":
		return I18N.tr2("A goalkeeper can only be replaced by another goalkeeper.", "Kalecinin yerine sadece kaleci girebilir.")
	return ""


func _sheet_apply_sub(in_id: String) -> void:
	if not _supports_live():
		return
	var out_id := _sheet_pid
	var err: String = _validate_live_sub(out_id, in_id)
	if err != "":
		_sheet_notice = err
		_refresh_sheet()
		return
	var minute: int = int(_match._minute) if _match != null else 0
	var ok: bool = _apply_live_change([{"kind": "sub", "minute": minute, "out": out_id, "in": in_id}])
	if not ok:
		_sheet_notice = I18N.t("LIVE CHANGE FAILED")
		_refresh_sheet()
		return
	var world = _app.career.world if _app != null and _app.career != null else null
	var out_p = world.players.get(out_id) if world != null else null
	var in_p = world.players.get(in_id) if world != null else null
	var on_name: String = in_p.short_name() if in_p != null else "?"
	var off_name: String = out_p.short_name() if out_p != null else "?"
	_close_sheet()
	_show_live_notice("%s · %s ▶ %s" % [I18N.t("LIVE CHANGE APPLIED"), off_name, on_name])


# ----------------------------------------------------------- tactics modal

func _tac_label(tkey: String) -> String:
	match tkey:
		"mentality":
			return I18N.t("MENTALITY")
		"pressing":
			return I18N.t("PRESSING")
		"tempo":
			return I18N.t("TEMPO")
		"width":
			return I18N.t("WIDTH")
		"passing_risk":
			return I18N.t("PASSING RISK")
	return tkey


func _tac_level_name(tkey: String, val: int) -> String:
	var table: Dictionary = TACTIC_LEVELS_TR if I18N.lang == "tr" else TACTIC_LEVELS_EN
	var arr: Array = table.get(tkey, ["1", "2", "3", "4", "5"])
	return str(arr[clampi(val, 1, 5) - 1])


func _ensure_tactics_modal() -> void:
	if _tactics_modal != null:
		return
	_tactics_modal = Control.new()
	_tactics_modal.name = "TacticsModal"
	_tactics_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tactics_modal.visible = false
	add_child(_tactics_modal)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.04, 0.66)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tactics_modal.add_child(backdrop)
	_tactics_holder = MarginContainer.new()
	_tactics_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tactics_holder.add_theme_constant_override("margin_left", 290)
	_tactics_holder.add_theme_constant_override("margin_right", 290)
	_tactics_holder.add_theme_constant_override("margin_top", 96)
	_tactics_holder.add_theme_constant_override("margin_bottom", 96)
	_tactics_modal.add_child(_tactics_holder)


func _open_tactics_modal() -> void:
	if not _supports_live():
		return
	if _ht_panel != null and _ht_panel.visible:
		return
	_close_sheet()
	_ensure_tactics_modal()
	if _live_formation == "":
		if _user_club != null:
			_live_formation = str(_user_club.formation)
		if _live_formation == "" or not ClubData.FORMATION_SLOTS.has(_live_formation):
			_live_formation = "4-3-3"
	_tac_formation = _live_formation
	_tac_tactics = _live_tactics.duplicate()
	for k in LIVE_TACTIC_KEYS:
		_tac_tactics[k] = clampi(int(_tac_tactics.get(k, 3)), 1, 5)
	_tac_notice = ""
	_freeze_for_overlay("tactics")
	_refresh_tactics_modal()
	_tactics_modal.visible = true


func _close_tactics_modal() -> void:
	if _tactics_modal != null:
		_tactics_modal.visible = false
	_tac_notice = ""
	_unfreeze_overlay("tactics")


func _refresh_tactics_modal() -> void:
	if _tactics_holder == null:
		return
	for c in _tactics_holder.get_children():
		_tactics_holder.remove_child(c)
		c.queue_free()
	var card := _styled_panel(Color(0.06, 0.08, 0.10, 0.98), 12, 20, 16, UI.OUTLINE)
	_tactics_holder.add_child(card)
	var root := UI.vbox(9)
	card.add_child(root)
	var head := UI.hbox(10)
	root.add_child(head)
	head.add_child(UI.label(I18N.t("CHANGE TACTICS"), 22, UI.GOLD, true))
	head.add_child(UI.spacer())
	head.add_child(UI.small_button(I18N.t("CLOSE"), Callable(self, "_close_tactics_modal")))
	root.add_child(UI.wrapped_label(I18N.tr2("Changes take effect from the current minute and re-simulate the rest of this half. Your club defaults stay untouched.", "Değişiklikler bu dakikadan itibaren geçerli olur ve bu yarının kalanını yeniden simüle eder. Kulüp varsayılanlarınız değişmez."), 12, UI.MUTED))
	root.add_child(UI.divider())
	var frow := UI.hbox(8)
	root.add_child(frow)
	var flbl := UI.label(I18N.t("FORMATION"), 14, UI.TEXT, true)
	flbl.custom_minimum_size = Vector2(120, 0)
	frow.add_child(flbl)
	frow.add_child(_ht_small_btn("‹", Callable(self, "_on_tac_formation").bind(-1), 36))
	var form_val := UI.label(_tac_formation, 17, UI.GOLD, true)
	form_val.custom_minimum_size = Vector2(86, 0)
	form_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frow.add_child(form_val)
	frow.add_child(_ht_small_btn("›", Callable(self, "_on_tac_formation").bind(1), 36))
	root.add_child(UI.divider())
	for tkey in LIVE_TACTIC_KEYS:
		var tval: int = clampi(int(_tac_tactics.get(tkey, 3)), 1, 5)
		var trow := UI.hbox(8)
		root.add_child(trow)
		var name_lbl := UI.label(_tac_label(tkey), 13, UI.TEXT, true)
		name_lbl.custom_minimum_size = Vector2(120, 0)
		trow.add_child(name_lbl)
		trow.add_child(_ht_small_btn("−", Callable(self, "_on_tac_tactic").bind(tkey, -1), 34))
		var val_lbl := UI.label("%d · %s" % [tval, _tac_level_name(tkey, tval)], 13, UI.GOLD, true)
		val_lbl.custom_minimum_size = Vector2(172, 0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		trow.add_child(val_lbl)
		trow.add_child(_ht_small_btn("+", Callable(self, "_on_tac_tactic").bind(tkey, 1), 34))
	if _tac_notice != "":
		root.add_child(UI.wrapped_label(_tac_notice, 12, UI.RED))
	root.add_child(UI.spacer())
	var foot := UI.hbox(10)
	root.add_child(foot)
	foot.add_child(UI.label(I18N.tr2("Applies to this match only.", "Sadece bu maç için geçerlidir."), 12, UI.MUTED))
	foot.add_child(UI.spacer())
	foot.add_child(_sheet_btn(I18N.t("CANCEL"), Callable(self, "_close_tactics_modal"), false, 40))
	var apply_btn := _sheet_btn(I18N.t("APPLY"), Callable(self, "_on_tac_apply"), true, 40)
	apply_btn.custom_minimum_size = Vector2(132, 40)
	apply_btn.disabled = _live_busy
	foot.add_child(apply_btn)


func _on_tac_formation(step: int) -> void:
	if _live_busy:
		return
	var forms: Array = ClubData.FORMATION_SLOTS.keys()
	var idx: int = forms.find(_tac_formation)
	if idx < 0:
		idx = 0
	idx = posmod(idx + step, forms.size())
	_tac_formation = str(forms[idx])
	_tac_notice = ""
	_refresh_tactics_modal()


func _on_tac_tactic(tkey: String, step: int) -> void:
	if _live_busy:
		return
	_tac_tactics[tkey] = clampi(int(_tac_tactics.get(tkey, 3)) + step, 1, 5)
	_tac_notice = ""
	_refresh_tactics_modal()


func _on_tac_apply() -> void:
	if _live_busy or not _supports_live():
		return
	var minute: int = int(_match._minute) if _match != null else 0
	var changes: Array = []
	if _tac_formation != _live_formation:
		changes.append({"kind": "formation", "minute": minute, "formation": _tac_formation})
	var same_tac: bool = true
	for k in LIVE_TACTIC_KEYS:
		if int(_tac_tactics.get(k, 3)) != int(_live_tactics.get(k, 3)):
			same_tac = false
			break
	if not same_tac:
		changes.append({"kind": "tactics", "minute": minute, "tactics": _tac_tactics.duplicate()})
	if changes.is_empty():
		_close_tactics_modal()
		return
	var pending_form := _tac_formation
	var pending_tac := _tac_tactics.duplicate()
	var ok: bool = _apply_live_change(changes)
	if not ok:
		_tac_notice = I18N.t("LIVE CHANGE FAILED")
		_refresh_tactics_modal()
		return
	if not same_tac:
		_live_formation = pending_form
		_live_tactics = pending_tac
	else:
		_live_formation = pending_form
	_close_tactics_modal()
	_show_live_notice("%s · %s" % [I18N.t("LIVE CHANGE APPLIED"), I18N.t("CHANGE TACTICS")])
# ---------------------------------------------------------------- half time

func _on_match_halted() -> void:
	## The view stopped at 45': show the half-time decisions panel.
	if _second_half_started or _ht_busy or _match_finished:
		return
	_close_sheet()
	_close_tactics_modal()
	_xi_ht_stamina = (_result.get("stamina", {}) as Dictionary).duplicate()
	if _xi_ht_stamina.is_empty() and _result.has("halftime"):
		_xi_ht_stamina = (_result["halftime"].get("stamina", {}) as Dictionary).duplicate()
	if _ht_panel == null:
		_build_halftime_panel()
	else:
		# Re-opening a built panel: clear stale notice from previous interactions.
		_ht_notice = ""
		_refresh_halftime()
	_ht_panel.visible = true
	_update_live_controls()
	_sync_status_badge()
	if _skip_btn != null:
		_skip_btn.visible = false


func _build_halftime_panel() -> void:
	var ht: Dictionary = _result.get("halftime", {})
	_ht_side = str(ht.get("user_side", "home"))
	_ht_lineup = ht.get("lineup", []).duplicate()
	_ht_bench = ht.get("bench", []).duplicate()
	_ht_subs_used = int(ht.get("subs_used", 0))
	_ht_max_subs = int(ht.get("max_subs", 5))
	_ht_ratings = ht.get("ratings", {})
	_ht_sent_off = ht.get("sent_off", []).duplicate()
	_ht_injured = ht.get("injured", []).duplicate()
	_ht_notice = ""
	_ht_talk_id = "none"
	_ht_subs = []
	_ht_sel_out = ""
	_ht_sel_in = ""
	_ht_busy = false
	var user_club = _app.career.current_club() if _app != null and _app.career != null else null
	if user_club == null:
		user_club = _user_club
	_ht_formation = _live_formation if _live_formation != "" else (str(user_club.formation) if user_club != null else "4-3-3")
	if not ClubData.FORMATION_SLOTS.has(_ht_formation):
		_ht_formation = "4-3-3"
	if not _live_tactics.is_empty():
		_ht_tactics = _live_tactics.duplicate()
	elif user_club != null:
		_ht_tactics = user_club.tactics.duplicate()
	else:
		_ht_tactics = {}
		for k in LIVE_TACTIC_KEYS:
			_ht_tactics[k] = 3
	_ht_panel = Control.new()
	_ht_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ht_panel.visible = false
	add_child(_ht_panel)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.04, 0.86)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ht_panel.add_child(backdrop)
	_ht_holder = MarginContainer.new()
	_ht_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ht_holder.add_theme_constant_override("margin_left", 40)
	_ht_holder.add_theme_constant_override("margin_right", 40)
	_ht_holder.add_theme_constant_override("margin_top", 26)
	_ht_holder.add_theme_constant_override("margin_bottom", 26)
	_ht_panel.add_child(_ht_holder)
	_refresh_halftime()


func _refresh_halftime() -> void:
	for c in _ht_holder.get_children():
		_ht_holder.remove_child(c)
		c.queue_free()
	var world = _app.career.world if _app != null and _app.career != null else null
	var card := UI.panel(Color(0.06, 0.08, 0.10, 0.98), 14, 18, UI.OUTLINE)
	_ht_holder.add_child(card)
	var root := UI.vbox(8)
	card.add_child(root)
	var hg: int = int(_result.get("home_goals", 0))
	var ag: int = int(_result.get("away_goals", 0))
	var st: Dictionary = _result.get("stats", {})
	var hs: Dictionary = st.get("home", {})
	var as_: Dictionary = st.get("away", {})
	var head := UI.hbox(14)
	root.add_child(head)
	head.add_child(UI.label(I18N.t("HALF TIME"), 26, UI.GOLD, true))
	head.add_child(UI.label("%s  %d - %d  %s" % [str(_result.get("home_name", "Home")), hg, ag, str(_result.get("away_name", "Away"))], 21, UI.TEXT, true))
	head.add_child(UI.spacer())
	head.add_child(UI.label(I18N.tr2("Assistant auto-subs: %s", "Yardımcı otomatik değişiklik: %s") % (I18N.tr2("ON", "AÇIK") if bool(_result.get("auto_subs", true)) else I18N.tr2("OFF", "KAPALI")), 13, UI.MUTED, true))
	if not st.is_empty():
		root.add_child(UI.wrapped_label(I18N.tr2("First half: possession %d%% - %d%%  ·  shots %d - %d  ·  on target %d - %d  ·  xG %.2f - %.2f. Pick a team talk and up to %d substitutions, then start the second half.", "İlk yarı: topa sahiplik %%%d - %%%d  ·  şut %d - %d  ·  isabetli %d - %d  ·  xG %.2f - %.2f. Bir takım konuşması ve en fazla %d değişiklik seçip ikinci yarıyı başlatın.") % [
			int(hs.get("possession", 50)), int(as_.get("possession", 50)), int(hs.get("shots", 0)), int(as_.get("shots", 0)),
			int(hs.get("on_target", 0)), int(as_.get("on_target", 0)), float(hs.get("xg", 0.0)), float(as_.get("xg", 0.0)), _ht_max_subs - _ht_subs_used], 13, UI.MUTED))
	if not _ht_sent_off.is_empty():
		var names: Array = []
		for pid in _ht_sent_off:
			var rp = world.players.get(str(pid)) if world != null else null
			names.append(rp.short_name() if rp != null else str(pid))
		root.add_child(UI.wrapped_label(I18N.tr2("RED CARD — %s sent off. They cannot play or be substituted in the second half; your team plays with %d men.", "KIRMIZI KART — %s oyundan atıldı. İkinci yarıda oynayamaz veya değiştirilemez; takımınız %d kişi oynar.") % [", ".join(names), maxi(0, 11 - _ht_sent_off.size())], 13, UI.RED))
	if not _ht_injured.is_empty():
		var inames: Array = []
		for pid in _ht_injured:
			var ip = world.players.get(str(pid)) if world != null else null
			inames.append(ip.short_name() if ip != null else str(pid))
		root.add_child(UI.wrapped_label(I18N.tr2("INJURY — %s cannot continue. Substitute them or they will not play the second half.", "SAKATLIK — %s devam edemiyor. Değiştirin ya da ikinci yarıda oynamayacak.") % ", ".join(inames), 13, UI.GOLD))

	var body := UI.hbox(22)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	# ---- left: team talk
	var left := UI.vbox(6)
	left.custom_minimum_size = Vector2(410, 0)
	body.add_child(left)
	left.add_child(UI.label(I18N.t("TEAM TALK"), 12, UI.MUTED, true))
	for opt in TeamTalk.options(I18N.lang):
		var oid: String = str(opt["id"])
		var selected: bool = oid == _ht_talk_id
		var btn := UI.button(("● " if selected else "○ ") + str(opt["label"]), Callable(self, "_on_ht_talk").bind(oid), selected, 38)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 15)
		btn.tooltip_text = str(opt["hint"])
		left.add_child(btn)
	var lead: bool = (hg > ag) if _ht_side == "home" else (ag > hg)
	var eff: Dictionary = TeamTalk.effect(_ht_talk_id, lead, (hg - ag) if _ht_side == "home" else (ag - hg))
	var eff_panel := UI.panel(UI.SURFACE2, 10, 10, UI.OUTLINE)
	left.add_child(eff_panel)
	var ev := UI.vbox(3)
	eff_panel.add_child(ev)
	var eff_note: String = str(eff.get("note_tr", eff["note"])) if I18N.lang == "tr" else str(eff["note"])
	var eff_sum: String = str(eff.get("summary_tr", eff["summary"])) if I18N.lang == "tr" else str(eff["summary"])
	ev.add_child(UI.wrapped_label(eff_note, 13, UI.TEXT))
	ev.add_child(UI.wrapped_label(eff_sum, 12, UI.GOLD))

	# ---- left: formation and the three instructions the engine reads
	left.add_child(UI.label(I18N.tr2("SHAPE & TACTICS FOR THE SECOND HALF", "İKİNCİ YARI DİZİLİŞ & TAKTİK"), 12, UI.MUTED, true))
	var form_row := UI.hbox(6)
	left.add_child(form_row)
	var form_lbl := UI.label(I18N.tr2("Formation", "Diziliş"), 13, UI.TEXT, true)
	form_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_row.add_child(form_lbl)
	var prev_f := _ht_small_btn("‹", Callable(self, "_on_ht_formation").bind(-1), 34)
	form_row.add_child(prev_f)
	_ht_formation_lbl = UI.label(_ht_formation, 15, UI.GOLD, true)
	_ht_formation_lbl.custom_minimum_size = Vector2(82, 0)
	_ht_formation_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	form_row.add_child(_ht_formation_lbl)
	var next_f := _ht_small_btn("›", Callable(self, "_on_ht_formation").bind(1), 34)
	form_row.add_child(next_f)
	var tactic_defs := [
		["mentality", I18N.t("MENTALITY"), ["Very defensive", "Defensive", "Balanced", "Attacking", "Very attacking"] if I18N.lang != "tr" else ["Çok defansif", "Defansif", "Dengeli", "Hücumcu", "Çok hücumcu"]],
		["pressing", I18N.t("PRESSING"), ["Very low", "Low", "Standard", "High", "Very high"] if I18N.lang != "tr" else ["Çok düşük", "Düşük", "Standart", "Yüksek", "Çok yüksek"]],
		["passing_risk", I18N.t("PASSING RISK"), ["Very safe", "Safe", "Standard", "Risky", "Very risky"] if I18N.lang != "tr" else ["Çok güvenli", "Güvenli", "Standart", "Riskli", "Çok riskli"]],
	]
	for d in tactic_defs:
		var tkey: String = str(d[0])
		var tlabels: Array = d[2]
		var tval: int = clampi(int(_ht_tactics.get(tkey, 3)), 1, 5)
		_ht_tactics[tkey] = tval
		var trow := UI.hbox(6)
		left.add_child(trow)
		var tl := UI.label(str(d[1]), 13, UI.TEXT, true)
		tl.custom_minimum_size = Vector2(96, 0)
		trow.add_child(tl)
		var tv := UI.label(str(tlabels[tval - 1]), 13, UI.GOLD, true)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.clip_text = true
		trow.add_child(tv)
		trow.add_child(_ht_small_btn("−", Callable(self, "_on_ht_tactic").bind(tkey, -1), 34))
		trow.add_child(_ht_small_btn("+", Callable(self, "_on_ht_tactic").bind(tkey, 1), 34))

	# ---- right: substitutions
	var right := UI.vbox(5)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var used_total: int = _ht_subs_used + _ht_subs.size()
	var sub_head := UI.hbox(10)
	right.add_child(sub_head)
	sub_head.add_child(UI.label(I18N.tr2("SUBSTITUTIONS  %d / %d", "DEĞİŞİKLİKLER  %d / %d") % [used_total, _ht_max_subs], 12, UI.MUTED, true))
	sub_head.add_child(UI.spacer())
	sub_head.add_child(UI.label(I18N.tr2("Tap a player to take off, then a substitute to bring on", "Çıkacak oyuncuya, sonra girecek oyuncuya dokunun"), 11, UI.MUTED))
	var lists := UI.hbox(14)
	lists.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(lists)
	# Each column keeps its heading fixed and scrolls through long squads.
	var col_on := UI.vbox(3)
	col_on.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_on.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lists.add_child(col_on)
	col_on.add_child(UI.label(I18N.tr2("ON PITCH — player to take off", "SAHADA — çıkacak oyuncu"), 11, UI.MUTED, true))
	var on_scroll := _ht_scroll()
	col_on.add_child(on_scroll)
	var on_rows := UI.vbox(2)
	on_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	on_scroll.add_child(on_rows)
	for pid in _ht_lineup:
		on_rows.add_child(_ht_player_row(str(pid), true))
	var col_bench := UI.vbox(3)
	col_bench.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_bench.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lists.add_child(col_bench)
	col_bench.add_child(UI.label(I18N.tr2("BENCH — substitute to bring on", "YEDEK — girecek oyuncu"), 11, UI.MUTED, true))
	var bench_scroll := _ht_scroll()
	col_bench.add_child(bench_scroll)
	var bench_rows := UI.vbox(2)
	bench_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bench_scroll.add_child(bench_rows)
	if _ht_bench.is_empty():
		bench_rows.add_child(UI.label(I18N.tr2("No available substitutes.", "Uygun yedek oyuncu yok."), 13, UI.MUTED))
	for pid in _ht_bench:
		bench_rows.add_child(_ht_player_row(str(pid), false))
	if not _ht_subs.is_empty():
		var lines: Array = []
		for sb in _ht_subs:
			var op = world.players.get(str(sb["out"])) if world != null else null
			var ip = world.players.get(str(sb["in"])) if world != null else null
			lines.append("%s for %s" % [ip.short_name() if ip != null else "?", op.short_name() if op != null else "?"])
		right.add_child(UI.wrapped_label(I18N.tr2("Ready at the restart: ", "İkinci yarı başlarken hazır: ") + "  ·  ".join(lines), 12, UI.GOLD))
	var ctl := UI.hbox(10)
	right.add_child(ctl)
	var notice_text: String = _ht_notice
	if notice_text == "":
		notice_text = I18N.tr2("Select a player to take off and a substitute to bring on.", "Çıkacak oyuncuyu ve yerine girecek oyuncuyu seçin.") if _ht_bench.size() > 0 else I18N.tr2("No substitutes are available.", "Uygun yedek oyuncu yok.")
	_ht_status_lbl = UI.wrapped_label(notice_text, 13, UI.GOLD if _ht_notice != "" else UI.MUTED)
	_ht_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctl.add_child(_ht_status_lbl)
	var undo_btn := UI.small_button(I18N.tr2("UNDO SUB", "DEĞİŞİKLİĞİ GERİ AL"), Callable(self, "_on_ht_undo_sub"))
	undo_btn.disabled = _ht_subs.is_empty() or _ht_busy
	ctl.add_child(undo_btn)
	var can_sub: bool = _ht_sel_out != "" and _ht_sel_in != "" and used_total < _ht_max_subs
	var make_btn := UI.button(I18N.tr2("MAKE SUB", "DEĞİŞİKLİK YAP"), Callable(self, "_on_ht_make_sub"), false, 38)
	make_btn.disabled = not can_sub or _ht_busy
	ctl.add_child(make_btn)

	var foot := UI.hbox(12)
	root.add_child(foot)
	foot.add_child(UI.label(I18N.tr2("The second half kicks off from 45' with your talk and substitutions applied.", "İkinci yarı 45'ten konuşmanız ve değişiklikleriniz uygulanmış olarak başlar."), 13, UI.MUTED))
	foot.add_child(UI.spacer())
	var start_btn := UI.button(I18N.t("SECOND HALF") if _ht_busy else I18N.t("START SECOND HALF"), Callable(self, "_on_start_second_half"), true, 46)
	start_btn.custom_minimum_size = Vector2(240, 46)
	start_btn.disabled = _ht_busy
	foot.add_child(start_btn)
	_ht_start_btn = start_btn


func _ht_scroll() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	return sc


func _ht_row_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


func _ht_player_row(pid: String, on_pitch: bool) -> Button:
	var world = _app.career.world if _app != null and _app.career != null else null
	var p = world.players.get(pid) if world != null else null
	if p == null:
		var blank := Button.new()
		blank.custom_minimum_size = Vector2(0, 28)
		blank.text = "?"
		return blank
	var selected: bool = (_ht_sel_out == pid) if on_pitch else (_ht_sel_in == pid)
	var pos: String = str(p.position)
	var ovr: int = int(p.overall)
	var info := ""
	var sent_off: bool = on_pitch and _ht_sent_off.has(pid)
	var injured: bool = on_pitch and _ht_injured.has(pid)
	if on_pitch:
		if sent_off:
			info = I18N.tr2("SENT OFF  ·  OVR %d", "ATILDI  ·  GÜÇ %d") % ovr
		elif injured:
			info = I18N.tr2("INJURED  ·  OVR %d", "SAKAT  ·  GÜÇ %d") % ovr
		elif _ht_ratings.has(pid):
			info = "%.1f  ·  OVR %d" % [float(_ht_ratings[pid]), ovr]
		else:
			info = I18N.tr2("on at HT  ·  OVR %d", "devre arası girdi  ·  GÜÇ %d") % ovr
	else:
		info = I18N.tr2("OVR %d  ·  fit %d%%", "GÜÇ %d  ·  kondisyon %%%d") % [ovr, int(p.fitness)]
	var text := "%s#%d  %s  %s   %s" % ["▶ " if selected else "", int(p.squad_number), p.short_name(), pos, info]
	var cb := (Callable(self, "_on_ht_select_out") if on_pitch else Callable(self, "_on_ht_select_in")).bind(pid)
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.custom_minimum_size = Vector2(0, 28)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_font_override("font", UI.bold_font())
	if injured:
		b.add_theme_stylebox_override("normal", _ht_row_style(Color("241F14"), Color("6A5A23")))
		b.add_theme_color_override("font_color", UI.GOLD)
	if sent_off:
		b.disabled = true
		b.add_theme_stylebox_override("disabled", _ht_row_style(Color("241417"), Color("5A2328")))
		b.add_theme_color_override("font_disabled_color", UI.RED)
		return b
	if selected:
		b.add_theme_stylebox_override("normal", _ht_row_style(UI.GOLD, UI.GOLD))
		b.add_theme_stylebox_override("hover", _ht_row_style(Color("E3C35A"), Color("E3C35A")))
		b.add_theme_stylebox_override("pressed", _ht_row_style(Color("B8962E"), Color("B8962E")))
		b.add_theme_color_override("font_color", UI.BG)
		b.add_theme_color_override("font_hover_color", UI.BG)
		b.add_theme_color_override("font_pressed_color", UI.BG)
	else:
		b.add_theme_stylebox_override("normal", _ht_row_style(UI.SURFACE2, UI.OUTLINE))
		b.add_theme_stylebox_override("hover", _ht_row_style(UI.SURFACE3, UI.OUTLINE))
		b.add_theme_stylebox_override("pressed", _ht_row_style(Color("151920"), UI.OUTLINE))
		b.add_theme_color_override("font_color", UI.TEXT)
		b.add_theme_color_override("font_hover_color", UI.TEXT)
		b.add_theme_color_override("font_pressed_color", UI.MUTED)
	b.pressed.connect(cb)
	return b


func _ht_small_btn(text: String, cb: Callable, width: int = 34) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(width, 30)
	b.add_theme_font_override("font", UI.bold_font())
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("normal", _ht_row_style(UI.SURFACE2, UI.OUTLINE))
	b.add_theme_stylebox_override("hover", _ht_row_style(UI.SURFACE3, UI.OUTLINE))
	b.add_theme_stylebox_override("pressed", _ht_row_style(Color("151920"), UI.OUTLINE))
	b.add_theme_stylebox_override("disabled", _ht_row_style(UI.SURFACE, Color("262C36")))
	b.add_theme_color_override("font_color", UI.TEXT)
	b.add_theme_color_override("font_hover_color", UI.TEXT)
	b.add_theme_color_override("font_pressed_color", UI.MUTED)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _on_ht_formation(step: int) -> void:
	if _ht_busy:
		return
	var forms: Array = ClubData.FORMATION_SLOTS.keys()
	var idx: int = forms.find(_ht_formation)
	if idx < 0:
		idx = 0
	idx = posmod(idx + step, forms.size())
	_ht_formation = str(forms[idx])
	_ht_notice = ""
	_refresh_halftime()


func _on_ht_tactic(key: String, step: int) -> void:
	if _ht_busy:
		return
	_ht_tactics[key] = clampi(int(_ht_tactics.get(key, 3)) + step, 1, 5)
	_ht_notice = ""
	_refresh_halftime()


func _on_ht_talk(talk_id: String) -> void:
	if _ht_busy:
		return
	_ht_talk_id = talk_id if TeamTalk.TALKS.has(talk_id) else "none"
	_ht_notice = ""
	_refresh_halftime()


func _on_ht_select_out(pid: String) -> void:
	if _ht_busy or _ht_sent_off.has(pid):
		_ht_notice = I18N.tr2("Sent-off players cannot be substituted.", "Atılan oyuncular değiştirilemez.")
		_refresh_halftime()
		return
	_ht_sel_out = "" if _ht_sel_out == pid else pid
	_ht_notice = ""
	_refresh_halftime()


func _on_ht_select_in(pid: String) -> void:
	if _ht_busy:
		return
	_ht_sel_in = "" if _ht_sel_in == pid else pid
	_ht_notice = ""
	_refresh_halftime()


func _on_ht_make_sub() -> void:
	if _ht_busy or _ht_sel_out == "" or _ht_sel_in == "":
		return
	var world = _app.career.world if _app != null and _app.career != null else null
	if world == null:
		_ht_notice = I18N.tr2("That substitution is no longer available.", "Bu değişiklik artık geçerli değil.")
		_refresh_halftime()
		return
	var used_total: int = _ht_subs_used + _ht_subs.size()
	if used_total >= _ht_max_subs:
		_ht_notice = I18N.tr2("All %d substitutions have been used.", "Tüm %d oyuncu değişikliği kullanıldı.") % _ht_max_subs
		_refresh_halftime()
		return
	var idx: int = _ht_lineup.find(_ht_sel_out)
	var bench_idx: int = _ht_bench.find(_ht_sel_in)
	if _ht_sent_off.has(_ht_sel_out):
		_ht_notice = I18N.tr2("Sent-off players cannot be substituted.", "Kırmızı kart gören oyuncular oyuna alınamaz.")
		_ht_sel_out = ""
		_ht_sel_in = ""
		_refresh_halftime()
		return
	if idx < 0 or bench_idx < 0:
		_ht_notice = I18N.tr2("That substitution is no longer available.", "Bu değişiklik artık geçerli değil.")
		_ht_sel_out = ""
		_ht_sel_in = ""
		_refresh_halftime()
		return
	var out_p = world.players.get(_ht_sel_out) if world != null else null
	var in_p = world.players.get(_ht_sel_in) if world != null else null
	if out_p == null or in_p == null:
		return
	if str(out_p.position) == "GK" and str(in_p.position) != "GK":
		_ht_notice = I18N.tr2("A goalkeeper can only be replaced by another goalkeeper.", "Kalecinin yerine sadece kaleci girebilir.")
		_refresh_halftime()
		return
	var out_id: String = _ht_sel_out
	var in_id: String = _ht_sel_in
	_ht_subs.append({"out": out_id, "in": in_id, "idx": idx})
	_ht_lineup[idx] = in_id
	_ht_bench.remove_at(bench_idx)
	_ht_sel_out = ""
	_ht_sel_in = ""
	_ht_notice = I18N.tr2("%s will come on for %s at the restart.", "%s ikinci yarıda %s yerine girecek.") % [in_p.short_name(), out_p.short_name()]
	_refresh_halftime()


func _on_ht_undo_sub() -> void:
	if _ht_busy or _ht_subs.is_empty():
		return
	var last: Dictionary = _ht_subs.pop_back()
	var idx: int = int(last.get("idx", -1))
	var out_id: String = str(last["out"])
	var in_id: String = str(last["in"])
	if idx >= 0 and idx < _ht_lineup.size():
		_ht_lineup[idx] = out_id
	_ht_bench.append(in_id)
	_ht_sel_out = ""
	_ht_sel_in = ""
	_ht_notice = I18N.tr2("Last substitution removed.", "Son değişiklik geri alındı.")
	_refresh_halftime()


func _on_start_second_half() -> void:
	if _second_half_started or _ht_busy:
		return
	if _app == null or not _app.has_method("start_second_half"):
		_ht_notice = I18N.tr2("Could not start the second half.", "İkinci yarı başlatılamadı.")
		_refresh_halftime()
		return
	_ht_busy = true
	_ht_notice = ""
	if _ht_start_btn != null:
		_ht_start_btn.disabled = true
	if _ht_status_lbl != null:
		_ht_status_lbl.text = I18N.tr2("SECOND HALF...", "İKİNCİ YARI...")
	await get_tree().process_frame
	if not is_inside_tree() or _match_finished or _second_half_started:
		_ht_busy = false
		return
	var subs: Array = []
	for sb in _ht_subs:
		subs.append({"out": str(sb["out"]), "in": str(sb["in"])})
	var full: Dictionary = _app.start_second_half({
		"team_talk": _ht_talk_id, "ht_subs": subs,
		"formation2": _ht_formation, "tactics2": _ht_tactics.duplicate(),
	})
	if full.is_empty():
		_ht_busy = false
		_ht_notice = I18N.tr2("Could not start the second half.", "İkinci yarı başlatılamadı.")
		_refresh_halftime()
		return
	# Snapshot first-half stamina before replacing the payload.
	_xi_ht_stamina = (_result.get("stamina", {}) as Dictionary).duplicate()
	if _xi_ht_stamina.is_empty() and _result.has("halftime"):
		_xi_ht_stamina = (_result["halftime"].get("stamina", {}) as Dictionary).duplicate()
	_second_half_started = true
	_finalized = false
	_ht_busy = false
	_ht_notice = ""
	_result = full
	_live_formation = _ht_formation
	_live_tactics = _ht_tactics.duplicate()
	if _ht_panel != null:
		_ht_panel.visible = false
	# Ensure play resumes even if user paused before halftime.
	if _speed_mult <= 0.01:
		_speed_mult = _resume_speed if _resume_speed > 0.01 else 1.0
		if _pause_btn != null:
			_pause_btn.text = I18N.t("PAUSE")
		if _speed_btn != null:
			_speed_btn.text = "%s %sx" % [I18N.t("SPEED"), _speed_label(_speed_mult)]
	if _match != null and _match.has_method("resume_with"):
		_match.resume_with(full)
		if _match.has_method("set_speed"):
			_match.set_speed(_speed_mult)
	if _skip_btn != null:
		_skip_btn.visible = true
	_refresh_xi_strip()
	_update_live_controls()
	_sync_status_badge()

func _exit_tree() -> void:
	_stop_audio()


func _on_finished() -> void:
	if _match_finished:
		return
	_match_finished = true
	_ht_busy = false
	_live_busy = false
	_close_sheet()
	_close_tactics_modal()
	if _ht_panel != null:
		_ht_panel.visible = false
	if _ambience != null:
		_ambience.stop()
	if _chant != null:
		_chant.stop()
	if _rain != null:
		_rain.stop()
	if _second_half_started and not _finalized and _app != null:
		_finalized = true
		if _app.has_method("finalize_match"):
			_app.finalize_match()
	if _skip_btn != null:
		_skip_btn.visible = false
	if _continue_btn != null:
		_continue_btn.visible = true
	_goal_banner_time = 0.0
	if _goal_banner != null:
		_goal_banner.modulate.a = 0.0
		_goal_banner.visible = false
	if _xi_panel != null:
		_xi_panel.visible = false
	_sync_status_badge()
	_update_live_controls()
	var has_ratings: bool = not _result.get("player_ratings", []).is_empty()
	if _ratings_btn != null:
		_ratings_btn.visible = has_ratings
	var st: Dictionary = _result.get("stats", {})
	if not st.is_empty():
		_stats_lbl.visible = true
		var hs: Dictionary = st["home"]
		var as_: Dictionary = st["away"]
		var stats_text := ""
		if I18N.lang == "tr":
			stats_text = "Topla oynama %d%% - %d%%   ·   Şut %d - %d   ·   İsabetli şut %d - %d   ·   xG %.2f - %.2f   ·   Korner %d - %d   ·   Faul %d - %d" % [
				int(hs["possession"]), int(as_["possession"]), int(hs["shots"]), int(as_["shots"]),
				int(hs["on_target"]), int(as_["on_target"]), float(hs["xg"]), float(as_["xg"]),
				int(hs["corners"]), int(as_["corners"]), int(hs.get("fouls", 0)), int(as_.get("fouls", 0))]
		else:
			stats_text = "Possession %d%% - %d%%   ·   Shots %d - %d   ·   On target %d - %d   ·   xG %.2f - %.2f   ·   Corners %d - %d   ·   Fouls %d - %d" % [
				int(hs.get("possession", 50)), int(as_["possession"]), int(hs["shots"]), int(as_["shots"]),
				int(hs["on_target"]), int(as_["on_target"]), float(hs["xg"]), float(as_["xg"]),
				int(hs["corners"]), int(as_["corners"]), int(hs.get("fouls", 0)), int(as_.get("fouls", 0))]
		if has_ratings:
			var motm_id := str(_result.get("motm", ""))
			var motm_name := ""
			var motm_rating := 0.0
			for pr in _result["player_ratings"]:
				if str(pr["id"]) == motm_id:
					motm_name = str(pr["name"])
					motm_rating = float(pr["rating"])
					break
			if motm_name != "":
				if I18N.lang == "tr":
					stats_text += "   ·   Maçın adamı: %s (%.1f)" % [motm_name, motm_rating]
				else:
					stats_text += "   ·   MOTM: %s (%.1f)" % [motm_name, motm_rating]
		var kind := str(_result.get("match_kind", ""))
		if kind == "cup" and int(_result.get("home_goals", 0)) == int(_result.get("away_goals", 0)):
			stats_text += "\n" + I18N.tr2("Cup tie level after 90 minutes. Penalties will decide the winner.", "90 dakika sonunda eşitlik. Kazanan penaltılarla belirlenecek.")
		_stats_lbl.text = stats_text
	_build_ft_panel()


func _team_name_for(team: String) -> String:
	return str(_result.get("home_name" if team == "home" else "away_name", "Home" if team == "home" else "Away"))


func _assessment_text() -> String:
	var hg: int = int(_result.get("home_goals", 0))
	var ag: int = int(_result.get("away_goals", 0))
	var is_home: bool = _user_side == "home"
	var ours: int = hg if is_home else ag
	var theirs: int = ag if is_home else hg
	var st: Dictionary = _result.get("stats", {})
	var us: Dictionary = st.get(_user_side, {})
	var them: Dictionary = st.get("away" if is_home else "home", {})
	var xg_us: float = float(us.get("xg", 0.0))
	var xg_them: float = float(them.get("xg", 0.0))
	var lines: Array = []
	if ours > theirs:
		if theirs == 0:
			lines.append(I18N.tr2("A controlled win with a clean sheet: the shape held and the chances were taken.", "Kale kapalı bir galibiyet: düzen korundu ve fırsatlar değerlendirildi."))
		else:
			lines.append(I18N.tr2("A winning performance: the team edged the key moments and managed the game well.", "Kazanan bir performans: takım kritik anlarda öne geçti ve oyunu iyi yönetti."))
	elif ours == theirs:
		if xg_us > xg_them + 0.6:
			lines.append(I18N.tr2("A draw that felt like two dropped points: more chances created than the opponent.", "İki puan kaybı gibi hissettiren beraberlik: rakibinden daha fazla fırsat üretildi."))
		elif xg_them > xg_us + 0.6:
			lines.append(I18N.tr2("A point earned under pressure: the opponent created the better chances.", "Baskı altında kazanılan bir puan: daha iyi fırsatlar rakibindeydi."))
		else:
			lines.append(I18N.tr2("An even draw: both sides had spells but neither found the decisive finish.", "Dengeli bir beraberlik: iki taraf da üstünlük kurdu ama belirleyici vuruş gelmedi."))
	else:
		if xg_us >= xg_them - 0.2:
			lines.append(I18N.tr2("A narrow defeat on the balance of play: the chances were there but the finishing was not.", "Oyun dengesinde dar bir yenilgi: fırsatlar vardı ama bitiricilik yoktu."))
		else:
			lines.append(I18N.tr2("A difficult afternoon: the opponent controlled the better chances and punished the gaps.", "Zor bir gün: rakip daha iyi fırsatları kontrol etti ve boşlukları cezalandırdı."))
	lines.append(I18N.tr2("xG %.2f - %.2f · possession %d%% · shots %d - %d · on target %d - %d.", "xG %.2f - %.2f · topla oynama %d%% · şut %d - %d · isabetli %d - %d.") % [
		xg_us, xg_them, int(us.get("possession", 50)), int(us.get("shots", 0)), int(them.get("shots", 0)),
		int(us.get("on_target", 0)), int(them.get("on_target", 0))])
	var talk = _result.get("team_talk", {})
	if typeof(talk) == TYPE_DICTIONARY and not talk.is_empty():
		var tnote: String = str(talk.get("note_tr", talk.get("note", ""))) if I18N.lang == "tr" else str(talk.get("note", ""))
		lines.append(I18N.tr2("Team talk: ", "Takım konuşması: ") + tnote)
	var motm_id := str(_result.get("motm", ""))
	if motm_id != "":
		for pr in _result.get("player_ratings", []):
			if str(pr.get("id", "")) == motm_id:
				lines.append(I18N.tr2("Man of the match: %s (%.1f).", "Maçın adamı: %s (%.1f).") % [str(pr.get("short_name", pr.get("name", "?"))), float(pr.get("rating", 0.0))])
				break
	var joined := "\n".join(PackedStringArray(lines))
	return joined


func _next_match_text() -> String:
	if _app == null or _app.career == null:
		return ""
	var nm: Dictionary = _app.career.next_match()
	if nm.is_empty():
		return I18N.t("NEXT MATCH NONE")
	var home_obj = nm.get("home", null)
	var away_obj = nm.get("away", null)
	var hn: String = str(home_obj.name) if typeof(home_obj) == TYPE_OBJECT else str(home_obj)
	var an: String = str(away_obj.name) if typeof(away_obj) == TYPE_OBJECT else str(away_obj)
	var kind := str(nm.get("kind", "league"))
	var comp_txt := I18N.tr2("League", "Lig")
	if kind == "cup":
		comp_txt = I18N.tr2("Cup", "Kupa")
	elif kind == "continental":
		comp_txt = I18N.tr2("Continental", "Avrupa")
	var home_id := str(home_obj.id) if typeof(home_obj) == TYPE_OBJECT else str(home_obj)
	var venue := I18N.tr2("Home", "Ev sahibi") if str(_user_club.id if _user_club != null else "") == home_id else I18N.tr2("Away", "Deplasman")
	var rnd_lbl := I18N.tr2("Round %d", "Hafta %d") % (int(nm.get("round", 0)) + 1)
	return "%s  ·  %s  ·  %s - %s (%s)" % [comp_txt, rnd_lbl, hn, an, venue]


func _ft_stat_row(parent: VBoxContainer, label_text: String, hv: String, av: String) -> void:
	var row := UI.hbox(6)
	parent.add_child(row)
	var hl := UI.label(hv, 12, UI.TEXT, true)
	hl.custom_minimum_size = Vector2(56, 0)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(hl)
	var ll := UI.label(label_text, 11, UI.MUTED)
	ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(ll)
	var al := UI.label(av, 12, UI.TEXT, true)
	al.custom_minimum_size = Vector2(56, 0)
	al.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(al)


func _rating_chip(rating: float) -> PanelContainer:
	var chip := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = _rating_color(rating)
	csb.set_corner_radius_all(4)
	csb.content_margin_left = 6
	csb.content_margin_right = 6
	csb.content_margin_top = 1
	csb.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", csb)
	chip.custom_minimum_size = Vector2(42, 0)
	var rl := UI.label("%.1f" % rating, 12, Color.WHITE, true)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.add_child(rl)
	return chip


func _populate_ft_key_events() -> void:
	if _ft_key_box == null:
		return
	var goals_txt := I18N.tr2("GOAL", "GOL")
	var pen_txt := I18N.tr2("PENALTY", "PENALTI")
	var yellow_txt := I18N.tr2("YELLOW CARD", "SARI KART")
	var red_txt := I18N.tr2("RED CARD", "KIRMIZI KART")
	var injury_txt := I18N.tr2("INJURY", "SAKATLIK")
	var talk_txt := I18N.tr2("TEAM TALK", "TAKIM KONUŞMASI")
	var half_txt := I18N.t("HALF TIME")
	var count := 0
	var world = _app.career.world if _app != null and _app.career != null else null
	for ev in _result.get("events", []):
		var etype := str(ev.get("type", ""))
		var minute: int = int(ev.get("minute", 0))
		var team := str(ev.get("team", "home"))
		var text := ""
		var col := UI.TEXT
		if etype == "goal":
			var p = world.players.get(str(ev.get("player", ""))) if world != null else null
			var pname: String = p.short_name() if p != null else str(ev.get("player", ""))
			text = "%d'  %s  %s  (%s)" % [minute, goals_txt, pname, _team_name_for(team)]
			col = UI.GOLD
		elif etype == "penalty":
			var p2 = world.players.get(str(ev.get("player", ""))) if world != null else null
			text = "%d'  %s  %s  (%s)" % [minute, pen_txt, p2.short_name() if p2 != null else "?", _team_name_for(team)]
			col = _accent
		elif etype == "yellow":
			var p3 = world.players.get(str(ev.get("player", ""))) if world != null else null
			text = "%d'  %s  %s  (%s)" % [minute, yellow_txt, p3.short_name() if p3 != null else "?", _team_name_for(team)]
			col = UI.GOLD
		elif etype == "red":
			var p4 = world.players.get(str(ev.get("player", ""))) if world != null else null
			text = "%d'  %s  %s  (%s)" % [minute, red_txt, p4.short_name() if p4 != null else "?", _team_name_for(team)]
			col = UI.RED
		elif etype == "injury":
			var p5 = world.players.get(str(ev.get("player", ""))) if world != null else null
			text = "%d'  %s  %s  (%s)" % [minute, injury_txt, p5.short_name() if p5 != null else "?", _team_name_for(team)]
			col = UI.GOLD
		elif etype == "talk" and team == _user_side:
			text = "%d'  %s  %s" % [minute, talk_txt, str(ev.get("text", "")).replace("Team talk: ", "")]
			col = _accent
		elif etype == "half":
			text = "%d'  %s  %d - %d" % [minute, half_txt, int(_result.get("home_goals", 0)) if minute == 45 else 0, 0]
			# Use the actual first-half score from the event text when available.
			text = "%d'  %s" % [minute, half_txt]
			col = UI.MUTED
		else:
			continue
		_ft_key_box.add_child(UI.label(text, 12, col))
		count += 1
	if count == 0:
		_ft_key_box.add_child(UI.label(I18N.tr2("No key events recorded.", "Kayda değer olay yok."), 12, UI.MUTED))


func _build_ft_panel() -> void:
	if _ft_panel != null:
		remove_child(_ft_panel)
		_ft_panel.queue_free()
		_ft_panel = null
	_ft_panel = Control.new()
	_ft_panel.name = "FullTimePanel"
	_ft_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ft_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ft_panel)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 92)
	margin.add_theme_constant_override("margin_bottom", 148)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ft_panel.add_child(margin)
	var card := _styled_panel(Color(0.05, 0.07, 0.09, 0.97), 12, 18, 12, UI.OUTLINE)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	margin.add_child(card)
	var root := UI.vbox(7)
	card.add_child(root)

	# Header: full time, competition, score and result badge.
	var head := UI.hbox(12)
	root.add_child(head)
	head.add_child(UI.label(I18N.t("FULL TIME"), 22, UI.GOLD, true))
	var comp_meta := UI.vbox(0)
	head.add_child(comp_meta)
	comp_meta.add_child(UI.label(_comp_name.to_upper(), 11, UI.MUTED, true))
	var phase_txt := I18N.tr2("90 minutes completed", "90 dakika tamamlandı")
	comp_meta.add_child(UI.label(phase_txt, 9, UI.MUTED))
	head.add_child(UI.spacer())
	var hg: int = int(_result.get("home_goals", 0))
	var ag: int = int(_result.get("away_goals", 0))
	var home_name := str(_result.get("home_name", "Home"))
	var away_name := str(_result.get("away_name", "Away"))
	var score_txt := UI.label("%s  %d - %d  %s" % [home_name, hg, ag, away_name], 20, Color.WHITE, true)
	score_txt.clip_text = true
	head.add_child(score_txt)
	var ours: int = hg if _user_side == "home" else ag
	var theirs: int = ag if _user_side == "home" else hg
	var badge_txt := I18N.t("WIN") if ours > theirs else (I18N.t("DRAW") if ours == theirs else I18N.t("LOSS"))
	var badge_col := UI.GREEN_LIGHT if ours > theirs else (UI.GOLD if ours == theirs else UI.RED)
	var badge := _styled_panel(Color(badge_col.r, badge_col.g, badge_col.b, 0.18), 6, 12, 4, badge_col)
	head.add_child(badge)
	badge.add_child(UI.label(badge_txt, 12, badge_col, true))
	root.add_child(UI.divider())

	var kind := str(_result.get("match_kind", ""))
	if kind == "cup" and hg == ag:
		var cup_note := _styled_panel(Color(_accent.r, _accent.g, _accent.b, 0.10), 8, 12, 8, Color(_accent.r, _accent.g, _accent.b, 0.45))
		root.add_child(cup_note)
		var cup_row := UI.hbox(10)
		cup_note.add_child(cup_row)
		var cup_title := UI.label(I18N.tr2("CUP TIE LEVEL AFTER 90'", "KUPA EŞLEŞMESİ 90 DAKİKA SONRASI BERABERE"), 12, _accent, true)
		cup_row.add_child(cup_title)
		var cup_body := UI.label(I18N.tr2("The tie will be decided by a penalty shootout.", "Tur, penaltı atışlarıyla belirlenecek."), 12, UI.TEXT)
		cup_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cup_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cup_row.add_child(cup_body)

	# Body: assessment / key events / stats.
	var body := UI.hbox(18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var left := UI.vbox(5)
	left.custom_minimum_size = Vector2(320, 0)
	body.add_child(left)
	left.add_child(UI.label(I18N.t("MANAGER ASSESSMENT"), 11, UI.MUTED, true))
	_ft_assessment_lbl = UI.wrapped_label(_assessment_text(), 13, UI.TEXT)
	left.add_child(_ft_assessment_lbl)
	left.add_child(UI.divider())
	left.add_child(UI.label(I18N.t("NEXT MATCH"), 11, UI.MUTED, true))
	_ft_next_lbl = UI.wrapped_label(_next_match_text(), 13, UI.GOLD)
	left.add_child(_ft_next_lbl)

	var middle := UI.vbox(5)
	middle.custom_minimum_size = Vector2(298, 0)
	body.add_child(middle)
	middle.add_child(UI.label(I18N.t("KEY EVENTS"), 11, UI.MUTED, true))
	var kscroll := _ht_scroll()
	kscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(kscroll)
	_ft_key_box = UI.vbox(3)
	_ft_key_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kscroll.add_child(_ft_key_box)
	_populate_ft_key_events()

	var right := UI.vbox(4)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(UI.label(I18N.t("MATCH STATS"), 11, UI.MUTED, true))
	_ft_stats_box = UI.vbox(2)
	right.add_child(_ft_stats_box)
	var st: Dictionary = _result.get("stats", {})
	var hs: Dictionary = st.get("home", {})
	var as_: Dictionary = st.get("away", {})
	if not hs.is_empty() and not as_.is_empty():
		_ft_stat_row(_ft_stats_box, I18N.tr2("Possession %", "Topla oynama %"), "%d%%" % int(hs.get("possession", 50)), "%d%%" % int(as_.get("possession", 50)))
		_ft_stat_row(_ft_stats_box, I18N.tr2("Shots", "Şut"), str(int(hs.get("shots", 0))), str(int(as_.get("shots", 0))))
		_ft_stat_row(_ft_stats_box, I18N.tr2("On target", "İsabetli şut"), str(int(hs.get("on_target", 0))), str(int(as_.get("on_target", 0))))
		_ft_stat_row(_ft_stats_box, "xG", "%.2f" % float(hs.get("xg", 0.0)), "%.2f" % float(as_.get("xg", 0.0)))
		_ft_stat_row(_ft_stats_box, I18N.tr2("Corners", "Korner"), str(int(hs.get("corners", 0))), str(int(as_.get("corners", 0))))
		_ft_stat_row(_ft_stats_box, I18N.tr2("Fouls", "Faul"), str(int(hs.get("fouls", 0))), str(int(as_.get("fouls", 0))))
		_ft_stat_row(_ft_stats_box, I18N.tr2("Passes", "Pas"), str(int(hs.get("passes", 0))), str(int(as_.get("passes", 0))))
		_ft_stat_row(_ft_stats_box, I18N.tr2("Pass accuracy", "Pas isabeti"), "%d%%" % int(hs.get("pass_accuracy", 0)), "%d%%" % int(as_.get("pass_accuracy", 0)))
		_ft_stat_row(_ft_stats_box, I18N.tr2("Saves", "Kurtarış"), str(int(hs.get("saves", 0))), str(int(as_.get("saves", 0))))
	right.add_child(UI.divider())
	right.add_child(UI.label(I18N.t("TOP PERFORMERS"), 11, UI.MUTED, true))
	var prs: Array = _result.get("player_ratings", [])
	var shown := 0
	for pr in prs:
		if shown >= 4:
			break
		var prow := UI.hbox(6)
		right.add_child(prow)
		var ttag := "EV" if str(pr.get("team", "home")) == "home" else "DEP"
		if I18N.lang == "tr":
			ttag = "EV" if str(pr.get("team", "home")) == "home" else "DEP"
		var tag_lbl := UI.label(ttag, 9, UI.MUTED, true)
		tag_lbl.custom_minimum_size = Vector2(22, 0)
		prow.add_child(tag_lbl)
		var pn := UI.label(str(pr.get("short_name", pr.get("name", "?"))), 12, UI.TEXT, true)
		pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pn.clip_text = true
		prow.add_child(pn)
		if str(pr.get("id", "")) == str(_result.get("motm", "")):
			prow.add_child(UI.label("MOTM", 9, UI.GOLD, true))
		prow.add_child(_rating_chip(float(pr.get("rating", 0.0))))
		shown += 1
	if shown == 0:
		right.add_child(UI.label("—", 12, UI.MUTED))

	var foot := UI.hbox(8)
	root.add_child(foot)
	foot.add_child(UI.label(I18N.tr2("Full player ratings: RATINGS · Return to the hub: CONTINUE", "Tüm oyuncu puanları: PUANLAR · Kariyere dönüş: DEVAM ET"), 11, UI.MUTED))
	foot.add_child(UI.spacer())
	if _ratings_btn != null and _ratings_btn.visible:
		foot.add_child(UI.small_button(I18N.t("RATINGS"), Callable(self, "_on_toggle_ratings")))


func _on_toggle_ratings() -> void:
	if _ratings_panel == null:
		_build_ratings_panel()
	_ratings_panel.visible = not _ratings_panel.visible


func _rating_color(rating: float) -> Color:
	if rating >= 7.5:
		return UI.GREEN_LIGHT
	if rating >= 6.5:
		return UI.GOLD
	if rating < 5.5:
		return UI.RED
	return UI.SURFACE3


func _build_ratings_panel() -> void:
	_ratings_panel = Control.new()
	_ratings_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ratings_panel.visible = false
	add_child(_ratings_panel)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.04, 0.80)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ratings_panel.add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	_ratings_panel.add_child(margin)
	var card := UI.panel(Color(0.06, 0.08, 0.10, 0.98), 14, 20, UI.OUTLINE)
	margin.add_child(card)
	var root := UI.vbox(10)
	card.add_child(root)

	var head := UI.hbox(14)
	root.add_child(head)
	head.add_child(UI.label(I18N.t("PLAYER RATINGS"), 26, UI.GOLD, true))
	head.add_child(UI.spacer())
	head.add_child(UI.small_button(I18N.t("CLOSE"), Callable(self, "_on_toggle_ratings")))
	root.add_child(UI.wrapped_label("Ratings come from the simulated match: goals, assists, passes, tackles, saves, cards, minutes played and the result.", 13, UI.MUTED))

	var cols := UI.hbox(28)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	for team_key in ["home", "away"]:
		var club = _home_club if team_key == "home" else _away_club
		var col := UI.vbox(4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(col)
		var team_name := str(_result.get("home_name" if team_key == "home" else "away_name", team_key.capitalize()))
		var avg_rating: float = float(_result.get("ratings", {}).get(team_key, 0.0))
		var thead := UI.hbox(8)
		col.add_child(thead)
		thead.add_child(UI.label(team_name, 18, UI.TEXT, true))
		thead.add_child(UI.spacer())
		thead.add_child(UI.label("avg %.2f" % avg_rating, 14, UI.MUTED, true))
		var hrow := UI.hbox(8)
		col.add_child(hrow)
		hrow.add_child(UI.label("#", 11, UI.MUTED, true))
		var pl_head := UI.label("PLAYER", 11, UI.MUTED, true)
		pl_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hrow.add_child(pl_head)
		hrow.add_child(UI.label("MIN", 11, UI.MUTED, true))
		hrow.add_child(UI.label("G/A", 11, UI.MUTED, true))
		hrow.add_child(UI.label("RTG", 11, UI.MUTED, true))
		col.add_child(UI.divider())
		var motm_id := str(_result.get("motm", ""))
		for pr in _result.get("player_ratings", []):
			if str(pr["team"]) != team_key:
				continue
			var row := UI.hbox(8)
			col.add_child(row)
			var num_lbl := UI.label(str(int(pr.get("number", 0))), 13, UI.MUTED)
			num_lbl.custom_minimum_size = Vector2(24, 0)
			row.add_child(num_lbl)
			var name_lbl := UI.label(str(pr.get("short_name", pr.get("name", "?"))), 15, UI.TEXT, true)
			name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_lbl.clip_text = true
			row.add_child(name_lbl)
			if str(pr["id"]) == motm_id:
				var tag := UI.label("MOTM", 10, UI.GOLD, true)
				row.add_child(tag)
			row.add_child(UI.label(str(pr.get("position", "")), 11, UI.MUTED))
			var min_lbl := UI.label(str(int(pr.get("minutes", 0))), 13, UI.MUTED)
			min_lbl.custom_minimum_size = Vector2(26, 0)
			min_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(min_lbl)
			var ga_text := ""
			if int(pr.get("goals", 0)) > 0:
				ga_text += "%dG" % int(pr["goals"])
			if int(pr.get("assists", 0)) > 0:
				ga_text += (" " if ga_text != "" else "") + "%dA" % int(pr["assists"])
			var ga_lbl := UI.label(ga_text if ga_text != "" else "-", 12, UI.GOLD if ga_text != "" else UI.MUTED)
			ga_lbl.custom_minimum_size = Vector2(44, 0)
			ga_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(ga_lbl)
			var rating: float = float(pr.get("rating", 0.0))
			var chip := PanelContainer.new()
			var csb := StyleBoxFlat.new()
			csb.bg_color = _rating_color(rating)
			csb.set_corner_radius_all(4)
			csb.content_margin_left = 6
			csb.content_margin_right = 6
			csb.content_margin_top = 1
			csb.content_margin_bottom = 1
			chip.add_theme_stylebox_override("panel", csb)
			chip.custom_minimum_size = Vector2(42, 0)
			row.add_child(chip)
			var rl := UI.label("%.1f" % rating, 13, Color.WHITE, true)
			rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			chip.add_child(rl)
		# Substitutions for this team.
		var sub_lines: Array = []
		for ev in _result.get("events", []):
			if str(ev.get("type", "")) == "sub" and str(ev.get("team", "")) == team_key:
				sub_lines.append("%d' %s" % [int(ev.get("minute", 0)), str(ev.get("text", ""))])
		if not sub_lines.is_empty():
			col.add_child(UI.divider())
			col.add_child(UI.wrapped_label("Substitutions: " + "  ·  ".join(sub_lines), 12, UI.MUTED))


func _on_continue() -> void:
	if _app == null:
		return
	if _second_half_started and not _finalized:
		_finalized = true
		if _app.has_method("finalize_match"):
			_app.finalize_match()
	if _app.has_method("finish_match"):
		_app.finish_match()
