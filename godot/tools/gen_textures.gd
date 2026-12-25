extends SceneTree
## UFU texture studio — renders high-resolution procedural textures with
## Godot shaders (grass albedo/normal, crowd stands, grain, etc.) and saves
## them as PNG files under res://assets/textures/.
## Usage: xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/gen_textures.gd

const OUT := "res://assets/textures/"

const GRASS_SHADER := """
shader_type canvas_item;
uniform vec2 tex_size = vec2(2048.0, 2048.0);
uniform float seed = 3.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.31, 311.7) + seed);
	p += dot(p, p.yx + 34.23);
	return fract((p.x + p.y) * p.x);
}

vec2 hash22(vec2 p) {
	float n = hash21(p);
	return vec2(n, hash21(p + n * 57.31));
}

// Periodic value noise so the texture tiles seamlessly.
float vnoise(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(mod(i, period));
	float b = hash21(mod(i + vec2(1.0, 0.0), period));
	float c = hash21(mod(i + vec2(0.0, 1.0), period));
	float d = hash21(mod(i + vec2(1.0, 1.0), period));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 uv, float base_period) {
	float v = 0.0;
	float amp = 0.5;
	float per = base_period;
	for (int i = 0; i < 5; i++) {
		v += amp * vnoise(uv * per, per);
		per *= 2.0;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float patchy = fbm(uv, 4.0);
	float broad = fbm(uv + 0.37, 2.0);
	float blades = fbm(uv * vec2(1.0, 1.0) + 0.11, 64.0);
	// Fine mown-blade streaks: high frequency vertical grain.
	float fine = vnoise(vec2(uv.x * 512.0, uv.y * 64.0), 512.0);
	float fine2 = vnoise(vec2(uv.x * 192.0, uv.y * 256.0), 192.0);
	float h = clamp(patchy * 0.40 + blades * 0.34 + fine * 0.16 + fine2 * 0.10, 0.0, 1.0);
	// Rich stadium grass palette.
	vec3 dark = vec3(0.085, 0.305, 0.120);
	vec3 mid = vec3(0.140, 0.415, 0.165);
	vec3 light = vec3(0.235, 0.545, 0.215);
	vec3 col = mix(dark, mid, smoothstep(0.30, 0.58, h));
	col = mix(col, light, smoothstep(0.58, 0.88, h) * 0.80);
	// Slight yellow warmth in sunlit patches.
	col += vec3(0.028, 0.026, -0.004) * smoothstep(0.55, 0.85, broad);
	// Tiny dark flecks for soil / shadowed blades.
	float fleck = step(0.86, vnoise(uv * 220.0, 220.0));
	col = mix(col, dark * 0.6, fleck * 0.25);
	COLOR = vec4(col, 1.0);
}
"""

const GRASS_NORMAL_SHADER := """
shader_type canvas_item;
uniform float seed = 3.0;
float hash21(vec2 p) {
	p = fract(p * vec2(127.31, 311.7) + seed);
	p += dot(p, p.yx + 34.23);
	return fract((p.x + p.y) * p.x);
}
float vnoise(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(mod(i, period));
	float b = hash21(mod(i + vec2(1.0, 0.0), period));
	float c = hash21(mod(i + vec2(0.0, 1.0), period));
	float d = hash21(mod(i + vec2(1.0, 1.0), period));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
float height(vec2 uv) {
	float blades = vnoise(uv * 64.0, 64.0) * 0.55;
	float fine = vnoise(uv * 256.0, 256.0) * 0.3;
	float patchy = vnoise(uv * 8.0, 8.0) * 0.15;
	return blades + fine + patchy;
}
void fragment() {
	float e = 1.0 / 512.0;
	float hL = height(UV - vec2(e, 0.0));
	float hR = height(UV + vec2(e, 0.0));
	float hD = height(UV - vec2(0.0, e));
	float hU = height(UV + vec2(0.0, e));
	float strength = 2.4;
	vec3 n = normalize(vec3((hL - hR) * strength, (hD - hU) * strength, 1.0));
	COLOR = vec4(n * 0.5 + 0.5, 1.0);
}
"""

