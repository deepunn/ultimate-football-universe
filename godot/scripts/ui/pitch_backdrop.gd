extends Control
## Stylised night-stadium pitch backdrop drawn procedurally behind setup
## and menu screens: perspective pitch with mowing stripes, floodlight glow and
## beams, crowd lights, mowing sheen, vignette and readability gradients.
## A very subtle shimmer/drift runs unless reduced_motion is enabled.
##
## Public field `line_color` is kept for compatibility: its alpha scales the
## pitch markings (set alpha to 0 to hide lines).

const UI = preload("res://scripts/ui/ui.gd")
const TEX_GLOW := "res://assets/textures/glow.png"
const TEX_VIGNETTE := "res://assets/textures/vignette.png"

var line_color := Color(1, 1, 1, 0.05)
var reduced_motion := false

var _glow: Texture2D
var _vignette: Texture2D
var _time := 0.0
var _redraw_acc := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	_resolve_reduced_motion()
	_glow = _load_tex(TEX_GLOW, 256)
	_vignette = _load_tex(TEX_VIGNETTE, 256)
	set_process(not reduced_motion)


func _resolve_reduced_motion() -> void:
	# Screens own `_app`; inherit its accessibility setting if available.
	var p := get_parent()
	if p != null and "_app" in p:
		var app = p.get("_app")
		if app != null and is_instance_valid(app) and app.get("reduced_motion") != null:
			reduced_motion = bool(app.get("reduced_motion"))


