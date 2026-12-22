extends Control
## Match screen: 3D viewport with broadcast-style scoreboard overlay.

const UI = preload("res://scripts/ui/ui.gd")
const Match3D = preload("res://scripts/ui/match_3d.gd")

var _app
var _result: Dictionary
var _match
var _minute_lbl: Label
var _score_lbl: Label
var _event_lbl: Label
var _continue_btn: Button
var _skip_btn: Button
var _home_lbl: Label
var _away_lbl: Label
var _stats_lbl: Label


func build(app, result: Dictionary) -> Control:
	_app = app
	_result = result
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return self


func _ready() -> void:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	var sv := SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.msaa_3d = Viewport.MSAA_DISABLED
	container.add_child(sv)
	_match = Match3D.new()
	sv.add_child(_match)
	_match.setup(_app.career.world, _result)
	_match.finished.connect(Callable(self, "_on_finished"))

	# ---------- Overlay ----------
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_left", 24)
	top.add_theme_constant_override("margin_right", 24)
	top.add_theme_constant_override("margin_top", 16)
	overlay.add_child(top)
	var top_row := UI.hbox(12)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(top_row)
	var score_panel := UI.panel(Color(0.05, 0.07, 0.09, 0.88), 12, 14, UI.OUTLINE)
	top_row.add_child(score_panel)
	var sh := UI.hbox(18)
	score_panel.add_child(sh)
	_home_lbl = UI.label(str(_result["home_name"]), 22, UI.TEXT, true)
	_home_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_home_lbl.custom_minimum_size = Vector2(260, 0)
	sh.add_child(_home_lbl)
	_score_lbl = UI.label("0 - 0", 30, UI.GOLD, true)
	_score_lbl.custom_minimum_size = Vector2(110, 0)
	_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sh.add_child(_score_lbl)
	_away_lbl = UI.label(str(_result["away_name"]), 22, UI.TEXT, true)
	_away_lbl.custom_minimum_size = Vector2(260, 0)
	sh.add_child(_away_lbl)
	var clock_panel := UI.panel(Color(0.05, 0.07, 0.09, 0.88), 12, 12, UI.OUTLINE)
	top_row.add_child(clock_panel)
	_minute_lbl = UI.label("0'", 22, UI.TEXT, true)
	_minute_lbl.custom_minimum_size = Vector2(56, 0)
	_minute_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_panel.add_child(_minute_lbl)

	# Bottom bar: event ticker + skip/continue (grows upward from the bottom edge)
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
	_event_lbl = UI.label("Kick-off", 17, UI.TEXT, true)
	_event_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ticker_h.add_child(_event_lbl)
	_skip_btn = UI.small_button("SKIP", Callable(self, "_on_skip"))
	_skip_btn.custom_minimum_size = Vector2(90, 38)
	ticker_h.add_child(_skip_btn)
	_continue_btn = UI.button("CONTINUE", Callable(self, "_on_continue"), true, 44)
	_continue_btn.visible = false
	_continue_btn.custom_minimum_size = Vector2(180, 44)
	ticker_h.add_child(_continue_btn)
	_stats_lbl = UI.label("", 13, UI.MUTED)
	_stats_lbl.visible = false
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ticker_v.add_child(_stats_lbl)


func _process(_delta: float) -> void:
	if _match == null:
		return
	_minute_lbl.text = "%d'" % _match.get_minute()
	_score_lbl.text = "%d - %d" % [_match._home_goals, _match._away_goals]
	_event_lbl.text = _match.last_event_text


func _on_skip() -> void:
	if _match != null and not _match.is_finished():
		_match.skip()


func _on_finished() -> void:
	_skip_btn.visible = false
	_continue_btn.visible = true
	var st: Dictionary = _result.get("stats", {})
	if not st.is_empty():
		_stats_lbl.visible = true
		var hs: Dictionary = st["home"]
		var as_: Dictionary = st["away"]
		_stats_lbl.text = "Possession %d%% - %d%%   ·   Shots %d - %d   ·   On target %d - %d   ·   xG %.2f - %.2f   ·   Corners %d - %d" % [
			int(hs["possession"]), int(as_["possession"]), int(hs["shots"]), int(as_["shots"]),
			int(hs["on_target"]), int(as_["on_target"]), float(hs["xg"]), float(as_["xg"]),
			int(hs["corners"]), int(as_["corners"])]


func _on_continue() -> void:
	_app.finish_match()
