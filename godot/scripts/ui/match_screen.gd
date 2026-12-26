extends Control
## Match screen: professional 2D broadcast view (default) with an optional 3D
## view, a competition-styled scoreboard, camera controls and post-match stats.

const UI = preload("res://scripts/ui/ui.gd")
const Match2D = preload("res://scripts/ui/match_2d.gd")
const Match3D = preload("res://scripts/ui/match_3d.gd")
const TeamTalk = preload("res://scripts/core/team_talk.gd")
const ClubData = preload("res://scripts/data/club.gd")
const AudioLibrary = preload("res://scripts/core/audio_library.gd")
const I18N = preload("res://scripts/ui/i18n.gd")

var _app
var _result: Dictionary
var _match                      # active view (Match2D or Match3D)
var _view_box: Control
var _view_mode := "2d"  # 2.5D broadcast (3D removed)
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
var _minute_at_switch := 0.0
var _ratings_btn: Button
var _replay_btn: Button
var _ratings_panel: Control
var _live_lbl: Label
var _weather_lbl: Label
var _accent := UI.GOLD
var _speed_btn: Button = null
var _pause_btn: Button = null
var _speed_mult := 1.0

# Interactive half time
var _second_half_started := false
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
	_make_view(_view_mode)
	_build_overlay()
	_setup_audio()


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


func _make_view(mode: String) -> void:
	var old_minute := _minute_at_switch
	for c in _view_box.get_children():
		c.queue_free()
	# Real 3D mode removed; both modes use the 2.5D broadcast view.
	# Internal mode names kept for compatibility with tests/settings.
	_view_mode = "3d" if mode == "3d" else "2d"
	_match = Match2D.new()
	_match.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view_box.add_child(_match)
	_match.setup(_app.career.world, _result)
	_match.finished.connect(Callable(self, "_on_finished"))
	_match.halted.connect(Callable(self, "_on_match_halted"))
	_match.reduced_motion = bool(_app.reduced_motion)
	if _match.has_method("set_speed"):
		_match.set_speed(_speed_mult)
	if old_minute > 0.0:
		_match._minute = old_minute
	if _is_interactive():
		_match.pause_at(45.0)
	if _cam_btn != null:
		_cam_btn.visible = true
		_cam_btn.text = "CAM · %s" % _match.camera_mode().to_upper()
	if _toggle_btn != null:
		_toggle_btn.text = "2.5D CAM" if _view_mode == "2d" else "2.5D WIDE"


