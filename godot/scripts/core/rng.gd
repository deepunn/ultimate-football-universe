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
	return _rng.randi_range(from, to)


func range_f(from: float, to: float) -> float:
	return _rng.randf_range(from, to)


func chance(p: float) -> bool:
	return _rng.randf() < p


func pick(arr: Array):
	if arr.is_empty():
		return null
	return arr[_rng.randi_range(0, arr.size() - 1)]


func shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func weighted_index(weights: Array) -> int:
	if weights.is_empty():
		return -1
	var total := 0.0
	for w in weights:
		total += maxf(0.0, float(w))
	if total <= 0.0:
		# Deterministic fallback: pick the first entry when no positive weight exists.
		return 0
	var roll := _rng.randf() * total
	var acc := 0.0
	var last_positive := 0
	for i in range(weights.size()):
		var weight := maxf(0.0, float(weights[i]))
		if weight > 0.0:
			last_positive = i
		acc += weight
		if roll <= acc and weight > 0.0:
			return i
	return last_positive
