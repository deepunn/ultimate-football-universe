extends RefCounted
## Procedural audio: the game ships no sound files, so short 16-bit mono PCM
## effects and a crowd ambience loop are synthesised in GDScript. Pure logic
## (returns PackedByteArray / AudioStreamWAV), deterministic for tests.

const SAMPLE_RATE := 22050

static var _cache := {}


static func _pack(samples: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = clampi(int(round(clampf(samples[i], -1.0, 1.0) * 32767.0)), -32768, 32767)
		out.encode_s16(i * 2, v)
	return out


static func whistle() -> PackedByteArray:
	## Referee whistle: a vibrato two-tone chirp with a fast decay.
	var dur := 0.45
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env: float = minf(t / 0.02, 1.0) * clampf((dur - t) / 0.18, 0.0, 1.0)
		var f: float = 2700.0 + 420.0 * sin(TAU * 28.0 * t)
		phase += TAU * f / SAMPLE_RATE
		s[i] = (sin(phase) * 0.55 + sin(phase * 2.0) * 0.12) * env
	return _pack(s)


static func kick() -> PackedByteArray:
	## Boot on ball: a short thump plus a noise transient.
	var n := int(0.14 * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(4242)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env: float = exp(-t * 38.0)
		var thump: float = sin(TAU * (140.0 - 60.0 * t) * t) * 0.7
		var snap: float = rng.range_f(-1.0, 1.0) * exp(-t * 90.0) * 0.5
		s[i] = (thump + snap) * env
	return _pack(s)


static func cheer() -> PackedByteArray:
	## Goal roar: swelling filtered noise with a bright edge.
	var dur := 1.8
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(9001)
	var lp := 0.0
	var hp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.90 + noise * 0.10
		hp = noise - lp
		var env: float = minf(t / 0.12, 1.0) * clampf((dur - t) / 0.9, 0.0, 1.0)
		var shimmer: float = 0.5 + 0.5 * sin(TAU * 3.1 * t + sin(TAU * 0.7 * t))
		s[i] = (lp * 1.8 + hp * 0.25 * shimmer) * env
	return _pack(s)


static func crowd_loop() -> PackedByteArray:
	## Three-second ambience bed: low-passed noise with slow modulation.
	var dur := 3.0
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(777)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		lp = lp * 0.93 + rng.range_f(-1.0, 1.0) * 0.07
		var mod: float = 0.55 + 0.25 * sin(TAU * 0.17 * t) + 0.15 * sin(TAU * 0.31 * t + 1.3)
		s[i] = lp * mod * 1.7
	return _pack(s)


static func sound(kind: String) -> PackedByteArray:
	## Cached PCM data for "whistle", "kick", "cheer" or "crowd".
	if _cache.has(kind):
		return _cache[kind]
	var data: PackedByteArray
	match kind:
		"whistle":
			data = whistle()
		"kick":
			data = kick()
		"cheer":
			data = cheer()
		_:
			data = crowd_loop()
	_cache[kind] = data
	return data


static func stream_for(kind: String, loop: bool = false) -> AudioStreamWAV:
	## Builds a playable stream. The crowd loop is looped seamlessly enough
	## for ambience; short effects play once.
	var data: PackedByteArray = sound(kind)
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = SAMPLE_RATE
	st.stereo = false
	st.data = data
	if loop or kind == "crowd":
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = data.size() / 2
	return st


static func is_looped(stream: AudioStreamWAV) -> bool:
	return stream != null and stream.loop_mode != AudioStreamWAV.LOOP_DISABLED