func _load_tex(path: String, max_w: int) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load(path) != OK or img.is_empty():
		return null
	if max_w > 0 and img.get_width() > max_w:
		var ratio: float = float(max_w) / float(img.get_width())
		img.resize(max_w, maxi(1, int(round(float(img.get_height()) * ratio))), Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	if reduced_motion:
		_redraw_acc = 0.0
		return
	_time += delta
	_redraw_acc += delta
	# ~15 fps is plenty for slow ambient light drift and keeps CPU/GPU low.
	if _redraw_acc >= 0.066:
		_redraw_acc = 0.0
		queue_redraw()


static func _hash(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)


static func _pt(u: float, v: float, cx: float, top: float, bottom: float, far_hw: float, near_hw: float) -> Vector2:
	var half: float = lerpf(far_hw, near_hw, v)
	return Vector2(cx + (u - 0.5) * 2.0 * half, lerpf(top, bottom, v))


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var t: float = 0.0 if reduced_motion else _time
	var bg: Color = UI.BG if UI != null else Color("0C1015")
	var shimmer: float = 1.0 if reduced_motion else 1.0 + 0.11 * sin(t * 0.8) + 0.04 * sin(t * 1.9 + 1.3)

	# --- Night sky / stadium wash -------------------------------------------
	_gradient_quad(0, 0, w, h, Color(0.035, 0.058, 0.095, 1.0), Color(0.028, 0.062, 0.062, 1.0), false)
	_gradient_quad(0, h * 0.34, w, h, Color(0.03, 0.07, 0.06, 0.0), Color(0.018, 0.045, 0.04, 1.0), false)

	var cx := w * 0.5
	var top := h * 0.25
	var bottom := h * 1.04
	var ph := bottom - top
	var far_hw := w * 0.36
	var near_hw := w * 0.80

	# --- Floodlight glows (behind stands) -----------------------------------
	var glow_size := maxf(maxf(w * 0.55, 280.0), h * 0.6)
	var left_pylon := Vector2(cx - w * 0.36, top - h * 0.215)
	var right_pylon := Vector2(cx + w * 0.36, top - h * 0.215)
	var warm := Color(1.0, 0.89, 0.64)
	if _glow != null and is_instance_valid(_glow):
		draw_texture_rect(_glow, Rect2(left_pylon.x - glow_size * 0.5, left_pylon.y - glow_size * 0.5, glow_size, glow_size), false, Color(warm.r, warm.g, warm.b, 0.17 * shimmer))
		draw_texture_rect(_glow, Rect2(right_pylon.x - glow_size * 0.5, right_pylon.y - glow_size * 0.5, glow_size, glow_size), false, Color(warm.r, warm.g, warm.b, 0.14 * shimmer))
	else:
		for pylon in [left_pylon, right_pylon]:
			for k in range(3):
				draw_circle(pylon, 120.0 + float(k) * 90.0, Color(warm.r, warm.g, warm.b, 0.022 * shimmer))

	# --- Floodlight beams fanning onto the pitch ----------------------------
	for side in [-1.0, 1.0]:
		var src: Vector2 = left_pylon if side < 0.0 else right_pylon
		var near_x: float = cx + side * w * 0.05
		var far_x: float = cx + side * w * 0.52
		# Order bottom edge as left/right so the beam quad stays convex for
		# both sides (otherwise side=-1 yields a self-intersecting bow-tie).
		var bx_left: float = minf(near_x, far_x)
		var bx_right: float = maxf(near_x, far_x)
		var beam := PackedVector2Array([
			src + Vector2(-w * 0.012, 0),
			src + Vector2(w * 0.012, 0),
			Vector2(bx_right, h * 0.94),
			Vector2(bx_left, h * 0.94),
		])
		var bc := Color(warm.r, warm.g, warm.b, 0.055 * shimmer)
		draw_polygon(beam, PackedColorArray([bc, bc, Color(warm.r, warm.g, warm.b, 0.0), Color(warm.r, warm.g, warm.b, 0.0)]))

	# --- Stadium bowl silhouette + crowd lights -----------------------------
	var bowl_cx := cx
	var bowl_cy := top + h * 0.02
	var bowl_rx := w * 0.78
	var bowl_ry := h * 0.215
	draw_colored_polygon(_ellipse(Vector2(bowl_cx, bowl_cy), bowl_rx, bowl_ry, 40), Color(0.018, 0.03, 0.048, 0.94))
	# tier rim line
	var rim_pts := _ellipse(Vector2(bowl_cx, bowl_cy + h * 0.055), bowl_rx * 0.97, bowl_ry * 0.82, 36)
	rim_pts.append(rim_pts[0])
	draw_polyline(rim_pts, Color(0.5, 0.62, 0.78, 0.07), 1.2, true)

	var crowd_n := 86
	for i in range(crowd_n):
		var fx: float = _hash(float(i) * 3.17 + 0.3)
		var fy: float = _hash(float(i) * 7.71 + 1.9)
		var yy: float = top - 4.0 - fy * h * 0.165
		var dy: float = (yy - bowl_cy) / bowl_ry
		var span: float = bowl_rx * sqrt(maxf(0.0, 1.0 - clampf(dy * dy, 0.0, 1.0)))
		if span <= 4.0:
			continue
		var px: float = bowl_cx + (fx - 0.5) * 2.0 * span
		var tw: float = 0.55
		if not reduced_motion:
			tw = 0.4 + 0.6 * (0.5 + 0.5 * sin(t * (0.8 + fx * 1.8) + float(i) * 1.7))
		var base_col := Color(0.74, 0.8, 0.94, 0.09 + 0.15 * tw)
		if i % 9 == 0:
			base_col = Color(0.95, 0.82, 0.55, 0.10 + 0.20 * tw)
		draw_circle(Vector2(px, yy), 0.9 + 1.1 * _hash(float(i) * 9.7), base_col)
	# Sparse camera flashes in the stands.
	for i in range(9):
		var fx2: float = 0.08 + 0.84 * _hash(float(i) * 11.3 + 2.7)
		var fy2: float = 0.15 + 0.75 * _hash(float(i) * 6.1 + 8.4)
		var yy2: float = top - 5.0 - fy2 * h * 0.15
		var flash_x: float = bowl_cx + (fx2 - 0.5) * 2.0 * bowl_rx * 0.82
		var pulse: float = 0.0
		if not reduced_motion:
			var ph_off: float = _hash(float(i) * 4.7 + 3.3) * TAU
			pulse = pow(maxf(0.0, sin(t * (0.7 + 0.6 * fx2) + ph_off)), 10.0)
		if pulse > 0.02:
			if _glow != null and is_instance_valid(_glow):
				draw_texture_rect(_glow, Rect2(flash_x - 24.0, yy2 - 24.0, 48.0, 48.0), false, Color(1.0, 0.97, 0.86, 0.30 * pulse))
			draw_circle(Vector2(flash_x, yy2), 1.5, Color(1, 1, 1, 0.72 * pulse))

	# --- Pitch turf (perspective trapezoid) ---------------------------------
	var tl := _pt(0.0, 0.0, cx, top, bottom, far_hw, near_hw)
	var tr := _pt(1.0, 0.0, cx, top, bottom, far_hw, near_hw)
	var br := _pt(1.0, 1.0, cx, top, bottom, far_hw, near_hw)
	var bl := _pt(0.0, 1.0, cx, top, bottom, far_hw, near_hw)
	var turf_far := Color(0.070, 0.165, 0.120, 0.94)
	var turf_near := Color(0.048, 0.135, 0.094, 0.97)
	draw_polygon(PackedVector2Array([tl, tr, br, bl]), PackedColorArray([turf_far, turf_far, turf_near, turf_near]))

	# Mowing stripes.
	var bands := 12
	for i in range(bands):
		if i % 2 == 0:
			continue
		var u0: float = float(i) / float(bands)
		var u1: float = float(i + 1) / float(bands)
		var strip := PackedVector2Array([
			_pt(u0, 0.0, cx, top, bottom, far_hw, near_hw),
			_pt(u1, 0.0, cx, top, bottom, far_hw, near_hw),
			_pt(u1, 1.0, cx, top, bottom, far_hw, near_hw),
			_pt(u0, 1.0, cx, top, bottom, far_hw, near_hw),
		])
		draw_colored_polygon(strip, Color(1.0, 1.0, 1.0, 0.028))

	# Center spotlight sheen on the grass.
	if _glow != null and is_instance_valid(_glow):
		var sw := w * 1.0
		var sh := ph * 0.78
		draw_texture_rect(_glow, Rect2(cx - sw * 0.5, (top + bottom) * 0.5 - sh * 0.5, sw, sh), false, Color(1.0, 0.96, 0.8, 0.10 * shimmer))

	# Moving broadcast sheen sweeping across the turf.
	if not reduced_motion:
		var sweep: float = fmod(t * 0.045, 1.55) - 0.28
		var su0: float = clampf(sweep, 0.0, 1.0)
		var su1: float = clampf(sweep + 0.15, 0.0, 1.0)
		if su1 > su0 + 0.003:
			var sheen := PackedVector2Array([
				_pt(su0, 0.0, cx, top, bottom, far_hw, near_hw),
				_pt(su1, 0.0, cx, top, bottom, far_hw, near_hw),
				_pt(su1, 1.0, cx, top, bottom, far_hw, near_hw),
				_pt(su0, 1.0, cx, top, bottom, far_hw, near_hw),
			])
			draw_polygon(sheen, PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.0)]))

	# --- Pitch markings -----------------------------------------------------
	var lc: Color = line_color if line_color is Color else Color(1, 1, 1, 0.05)
	if lc.a > 0.0:
		var la: float = clampf(lc.a * 2.6, 0.0, 0.6)
		lc = Color(lc.r, lc.g, lc.b, la)
		var lw: float = clampf(minf(w, h) * 0.0036, 1.2, 2.4)
		var spot_r: float = maxf(2.0, lw * 1.25)
		_draw_markings(cx, top, bottom, far_hw, near_hw, lc, lw, spot_r)

	# --- Readability gradients + vignette -----------------------------------
	_gradient_quad(0, 0, w, h * 0.2, Color(bg.r, bg.g, bg.b, 0.42), Color(bg.r, bg.g, bg.b, 0.0), false)
	_gradient_quad(0, h * 0.62, w, h * 0.84, Color(bg.r, bg.g, bg.b, 0.0), Color(bg.r, bg.g, bg.b, 0.44), false)
	_gradient_quad(0, h * 0.84, w, h, Color(bg.r, bg.g, bg.b, 0.44), Color(bg.r, bg.g, bg.b, 0.80), false)
	if _vignette != null and is_instance_valid(_vignette):
		draw_texture_rect(_vignette, Rect2(0, 0, w, h), false, Color(1, 1, 1, 0.9))
	else:
		_gradient_quad(0, 0, w * 0.16, h, Color(bg.r, bg.g, bg.b, 0.42), Color(bg.r, bg.g, bg.b, 0.0), true)
		_gradient_quad(w * 0.84, 0, w, h, Color(bg.r, bg.g, bg.b, 0.0), Color(bg.r, bg.g, bg.b, 0.42), true)


