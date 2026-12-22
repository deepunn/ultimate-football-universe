extends SceneTree

## Smoke test: the main scene must load and instantiate without the editor.
## Run: godot --headless --path godot --script res://tests/test_main_scene.gd


func _init() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		print("SCENE_LOAD_FAILED")
		quit(1)
		return
	var node := scene.instantiate()
	print("SCENE_OK: ", node.name, " children=", node.get_child_count())
	node.free()
	quit()
