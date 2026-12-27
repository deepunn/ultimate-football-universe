extends RefCounted
## Procedural audio: the game ships no sound files, so short 16-bit mono PCM
## effects and ambience loops are synthesised in GDScript. Pure logic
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


static func _env_attack_release(t: float, dur: float, attack: float, release: float) -> float:
	var a: float = 1.0 if attack <= 0.0 else clampf(t / attack, 0.0, 1.0)
	var r: float = 1.0 if release <= 0.0 else clampf((dur - t) / release, 0.0, 1.0)
	return a * r


static func _crossfade_loop(s: PackedFloat32Array, fade_samples: int) -> void:
	var n := s.size()
	var fade: int = mini(fade_samples, n / 2)
	if fade <= 1:
		return
	for i in range(fade):
		var a := float(i) / float(fade)
		var head := i
		var tail := n - fade + i
		var blended := s[tail] * (1.0 - a) + s[head] * a
		s[tail] = blended
		s[head] = blended


static func _soft_clip(x: float) -> float:
	# Gentle saturation keeps peaks controlled without harsh digital clipping.
	if x > 1.2:
		return 1.0
	if x < -1.2:
		return -1.0
	return x - (x * x * x) * 0.18


static func whistle() -> PackedByteArray:
	## Referee whistle: a vibrato two-tone chirp with breath noise and a fast decay.
	var dur := 0.42
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(2718)
	var phase := 0.0
	var phase2 := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := _env_attack_release(t, dur, 0.015, 0.16)
		env *= 0.85 + 0.15 * sin(TAU * 5.5 * t)
		var f: float = 2720.0 + 360.0 * sin(TAU * 26.0 * t) + 40.0 * sin(TAU * 7.3 * t)
		phase += TAU * f / SAMPLE_RATE
		phase2 += TAU * (f * 2.01) / SAMPLE_RATE
		var tone: float = sin(phase) * 0.58 + sin(phase2) * 0.10 + sin(phase * 3.0) * 0.03
		var breath: float = rng.range_f(-1.0, 1.0) * 0.035 * env
		s[i] = _soft_clip((tone * env) + breath)
	return _pack(s)


static func whistle_long() -> PackedByteArray:
	## Longer referee whistle: two sustained bursts with a brief dip.
	var dur := 0.95
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(2719)
	var phase := 0.0
	var phase2 := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := _env_attack_release(t, dur, 0.02, 0.22)
		var dip: float = 0.72 if (t > 0.36 and t < 0.46) else 1.0
		var f: float = 2550.0 + 320.0 * sin(TAU * 24.0 * t) + 25.0 * sin(TAU * 6.0 * t)
		phase += TAU * f / SAMPLE_RATE
		phase2 += TAU * (f * 2.02) / SAMPLE_RATE
		var tone: float = sin(phase) * 0.56 + sin(phase2) * 0.09 + sin(phase * 3.0) * 0.025
		var breath: float = rng.range_f(-1.0, 1.0) * 0.03
		s[i] = _soft_clip((tone + breath) * env * dip)
	return _pack(s)