func _draw_markings(cx: float, top: float, bottom: float, far_hw: float, near_hw: float, lc: Color, lw: float, spot_r: float) -> void:
	var ru: float = 9.15 / 68.0
	var rv: float = 9.15 / 105.0
	# Outer boundary.
	var rect_pts := PackedVector2Array([
		_pt(0.0, 0.0, cx, top, bottom, far_hw, near_hw),
		_pt(1.0, 0.0, cx, top, bottom, far_hw, near_hw),
		_pt(1.0, 1.0, cx, top, bottom, far_hw, near_hw),
		_pt(0.0, 1.0, cx, top, bottom, far_hw, near_hw),
		_pt(0.0, 0.0, cx, top, bottom, far_hw, near_hw),
	])
	draw_polyline(rect_pts, lc, lw, true)
	# Halfway line.
	draw_line(_pt(0.0, 0.5, cx, top, bottom, far_hw, near_hw), _pt(1.0, 0.5, cx, top, bottom, far_hw, near_hw), lc, lw, true)
	# Center circle + spot.
	_stroke_arc(0.5, 0.5, ru, rv, 0.0, TAU, 44, cx, top, bottom, far_hw, near_hw, lc, lw, true)
	draw_circle(_pt(0.5, 0.5, cx, top, bottom, far_hw, near_hw), spot_r, lc)

	# Penalty boxes (40.32m wide, 16.5m deep) and six-yard boxes.
	var pbw: float = 40.32 / 68.0 * 0.5
	var pbd: float = 16.5 / 105.0
	var sbw: float = 18.32 / 68.0 * 0.5
	var sbd: float = 5.5 / 105.0
	for is_bottom in [false, true]:
		var v_out: float = 1.0 if is_bottom else 0.0
		var v_in: float = (1.0 - pbd) if is_bottom else pbd
		_stroke_pitch_rect(0.5 - pbw, v_out, 0.5 + pbw, v_in, cx, top, bottom, far_hw, near_hw, lc, lw)
		var v_in6: float = (1.0 - sbd) if is_bottom else sbd
		_stroke_pitch_rect(0.5 - sbw, v_out, 0.5 + sbw, v_in6, cx, top, bottom, far_hw, near_hw, lc, lw)
		# Goal frame (7.32m wide) behind the goal line.
		var gw: float = 7.32 / 68.0 * 0.5
		var gd: float = 2.0 / 105.0
		var v_back: float = (1.0 + gd) if is_bottom else -gd
		_stroke_pitch_rect(0.5 - gw, v_out, 0.5 + gw, v_back, cx, top, bottom, far_hw, near_hw, lc, lw)
		# Net hint lines.
		for k in range(1, 4):
			var nu: float = 0.5 - gw + (float(k) / 4.0) * gw * 2.0
			draw_line(_pt(nu, v_out, cx, top, bottom, far_hw, near_hw), _pt(nu, v_back, cx, top, bottom, far_hw, near_hw), Color(lc.r, lc.g, lc.b, lc.a * 0.45), maxf(1.0, lw * 0.6), true)

	# Penalty spots + arcs outside the box.
	var psv: float = 11.0 / 105.0
	draw_circle(_pt(0.5, psv, cx, top, bottom, far_hw, near_hw), spot_r, lc)
	draw_circle(_pt(0.5, 1.0 - psv, cx, top, bottom, far_hw, near_hw), spot_r, lc)
	var a0: float = asin(clampf((pbd - psv) / rv, -1.0, 1.0))
	_stroke_arc(0.5, psv, ru, rv, a0, PI - a0, 24, cx, top, bottom, far_hw, near_hw, lc, lw, false)
	_stroke_arc(0.5, 1.0 - psv, ru, rv, PI + a0, TAU - a0, 24, cx, top, bottom, far_hw, near_hw, lc, lw, false)

	# Corner arcs (1m radius).
	var cru: float = 1.0 / 68.0
	var crv: float = 1.0 / 105.0
	_stroke_arc(0.0, 0.0, cru, crv, 0.0, PI * 0.5, 8, cx, top, bottom, far_hw, near_hw, lc, lw, false)
	_stroke_arc(1.0, 0.0, cru, crv, PI * 0.5, PI, 8, cx, top, bottom, far_hw, near_hw, lc, lw, false)
	_stroke_arc(1.0, 1.0, cru, crv, PI, PI * 1.5, 8, cx, top, bottom, far_hw, near_hw, lc, lw, false)
	_stroke_arc(0.0, 1.0, cru, crv, PI * 1.5, TAU, 8, cx, top, bottom, far_hw, near_hw, lc, lw, false)


