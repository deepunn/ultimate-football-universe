extends RefCounted
## UFU design system: palette, typography and reusable control builders.
## The palette is applied at boot from the persisted colour mode
## (AppSettings) so colour-blind and high-contrast modes restyle every screen.

const AppSettings = preload("res://scripts/core/app_settings.gd")
const AudioLibrary = preload("res://scripts/core/audio_library.gd")

## Premium dark color palette - restrained gold accents, deep charcoal surfaces,
## refined typography hierarchy. Gold is used sparingly as an accent only,
## never as dominant background color.
static var BG := Color("0A0E14")
static var SURFACE := Color("131923")
static var SURFACE2 := Color("1C2431")
static var SURFACE3 := Color("252E3E")
static var PANEL := Color("171D29")
static var GOLD := Color("C9A227")
static var GOLD_DARK := Color("8F731E")
static var GOLD_MUTED := Color("5B5235")
static var PRIMARY := Color("2E5E8C")
static var PRIMARY_HOVER := Color("4A7B9E")
static var PRIMARY_MUTED := Color("3A6B99")
static var GREEN := Color("2E7D32")
static var GREEN_LIGHT := Color("43A047")
static var TEXT := Color("E8EAED")
static var TEXT_MUTED := Color("8A97A5")
static var MUTED := Color("8A97A5")
static var RED := Color("C0504D")
static var RED_MUTED := Color("7A3A38")
static var OUTLINE := Color("2A3542")
static var SHADOW := Color("000000", 0.35)

# Typography scale (px) for consistent hierarchy across screens.
const FONT_SIZE_CAPTION := 11
const FONT_SIZE_BODY := 14
const FONT_SIZE_LABEL := 16
const FONT_SIZE_TITLE := 20
const FONT_SIZE_HERO := 32
const FONT_SIZE_DISPLAY := 48

# Spacing / radius tokens (additive helpers; existing call sites unchanged).
const RADIUS_SM := 6
const RADIUS_MD := 10
const RADIUS_LG := 14
const PAD_SM := 8
const PAD_MD := 14
const PAD_LG := 20
const PAD_XL := 28

const FONT_BODY := "res://assets/fonts/Barlow-Regular.ttf"
const FONT_BODY_MEDIUM := "res://assets/fonts/Barlow-Medium.ttf"
const FONT_BODY_SEMIBOLD := "res://assets/fonts/Barlow-SemiBold.ttf"
const FONT_CONDENSED := "res://assets/fonts/BarlowCondensed-SemiBold.ttf"
const FONT_CONDENSED_BOLD := "res://assets/fonts/BarlowCondensed-Bold.ttf"
const FONT_CONDENSED_BLACK := "res://assets/fonts/BarlowCondensed-ExtraBold.ttf"

static var _bold_font: Font = null
static var _regular_font: Font = null
static var _medium_font: Font = null
static var _display_font: Font = null
static var _display_black_font: Font = null
static var _click_player: AudioStreamPlayer = null
static var _hover_player: AudioStreamPlayer = null
static var ui_audio_bus: String = "Master"
static var ui_click_volume_db: float = -9.0
static var ui_hover_volume_db: float = -16.0
static var ui_audio_enabled: bool = true
static var _flag_cache: Dictionary = {}


static func _load_font(path: String, fallback_weight: int) -> Font:
	## Loads a bundled OFL typeface, falling back to a system sans-serif so the
	## game still renders if the asset pack is missing.
	if FileAccess.file_exists(path):
		# Loaded directly from the raw TTF so bundled fonts work without the
		# editor import cache (including in exported builds via assets/*).
		var ff := FontFile.new()
		if ff.load_dynamic_font(path) == OK:
			return ff
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["sans-serif", "Roboto", "Noto Sans"])
	sf.font_weight = fallback_weight
	return sf


static func apply_palette(mode: String) -> void:
	## Applies a colour mode ("default", "colourblind", "high_contrast").
	var p: Dictionary = AppSettings.palette(mode)
	# Refined studio default palette; accessibility palettes remain source-of-truth.
	if mode == "default":
		p = {
			"bg": Color("0A0E14"), "surface": Color("131923"), "surface2": Color("1C2431"), "surface3": Color("252E3E"),
			"panel": Color("171D29"), "gold": Color("C9A227"), "gold_dark": Color("8F731E"), "gold_muted": Color("5B5235"),
			"primary": Color("2E5E8C"), "primary_hover": Color("4A7B9E"), "primary_muted": Color("3A6B99"),
			"green": Color("2E7D32"), "green_light": Color("43A047"),
			"text": Color("E8EAED"), "text_muted": Color("8A97A5"), "red": Color("C0504D"), "red_muted": Color("7A3A38"), "outline": Color("2A3542"),
		}
	BG = p["bg"]
	SURFACE = p["surface"]
	SURFACE2 = p["surface2"]
	SURFACE3 = p["surface3"]
	PANEL = p["panel"]
	GOLD = p["gold"]
	GOLD_DARK = p["gold_dark"]
	GOLD_MUTED = p["gold_muted"]
	PRIMARY = p["primary"]
	PRIMARY_HOVER = p["primary_hover"]
	PRIMARY_MUTED = p["primary_muted"]
	GREEN = p["green"]
	GREEN_LIGHT = p["green_light"]
	TEXT = p["text"]
	TEXT_MUTED = p["text_muted"]
	MUTED = p["text_muted"]
	RED = p["red"]
	RED_MUTED = p["red_muted"]
	OUTLINE = p["outline"]