func _build_overlay() -> void:
	var palette := _palette(_comp_name)
	var bg: Color = palette[0]
	var accent: Color = palette[1]
	_accent = accent

	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	# ---------- broadcast scoreboard ----------
	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_left", 24)
	top.add_theme_constant_override("margin_right", 24)
	top.add_theme_constant_override("margin_top", 14)
	overlay.add_child(top)
	var top_row := UI.hbox(10)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(top_row)

	var sb := PanelContainer.new()
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = Color(bg.r, bg.g, bg.b, 0.95)
	sb_style.set_corner_radius_all(6)
	sb_style.border_color = accent
	sb_style.border_width_bottom = 3
	sb_style.content_margin_left = 14
	sb_style.content_margin_right = 14
	sb_style.content_margin_top = 6
	sb_style.content_margin_bottom = 8
	sb.add_theme_stylebox_override("panel", sb_style)
	top_row.add_child(sb)
	var sbv := UI.vbox(2)
	sb.add_child(sbv)
	_comp_lbl = UI.label(_comp_name.to_upper(), 11, accent, true)
	_comp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sbv.add_child(_comp_lbl)
	var row := UI.hbox(14)
	sbv.add_child(row)
	var home_chip := ColorRect.new()
	home_chip.color = _club_color(_home_club, UI.GREEN)
	home_chip.custom_minimum_size = Vector2(6, 30)
	home_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(home_chip)
	_home_lbl = UI.label(str(_result.get("home_name", "Home")), 20, Color.WHITE, true)
	_home_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_home_lbl.custom_minimum_size = Vector2(230, 0)
	_home_lbl.clip_text = true
	row.add_child(_home_lbl)
	_score_lbl = UI.label("0 - 0", 26, Color.WHITE, true)
	_score_lbl.custom_minimum_size = Vector2(96, 0)
	_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_score_lbl)
	_away_lbl = UI.label(str(_result.get("away_name", "Away")), 20, Color.WHITE, true)
	_away_lbl.custom_minimum_size = Vector2(230, 0)
	_away_lbl.clip_text = true
	row.add_child(_away_lbl)
	var away_chip := ColorRect.new()
	away_chip.color = _club_color(_away_club, UI.RED)
	away_chip.custom_minimum_size = Vector2(6, 30)
	away_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(away_chip)

	var clock_panel := PanelContainer.new()
	var cp_style := StyleBoxFlat.new()
	cp_style.bg_color = Color(bg.r, bg.g, bg.b, 0.95)
	cp_style.set_corner_radius_all(6)
	cp_style.border_color = accent
	cp_style.border_width_bottom = 3
	cp_style.content_margin_left = 14
	cp_style.content_margin_right = 14
	clock_panel.add_theme_stylebox_override("panel", cp_style)
	top_row.add_child(clock_panel)
	var clock_v := UI.vbox(0)
	clock_panel.add_child(clock_v)
	_minute_lbl = UI.label("0'", 22, Color.WHITE, true)
	_minute_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_v.add_child(_minute_lbl)
	_live_lbl = UI.label(I18N.t("LIVE"), 10, accent, true)
	_live_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_v.add_child(_live_lbl)
	var weather: Dictionary = _result.get("weather", {})
	if not weather.is_empty():
		_weather_lbl = UI.label("%s %d°" % [str(weather.get("label", "Clear")).to_upper(), int(weather.get("temp_c", 15))], 9, UI.MUTED, true)
		_weather_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		clock_v.add_child(_weather_lbl)

	# ---------- view controls ----------
	var ctrl := MarginContainer.new()
	ctrl.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	ctrl.add_theme_constant_override("margin_top", 110)
	ctrl.add_theme_constant_override("margin_right", 24)
	overlay.add_child(ctrl)
	var ctrl_h := UI.hbox(8)
	ctrl.add_child(ctrl_h)
	_toggle_btn = UI.small_button("2.5D CAM", Callable(self, "_on_toggle_view"))
	ctrl_h.add_child(_toggle_btn)
	_cam_btn = UI.small_button("CAM · BROADCAST", Callable(self, "_on_camera"))
	_cam_btn.visible = true
	ctrl_h.add_child(_cam_btn)

	# ---------- goal banner ----------
	_goal_banner = UI.label("", 44, accent, true)
	_goal_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_goal_banner.offset_top = 150
	_goal_banner.offset_left = -400
	_goal_banner.offset_right = 400
	_goal_banner.modulate.a = 0.0
	overlay.add_child(_goal_banner)

	# ---------- bottom bar ----------
	var bottom := UI.vbox(8)
	bottom.anchor_left = 0.0
	bottom.anchor_right = 1.0
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_left = 24.0
	bottom.offset_right = -24.0
	bottom.offset_top = -12.0
	bottom.offset_bottom = -16.0
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	overlay.add_child(bottom)
	var ticker_panel := UI.panel(Color(0.05, 0.07, 0.09, 0.90), 10, 12, UI.OUTLINE)
	bottom.add_child(ticker_panel)
	var ticker_v := UI.vbox(6)
	ticker_panel.add_child(ticker_v)
	var ticker_h := UI.hbox(12)
	ticker_v.add_child(ticker_h)
	_event_lbl = UI.label("Santra" if I18N.lang == "tr" else "Kick-off", 17, UI.TEXT, true)
	_event_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ticker_h.add_child(_event_lbl)
	_pause_btn = UI.small_button(I18N.t("PAUSE"), Callable(self, "_on_toggle_pause"))
	_pause_btn.custom_minimum_size = Vector2(90, 38)
	ticker_h.add_child(_pause_btn)
	_speed_btn = UI.small_button("SPEED 1x", Callable(self, "_on_cycle_speed"))
	_speed_btn.custom_minimum_size = Vector2(100, 38)
	ticker_h.add_child(_speed_btn)
	_replay_btn = UI.small_button(I18N.t("REPLAY"), Callable(self, "_on_replay"))
	_replay_btn.custom_minimum_size = Vector2(100, 38)
	_replay_btn.disabled = true
	ticker_h.add_child(_replay_btn)
	_ratings_btn = UI.small_button(I18N.t("RATINGS"), Callable(self, "_on_toggle_ratings"))
	_ratings_btn.custom_minimum_size = Vector2(110, 38)
	_ratings_btn.visible = false
	ticker_h.add_child(_ratings_btn)
	_skip_btn = UI.small_button(I18N.t("SKIP"), Callable(self, "_on_skip"))
	_skip_btn.custom_minimum_size = Vector2(90, 38)
	ticker_h.add_child(_skip_btn)
	_continue_btn = UI.button(I18N.t("CONTINUE"), Callable(self, "_on_continue"), true, 44)
	_continue_btn.visible = false
	_continue_btn.custom_minimum_size = Vector2(180, 44)
	ticker_h.add_child(_continue_btn)
	_stats_lbl = UI.label("", 13, UI.MUTED)
	_stats_lbl.visible = false
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ticker_v.add_child(_stats_lbl)


