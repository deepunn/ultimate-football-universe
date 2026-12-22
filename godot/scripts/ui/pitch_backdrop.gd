extends Control
## Subtle stylized football pitch drawn in the background of menus.

var line_color := Color(1, 1, 1, 0.055)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0 or h <= 0:
		return
	var lw := 2.0
	# Pitch rectangle: perspective-ish large pitch anchored to the bottom.
	var left := w * 0.08
	var right := w * 0.92
	var top := h * 0.16
	var bottom := h * 1.05
	var center_y := (top + bottom) * 0.5
	var cx := (left + right) * 0.5
	# Outer boundary
	draw_rect(Rect2(left, top, right - left, bottom - top), line_color, false, lw)
	# Halfway line
	draw_line(Vector2(left, center_y), Vector2(right, center_y), line_color, lw)
	# Center circle
	var radius := (right - left) * 0.13
	draw_arc(Vector2(cx, center_y), radius, 0, TAU, 64, line_color, lw)
	draw_circle(Vector2(cx, center_y), 5.0, line_color)
	# Penalty boxes (top and bottom)
	var pb_w := (right - left) * 0.42
	var pb_h := (bottom - top) * 0.16
	draw_rect(Rect2(cx - pb_w * 0.5, top, pb_w, pb_h), line_color, false, lw)
	draw_rect(Rect2(cx - pb_w * 0.5, bottom - pb_h, pb_w, pb_h), line_color, false, lw)
	# Six yard boxes
	var sb_w := (right - left) * 0.2
	var sb_h := (bottom - top) * 0.06
	draw_rect(Rect2(cx - sb_w * 0.5, top, sb_w, sb_h), line_color, false, lw)
	draw_rect(Rect2(cx - sb_w * 0.5, bottom - sb_h, sb_w, sb_h), line_color, false, lw)
	# Goal boxes
	var gb_w := (right - left) * 0.1
	draw_rect(Rect2(cx - gb_w * 0.5, top - 12, gb_w, 12), line_color, false, lw)
	draw_rect(Rect2(cx - gb_w * 0.5, bottom, gb_w, 12), line_color, false, lw)