func _stroke_pitch_rect(u0: float, v0: float, u1: float, v1: float, cx: float, top: float, bottom: float, far_hw: float, near_hw: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array([
		_pt(u0, v0, cx, top, bottom, far_hw, near_hw),
		_pt(u1, v0, cx, top, bottom, far_hw, near_hw),
		_pt(u1, v1, cx, top, bottom, far_hw, near_hw),
		_pt(u0, v1, cx, top, bottom, far_hw, near_hw),
		_pt(u0, v0, cx, top, bottom, far_hw, near_hw),
	])
	draw_polyline(pts, col, width, true)


func _stroke_arc(cu: float, cv: float, ru: float, rv: float, a_start: float, a_end: float, steps: int, cx: float, top: float, bottom: float, far_hw: float, near_hw: float, col: Color, width: float, closed: bool) -> void:
	if steps < 2:
		return
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var a: float = lerpf(a_start, a_end, float(i) / float(steps))
		var u: float = cu + cos(a) * ru
		var v: float = cv + sin(a) * rv
		pts.append(_pt(u, v, cx, top, bottom, far_hw, near_hw))
	if closed and pts.size() > 2:
		pts.append(pts[0])
	draw_polyline(pts, col, width, true)


static func _ellipse(center: Vector2, rx: float, ry: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps):
		var a: float = TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _gradient_quad(x0: float, y0: float, x1: float, y1: float, c0: Color, c1: Color, horizontal: bool) -> void:
	if is_nan(x0) or is_nan(x1) or is_nan(y0) or is_nan(y1):
		return
	if is_equal_approx(x0, x1) or is_equal_approx(y0, y1):
		return
	var pts := PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])
	if horizontal:
		draw_polygon(pts, PackedColorArray([c0, c1, c1, c0]))
	else:
		draw_polygon(pts, PackedColorArray([c0, c0, c1, c1]))
