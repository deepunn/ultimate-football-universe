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
var _bg: ColorRect = null
var _busy := false
var _nav_token := 0
var current_save_slot := 1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var st: Dictionary = AppSettings.load_settings()
	I18N.lang = str(st.get("language", I18N.lang))
	default_match_view = str(st.get("default_match_view", "2d"))
	if default_match_view not in ["2d", "2.5d"]:
		default_match_view = "2d"
	text_scale = clampf(float(st.get("text_scale", 1.0)), 0.9, 1.5)
	reduced_motion = bool(st.get("reduced_motion", false))
	color_mode = str(st.get("color_mode", "default"))
	if not AppSettings.COLOR_MODES.has(color_mode):
		color_mode = "default"
	audio_volume = clampf(float(st.get("audio_volume", 0.7)), 0.0, 1.0)
	UI.apply_palette(color_mode)
	_apply_audio_bus()
	_ensure_music()
	_apply_window_scale()
	_bg = ColorRect.new()
	_bg.color = UI.BG
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	show_menu()


func save_app_settings() -> void:
	AppSettings.save_settings({
		"default_match_view": default_match_view,
		"text_scale": text_scale,
		"reduced_motion": reduced_motion,
		"color_mode": color_mode,
		"audio_volume": audio_volume,
		"language": I18N.lang,
	})


func apply_color_mode(mode: String) -> void:
	color_mode = mode if AppSettings.COLOR_MODES.has(mode) else "default"
	UI.apply_palette(color_mode)
	if _bg != null and is_instance_valid(_bg):
		_bg.color = UI.BG
	save_app_settings()


func apply_audio_volume(v: float) -> void:
	audio_volume = clampf(v, 0.0, 1.0)
	_apply_audio_bus()
	save_app_settings()


func _apply_audio_bus() -> void:
	# 0 volume is -80 dB (silence); otherwise map the linear setting to the bus.
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(audio_volume, 0.0001)) if audio_volume > 0.0 else -80.0)


func _apply_window_scale() -> void:
	var win := get_window()
	if win != null:
		win.content_scale_factor = text_scale


func apply_text_scale(v: float) -> void:
	text_scale = clampf(v, 0.9, 1.5)
	_apply_window_scale()


func toggle_reduced_motion() -> bool:
	reduced_motion = not reduced_motion
	save_app_settings()
	return reduced_motion


func _set_screen(screen: Control) -> void:
	_nav_token += 1
	if current_screen != null and is_instance_valid(current_screen):
		current_screen.queue_free()
	current_screen = screen
	if screen == null:
		return
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)


func _ensure_music() -> void:
	## Looping menu theme from the bundled audio pack (synth fallback).
	if _music != null and is_instance_valid(_music):
		return
	_music = AudioStreamPlayer.new()
	_music.name = "MenuMusic"
	_music.stream = AudioLibrary.stream("theme")
	_music.volume_db = -15.0
	add_child(_music)


func set_menu_music(on: bool) -> void:
	_ensure_music()
	if _music == null or not is_instance_valid(_music):
		return
	if on:
		if not _music.playing:
			_music.play()
	elif _music.playing:
		_music.stop()


func show_menu() -> void:
	# Autosave when returning to menu so active career progress is not lost.
	if career != null and not _busy:
		save_career(current_save_slot)
	set_menu_music(true)
	_set_screen(MenuScreen.new().build(self))


func show_new_career() -> void:
	if _busy:
		return
	set_menu_music(true)
	if world_preview == null:
		_busy = true
		preview_seed = int(Time.get_unix_time_from_system()) % 1000000 + 1
		_set_screen(_loading_screen(I18N.tr2("Preparing football world", "Futbol dünyası hazırlanıyor"), I18N.tr2("Building clubs, squads, and competitions.", "Kulüpler, kadrolar ve organizasyonlar hazırlanıyor.")))
		var token := _nav_token
		await get_tree().process_frame
		if not is_inside_tree() or _nav_token != token:
			_busy = false
			return
		world_preview = _generate_world(preview_seed)
		_busy = false
		if not is_inside_tree() or _nav_token != token:
			return
	_set_screen(NewCareerScreen.new().build(self))


func _generate_world(seed_value: int):
	if WorldGenerator.real_world_available():
		return WorldGenerator.generate_real(seed_value)
	return WorldGenerator.generate(seed_value)


