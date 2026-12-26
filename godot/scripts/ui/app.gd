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
const PhoneScreen = preload("res://scripts/ui/phone_screen.gd")
const SettingsScreen = preload("res://scripts/ui/settings_screen.gd")
const AppSettings = preload("res://scripts/core/app_settings.gd")
const I18N = preload("res://scripts/ui/i18n.gd")
const ModManager = preload("res://scripts/core/mod_manager.gd")
const AudioLibrary = preload("res://scripts/core/audio_library.gd")

var career = null
var world_preview = null
var preview_seed := 0
var current_screen: Control = null
var default_match_view := "2d"
var text_scale := 1.0
var reduced_motion := false
var color_mode := "default"
var audio_volume := 0.7
var _music: AudioStreamPlayer = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var st: Dictionary = AppSettings.load_settings()
	I18N.lang = str(st.get("language", "en"))
	default_match_view = str(st.get("default_match_view", "2d"))
	if default_match_view not in ["2d", "2.5d"]:
		default_match_view = "2d"
	else:
		default_match_view = "2d"
	text_scale = float(st.get("text_scale", 1.0))
	reduced_motion = bool(st.get("reduced_motion", false))
	color_mode = str(st.get("color_mode", "default"))
	audio_volume = float(st.get("audio_volume", 0.7))
	UI.apply_palette(color_mode)
	_apply_audio_bus()
	_ensure_music()
	get_window().content_scale_factor = text_scale
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	show_menu()


func save_app_settings() -> void:
	AppSettings.save_settings({"default_match_view": default_match_view, "text_scale": text_scale, "reduced_motion": reduced_motion, "color_mode": color_mode, "audio_volume": audio_volume, "language": I18N.lang})


func apply_color_mode(mode: String) -> void:
	color_mode = mode if AppSettings.COLOR_MODES.has(mode) else "default"
	UI.apply_palette(color_mode)
	save_app_settings()


func apply_audio_volume(v: float) -> void:
	audio_volume = clampf(v, 0.0, 1.0)
	_apply_audio_bus()
	save_app_settings()


func _apply_audio_bus() -> void:
	# 0 volume is -80 dB (silence); otherwise map the linear setting to the bus.
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(audio_volume, 0.0001)) if audio_volume > 0.0 else -80.0)


func apply_text_scale(v: float) -> void:
	text_scale = clampf(v, 0.9, 1.5)
	get_window().content_scale_factor = text_scale


func toggle_reduced_motion() -> bool:
	reduced_motion = not reduced_motion
	save_app_settings()
	return reduced_motion


func _set_screen(screen: Control) -> void:
	if current_screen != null:
		current_screen.queue_free()
	current_screen = screen
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)


func _ensure_music() -> void:
	## Looping menu theme from the bundled audio pack (synth fallback).
	if _music != null:
		return
	_music = AudioStreamPlayer.new()
	_music.stream = AudioLibrary.stream("theme")
	_music.volume_db = -15.0
	add_child(_music)


func set_menu_music(on: bool) -> void:
	_ensure_music()
	if _music == null:
		return
	if on:
		if not _music.playing:
			_music.play()
	elif _music.playing:
		_music.stop()


func show_menu() -> void:
	set_menu_music(true)
	_set_screen(MenuScreen.new().build(self))


func show_new_career() -> void:
	set_menu_music(true)
	if world_preview == null:
		preview_seed = int(Time.get_unix_time_from_system()) % 1000000 + 1
		_set_screen(_loading_screen("BUILDING FOOTBALL WORLD..."))
		await get_tree().process_frame
		world_preview = _generate_world(preview_seed)
	_set_screen(NewCareerScreen.new().build(self))


func _generate_world(seed_value: int):
	if WorldGenerator.real_world_available():
		return WorldGenerator.generate_real(seed_value)
	return WorldGenerator.generate(seed_value)


func _loading_screen(text: String) -> Control:
	var screen := Control.new()
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)
	var v := UI.vbox(10)
	center.add_child(v)
	v.add_child(UI.label(text, 26, UI.GOLD, true))
	v.add_child(UI.label("Real clubs, squads and stadiums are being prepared. This takes a few seconds.", 15, UI.MUTED))
	return screen


func start_new_career(manager_name: String, club_id: String) -> void:
	if world_preview == null:
		preview_seed = int(Time.get_unix_time_from_system()) % 1000000 + 1
		world_preview = _generate_world(preview_seed)
	career = Career.create_with_world(manager_name, club_id, world_preview)
	world_preview = null
	ModManager.apply_to_career(career)
	career.run_preseason()
	show_career()


func load_career(slot: int) -> bool:
	var data: Dictionary = SaveSystem.load_slot(slot)
	if data.is_empty():
		return false
	career = Career.from_dict(data)
	ModManager.apply_to_career(career)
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
	set_menu_music(false)
	_set_screen(CareerScreen.new().build(self))


func show_settings() -> void:
	_set_screen(SettingsScreen.new().build(self))


func show_phone() -> void:
	if career == null:
		return
	_set_screen(PhoneScreen.new().build(self))


func play_next_match() -> void:
	if career == null:
		return
	_set_screen(_loading_screen("MATCHDAY..."))
	await get_tree().process_frame
	var res: Dictionary = career.begin_match()
	if res.is_empty():
		show_career()
		return
	show_match(res)


func finish_first_half(ht_plan: Dictionary) -> Dictionary:
	## Called by the match screen at half time with the user's team talk and
	## substitutions: simulates the second half and completes the matchday.
	if career == null:
		return {}
	return career.finish_match(ht_plan)


func start_second_half(ht_plan: Dictionary) -> Dictionary:
	## Half-time decisions applied without committing the matchday yet, so the
	## user can still make live changes during the second half.
	if career == null:
		return {}
	return career.start_second_half(ht_plan)


func apply_live_changes(changes: Array) -> Dictionary:
	## Live touchline interventions (sub / tactics / formation / talk) during
	## the current half. Re-simulates that half deterministically and returns
	## the refreshed match payload.
	if career == null:
		return {}
	return career.apply_live_changes(changes)


func finalize_match() -> Dictionary:
	## Commits the pending match at full time (world stats, league round, cups,
	## finances, calendar). Safe to call more than once.
	if career == null:
		return {}
	return career.finalize_match()


func show_match(res: Dictionary) -> void:
	set_menu_music(false)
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
