extends Control
## Subtle stylized football pitch drawn in the background of menus.

var line_color := Color(1, 1, 1, 0.05)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var lw := 1.5
	# Pitch rectangle: large pitch anchored to the bottom for a stadium-board feel.
	var left := w * 0.08
	var right := w * 0.92
	var top := h * 0.16
	var bottom := h * 1.05
	var pitch_w := right - left
	var pitch_h := bottom - top
	if pitch_w <= 0.0 or pitch_h <= 0.0:
		return
	var center_y := (top + bottom) * 0.5
	var cx := (left + right) * 0.5
	var lc: Color = line_color if line_color is Color else Color(1, 1, 1, 0.05)
	if lc.a <= 0.0:
		return

	# Outer boundary
	draw_rect(Rect2(left, top, pitch_w, pitch_h), lc, false, lw)
	# Halfway line
	draw_line(Vector2(left, center_y), Vector2(right, center_y), lc, lw)
	# Center circle
	var radius := pitch_w * 0.13
	if radius > 0.0:
		draw_arc(Vector2(cx, center_y), radius, 0, TAU, 64, lc, lw, true)
	draw_circle(Vector2(cx, center_y), maxf(2.5, lw * 1.6), lc)

	# Penalty boxes (top and bottom)
	var pb_w := pitch_w * 0.42
	var pb_h := pitch_h * 0.16
	draw_rect(Rect2(cx - pb_w * 0.5, top, pb_w, pb_h), lc, false, lw)
	draw_rect(Rect2(cx - pb_w * 0.5, bottom - pb_h, pb_w, pb_h), lc, false, lw)

	# Six yard boxes
	var sb_w := pitch_w * 0.2
	var sb_h := pitch_h * 0.06
	draw_rect(Rect2(cx - sb_w * 0.5, top, sb_w, sb_h), lc, false, lw)
	draw_rect(Rect2(cx - sb_w * 0.5, bottom - sb_h, sb_w, sb_h), lc, false, lw)

	# Goal boxes
	var gb_w := pitch_w * 0.1
	draw_rect(Rect2(cx - gb_w * 0.5, top - 12, gb_w, 12), lc, false, lw)
	draw_rect(Rect2(cx - gb_w * 0.5, bottom, gb_w, 12), lc, false, lw)

	# Penalty spots
	var spot_r := maxf(2.0, lw * 1.2)
	var top_spot := Vector2(cx, top + pb_h * 0.68)
	var bot_spot := Vector2(cx, bottom - pb_h * 0.68)
	draw_circle(top_spot, spot_r, lc)
	draw_circle(bot_spot, spot_r, lc)

	# Penalty arcs (only the part outside the box).
	var arc_r := pitch_w * 0.11
	if arc_r > 0.0:
		var top_angle := acos(clampf((pb_h - (top_spot.y - top)) / arc_r, -1.0, 1.0))
		draw_arc(top_spot, arc_r, top_angle, PI - top_angle, 32, lc, lw, true)
		var bot_angle := acos(clampf((pb_h - (bottom - bot_spot.y)) / arc_r, -1.0, 1.0))
		draw_arc(bot_spot, arc_r, PI + bot_angle, TAU - bot_angle, 32, lc, lw, true)

	# Corner arcs for a more authentic pitch feel.
	var c_r := pitch_w * 0.018
	if c_r > 0.0:
		draw_arc(Vector2(left, top), c_r, 0.0, PI * 0.5, 12, lc, lw, true)
		draw_arc(Vector2(right, top), c_r, PI * 0.5, PI, 12, lc, lw, true)
		draw_arc(Vector2(right, bottom), c_r, PI, PI * 1.5, 12, lc, lw, true)
		draw_arc(Vector2(left, bottom), c_r, PI * 1.5, TAU, 12, lc, lw, true)
