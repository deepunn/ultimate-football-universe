extends RefCounted
## UFU design system: palette, typography and reusable control builders.
## The palette is applied at boot from the persisted colour mode
## (AppSettings) so colour-blind and high-contrast modes restyle every screen.

const AppSettings = preload("res://scripts/core/app_settings.gd")

static var BG := Color("0E1116")
static var SURFACE := Color("161A21")
static var SURFACE2 := Color("1F242D")
static var SURFACE3 := Color("2A303C")
static var GOLD := Color("D4AF37")
static var GREEN := Color("2E7D32")
static var GREEN_LIGHT := Color("43A047")
static var TEXT := Color("E8EAED")
static var MUTED := Color("9AA3B2")
static var RED := Color("E53935")
static var OUTLINE := Color("3A4150")

static var _bold_font: Font = null
static var _regular_font: Font = null


static func apply_palette(mode: String) -> void:
	## Applies a colour mode ("default", "colourblind", "high_contrast").
	var p: Dictionary = AppSettings.palette(mode)
	BG = p["bg"]
	SURFACE = p["surface"]
	SURFACE2 = p["surface2"]
	SURFACE3 = p["surface3"]
	GOLD = p["gold"]
	GREEN = p["green"]
	GREEN_LIGHT = p["green_light"]
	TEXT = p["text"]
	MUTED = p["muted"]
	RED = p["red"]
	OUTLINE = p["outline"]


static func bold_font() -> Font:
	if _bold_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["sans-serif", "Roboto", "Noto Sans"])
		f.font_weight = 700
		_bold_font = f
	return _bold_font


static func regular_font() -> Font:
	if _regular_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["sans-serif", "Roboto", "Noto Sans"])
		f.font_weight = 400
		_regular_font = f
	return _regular_font


static func label(text: String, size: int = 16, color = null, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", TEXT if color == null else color)
	l.add_theme_font_override("font", bold_font() if bold else regular_font())
	return l


static func wrapped_label(text: String, size: int = 15, color = null) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func _button_style(bg: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(10)
	sb.border_color = border
	sb.set_border_width_all(1 if border.a > 0.0 else 0)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func button(text: String, cb: Callable = Callable(), accent: bool = false, min_h: int = 50) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_font_override("font", bold_font())
	b.focus_mode = Control.FOCUS_NONE
	if accent:
		b.add_theme_stylebox_override("normal", _button_style(GOLD))
		b.add_theme_stylebox_override("hover", _button_style(Color("E3C35A")))
		b.add_theme_stylebox_override("pressed", _button_style(Color("B8962E")))
		b.add_theme_stylebox_override("disabled", _button_style(Color("4A4535")))
		b.add_theme_color_override("font_color", BG)
		b.add_theme_color_override("font_hover_color", BG)
		b.add_theme_color_override("font_pressed_color", BG)
		b.add_theme_color_override("font_disabled_color", Color("8A8468"))
	else:
		b.add_theme_stylebox_override("normal", _button_style(SURFACE2, OUTLINE))
		b.add_theme_stylebox_override("hover", _button_style(SURFACE3, OUTLINE))
		b.add_theme_stylebox_override("pressed", _button_style(Color("151920"), OUTLINE))
		b.add_theme_stylebox_override("disabled", _button_style(SURFACE, Color("262C36")))
		b.add_theme_color_override("font_color", TEXT)
		b.add_theme_color_override("font_hover_color", TEXT)
		b.add_theme_color_override("font_pressed_color", MUTED)
		b.add_theme_color_override("font_disabled_color", Color("5A6270"))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


static func small_button(text: String, cb: Callable = Callable()) -> Button:
	var b := button(text, cb, false, 36)
	b.add_theme_font_size_override("font_size", 14)
	return b


static func panel(bg = null, radius: int = 14, pad: int = 16, border: Color = Color.TRANSPARENT) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = SURFACE if bg == null else bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(1 if border.a > 0.0 else 0)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	p.add_theme_stylebox_override("panel", sb)
	return p


static func hbox(sep: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func vbox(sep: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func progress(value: float, color = null, height: int = 10) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0
	pb.max_value = 100
	pb.value = clampf(value, 0, 100)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(120, height)
	var bg := StyleBoxFlat.new()
	bg.bg_color = SURFACE3
	bg.set_corner_radius_all(height / 2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD if color == null else color
	fill.set_corner_radius_all(height / 2)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	return pb


static func hex_color(hex: String, fallback = null) -> Color:
	if hex.is_valid_html_color():
		return Color(hex)
	return GREEN if fallback == null else fallback


static func money(value: int) -> String:
	var v := absi(value)
	var s := ""
	if v >= 1_000_000_000:
		s = "%.2fB" % (float(v) / 1_000_000_000.0)
	elif v >= 1_000_000:
		s = "%.1fM" % (float(v) / 1_000_000.0)
	elif v >= 1_000:
		s = "%.0fK" % (float(v) / 1_000.0)
	else:
		s = str(v)
	return ("-" if value < 0 else "") + "€" + s


static func divider() -> ColorRect:
	var r := ColorRect.new()
	r.color = OUTLINE
	r.custom_minimum_size = Vector2(0, 1)
	return r
