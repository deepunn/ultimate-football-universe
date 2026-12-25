extends SceneTree
## Generates the app launcher icons (legacy 192, adaptive foreground 432,
## adaptive background 432 + 512 store icon) from procedural vector drawing.
## Run: xvfb-run -a -s "-screen 0 512x512x24" godot --path . --rendering-driver opengl3 --script res://tools/gen_icons.gd

const OUT_DIR := "res://assets/textures/"
const FONT_DISPLAY := "res://assets/fonts/BarlowCondensed-ExtraBold.ttf"
const FONT_BOLD := "res://assets/fonts/BarlowCondensed-SemiBold.ttf"


class IconCanvas extends Control:
	var mode := "full"  # full | foreground | background
	var display_font: Font
	var bold_font: Font

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		var cy := h * 0.5
		if mode == "background":
			_draw_background(w, h)
			return
		if mode == "full":
			_draw_background(w, h)
			_draw_shield(cx, cy + h * 0.005, h * 0.80)
		elif mode == "foreground":
			_draw_shield(cx, cy + h * 0.005, h * 0.56)

	func _draw_background(w: float, h: float) -> void:
		# Deep night-sky navy with a stadium floodlight bloom behind the badge.
		var bands := 64
		for i in range(bands):
			var t := float(i) / float(bands)
			var col := Color("0C1B2E").lerp(Color("05080E"), t)
			draw_rect(Rect2(0, h * t, w, h / float(bands) + 1.0), col)
		var glow_c := Vector2(w * 0.5, h * 0.44)
		for k in range(36):
			var r := w * (0.52 - float(k) * 0.0125)
			var a := 0.010 + float(k) * 0.0016
			draw_circle(glow_c, r, Color(0.96, 0.80, 0.38, a))
		# Subtle pitch stripes along the bottom third.
		for i in range(10):
			var sx := w * (float(i) / 10.0)
			var col2 := Color(0.10, 0.34, 0.20, 0.10) if i % 2 == 0 else Color(0.05, 0.20, 0.12, 0.10)
			draw_rect(Rect2(sx, h * 0.70, w / 10.0 + 1.0, h * 0.30), col2)
		# Thin gold frame inset.
		var inset := w * 0.045
		var frame := Color(0.91, 0.76, 0.35, 0.55)
		draw_rect(Rect2(inset, inset, w - inset * 2.0, h - inset * 2.0), frame, false, maxf(1.0, w * 0.008))

	func _shield_points(cx: float, cy: float, hh: float) -> PackedVector2Array:
		var hw := hh * 0.40
		var pts := PackedVector2Array()
		# Rounded top shoulders using a quadratic curve.
		var top := cy - hh * 0.5
		var shoulder := top + hh * 0.14
		var side_bottom := cy + hh * 0.10
		var bottom := cy + hh * 0.5
		# Top edge curve (centre dips slightly like a classic crest).
		for i in range(13):
			var t := float(i) / 12.0
			var x := lerpf(-hw * 0.86, hw * 0.86, t)
			var y := top + hh * 0.045 * (1.0 - sin(t * PI))
			pts.append(Vector2(cx + x, y))
		# Right shoulder curve.
		for i in range(1, 9):
			var t := float(i) / 8.0
			var p := _quad(Vector2(cx + hw * 0.86, top), Vector2(cx + hw * 0.95, top + hh * 0.012), Vector2(cx + hw, shoulder), t)
			pts.append(p)
		# Right side tapering to the point.
		for i in range(1, 13):
			var t := float(i) / 12.0
			var p := _quad(Vector2(cx + hw, shoulder), Vector2(cx + hw, side_bottom), Vector2(cx, bottom), t)
			pts.append(p)
		# Left side mirrored.
		for i in range(1, 13):
			var t := float(i) / 12.0
			var p := _quad(Vector2(cx, bottom), Vector2(cx - hw, side_bottom), Vector2(cx - hw, shoulder), t)
			pts.append(p)
		for i in range(1, 9):
			var t := float(i) / 8.0
			var p := _quad(Vector2(cx - hw, shoulder), Vector2(cx - hw * 0.95, top + hh * 0.012), Vector2(cx - hw * 0.86, top), t)
			pts.append(p)
		return pts

	func _quad(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
		var u := 1.0 - t
		return a * (u * u) + b * (2.0 * u * t) + c * (t * t)

	func _clip_halfplane(poly: PackedVector2Array, origin: Vector2, normal: Vector2, keep_greater: bool) -> PackedVector2Array:
		var out := PackedVector2Array()
		if poly.is_empty():
			return out
		var n := poly.size()
		for i in range(n):
			var a := poly[i]
			var b := poly[(i + 1) % n]
			var da := (a - origin).dot(normal)
			var db := (b - origin).dot(normal)
			if not keep_greater:
				da = -da
				db = -db
			var in_a := da >= 0.0
			var in_b := db >= 0.0
			if in_a:
				out.append(a)
			if in_a != in_b:
				var t := da / (da - db)
				out.append(a.lerp(b, t))
		return out

	func _draw_shield(cx: float, cy: float, hh: float) -> void:
		# Soft drop shadow halo (many thin layers for a smooth falloff).
		for k in range(14):
			var sh := _shield_points(cx, cy + hh * 0.020 + float(k) * hh * 0.003, hh * (1.015 + float(k) * 0.005))
			draw_colored_polygon(sh, Color(0, 0, 0, 0.035))
		# Gold outer crest with a bright inner rim.
		draw_colored_polygon(_shield_points(cx, cy, hh), Color("E9C45C"))
		draw_colored_polygon(_shield_points(cx, cy, hh * 0.965), Color("F7E39B"))
		draw_colored_polygon(_shield_points(cx, cy, hh * 0.935), Color("B88A2A"))
		# Inner field: green with horizontal shading, stripes and a diagonal sash.
		var inner := _shield_points(cx, cy, hh * 0.885)
		var top := cy - hh * 0.5
		var bot := cy + hh * 0.5
		var bands := 28
		for i in range(bands):
			var t0 := float(i) / float(bands)
			var t1 := float(i + 1) / float(bands)
			var y0 := lerpf(top, bot, t0)
			var y1 := lerpf(top, bot, t1)
			var c := Color("1E8A52").lerp(Color("0C4E2E"), t0)
			var strip := _clip_halfplane(_clip_halfplane(inner, Vector2(0, y0), Vector2(0, 1), true), Vector2(0, y1), Vector2(0, 1), false)
			if strip.size() >= 3:
				draw_colored_polygon(strip, c)
		# Alternating darker vertical stripes clipped to the shield.
		var hw := hh * 0.40
		for i in range(6):
			if i % 2 != 0:
				continue
			var x0 := cx - hw + (float(i) / 6.0) * hw * 2.0
			var x1 := cx - hw + (float(i + 1) / 6.0) * hw * 2.0
			var sp := _clip_halfplane(_clip_halfplane(inner, Vector2(x0, 0), Vector2(1, 0), true), Vector2(x1, 0), Vector2(1, 0), false)
			if sp.size() >= 3:
				draw_colored_polygon(sp, Color(0.02, 0.12, 0.06, 0.22))
		# Gold diagonal sash.
		var sash_o := Vector2(cx - hh * 0.10, cy)
		var sn := Vector2(-0.7071, 0.7071)
		var sash := _clip_halfplane(_clip_halfplane(inner, sash_o + sn * hh * 0.075, sn, false), sash_o - sn * hh * 0.075, sn, true)
		if sash.size() >= 3:
			draw_colored_polygon(sash, Color(0.95, 0.80, 0.38, 0.95))
		# Inner highlight arc along the top-left rim.
		var hl := _clip_halfplane(_clip_halfplane(inner, Vector2(0, top + hh * 0.01), Vector2(0, 1), true), Vector2(0, top + hh * 0.10), Vector2(0, 1), false)
		if hl.size() >= 3:
			draw_colored_polygon(hl, Color(1, 1, 1, 0.10))
		# Monogram UFU with a dark drop shadow.
		var fs := int(hh * 0.40)
		var text := "UFU"
		var sz := display_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var tp := Vector2(cx - sz.x * 0.5, cy + hh * 0.055)
		# Soft dark plate behind the letters for contrast.
		draw_circle(Vector2(cx, cy), hh * 0.255, Color(0.03, 0.10, 0.05, 0.35))
		draw_string(display_font, tp + Vector2(0, maxf(1.5, hh * 0.018)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.55))
		draw_string(display_font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("FFF9E8"))
		# Gold star above the monogram.
		var star_c := Vector2(cx, cy - hh * 0.285)
		var star_r := hh * 0.045
		draw_colored_polygon(_star(star_c, star_r, star_r * 0.45), Color("FFE38A"))
		# Tiny "EST. 2026" arc line at the bottom tip.
		var small := "FOOTBALL UNIVERSE"
		var sfs := int(hh * 0.062)
		var ssz := bold_font.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs)
		draw_string(bold_font, Vector2(cx - ssz.x * 0.5, cy + hh * 0.335), small, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(0.98, 0.92, 0.72, 0.94))
		# Outer gold rim stroke for crispness.
		var rim := _shield_points(cx, cy, hh)
		rim.append(rim[0])
		draw_polyline(rim, Color(0.32, 0.22, 0.06, 0.85), maxf(1.5, hh * 0.012), true)

	func _star(c: Vector2, r_out: float, r_in: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in range(10):
			var ang := -PI * 0.5 + float(i) * PI / 5.0
			var r := r_out if i % 2 == 0 else r_in
			pts.append(c + Vector2(cos(ang), sin(ang)) * r)
		return pts


func _init() -> void:
	call_deferred("_run")


func _frames(n: int = 3) -> void:
	for i in range(n):
		await process_frame


func _render(mode: String, size_px: int, out_name: String) -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(size_px, size_px)
	sv.transparent_bg = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var canvas := IconCanvas.new()
	canvas.mode = mode
	canvas.display_font = FontFile.new()
	canvas.display_font.load_dynamic_font(FONT_DISPLAY)
	canvas.bold_font = FontFile.new()
	canvas.bold_font.load_dynamic_font(FONT_BOLD)
	canvas.size = Vector2(size_px, size_px)
	canvas.position = Vector2.ZERO
	sv.add_child(canvas)
	await _frames(4)
	await RenderingServer.frame_post_draw
	var img: Image = sv.get_texture().get_image()
	var path: String = OUT_DIR + out_name
	var err := img.save_png(ProjectSettings.globalize_path(path))
	print("ICON %s %dx%d err=%d" % [out_name, img.get_width(), img.get_height(), err])
	sv.queue_free()
	await _frames(2)


func _run() -> void:
	await _render("full", 192, "icon_192.png")
	await _render("foreground", 432, "icon_432.png")
	await _render("background", 432, "icon_bg_432.png")
	await _render("full", 512, "icon_512.png")
	quit()
