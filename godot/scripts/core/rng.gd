extends RefCounted
## Deterministic random number generator wrapper.
## Every simulation takes an explicit RNG so results are reproducible from a seed.

var _rng: RandomNumberGenerator


func _init(seed_value: int = 1) -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = seed_value


func seed_value() -> int:
	return _rng.seed


func state() -> int:
	## Opaque snapshot of the generator stream; pair with set_state() to
	## replay or branch deterministically (live in-match interventions).
	return _rng.state


func set_state(s: int) -> void:
	_rng.state = s


func randi() -> int:
	return _rng.randi()


func randf() -> float:
	return _rng.randf()


func range_i(from: int, to: int) -> int:
	## Inclusive integer range; reversed bounds are tolerated.
	var lo: int = mini(from, to)
	var hi: int = maxi(from, to)
	if lo == hi:
		return lo
	return _rng.randi_range(lo, hi)


func range_f(from: float, to: float) -> float:
	## Inclusive float range; reversed bounds are tolerated and non-finite
	## inputs fall back to a finite value instead of poisoning simulations.
	if is_nan(from) and is_nan(to):
		return 0.0
	if is_nan(from):
		return to if is_finite(to) else 0.0
	if is_nan(to):
		return from if is_finite(from) else 0.0
	if not is_finite(from) or not is_finite(to):
		if is_finite(from):
			return from
		if is_finite(to):
			return to
		return 0.0
	var lo: float = minf(from, to)
	var hi: float = maxf(from, to)
	if lo == hi:
		return lo
	return _rng.randf_range(lo, hi)


func chance(p: float) -> bool:
	## Probability is clamped implicitly: <=0 / NaN never succeed, >=1 always succeeds.
	if is_nan(p) or p <= 0.0:
		return false
	if p >= 1.0:
		return true
	return _rng.randf() < p


func pick(arr: Array):
	if arr.is_empty():
		return null
	return arr[range_i(0, arr.size() - 1)]


func shuffle(arr: Array) -> void:
	if arr.size() < 2:
		return
	for i in range(arr.size() - 1, 0, -1):
		var j := range_i(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _weight_of(w) -> float:
	var t: int = typeof(w)
	if t != TYPE_INT and t != TYPE_FLOAT:
		return 0.0
	var wf: float = float(w)
	if is_nan(wf) or not is_finite(wf) or wf <= 0.0:
		return 0.0
	return wf


func weighted_index(weights: Array) -> int:
	if weights.is_empty():
		return -1
	var total := 0.0
	for w in weights:
		total += _weight_of(w)
	if total <= 0.0:
		# Deterministic fallback: pick the first entry when no positive weight exists.
		return 0
	var roll := _rng.randf() * total
	var acc := 0.0
	var last_positive := 0
	for i in range(weights.size()):
		var weight := _weight_of(weights[i])
		if weight > 0.0:
			last_positive = i
		acc += weight
		if roll <= acc and weight > 0.0:
			return i
	return last_positive