func _club_color(club, fallback: Color) -> Color:
	if club == null:
		return fallback
	var s: String = str(club.primary_color)
	return Color(s) if s.is_valid_html_color() else fallback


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


func _score_at(minute: float) -> Vector2i:
	var h := 0
	var a := 0
	for ev in _result.get("events", []):
		if int(ev.get("minute", 0)) > minute:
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
	_minute_lbl.text = "%d'" % _match.get_minute()
	var sc := _score_at(float(_match._minute))
	_score_lbl.text = "%d - %d" % [sc.x, sc.y]
	_event_lbl.text = _match.last_event_text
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
	var goals := sc.x + sc.y
	if goals > _last_goal_count:
		_last_goal_count = goals
		_goal_banner_time = 2.6
		_goal_banner.text = _event_lbl.text
	if _goal_banner_time > 0.0:
		_goal_banner_time -= delta
		_goal_banner.modulate.a = clampf(_goal_banner_time / 0.6, 0.0, 1.0)
	else:
		_goal_banner.modulate.a = 0.0


func _on_toggle_view() -> void:
	# Real 3D removed; toggle between two 2.5D broadcast camera presets.
	_make_view("3d" if _view_mode == "2d" else "2d")


func _on_replay() -> void:
	if _match != null and _match.has_method("replay_last_goal"):
		_match.replay_last_goal()


func _on_camera() -> void:
	if _match == null:
		return
	var mode: String = _match.cycle_camera_mode()
	_cam_btn.text = "CAM · %s" % mode.to_upper()


func _is_interactive() -> bool:
	## True while the match is paused-capable (first half of an interactive
	## match started by Career.begin_match).
	return bool(_result.get("interactive", false)) and _result.has("halftime") and not _second_half_started


func _on_toggle_pause() -> void:
	if _speed_mult <= 0.01:
		_speed_mult = 1.0
	else:
		_speed_mult = 0.0
	if _match != null and _match.has_method("set_speed"):
		_match.set_speed(_speed_mult)
	if _pause_btn != null:
		_pause_btn.text = I18N.t("PLAY") if _speed_mult <= 0.01 else I18N.t("PAUSE")
	if _speed_btn != null:
		_speed_btn.text = "SPEED %sx" % str(_speed_mult)

func _on_cycle_speed() -> void:
	var steps: Array[float] = [0.5, 1.0, 2.0, 4.0, 8.0]
	var idx := 1
	for i in range(steps.size()):
		if absf(_speed_mult - steps[i]) < 0.05:
			idx = (i + 1) % steps.size()
			break
	_speed_mult = steps[idx]
	if _match != null and _match.has_method("set_speed"):
		_match.set_speed(_speed_mult)
	if _speed_btn != null:
		_speed_btn.text = "SPEED %sx" % str(_speed_mult)
	if _pause_btn != null:
		_pause_btn.text = I18N.t("PAUSE")