static func bold_font() -> Font:
	if _bold_font == null:
		_bold_font = _load_font(FONT_CONDENSED, 600)
	return _bold_font


static func regular_font() -> Font:
	if _regular_font == null:
		_regular_font = _load_font(FONT_BODY, 400)
	return _regular_font


static func medium_font() -> Font:
	if _medium_font == null:
		_medium_font = _load_font(FONT_BODY_MEDIUM, 500)
	return _medium_font


static func display_font() -> Font:
	if _display_font == null:
		_display_font = _load_font(FONT_CONDENSED_BOLD, 700)
	return _display_font


static func display_black_font() -> Font:
	if _display_black_font == null:
		_display_black_font = _load_font(FONT_CONDENSED_BLACK, 800)
	return _display_black_font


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
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 1
	return l


static func caption(text: String, color = null) -> Label:
	return label(text, FONT_SIZE_CAPTION, TEXT_MUTED if color == null else color, false)


static func section_title(text: String, color = null) -> Label:
	var l := label(text, FONT_SIZE_CAPTION, TEXT_MUTED if color == null else color, true)
	l.uppercase = true
	return l


static func section_header(text: String, color = null) -> Label:
	## Consistent in-panel section header (stronger than section_title).
	return label(text, FONT_SIZE_LABEL, TEXT if color == null else color, true)


static func title_label(text: String, color = null) -> Label:
	return label(text, FONT_SIZE_TITLE, TEXT if color == null else color, true)