const CROWD_SHADER := """
shader_type canvas_item;
uniform vec2 tex_size = vec2(4096.0, 2048.0);
uniform vec3 tint_a = vec3(0.92, 0.36, 0.10);
uniform vec3 tint_b = vec3(0.10, 0.38, 0.80);
uniform float density = 1.0;
uniform float seed = 7.0;

float hash11(float p) {
	p = fract(p * 0.1031 + seed);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}
float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031 + seed);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973) + seed);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

vec3 palette(float h, float row) {
	// Shirt colour: crowd mix with visible blocks of the two club colours.
	float base = hash11(h * 7.13 + row * 3.7);
	if (base < 0.26) return tint_a * (0.75 + 0.5 * hash11(h * 91.0));
	if (base < 0.48) return mix(tint_b, vec3(0.95, 0.95, 0.97), hash11(h * 41.0) * 0.35) * (0.7 + 0.5 * hash11(h * 17.0));
	float r = hash11(h * 5.7 + row);
	float g = hash11(h * 11.3 + row * 2.0);
	float b = hash11(h * 23.1 + row * 5.0);
	vec3 c = vec3(0.35 + r * 0.6, 0.35 + g * 0.55, 0.35 + b * 0.55);
	if (hash11(h * 61.0 + row) < 0.30) c = vec3(0.08 + r * 0.25);
	// Occasional bright accent (scarves, flags).
	if (hash11(h * 151.0 + row * 0.3) < 0.035) c = vec3(1.0, 0.82, 0.2);
	return c;
}

void fragment() {
	vec2 px = UV * tex_size;
	// Stand geometry: rows are 26 px tall, seats 22 px wide.
	float row_h = 26.0;
	float col_w = 22.0;
	float row = floor(px.y / row_h);
	float row_frac = fract(px.y / row_h);
	// Stagger odd rows like real seating.
	float xoff = mod(row, 2.0) * 0.5 * col_w;
	float colf = (px.x + xoff) / col_w;
	float col = floor(colf);
	vec2 cell = vec2(col, row);
	vec2 rnd = hash22(cell);
	vec2 rnd2 = hash22(cell + 19.7);
	// Aisles / stairways every ~26 seats.
	float aisle_period = 26.0;
	float aisle = step(abs(mod(col + 3.0, aisle_period) - 0.5), 1.05);
	// Empty seats.
	float occupied = step(rnd.x, 0.93 * density);
	float seat_gap = step(0.10, fract(colf));
	// Fan centre inside cell.
	vec2 cc = vec2((col + 0.5) * col_w - xoff, (row + 0.5) * row_h);
	cc.x += (rnd.x - 0.5) * 5.0;
	cc.y += (rnd.y - 0.5) * 3.0;
	vec2 d = px - cc;
	// Head: circle radius ~4.4, body: shoulder ellipse.
	float head_r = 4.3 + rnd2.x * 0.8;
	float head = smoothstep(head_r, head_r - 1.2, length(d - vec2(0.0, -4.5)));
	float body = smoothstep(1.0, 0.82, length(d / vec2(8.6, 6.4)) - 0.0);
	body *= step(-1.0, d.y);
	body *= smoothstep(-3.0, 1.0, d.y);
	// Hair on top half of the head.
	float hair = head * step(d.y - vec2(0.0, -4.5).y, 0.2 + rnd2.y * 2.5);
	vec3 skin_palette[4] = vec3[4](vec3(0.95, 0.78, 0.62), vec3(0.84, 0.63, 0.47), vec3(0.62, 0.42, 0.30), vec3(0.38, 0.25, 0.17));
	vec3 skin = skin_palette[int(floor(rnd2.y * 3.99))];
	vec3 hair_col = mix(vec3(0.07, 0.05, 0.04), vec3(0.45, 0.28, 0.12), rnd2.x * rnd2.x);
	vec3 shirt = palette(rnd.x * 97.0 + rnd2.x * 13.0, row);
	vec3 col_out = vec3(0.055, 0.065, 0.085); // dark seat / shadow background
	// Seat back faintly visible.
	vec2 seat_d = px - vec2((col + 0.5) * col_w - xoff, (row + 0.92) * row_h);
	float seat = smoothstep(1.0, 0.85, length(seat_d / vec2(9.5, 5.0)));
	col_out = mix(col_out, vec3(0.10, 0.12, 0.16), seat * 0.7);
	if (aisle < 0.5 && occupied > 0.5 && seat_gap > 0.5) {
		vec3 fan = col_out;
		fan = mix(fan, shirt, body);
		fan = mix(fan, skin, head);
		fan = mix(fan, hair_col, hair);
		// Shading: light from above, darker at the bottom of the body.
		float shade = 0.72 + 0.34 * smoothstep(8.0, -7.0, d.y);
		fan *= shade;
		// Rim highlight on head.
		fan += vec3(0.10, 0.09, 0.07) * head * smoothstep(3.0, 0.0, length(d - vec2(-1.3, -3.5)));
		col_out = fan;
	}
	// Subtle horizontal row shading (depth).
	col_out *= 0.86 + 0.18 * row_frac;
	// Stairway stripe.
	if (aisle > 0.5) {
		float steps = 0.5 + 0.25 * step(0.5, fract(px.y / 13.0));
		col_out = vec3(0.085, 0.095, 0.115) * steps;
	}
	COLOR = vec4(col_out, 1.0);
}
"""