static func kick() -> PackedByteArray:
	## Boot on ball: low thump, leather snap, and a short click transient.
	var n := int(0.16 * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(4242)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env: float = exp(-t * 34.0)
		var body: float = sin(TAU * (150.0 - 70.0 * t) * t) * 0.72
		var low: float = sin(TAU * 78.0 * t) * exp(-t * 55.0) * 0.25
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.78 + noise * 0.22
		var snap: float = lp * exp(-t * 85.0) * 0.45
		var click: float = noise * exp(-t * 180.0) * 0.18
		s[i] = _soft_clip((body + low + snap + click) * env)
	return _pack(s)


static func post() -> PackedByteArray:
	## Ball on post: metallic ping over a muted thump.
	var n := int(0.32 * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(7331)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var ping_env: float = exp(-t * 18.0)
		var thump_env: float = exp(-t * 42.0)
		var ping: float = sin(TAU * 1180.0 * t) * 0.28 + sin(TAU * 2360.0 * t) * 0.10 + sin(TAU * 740.0 * t) * 0.08
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.82 + noise * 0.18
		var thump: float = sin(TAU * 120.0 * t) * 0.45 + lp * 0.12
		s[i] = _soft_clip(ping * ping_env + thump * thump_env)
	return _pack(s)


static func net() -> PackedByteArray:
	## Net swish: short filtered noise burst with a soft body.
	var n := int(0.24 * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(5150)
	var lp := 0.0
	var hp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := _env_attack_release(t, float(n) / SAMPLE_RATE, 0.01, 0.18)
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.88 + noise * 0.12
		hp = noise - lp
		var body: float = sin(TAU * 180.0 * t) * exp(-t * 22.0) * 0.12
		s[i] = _soft_clip((hp * 0.35 + lp * 0.18 + body) * env)
	return _pack(s)


static func save() -> PackedByteArray:
	## Keeper save: glove punch with a dull impact.
	var n := int(0.20 * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(8088)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env: float = exp(-t * 28.0)
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.84 + noise * 0.16
		var punch: float = sin(TAU * 110.0 * t) * 0.55 + sin(TAU * 220.0 * t) * exp(-t * 45.0) * 0.18
		s[i] = _soft_clip((punch + lp * 0.35) * env)
	return _pack(s)


static func cheer() -> PackedByteArray:
	## Goal roar: swelling filtered noise with a bright edge.
	var dur := 1.8
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(9001)
	var lp := 0.0
	var bp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.92 + noise * 0.08
		bp = bp * 0.78 + (noise - lp) * 0.22
		var env := _env_attack_release(t, dur, 0.10, 0.85)
		var swell: float = 0.75 + 0.25 * sin(TAU * 2.6 * t + sin(TAU * 0.6 * t))
		var chant: float = 0.88 + 0.12 * sin(TAU * 1.8 * t)
		s[i] = _soft_clip((lp * 1.35 + bp * 0.28 * swell) * env * chant)
	return _pack(s)


static func goal_home() -> PackedByteArray:
	## Home-goal roar: warmer and a bit more celebratory than the generic cheer.
	var dur := 1.9
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(9017)
	var lp := 0.0
	var bp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.915 + noise * 0.085
		bp = bp * 0.76 + (noise - lp) * 0.24
		var env := _env_attack_release(t, dur, 0.08, 0.9)
		var swell: float = 0.72 + 0.28 * sin(TAU * 3.0 * t + sin(TAU * 0.8 * t))
		var whoop: float = sin(TAU * (420.0 + 90.0 * t) * t) * exp(-t * 2.8) * 0.05
		s[i] = _soft_clip((lp * 1.3 + bp * 0.32 * swell + whoop) * env)
	return _pack(s)


static func boo() -> PackedByteArray:
	## Disappointed crowd: darker filtered noise with a heavier low end.
	var dur := 1.2
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(6611)
	var lp := 0.0
	var lp2 := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.95 + noise * 0.05
		lp2 = lp2 * 0.985 + noise * 0.015
		var env := _env_attack_release(t, dur, 0.12, 0.6)
		var groan: float = 0.8 + 0.2 * sin(TAU * 0.35 * t)
		s[i] = _soft_clip((lp * 1.1 + lp2 * 0.55) * env * groan)
	return _pack(s)


static func crowd_loop() -> PackedByteArray:
	## Ambience bed: low-passed noise with slow modulation, loop-friendly.
	var dur := 3.0
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(777)
	var lp := 0.0
	var bp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.94 + noise * 0.06
		bp = bp * 0.86 + (noise - lp) * 0.14
		var mod: float = 0.58 + 0.20 * sin(TAU * 0.17 * t) + 0.12 * sin(TAU * 0.31 * t + 1.3)
		s[i] = _soft_clip((lp * 1.35 + bp * 0.10) * mod)
	_crossfade_loop(s, int(SAMPLE_RATE * 0.18))
	return _pack(s)


static func chant_loop() -> PackedByteArray:
	## Rhythmic crowd chant: pulsing murmur that feels more alive than plain ambience.
	var dur := 2.4
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(9191)
	var lp := 0.0
	var bp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.93 + noise * 0.07
		bp = bp * 0.80 + (noise - lp) * 0.20
		# Two-beat chant pulse (about 2 pulses per second) with slight swing.
		var pulse: float = maxf(0.0, sin(TAU * 2.0 * t))
		pulse = pulse * pulse
		var swell: float = 0.52 + 0.28 * pulse + 0.10 * sin(TAU * 0.25 * t)
		var tone: float = sin(TAU * 180.0 * t) * 0.03 * (0.4 + 0.6 * pulse)
		s[i] = _soft_clip((lp * 1.15 + bp * 0.18 + tone) * swell)
	_crossfade_loop(s, int(SAMPLE_RATE * 0.14))
	return _pack(s)


static func tension_loop() -> PackedByteArray:
	## Tense crowd bed: quieter, darker, with a subtle pulse.
	var dur := 2.8
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(1313)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		lp = lp * 0.96 + rng.range_f(-1.0, 1.0) * 0.04
		var pulse: float = 0.55 + 0.18 * sin(TAU * 0.9 * t) + 0.10 * sin(TAU * 0.23 * t)
		s[i] = _soft_clip(lp * pulse * 1.25)
	_crossfade_loop(s, int(SAMPLE_RATE * 0.16))
	return _pack(s)


static func rain_loop() -> PackedByteArray:
	## Rain ambience: brighter filtered noise with gentle density variation.
	var dur := 2.6
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(2024)
	var lp := 0.0
	var hp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.90 + noise * 0.10
		hp = noise - lp
		var density: float = 0.55 + 0.20 * sin(TAU * 0.21 * t) + 0.10 * sin(TAU * 0.53 * t + 0.7)
		s[i] = _soft_clip((hp * 0.22 + lp * 0.08) * density)
	_crossfade_loop(s, int(SAMPLE_RATE * 0.16))
	return _pack(s)


static func theme_loop() -> PackedByteArray:
	## Menu ambience: a restrained pad, not a melody, to avoid cheap synth jingles.
	var dur := 4.0
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		# Frequencies chosen to align with the 4s loop boundary to reduce seam clicks.
		var a := sin(TAU * 110.0 * t) * 0.10
		var b := sin(TAU * 165.0 * t + 0.2) * 0.08
		var c := sin(TAU * 220.0 * t + 0.4) * 0.05
		var slow: float = 0.75 + 0.25 * sin(TAU * 0.125 * t)
		s[i] = _soft_clip((a + b + c) * slow)
	_crossfade_loop(s, int(SAMPLE_RATE * 0.25))
	return _pack(s)


static func miss() -> PackedByteArray:
	## Near-miss: a short, deflating "oof" swell that fades quickly.
	var dur := 0.7
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(4545)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.97 + noise * 0.03
		var env := _env_attack_release(t, dur, 0.08, 0.45)
		# Slight downward pitch bend gives a more disappointed feel.
		var tone: float = sin(TAU * (190.0 - 55.0 * t) * t) * 0.10
		var overtone: float = sin(TAU * (120.0 - 25.0 * t) * t) * 0.04
		s[i] = _soft_clip((lp * 0.85 + tone + overtone) * env)
	return _pack(s)


static func ui_notification() -> PackedByteArray:
	## Soft UI notification: two gentle chimes.
	var dur := 0.28
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	var phase2 := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := _env_attack_release(t, dur, 0.005, 0.18)
		var note := 880.0 if t < 0.09 else 1174.66
		phase += TAU * note / SAMPLE_RATE
		phase2 += TAU * note * 2.0 / SAMPLE_RATE
		var ping: float = sin(phase) * 0.28 + sin(phase2) * 0.04
		s[i] = _soft_clip(ping * env)
	return _pack(s)


static func click() -> PackedByteArray:
	## UI click: tiny, dry tick.
	var n := int(0.045 * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(303)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := exp(-t * 140.0)
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.70 + noise * 0.30
		s[i] = _soft_clip((sin(TAU * 1800.0 * t) * 0.15 + lp * 0.35) * env)
	return _pack(s)


static func hover() -> PackedByteArray:
	## UI hover: very subtle tick.
	var n := int(0.03 * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(304)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := exp(-t * 180.0)
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.65 + noise * 0.35
		s[i] = _soft_clip((sin(TAU * 2200.0 * t) * 0.08 + lp * 0.18) * env)
	return _pack(s)


static func back() -> PackedByteArray:
	## UI back: softer, lower tick.
	var n := int(0.05 * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(305)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := exp(-t * 120.0)
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.75 + noise * 0.25
		s[i] = _soft_clip((sin(TAU * 900.0 * t) * 0.12 + lp * 0.25) * env)
	return _pack(s)


static func card() -> PackedByteArray:
	## Card shown: short sharp whistle accent with a bit of air.
	var dur := 0.24
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(611)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := _env_attack_release(t, dur, 0.01, 0.12)
		var f := 3200.0 + 180.0 * sin(TAU * 30.0 * t)
		phase += TAU * f / SAMPLE_RATE
		var breath: float = rng.range_f(-1.0, 1.0) * 0.02 * env
		var tone: float = sin(phase) * 0.42 + sin(phase * 2.01) * 0.05
		s[i] = _soft_clip(tone * env + breath)
	return _pack(s)


static func substitution() -> PackedByteArray:
	## Substitution: two short whistle blips.
	var dur := 0.52
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var gate := 1.0
		if t > 0.16 and t < 0.24:
			gate = 0.0
		var local_t := t if t < 0.24 else t - 0.24
		var local_dur := 0.16 if t < 0.24 else 0.28
		var env := _env_attack_release(local_t, local_dur, 0.01, 0.1) * gate
		var f := 2850.0 + 140.0 * sin(TAU * 22.0 * t)
		phase += TAU * f / SAMPLE_RATE
		s[i] = _soft_clip(sin(phase) * 0.42 * env)
	return _pack(s)


static func match_start() -> PackedByteArray:
	## Match start: confident whistle burst.
	var dur := 0.62
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(1200)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := _env_attack_release(t, dur, 0.015, 0.2)
		var f := 2600.0 + 260.0 * sin(TAU * 20.0 * t)
		phase += TAU * f / SAMPLE_RATE
		var breath: float = rng.range_f(-1.0, 1.0) * 0.02
		s[i] = _soft_clip((sin(phase) * 0.52 + sin(phase * 2.0) * 0.07 + breath) * env)
	return _pack(s)


static func halftime_sting() -> PackedByteArray:
	## Half-time sting: short neutral tonal cue.
	var dur := 0.7
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := _env_attack_release(t, dur, 0.01, 0.35)
		var a := sin(TAU * 392.0 * t) * 0.18
		var b := sin(TAU * 523.25 * t) * 0.14
		var c := sin(TAU * 659.25 * t) * 0.10
		s[i] = _soft_clip((a + b + c) * env)
	return _pack(s)


static func victory() -> PackedByteArray:
	## Victory: brighter, slightly longer cheer with a subtle tonal lift.
	var dur := 2.2
	var n := int(dur * SAMPLE_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng = load("res://scripts/core/rng.gd").new(9002)
	var lp := 0.0
	var bp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var noise: float = rng.range_f(-1.0, 1.0)
		lp = lp * 0.91 + noise * 0.09
		bp = bp * 0.76 + (noise - lp) * 0.24
		var env := _env_attack_release(t, dur, 0.08, 0.9)
		var swell: float = 0.78 + 0.22 * sin(TAU * 3.2 * t + sin(TAU * 0.7 * t))
		# Soft major shimmer keeps it celebratory without turning into a jingle.
		var shimmer: float = (sin(TAU * 523.25 * t) + sin(TAU * 659.25 * t) * 0.7) * 0.02 * exp(-t * 1.2)
		s[i] = _soft_clip((lp * 1.25 + bp * 0.34 * swell + shimmer) * env)
	return _pack(s)


static func sound(kind: String) -> PackedByteArray:
	## Cached PCM data for known sound kinds. Unknown kinds fall back to crowd.
	if _cache.has(kind):
		return _cache[kind]
	var data: PackedByteArray
	match kind:
		"whistle":
			data = whistle()
		"whistle_long", "full_time":
			data = whistle_long()
		"match_start":
			data = match_start()
		"kick":
			data = kick()
		"post":
			data = post()
		"net":
			data = net()
		"save", "keeper_save":
			data = save()
		"cheer", "goal":
			data = cheer()
		"goal_home":
			data = goal_home()
		"victory":
			data = victory()
		"boo":
			data = boo()
		"miss":
			data = miss()
		"crowd", "ambience":
			data = crowd_loop()
		"chant":
			data = chant_loop()
		"tension":
			data = tension_loop()
		"rain":
			data = rain_loop()
		"theme", "menu", "music":
			data = theme_loop()
		"notification":
			data = ui_notification()
		"click":
			data = click()
		"hover":
			data = hover()
		"back", "ui_back":
			data = back()
		"card", "yellow_card", "red_card":
			data = card()
		"substitution", "sub":
			data = substitution()
		"halftime_sting", "half_time":
			data = halftime_sting()
		_:
			data = crowd_loop()
	_cache[kind] = data
	return data


static func _is_loop_kind(kind: String) -> bool:
	return kind in ["crowd", "ambience", "chant", "tension", "rain", "theme", "menu", "music"]


static func stream_for(kind: String, loop: bool = false) -> AudioStreamWAV:
	## Builds a playable stream. Looping ambience kinds loop seamlessly enough
	## for fallback playback; short effects play once unless loop is requested.
	var data: PackedByteArray = sound(kind)
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = SAMPLE_RATE
	st.stereo = false
	st.data = data
	if loop or _is_loop_kind(kind):
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = data.size() / 2
	return st


static func is_looped(stream: AudioStreamWAV) -> bool:
	return stream != null and stream.loop_mode != AudioStreamWAV.LOOP_DISABLED