static func empty_state_label(text: String, size: int = FONT_SIZE_BODY, color = null) -> Label:
	## Consistent muted empty-state message (wrapped + centered).
	var l := wrapped_label(text, size, TEXT_MUTED if color == null else color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func _button_style(bg: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(RADIUS_MD)
	sb.border_color = border
	sb.set_border_width_all(1 if border.a > 0.0 else 0)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func _text_button_style(bg: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	## Flat text-style button stylebox: transparent fill, thin border only.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.TRANSPARENT
	sb.set_corner_radius_all(RADIUS_MD)
	sb.border_color = border
	sb.set_border_width_all(1 if border.a > 0.0 else 0)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func button(text: String, cb: Callable = Callable(), accent: bool = false, min_h: int = 50, focusable: bool = false, variant: String = "solid") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_size_override("font_size", FONT_SIZE_LABEL)
	b.add_theme_font_override("font", bold_font())
	b.focus_mode = Control.FOCUS_ALL if focusable else Control.FOCUS_NONE
	if variant == "accent" or accent:
		b.add_theme_stylebox_override("normal", _button_style(GOLD, Color("DFC458")))
		b.add_theme_stylebox_override("hover", _button_style(Color("DFC458"), Color("F0D97A")))
		b.add_theme_stylebox_override("pressed", _button_style(Color("B9962D"), Color("CFAF45")))
		b.add_theme_stylebox_override("disabled", _button_style(Color("4A4535"), Color("5A5442")))
		b.add_theme_color_override("font_color", BG)
		b.add_theme_color_override("font_hover_color", BG)
		b.add_theme_color_override("font_pressed_color", BG)
		b.add_theme_color_override("font_disabled_color", Color("CFC6A6"))
	elif variant == "outline":
		b.add_theme_stylebox_override("normal", _text_button_style(Color.TRANSPARENT, OUTLINE))
		b.add_theme_stylebox_override("hover", _text_button_style(Color("1C2430"), Color("4A5566")))
		b.add_theme_stylebox_override("pressed", _text_button_style(Color("101620"), OUTLINE))
		b.add_theme_stylebox_override("disabled", _text_button_style(Color.TRANSPARENT, Color("2E3642")))
		b.add_theme_color_override("font_color", TEXT)
		b.add_theme_color_override("font_hover_color", GOLD)
		b.add_theme_color_override("font_pressed_color", TEXT)
		b.add_theme_color_override("font_disabled_color", Color("8A93A1"))
	else:
		b.add_theme_stylebox_override("normal", _button_style(SURFACE2, OUTLINE))
		b.add_theme_stylebox_override("hover", _button_style(SURFACE3, Color("4A5566")))
		b.add_theme_stylebox_override("pressed", _button_style(Color("141920"), OUTLINE))
		b.add_theme_stylebox_override("disabled", _button_style(SURFACE, Color("2E3642")))
		b.add_theme_color_override("font_color", TEXT)
		b.add_theme_color_override("font_hover_color", TEXT)
		b.add_theme_color_override("font_pressed_color", TEXT_MUTED)
		b.add_theme_color_override("font_disabled_color", Color("8A93A1"))
	if cb.is_valid():
		b.pressed.connect(cb)
	b.pressed.connect(play_click)
	b.mouse_entered.connect(play_hover)
	return b


static func ghost_button(text: String, cb: Callable = Callable(), min_h: int = 44, focusable: bool = false) -> Button:
	## Subdued text-only action for secondary rows (e.g. language toggle).
	return button(text, cb, false, min_h, focusable, "outline")


static func configure_ui_audio(bus_name: String = "Master", click_db: float = -9.0, hover_db: float = -16.0, enabled: bool = true) -> void:
	## Settings-friendly hook for UI feedback audio (bus/volume/enable).
	ui_audio_bus = bus_name
	ui_click_volume_db = click_db
	ui_hover_volume_db = hover_db
	ui_audio_enabled = enabled
	if _click_player != null and is_instance_valid(_click_player):
		_click_player.bus = ui_audio_bus
		_click_player.volume_db = ui_click_volume_db
	if _hover_player != null and is_instance_valid(_hover_player):
		_hover_player.bus = ui_audio_bus
		_hover_player.volume_db = ui_hover_volume_db


static func _ui_player(which: String) -> AudioStreamPlayer:
	var loop := Engine.get_main_loop()
	if loop == null or not (loop is SceneTree):
		return null
	var p := AudioStreamPlayer.new()
	p.stream = AudioLibrary.stream(which)
	p.bus = ui_audio_bus
	(loop as SceneTree).root.add_child(p)
	return p


static func play_click() -> void:
	## Soft UI click for every button; safe in headless tests.
	if not ui_audio_enabled:
		return
	if _click_player == null or not is_instance_valid(_click_player):
		_click_player = _ui_player("click")
	if _click_player != null and _click_player.stream != null:
		_click_player.bus = ui_audio_bus
		_click_player.volume_db = ui_click_volume_db
		_click_player.play()


static func play_hover() -> void:
	if not ui_audio_enabled:
		return
	if _hover_player == null or not is_instance_valid(_hover_player):
		_hover_player = _ui_player("hover")
	if _hover_player != null and _hover_player.stream != null and not _hover_player.playing:
		_hover_player.bus = ui_audio_bus
		_hover_player.volume_db = ui_hover_volume_db
		_hover_player.play()


static var _portrait_cache: Dictionary = {}
static var _crest_cache: Dictionary = {}

static func _tex_from_res(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var buf: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	var img := Image.new()
	var ok := ERR_FILE_UNRECOGNIZED
	if path.to_lower().ends_with(".png"):
		ok = img.load_png_from_buffer(buf)
	elif path.to_lower().ends_with(".jpg") or path.to_lower().ends_with(".jpeg"):
		ok = img.load_jpg_from_buffer(buf)
	elif path.to_lower().ends_with(".webp"):
		ok = img.load_webp_from_buffer(buf)
	else:
		ok = img.load_png_from_buffer(buf)
	if ok != OK or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)

static func flag_tex(country_code: String) -> Texture2D:
	var key := str(country_code).to_lower()
	if _flag_cache.has(key):
		return _flag_cache[key]
	var tex := _tex_from_res("res://assets/flags/%s.png" % key)
	_flag_cache[key] = tex
	return tex

static func portrait_key(player_name: String, club_id: String = "") -> String:
	var base := (str(club_id) + "_" + str(player_name)).to_lower().strip_edges()
	var out := ""
	for i in range(base.length()):
		var ch := base.substr(i, 1)
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif ch == " " or ch == "-" or ch == "_" or ch == ".":
			out += "_"
	# collapse underscores
	while out.find("__") != -1:
		out = out.replace("__", "_")
	return out.strip_edges()

static func portrait_tex(player_id: String) -> Texture2D:
	## Licensed/local player portrait. Returns null when no real photo is available.
	var key := str(player_id)
	if _portrait_cache.has(key):
		return _portrait_cache[key]
	var tex := _tex_from_res("res://assets/portraits/%s.png" % key)
	if tex == null:
		tex = _tex_from_res("res://assets/portraits/%s.jpg" % key)
	_portrait_cache[key] = tex
	return tex

static func club_logo_tex(club_id: String) -> Texture2D:
	## Licensed/local club crest. Returns null when no real crest is available.
	var key := str(club_id)
	if _crest_cache.has(key):
		return _crest_cache[key]
	var tex := _tex_from_res("res://assets/crests/%s.png" % key)
	if tex == null:
		tex = _tex_from_res("res://assets/crests/%s.jpg" % key)
	_crest_cache[key] = tex
	return tex


static func small_button(text: String, cb: Callable = Callable(), focusable: bool = false) -> Button:
	var b := button(text, cb, false, 44, focusable)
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


static func card(pad: int = PAD_MD) -> PanelContainer:
	## Standard content card with consistent surface, border and radius.
	return panel(SURFACE2, RADIUS_LG, pad, OUTLINE)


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


static func progress(value: float, color = null, height: int = 10, min_width: int = 120) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0
	pb.max_value = 100
	pb.value = clampf(value, 0, 100)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(min_width, height)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := StyleBoxFlat.new()
	bg.bg_color = SURFACE3
	bg.set_corner_radius_all(maxi(1, height / 2))
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD if color == null else color
	fill.set_corner_radius_all(maxi(1, height / 2))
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
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
