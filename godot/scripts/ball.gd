extends MeshInstance3D

## Minimal first-light script: the ball spins and gently bounces so the 3D
## scene is verifiably alive on device.

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	rotate_y(0.6 * delta)
	rotate_x(0.3 * delta)
	position.y = 0.11 + absf(sin(_time * 1.5)) * 0.4