func _loading_screen(text: String, subtitle: String = "") -> Control:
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
	var title := UI.label(text, 26, UI.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub_text := subtitle
	if sub_text == "":
		sub_text = I18N.tr2("This may take a moment.", "Bu işlem birkaç saniye sürebilir.")
	var sub := UI.label(sub_text, 15, UI.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(420, 0)
	v.add_child(sub)
	return screen


func start_new_career(manager_name: String, club_id: String) -> void:
	if _busy:
		return
	var safe_name := manager_name.strip_edges()
	if safe_name == "":
		safe_name = "Manager"
	var safe_club_id := club_id.strip_edges()
	if safe_club_id == "":
		return
	_busy = true
	if world_preview == null:
		preview_seed = int(Time.get_unix_time_from_system()) % 1000000 + 1
		world_preview = _generate_world(preview_seed)
	if world_preview == null:
		_busy = false
		show_menu()
		return
	career = Career.create_with_world(safe_name, safe_club_id, world_preview)
	world_preview = null
	if career == null:
		_busy = false
		show_menu()
		return
	ModManager.apply_to_career(career)
	career.run_preseason()
	save_career(1)
	_busy = false
	show_career()


func load_career(slot: int) -> bool:
	if _busy or slot < 1:
		return false
	_busy = true
	var data: Dictionary = SaveSystem.load_slot(slot)
	if data.is_empty():
		_busy = false
		return false
	var loaded = Career.from_dict(data)
	if loaded == null:
		_busy = false
		return false
	career = loaded
	current_save_slot = slot
	ModManager.apply_to_career(career)
	_busy = false
	show_career()
	return true


func save_career(slot: int = 1) -> bool:
	if career == null:
		return false
	var safe_slot := maxi(1, slot)
	var club_name := ""
	if career.has_method("current_club"):
		var club = career.current_club()
		if club != null:
			club_name = str(club.name)
	var meta := {
		"manager": str(career.manager_name),
		"club": club_name,
		"season": str(career.season_label()),
		"date": str(career.date_string()),
		"position": int(career.user_position()),
	}
	var ok := SaveSystem.save_slot(safe_slot, career.to_dict(), meta)
	if ok:
		current_save_slot = safe_slot
	return ok


func show_career() -> void:
	if career == null:
		show_menu()
		return
	set_menu_music(false)
	_set_screen(CareerScreen.new().build(self))


func show_settings() -> void:
	if _busy:
		return
	_set_screen(SettingsScreen.new().build(self))


func show_phone() -> void:
	if career == null or _busy:
		return
	_set_screen(PhoneScreen.new().build(self))


func play_next_match() -> void:
	if career == null or _busy:
		return
	_busy = true
	_set_screen(_loading_screen(I18N.tr2("Preparing matchday", "Maç günü hazırlanıyor"), I18N.tr2("Loading teams and match data.", "Takımlar ve maç verileri yükleniyor.")))
	var token := _nav_token
	await get_tree().process_frame
	if not is_inside_tree() or _nav_token != token:
		_busy = false
		return
	if career == null:
		_busy = false
		show_menu()
		return
	var res: Dictionary = {}
	# Resume an in-progress (pending) match instead of starting a new one.
	var pending_val = career._pending_match if "_pending_match" in career else {}
	var pending: Dictionary = pending_val if pending_val is Dictionary else {}
	if not pending.is_empty():
		if bool(pending.get("second_started", false)):
			res = pending.get("second_res", {})
			if res.is_empty() and career.has_method("_run_second_half"):
				res = career._run_second_half()
		elif pending.has("session") and career.has_method("_first_half_payload"):
			res = career._first_half_payload(pending["session"], str(pending.get("user_side", "home")))
		else:
			res = {}
	else:
		res = career.begin_match()
	_busy = false
	if not is_inside_tree() or _nav_token != token:
		return
	if res.is_empty() or career == null:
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
	var res: Dictionary = career.finalize_match()
	# Autosave immediately so a finalized result is never lost on app suspension.
	if not res.is_empty():
		save_career(current_save_slot)
	return res


func show_match(res: Dictionary) -> void:
	if career == null or res.is_empty():
		show_career()
		return
	set_menu_music(false)
	_set_screen(MatchScreen.new().build(self, res))


func finish_match() -> void:
	# Ensure the match is committed and saved so progress survives app suspension.
	if career != null:
		career.finalize_match()
		save_career(current_save_slot)
	show_career()


func start_next_season(skip_preseason: bool = false, fast_forward: bool = false) -> void:
	if career == null or _busy:
		return
	_busy = true
	career.start_next_season(skip_preseason, fast_forward)
	save_career(current_save_slot)
	_busy = false
	show_career()