const GLOW_SHADER := """
shader_type canvas_item;
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.4);
	COLOR = vec4(1.0, 0.97, 0.88, a);
}
"""

const VIGNETTE_SHADER := """
shader_type canvas_item;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.15, 1.0);
	float d = length(p) * 1.28;
	float a = smoothstep(0.42, 0.98, d);
	// Subtle broadcast letterbox darkening at the very edges.
	COLOR = vec4(0.015, 0.02, 0.03, a * 0.82);
}
"""

const BEAM_SHADER := """
shader_type canvas_item;
void fragment() {
	float x = UV.x - 0.5;
	float spread = mix(0.08, 0.46, UV.y);
	float a = smoothstep(spread, spread * 0.25, abs(x)) * pow(1.0 - UV.y, 1.6) * 0.85;
	COLOR = vec4(1.0, 0.95, 0.82, a);
}
"""

const GRAIN_SHADER := """
shader_type canvas_item;
uniform float seed = 11.0;
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031 + seed);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
void fragment() {
	float n = hash(floor(UV * 512.0));
	float vign = smoothstep(0.75, 0.2, length(UV - 0.5));
	float a = 0.045;
	COLOR = vec4(vec3(n), 1.0);
}
"""


func _render_shader(code: String, w: int, h: int, uniforms: Dictionary = {}, keep_alpha: bool = false) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.disable_3d = true
	vp.transparent_bg = keep_alpha
	root.add_child(vp)
	var rect := ColorRect.new()
	rect.size = Vector2(w, h)
	var sh := Shader.new()
	sh.code = code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	for k in uniforms:
		mat.set_shader_parameter(k, uniforms[k])
	rect.material = mat
	vp.add_child(rect)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	vp.queue_free()
	await process_frame
	img.convert(Image.FORMAT_RGBA8 if keep_alpha else Image.FORMAT_RGB8)
	return img


func _save(img: Image, name: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var path := OUT + name
	var err := img.save_png(path)
	var abs_path := ProjectSettings.globalize_path(path)
	var sz := FileAccess.get_file_as_bytes(path).size() if FileAccess.file_exists(path) else 0
	print("  %-28s %dx%d  %6.2f MB  err=%d" % [name, img.get_width(), img.get_height(), float(sz) / 1048576.0, err])


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var only := OS.get_environment("UFU_TEX_ONLY")
	print("[UFU texture studio]")
	if only == "" or only == "grass":
		var t0 := Time.get_ticks_msec()
		var grass := await _render_shader(GRASS_SHADER, 2048, 2048)
		_save(grass, "pitch_grass_albedo.png")
		var normal := await _render_shader(GRASS_NORMAL_SHADER, 2048, 2048)
		_save(normal, "pitch_grass_normal.png")
		print("  grass textures in %d ms" % (Time.get_ticks_msec() - t0))
	if only == "" or only == "crowd":
		var t1 := Time.get_ticks_msec()
		var crowd := await _render_shader(CROWD_SHADER, 4096, 2048, {"tex_size": Vector2(4096, 2048)})
		_save(crowd, "crowd_stands.png")
		print("  crowd texture in %d ms" % (Time.get_ticks_msec() - t1))
	if only == "" or only == "grain":
		var grain := await _render_shader(GRAIN_SHADER, 512, 512)
		_save(grain, "grain.png")
	if only == "" or only == "fx":
		var glow := await _render_shader(GLOW_SHADER, 512, 512, {}, true)
		_save(glow, "glow.png")
		var vig := await _render_shader(VIGNETTE_SHADER, 1024, 1024, {}, true)
		_save(vig, "vignette.png")
		var beam := await _render_shader(BEAM_SHADER, 256, 512, {}, true)
		_save(beam, "beam.png")
	quit()
