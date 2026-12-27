extends Control
## Procedural club crest: a shield in the club's colours with a monogram and an
## optional star for the current captain. Drawn entirely in code so every one
## of the 900+ clubs gets a unique, resolution-independent badge.

const UI = preload("res://scripts/ui/ui.gd")

var primary := Color("1B5E3B")
var secondary := Color("D4AF37")
var text_color := Color.WHITE
var initials := "UFU"
var pattern := "stripes"  # stripes | halves | sash | hoop
var captain := false
var gold_trim := true


func setup(club, is_captain: bool = false) -> Control:
	## Configures the crest from a ClubData (or dictionary) and returns self.
	captain = is_captain
	if club != null:
		_apply_club(club)
	custom_minimum_size = Vector2(44, 44)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func _apply_club(club) -> void:
	var p := str(club.primary_color)
	var s := str(club.secondary_color)
	primary = Color(p) if p.is_valid_html_color() else Color("1B5E3B")
	secondary = Color(s) if s.is_valid_html_color() else Color("D4AF37")
	# Keep enough contrast between the two shield colours.
	if _dist(primary, secondary) < 0.32:
		secondary = Color.WHITE if primary.get_luminance() < 0.6 else Color("101418")
	text_color = Color.WHITE if primary.get_luminance() < 0.62 else Color("101418")
	initials = _short_initials(str(club.name))
	var h := absi(int(str(club.id).hash())) % 4
	pattern = ["stripes", "halves", "sash", "hoop"][h]


static func _short_initials(name: String) -> String:
	var words := name.replace("-", " ").replace(".", " ").split(" ", false)
	var out := ""
	for w in words:
		if w.length() > 0:
			out += w.substr(0, 1).to_upper()
	if out.length() > 3:
		out = out.substr(0, 3)
	if out.length() == 1 and name.length() >= 3:
		out = name.substr(0, 3).to_upper()
	return out


static func _dist(a: Color, b: Color) -> float:
	return sqrt(pow(a.r - b.r, 2.0) + pow(a.g - b.g, 2.0) + pow(a.b - b.b, 2.0))


func _half_width(t: float, w: float) -> float:
	# Shield profile: rounded shoulders then a taper to the bottom point.
	if t < 0.06:
		return w * 0.5 * (0.58 + 0.42 * sqrt(clampf(t / 0.06, 0.0, 1.0)))
	if t < 0.62:
		return w * 0.5 * (1.0 - 0.08 * smoothstep(0.0, 1.0, (t - 0.36) / 0.26))
	var k := clampf((t - 0.62) / 0.38, 0.0, 1.0)
	return w * 0.5 * 0.92 * sqrt(maxf(0.0, 1.0 - k * k))


func _shield_points(w: float, h: float, steps: int = 22) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cx := w * 0.5
	# Left edge top -> bottom point.
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		pts.append(Vector2(cx - _half_width(t, w), t * h))
	# Right edge bottom -> top.
	for i in range(steps, -1, -1):
		var t := float(i) / float(steps)
		pts.append(Vector2(cx + _half_width(t, w), t * h))
	return pts


func _band_polygon(w: float, h: float, x0: float, x1: float, steps: int = 18) -> PackedVector2Array:
	## Clips the shield shape to a vertical band [x0, x1] (relative to half width).
	var cx := w * 0.5
	var pts := PackedVector2Array()
	var left_pts: Array = []
	var right_pts: Array = []
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var hw := _half_width(t, w)
		var l: float = clampf(cx - hw, cx + x0, cx + x1)
		var r: float = clampf(cx + hw, cx + x0, cx + x1)
		if r <= l:
			continue
		left_pts.append(Vector2(l, t * h))
		right_pts.append(Vector2(r, t * h))
	if left_pts.is_empty():
		return pts
	for p in left_pts:
		pts.append(p)
	for i in range(right_pts.size() - 1, -1, -1):
		pts.append(right_pts[i])
	return pts