func _on_skip() -> void:
	if _match != null and not _match.is_finished():
		_match.skip()


# ---------------------------------------------------------------- half time

func _on_match_halted() -> void:
	## The view stopped at 45': show the half-time decisions panel.
	if _second_half_started or _ht_busy:
		return
	if _ht_panel == null:
		_build_halftime_panel()
	_ht_panel.visible = true
	if _live_lbl != null:
		_live_lbl.text = "HT"
		_live_lbl.add_theme_color_override("font_color", UI.GOLD)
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
	var user_club = _app.career.current_club()
	_ht_formation = str(user_club.formation)
	if not ClubData.FORMATION_SLOTS.has(_ht_formation):
		_ht_formation = "4-3-3"
	_ht_tactics = user_club.tactics.duplicate()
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
	var world = _app.career.world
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
	head.add_child(UI.label("HALF TIME", 26, UI.GOLD, true))
	head.add_child(UI.label("%s  %d - %d  %s" % [str(_result.get("home_name", "Home")), hg, ag, str(_result.get("away_name", "Away"))], 21, UI.TEXT, true))
	head.add_child(UI.spacer())
	head.add_child(UI.label("Assistant auto-subs: %s" % ("ON" if bool(_result.get("auto_subs", true)) else "OFF"), 13, UI.MUTED, true))
	if not st.is_empty():
		root.add_child(UI.wrapped_label("First half: possession %d%% - %d%%  ·  shots %d - %d  ·  on target %d - %d  ·  xG %.2f - %.2f. Pick a team talk and up to %d substitutions, then start the second half." % [
			int(hs.get("possession", 50)), int(as_.get("possession", 50)), int(hs.get("shots", 0)), int(as_.get("shots", 0)),
			int(hs.get("on_target", 0)), int(as_.get("on_target", 0)), float(hs.get("xg", 0.0)), float(as_.get("xg", 0.0)), _ht_max_subs - _ht_subs_used], 13, UI.MUTED))
	if not _ht_sent_off.is_empty():
		var names: Array = []
		for pid in _ht_sent_off:
			var rp = world.players.get(str(pid))
			names.append(rp.short_name() if rp != null else str(pid))
		root.add_child(UI.wrapped_label("RED CARD — %s sent off. They cannot play or be substituted in the second half; your team plays with %d men." % [", ".join(names), maxi(0, 11 - _ht_sent_off.size())], 13, UI.RED))
	if not _ht_injured.is_empty():
		var inames: Array = []
		for pid in _ht_injured:
			var ip = world.players.get(str(pid))
			inames.append(ip.short_name() if ip != null else str(pid))
		root.add_child(UI.wrapped_label("INJURY — %s cannot continue. Substitute them or they will not play the second half." % ", ".join(inames), 13, UI.GOLD))

	var body := UI.hbox(22)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	# ---- left: team talk
	var left := UI.vbox(6)
	left.custom_minimum_size = Vector2(410, 0)
	body.add_child(left)
	left.add_child(UI.label("TEAM TALK", 12, UI.MUTED, true))
	for opt in TeamTalk.options():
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
	ev.add_child(UI.wrapped_label(str(eff["note"]), 13, UI.TEXT))
	ev.add_child(UI.wrapped_label(str(eff["summary"]), 12, UI.GOLD))

	# ---- left: formation and the three instructions the engine reads
	left.add_child(UI.label("SHAPE & TACTICS FOR THE SECOND HALF", 12, UI.MUTED, true))
	var form_row := UI.hbox(6)
	left.add_child(form_row)
	var form_lbl := UI.label("Formation", 13, UI.TEXT, true)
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
		["mentality", "Mentality", ["Very defensive", "Defensive", "Balanced", "Attacking", "Very attacking"]],
		["pressing", "Pressing", ["Very low", "Low", "Standard", "High", "Very high"]],
		["passing_risk", "Passing risk", ["Very safe", "Safe", "Standard", "Risky", "Very risky"]],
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
	sub_head.add_child(UI.label("SUBMISSIONS  %d / %d" % [used_total, _ht_max_subs], 12, UI.MUTED, true))
	sub_head.add_child(UI.spacer())
	sub_head.add_child(UI.label("Tap a player to take off, then a substitute to bring on", 11, UI.MUTED))
	var lists := UI.hbox(14)
	lists.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(lists)
	# Each column keeps its heading fixed and scrolls through long squads.
	var col_on := UI.vbox(3)
	col_on.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_on.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lists.add_child(col_on)
	col_on.add_child(UI.label("ON PITCH — player to take off", 11, UI.MUTED, true))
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
	col_bench.add_child(UI.label("BENCH — substitute to bring on", 11, UI.MUTED, true))
	var bench_scroll := _ht_scroll()
	col_bench.add_child(bench_scroll)
	var bench_rows := UI.vbox(2)
	bench_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bench_scroll.add_child(bench_rows)
	if _ht_bench.is_empty():
		bench_rows.add_child(UI.label("No available substitutes.", 13, UI.MUTED))
	for pid in _ht_bench:
		bench_rows.add_child(_ht_player_row(str(pid), false))
	if not _ht_subs.is_empty():
		var lines: Array = []
		for sb in _ht_subs:
			var op = world.players.get(str(sb["out"]))
			var ip = world.players.get(str(sb["in"]))
			lines.append("%s for %s" % [ip.short_name() if ip != null else "?", op.short_name() if op != null else "?"])
		right.add_child(UI.wrapped_label("Ready at the restart: " + "  ·  ".join(lines), 12, UI.GOLD))
	var ctl := UI.hbox(10)
	right.add_child(ctl)
	var notice_text: String = _ht_notice
	if notice_text == "":
		notice_text = "Select a player to take off and a substitute to bring on." if _ht_bench.size() > 0 else "No substitutes are available."
	_ht_status_lbl = UI.wrapped_label(notice_text, 13, UI.GOLD if _ht_notice != "" else UI.MUTED)
	_ht_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctl.add_child(_ht_status_lbl)
	var undo_btn := UI.small_button("UNDO SUB", Callable(self, "_on_ht_undo_sub"))
	undo_btn.disabled = _ht_subs.is_empty() or _ht_busy
	ctl.add_child(undo_btn)
	var can_sub: bool = _ht_sel_out != "" and _ht_sel_in != "" and used_total < _ht_max_subs
	var make_btn := UI.button("MAKE SUB", Callable(self, "_on_ht_make_sub"), false, 38)
	make_btn.disabled = not can_sub or _ht_busy
	ctl.add_child(make_btn)

	var foot := UI.hbox(12)
	root.add_child(foot)
	foot.add_child(UI.label("The second half kicks off from 45' with your talk and substitutions applied.", 13, UI.MUTED))
	foot.add_child(UI.spacer())
	var start_btn := UI.button("SECOND HALF" if _ht_busy else "START SECOND HALF", Callable(self, "_on_start_second_half"), true, 46)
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
	var world = _app.career.world
	var p = world.players.get(pid)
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
			info = "SENT OFF  ·  OVR %d" % ovr
		elif injured:
			info = "INJURED  ·  OVR %d" % ovr
		elif _ht_ratings.has(pid):
			info = "%.1f  ·  OVR %d" % [float(_ht_ratings[pid]), ovr]
		else:
			info = "on at HT  ·  OVR %d" % ovr
	else:
		info = "OVR %d  ·  fit %d%%" % [ovr, int(p.fitness)]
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
		_ht_notice = "Sent-off players cannot be substituted."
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
	var world = _app.career.world
	var used_total: int = _ht_subs_used + _ht_subs.size()
	if used_total >= _ht_max_subs:
		_ht_notice = "All %d substitutions have been used." % _ht_max_subs
		_refresh_halftime()
		return
	var idx: int = _ht_lineup.find(_ht_sel_out)
	var bench_idx: int = _ht_bench.find(_ht_sel_in)
	if _ht_sent_off.has(_ht_sel_out):
		_ht_notice = "Sent-off players cannot be substituted."
		_ht_sel_out = ""
		_ht_sel_in = ""
		_refresh_halftime()
		return
	if idx < 0 or bench_idx < 0:
		_ht_notice = "That substitution is no longer available."
		_ht_sel_out = ""
		_ht_sel_in = ""
		_refresh_halftime()
		return
	var out_p = world.players.get(_ht_sel_out)
	var in_p = world.players.get(_ht_sel_in)
	if out_p == null or in_p == null:
		return
	if str(out_p.position) == "GK" and str(in_p.position) != "GK":
		_ht_notice = "A goalkeeper can only be replaced by another goalkeeper."
		_refresh_halftime()
		return
	var out_id: String = _ht_sel_out
	var in_id: String = _ht_sel_in
	_ht_subs.append({"out": out_id, "in": in_id, "idx": idx})
	_ht_lineup[idx] = in_id
	_ht_bench.remove_at(bench_idx)
	_ht_sel_out = ""
	_ht_sel_in = ""
	_ht_notice = "%s will come on for %s at the restart." % [in_p.short_name(), out_p.short_name()]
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
	_ht_notice = "Last substitution removed."
	_refresh_halftime()


