extends Control
## Root application controller: owns the career state and switches screens.

const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const Career = preload("res://scripts/core/career.gd")
const SaveSystem = preload("res://scripts/core/save_system.gd")
const UI = preload("res://scripts/ui/ui.gd")
const MenuScreen = preload("res://scripts/ui/menu_screen.gd")
const NewCareerScreen = preload("res://scripts/ui/new_career_screen.gd")
const CareerScreen = preload("res://scripts/ui/career_screen.gd")
const MatchScreen = preload("res://scripts/ui/match_screen.gd")

var career = null
var world_preview = null
var preview_seed := 0
var current_screen: Control = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	show_menu()


func _set_screen(screen: Control) -> void:
	if current_screen != null:
		current_screen.queue_free()
	current_screen = screen
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)


func show_menu() -> void:
	_set_screen(MenuScreen.new().build(self))


func show_new_career() -> void:
	if world_preview == null:
		preview_seed = int(Time.get_unix_time_from_system()) % 1000000 + 1
		world_preview = WorldGenerator.generate(preview_seed)
	_set_screen(NewCareerScreen.new().build(self))


func start_new_career(manager_name: String, club_id: String) -> void:
	if world_preview == null:
		preview_seed = int(Time.get_unix_time_from_system()) % 1000000 + 1
		world_preview = WorldGenerator.generate(preview_seed)
	career = Career.create_with_world(manager_name, club_id, world_preview)
	world_preview = null
	show_career()


func load_career(slot: int) -> bool:
	var data: Dictionary = SaveSystem.load_slot(slot)
	if data.is_empty():
		return false
	career = Career.from_dict(data)
	show_career()
	return true


func save_career(slot: int = 1) -> bool:
	if career == null:
		return false
	var meta := {
		"manager": career.manager_name,
		"club": career.current_club().name,
		"season": career.season_label(),
		"date": career.date_string(),
		"position": career.user_position(),
	}
	return SaveSystem.save_slot(slot, career.to_dict(), meta)


func show_career() -> void:
	_set_screen(CareerScreen.new().build(self))


func play_next_match() -> void:
	if career == null:
		return
	var res: Dictionary = career.play_next_match()
	if res.is_empty():
		return
	show_match(res)


func show_match(res: Dictionary) -> void:
	_set_screen(MatchScreen.new().build(self, res))


func finish_match() -> void:
	# Autosave after each match so career progress survives app suspension.
	if career != null:
		save_career(1)
	show_career()


func start_next_season() -> void:
	if career == null:
		return
	career.start_next_season()
	save_career(1)
	show_career()