func _draw() -> void:
	var w: float = minf(size.x, size.y)
	var h: float = w * 1.12
	var ox: float = (size.x - w) * 0.5
	var oy: float = (size.y - h) * 0.5 - (w * 0.06 if captain else 0.0)
	# Soft drop shadow.
	var shadow := _shield_points(w, h)
	var sh_col := Color(0, 0, 0, 0.28)
	var sh_pts := PackedVector2Array()
	for p in shadow:
		sh_pts.append(Vector2(ox, oy) + p + Vector2(0, maxf(1.5, w * 0.045)))
	draw_colored_polygon(sh_pts, sh_col)
	var base := _shield_points(w, h)
	var base_world := PackedVector2Array()
	for p in base:
		base_world.append(Vector2(ox, oy) + p)
	draw_colored_polygon(base_world, primary)
	# Pattern overlays, clipped to the shield profile.
	var sec := secondary
	if pattern == "halves":
		var band := _band_polygon(w, h, 0.0, w * 0.5)
		var world := PackedVector2Array()
		for p in band:
			world.append(Vector2(ox, oy) + p)
		if world.size() >= 3:
			draw_colored_polygon(world, sec)
	elif pattern == "stripes":
		for k in range(-2, 3):
			var x0: float = k * w * 0.28 - w * 0.06
			var x1: float = x0 + w * 0.12
			var band2 := _band_polygon(w, h, x0, x1)
			var world2 := PackedVector2Array()
			for p in band2:
				world2.append(Vector2(ox, oy) + p)
			if world2.size() >= 3:
				draw_colored_polygon(world2, Color(sec.r, sec.g, sec.b, 0.88))
	elif pattern == "sash":
		# Diagonal sash drawn as clipped thin bands.
		var steps := 20
		for s in range(steps):
			var y0: float = h * float(s) / steps
			var y1: float = h * float(s + 1) / steps
			var shift0: float = lerpf(-w * 0.42, w * 0.42, float(s) / steps)
			var xa: float = w * 0.5 + shift0 - w * 0.16
			var xb: float = w * 0.5 + shift0 + w * 0.16
			# Clip to shield width at this row.
			var t_mid: float = (y0 + y1) * 0.5 / h
			var hw := _half_width(t_mid, w)
			var l: float = maxf(w * 0.5 - hw, minf(xa, xb))
			var r: float = minf(w * 0.5 + hw, maxf(xa, xb))
			if r > l:
				var quad := PackedVector2Array([
					Vector2(ox + l, oy + y0), Vector2(ox + r, oy + y0),
					Vector2(ox + r, oy + y1), Vector2(ox + l, oy + y1)])
				draw_colored_polygon(quad, sec)
	else:  # hoop
		var y_top: float = h * 0.36
		var y_bot: float = h * 0.54
		var steps_h := 10
		for s in range(steps_h):
			var ya: float = lerpf(y_top, y_bot, float(s) / steps_h)
			var yb: float = lerpf(y_top, y_bot, float(s + 1) / steps_h)
			var hwa := _half_width(ya / h, w)
			var hwb := _half_width(yb / h, w)
			var quad2 := PackedVector2Array([
				Vector2(ox + w * 0.5 - hwa, oy + ya), Vector2(ox + w * 0.5 + hwa, oy + ya),
				Vector2(ox + w * 0.5 + hwb, oy + yb), Vector2(ox + w * 0.5 - hwb, oy + yb)])
			draw_colored_polygon(quad2, sec)
	# Glossy top light and inner shading.
	var gloss_h: float = h * 0.40
	var gloss := _band_polygon(w, gloss_h, -w, w)
	var gloss_world := PackedVector2Array()
	for p in gloss:
		gloss_world.append(Vector2(ox, oy) + p)
	if gloss_world.size() >= 3:
		draw_colored_polygon(gloss_world, Color(1, 1, 1, 0.07))
	# Border trim.
	var outline := PackedVector2Array()
	for p in base:
		outline.append(Vector2(ox, oy) + p)
	outline.append(Vector2(ox, oy) + base[0])
	var trim := Color("D8BE62") if gold_trim else Color(1, 1, 1, 0.85)
	draw_polyline(outline, trim, maxf(1.5, w * 0.055), true)
	# Inner top highlight.
	var inner := PackedVector2Array()
	for p in _shield_points(w * 0.86, h * 0.86):
		inner.append(Vector2(ox + w * 0.07, oy + h * 0.06) + p)
	inner.append(Vector2(ox + w * 0.07, oy + h * 0.06) + _shield_points(w * 0.86, h * 0.86)[0])
	draw_polyline(inner, Color(1, 1, 1, 0.18), maxf(1.0, w * 0.02), true)
	# Monogram.
	if w >= 18.0:
		var fs: int = clampi(int(w * (0.44 if initials.length() <= 2 else 0.34)), 8, 96)
		var font: Font = UI.display_black_font()
		var tw: float = font.get_string_size(initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var ty: float = oy + h * 0.54 + fs * 0.34
		var tc: Color = Color("12171D") if primary.get_luminance() > 0.62 else Color("F4F5F7")
		# Subtle drop shadow for legibility over patterned fills.
		draw_string(font, Vector2(ox + w * 0.5 - tw * 0.5 + maxf(0.5, w * 0.015), ty + maxf(0.5, w * 0.02)), initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.40))
		draw_string(font, Vector2(ox + w * 0.5 - tw * 0.5, ty), initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)
	# Captain star above the crest.
	if captain and w >= 24.0:
		var star_c := Vector2(ox + w * 0.5, oy - w * 0.02)
		_draw_star(star_c, w * 0.16, Color("FFD54F"))
		_draw_star(star_c, w * 0.07, Color("FFF8DC"))


func _draw_star(center: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(10):
		var ang: float = -PI * 0.5 + float(i) * PI / 5.0
		var rr: float = r if i % 2 == 0 else r * 0.45
		pts.append(center + Vector2(cos(ang), sin(ang)) * rr)
	draw_colored_polygon(pts, col)