func _on_start_second_half() -> void:
	if _second_half_started or _ht_busy:
		return
	_ht_busy = true
	if _ht_start_btn != null:
		_ht_start_btn.disabled = true
	if _ht_status_lbl != null:
		_ht_status_lbl.text = "SECOND HALF..."
	await get_tree().process_frame
	var subs: Array = []
	for sb in _ht_subs:
		subs.append({"out": str(sb["out"]), "in": str(sb["in"])})
	var full: Dictionary = _app.finish_first_half({
		"team_talk": _ht_talk_id, "ht_subs": subs,
		"formation2": _ht_formation, "tactics2": _ht_tactics.duplicate(),
	})
	if full.is_empty():
		_ht_busy = false
		_ht_notice = "Could not start the second half."
		_refresh_halftime()
		return
	_second_half_started = true
	_ht_busy = false
	_result = full
	if _ht_panel != null:
		_ht_panel.visible = false
	if _match != null and _match.has_method("resume_with"):
		_match.resume_with(full)
	if _live_lbl != null:
		_live_lbl.text = "LIVE"
		_live_lbl.add_theme_color_override("font_color", _accent)
	if _skip_btn != null:
		_skip_btn.visible = true


func _exit_tree() -> void:
	_stop_audio()


func _on_finished() -> void:
	if _ambience != null:
		_ambience.stop()
	if _chant != null:
		_chant.stop()
	if _rain != null:
		_rain.stop()
	_skip_btn.visible = false
	_continue_btn.visible = true
	_goal_banner_time = 0.0
	_goal_banner.modulate.a = 0.0
	if _live_lbl != null:
		_live_lbl.text = "FT"
		_live_lbl.add_theme_color_override("font_color", UI.MUTED)
	var has_ratings: bool = not _result.get("player_ratings", []).is_empty()
	_ratings_btn.visible = has_ratings
	var st: Dictionary = _result.get("stats", {})
	if not st.is_empty():
		_stats_lbl.visible = true
		var hs: Dictionary = st["home"]
		var as_: Dictionary = st["away"]
		var stats_text := "Possession %d%% - %d%%   ·   Shots %d - %d   ·   On target %d - %d   ·   xG %.2f - %.2f   ·   Corners %d - %d   ·   Fouls %d - %d" % [
			int(hs["possession"]), int(as_["possession"]), int(hs["shots"]), int(as_["shots"]),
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
				stats_text += "   ·   MOTM: %s (%.1f)" % [motm_name, motm_rating]
		_stats_lbl.text = stats_text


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
	head.add_child(UI.label("PLAYER RATINGS", 26, UI.GOLD, true))
	head.add_child(UI.spacer())
	head.add_child(UI.small_button("CLOSE", Callable(self, "_on_toggle_ratings")))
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
	_app.finish_match()
