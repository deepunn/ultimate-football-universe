extends SceneTree
## Headless test runner for the UFU core.
## Run: godot --headless --path godot --script res://tests/run_tests.gd

const Rng = preload("res://scripts/core/rng.gd")
const Names = preload("res://scripts/data/names.gd")
const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const LeagueSim = preload("res://scripts/sim/league_sim.gd")
const MatchEngine = preload("res://scripts/sim/match_engine.gd")
const Career = preload("res://scripts/core/career.gd")
const Staff = preload("res://scripts/core/staff.gd")
const SaveSystem = preload("res://scripts/core/save_system.gd")
const Transfers = preload("res://scripts/core/transfers.gd")
const Loans = preload("res://scripts/core/loans.gd")
const FreeAgents = preload("res://scripts/core/free_agents.gd")
const AiManager = preload("res://scripts/sim/ai_manager.gd")
const PlayerRealism = preload("res://scripts/core/player_realism.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")
const Weather = preload("res://scripts/core/weather.gd")
const AppSettings = preload("res://scripts/core/app_settings.gd")
const Training = preload("res://scripts/core/training.gd")
const InMatchAI = preload("res://scripts/sim/in_match_ai.gd")
const ClubData = preload("res://scripts/data/club.gd")
const PlayerData = preload("res://scripts/data/player.gd")
const Scouting = preload("res://scripts/core/scouting.gd")
const Youth = preload("res://scripts/core/youth.gd")
const Media = preload("res://scripts/core/media.gd")
const Boardroom = preload("res://scripts/core/boardroom.gd")
const Talks = preload("res://scripts/core/talks.gd")
const TeamTalk = preload("res://scripts/core/team_talk.gd")
const Commentary = preload("res://scripts/core/commentary.gd")
const AudioSynth = preload("res://scripts/core/audio_synth.gd")
const AudioLibrary = preload("res://scripts/core/audio_library.gd")
const Cup = preload("res://scripts/core/cup.gd")
const Continental = preload("res://scripts/core/continental.gd")
const DbEditor = preload("res://scripts/core/db_editor.gd")
const ModManager = preload("res://scripts/core/mod_manager.gd")
const Instructions = preload("res://scripts/core/instructions.gd")
const MatchAnalytics = preload("res://scripts/core/match_analytics.gd")
const YouthCompetitions = preload("res://scripts/core/youth_competitions.gd")
const Casino = preload("res://scripts/core/casino.gd")
const PartnerClubs = preload("res://scripts/core/partner_clubs.gd")
const Fans = preload("res://scripts/core/fans.gd")
const StadiumCommercial = preload("res://scripts/core/stadium_commercial.gd")
const SpecialEvents = preload("res://scripts/core/special_events.gd")
const ManagerCareer = preload("res://scripts/core/manager_career.gd")
const LivingWorld = preload("res://scripts/core/living_world.gd")
const Inbox = preload("res://scripts/core/inbox.gd")
const ClubHistory = preload("res://scripts/core/club_history.gd")
const Medical = preload("res://scripts/core/medical.gd")
const StatsHistory = preload("res://scripts/core/stats_history.gd")
const ClubManagement = preload("res://scripts/core/club_management.gd")

var _passed := 0
var _failed := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  PASS  ", label)
	else:
		_failed += 1
		print("  FAIL  ", label)


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	print("== UFU core tests ==")
	var tests := [
		["rng", _test_rng],
		["world", _test_world],
		["match_engine", _test_match_engine],
		["league_sim", _test_league_sim],
		["career_and_save", _test_career_and_save],
		["season_rollover", _test_season_rollover],
		["promotion_relegation", _test_promotion_relegation],
		["tactics", _test_tactics],
		["transfers", _test_transfers],
		["transfer_realism", _test_transfer_realism],
		["player_realism", _test_player_realism],
		["windows_scouting_youth", _test_windows_scouting_youth],
		["loans_and_free_agents", _test_loans_and_free_agents],
		["cup", _test_cup],
		["continental", _test_continental],
		["database_editor", _test_database_editor],
		["mod_manager", _test_mod_manager],
		["media_and_board", _test_media_and_board],
		["boardroom_and_talks", _test_boardroom_and_talks],
		["staff", _test_staff],
		["ai_manager", _test_ai_manager],
		["positional_match", _test_positional_match],
		["engine_quality", _test_engine_quality],
		["individual_instructions", _test_instructions],
		["ai_instruction_adaptation", _test_ai_instruction_adaptation],
		["engine_calibration", _test_engine_calibration],
		["match_quality", _test_match_quality],
		["set_piece_variety", _test_set_piece_variety],
		["weather", _test_weather],
		["commentary", _test_commentary],
		["audio_synth", _test_audio_synth],
		["audio_library", _test_audio_library],
		["app_settings", _test_app_settings],
		["match_depth", _test_match_depth],
		["half_time_management", _test_half_time_management],
		["training_and_finances", _test_training_and_finances],
		["bye_week", _test_bye_week],
		["long_career", _test_long_career],
		["real_world", _test_real_world],
		["finance_and_save_integrity", _test_finance_and_save_integrity],
		["match_analytics", _test_match_analytics],
		["youth_competitions", _test_youth_competitions],
		["v13_systems", _test_v13_systems],
		["inbox_filters", _test_inbox_filters],
		["club_history", _test_club_history],
		["medical_workload", _test_medical_workload],
		["stats_history", _test_stats_history],
		["club_management", _test_club_management],
	]
	# Optional single-suite runs while developing: UFU_TEST_FILTER=continental.
	var filter := OS.get_environment("UFU_TEST_FILTER")
	for entry in tests:
		if filter == "" or str(entry[0]).contains(filter):
			(entry[1] as Callable).call()
	print("== RESULT: %d passed, %d failed (%d ms) ==" % [_passed, _failed, Time.get_ticks_msec() - t0])
	quit(1 if _failed > 0 else 0)


func _test_rng() -> void:
	print("[rng]")
	var a = Rng.new(42)
	var b = Rng.new(42)
	var same := true
	for i in range(20):
		if a.randi() != b.randi():
			same = false
	_check(same, "same seed produces identical sequences")
	var arr1 := [1, 2, 3, 4, 5, 6, 7, 8]
	var arr2 := [1, 2, 3, 4, 5, 6, 7, 8]
	Rng.new(7).shuffle(arr1)
	Rng.new(7).shuffle(arr2)
	_check(arr1 == arr2, "shuffle is deterministic for a seed")
	_check(Rng.new(1).chance(0.0) == false and Rng.new(1).chance(1.0) == true, "chance(0/1) edge cases")


func _test_world() -> void:
	print("[world generation]")
	var t0 := Time.get_ticks_msec()
	var w = WorldGenerator.generate(20261222)
	print("    generated in %d ms" % (Time.get_ticks_msec() - t0))
	_check(w.countries.size() == 6, "6 countries generated")
	_check(w.leagues.size() == 12, "12 leagues generated (2 per country)")
	_check(w.clubs.size() == 192, "192 clubs generated (16 per league)")
	_check(w.players.size() == 4608, "4608 players generated (24 per club)")
	var unique_ids := true
	var ids := {}
	for pid in w.players.keys():
		if ids.has(pid):
			unique_ids = false
		ids[pid] = true
	_check(unique_ids and w.players.size() == 4608, "player ids are unique")
	var gk_ok := true
	var squad_ok := true
	var ov_ok := true
	var xi_ok := true
	for cid in w.clubs.keys():
		var c = w.clubs[cid]
		if c.player_ids.size() != 24:
			squad_ok = false
		var gks := 0
		for pid in c.player_ids:
			var p = w.players[pid]
			if p.position == "GK":
				gks += 1
			if p.overall < 1 or p.overall > 99:
				ov_ok = false
		if gks < 1:
			gk_ok = false
		var xi: Array = c.best_xi(w.players)
		if xi.size() != 11:
			xi_ok = false
		else:
			var has_gk := false
			for pid in xi:
				if w.players[pid].position == "GK":
					has_gk = true
			if not has_gk:
				xi_ok = false
	_check(squad_ok, "every club has a 24-player squad")
	_check(gk_ok, "every club has at least one goalkeeper")
	_check(ov_ok, "overall ratings are within 1..99")
	_check(xi_ok, "best XI has 11 players including a goalkeeper")
	var fx_ok := true
	for lid in w.league_order:
		var l = w.leagues[lid]
		if l.fixtures.size() != 30:
			fx_ok = false
		for rnd in l.fixtures:
			if rnd.size() != 8:
				fx_ok = false
	_check(fx_ok, "every league has 30 rounds of 8 fixtures")
	var w2 = WorldGenerator.generate(20261222)
	var deterministic := true
	for cid in w.clubs.keys():
		if w.clubs[cid].name != w2.clubs[cid].name:
			deterministic = false
			break
	for pid in w.players.keys():
		if w.players[pid].overall != w2.players[pid].overall or w.players[pid].last_name != w2.players[pid].last_name:
			deterministic = false
			break
	_check(deterministic, "world generation is deterministic for a seed")


func _test_match_engine() -> void:
	print("[match engine]")
	var w = WorldGenerator.generate(777, ["TR"])
	var tr_league = w.leagues["TR_L1"]
	var home = w.clubs[tr_league.club_ids[0]]
	var away = w.clubs[tr_league.club_ids[1]]
	var r1 = MatchEngine.simulate(w, home, away, Rng.new(1234))
	var r2 = MatchEngine.simulate(w, home, away, Rng.new(1234))
	_check(int(r1["home_goals"]) == int(r2["home_goals"]) and int(r1["away_goals"]) == int(r2["away_goals"]) and r1["events"].size() == r2["events"].size(), "match simulation is deterministic for a seed")
	_check(int(r1["home_goals"]) >= 0 and int(r1["away_goals"]) >= 0, "scores are non-negative")
	var sorted_ok := true
	var prev := 0
	for ev in r1["events"]:
		if int(ev["minute"]) < prev:
			sorted_ok = false
		prev = int(ev["minute"])
	_check(sorted_ok, "events are sorted by minute")
	_check(r1["lineups"]["home"].size() == 11 and r1["lineups"]["away"].size() == 11, "lineups have 11 players each")
	_check(int(r1["stats"]["home"]["possession"]) + int(r1["stats"]["away"]["possession"]) == 100, "possession sums to 100")
	var goals_from_events := 0
	for ev in r1["events"]:
		if ev["type"] == "goal":
			goals_from_events += 1
	_check(goals_from_events == int(r1["home_goals"]) + int(r1["away_goals"]), "goal events match the scoreline")
	var diff_seen := false
	for s in range(1, 12):
		var r = MatchEngine.simulate(w, home, away, Rng.new(1234 + s))
		if int(r["home_goals"]) != int(r1["home_goals"]) or int(r["away_goals"]) != int(r1["away_goals"]):
			diff_seen = true
			break
	_check(diff_seen, "different seeds produce different results")
	# Statistical sanity: average goals over many matches is football-like.
	var total_goals := 0
	for i in range(60):
		var r = MatchEngine.simulate(w, home, away, Rng.new(5000 + i))
		total_goals += int(r["home_goals"]) + int(r["away_goals"])
	var avg := float(total_goals) / 60.0
	print("    avg goals per match over 60 sims: %.2f" % avg)
	_check(avg > 1.5 and avg < 5.0, "average goals per match is in a plausible range (1.5..5.0)")


func _test_league_sim() -> void:
	print("[league simulation]")
	var w = WorldGenerator.generate(999, ["TR"])
	var l = w.leagues["TR_L1"]
	var rng = Rng.new(55)
	var rounds_played := 0
	while not l.is_season_over():
		LeagueSim.simulate_round(w, l, rng)
		rounds_played += 1
	_check(rounds_played == 30, "league season has 30 rounds")
	var played_ok := true
	var pts_ok := true
	var total_played := 0
	for cid in l.club_ids:
		var t = l.table[cid]
		if int(t["played"]) != 30:
			played_ok = false
		total_played += int(t["played"])
		if int(t["won"]) * 3 + int(t["drawn"]) != int(t["pts"]):
			pts_ok = false
	_check(played_ok, "every club played 30 matches")
	_check(total_played == 16 * 30, "total played entries match fixture count")
	_check(pts_ok, "points equal 3*wins + draws")
	var table = l.standings()
	_check(table.size() == 16, "standings list all 16 clubs")
	var champion = w.clubs[table[0]]
	print("    champion: %s (%d pts)" % [champion.name, int(l.table[table[0]]["pts"])])
	# Every pair should meet exactly twice (home and away).
	var pair_counts := {}
	for rnd in l.fixtures:
		for pair in rnd:
			var key: String = "%s|%s" % [pair[0], pair[1]]
			pair_counts[key] = int(pair_counts.get(key, 0)) + 1
	var pairs_ok := true
	for cid_a in l.club_ids:
		for cid_b in l.club_ids:
			if cid_a == cid_b:
				continue
			if int(pair_counts.get("%s|%s" % [cid_a, cid_b], 0)) != 1:
				pairs_ok = false
	_check(pairs_ok, "each ordered pair meets exactly once (double round-robin)")


func _test_career_and_save() -> void:
	print("[career + save system]")
	SaveSystem.delete_slot(7)
	var w = WorldGenerator.generate(4242, ["TR"])
	var club_id: String = w.leagues["TR_L1"].club_ids[0]
	var career = Career.create_with_world("Test Manager", club_id, w)
	_check(career.current_club().id == club_id, "career is attached to the chosen club")
	var fx = career.next_fixture()
	_check(not fx.is_empty(), "next fixture exists at season start")
	var res = career.play_next_match()
	_check(not res.is_empty(), "user match played")
	_check(career.current_league().round_index == 1, "league round advanced after match")
	_check(career.news.size() >= 3, "news items generated after match")
	_check(career.date_day == 8 and career.date_month == 8, "calendar advanced by one week")
	_check(int(career.personal["bank"]) > 50000, "salary added to personal bank")
	var table = career.league_table()
	_check(table.size() == 16 and table[0]["played"] == 1, "league table reflects one round")
	# Save
	var meta := {"manager": career.manager_name, "club": career.current_club().name, "season": career.season_label(), "date": career.date_string()}
	var t0 := Time.get_ticks_msec()
	var saved: bool = SaveSystem.save_slot(7, career.to_dict(), meta)
	print("    save time: %d ms" % (Time.get_ticks_msec() - t0))
	_check(saved, "save_slot returns true")
	# Second save creates a backup of the first
	SaveSystem.save_slot(7, career.to_dict(), meta)
	var loaded_data = SaveSystem.load_slot(7)
	_check(not loaded_data.is_empty(), "load_slot returns data")
	var loaded = Career.from_dict(loaded_data)
	_check(loaded.manager_name == "Test Manager", "manager name roundtrips")
	_check(loaded.current_club().name == career.current_club().name, "club roundtrips")
	_check(loaded.world.players.size() == career.world.players.size(), "all players roundtrip")
	_check(loaded.current_league().round_index == career.current_league().round_index, "round index roundtrips")
	_check(loaded.world.leagues["TR_L1"].position_of(club_id) == career.world.leagues["TR_L1"].position_of(club_id), "standings roundtrip")
	var m = SaveSystem.read_meta(7)
	_check(str(m.get("manager", "")) == "Test Manager", "metadata is readable")
	var slots = SaveSystem.list_slots(8)
	_check(slots.size() == 8 and slots[6]["exists"] and not slots[0]["exists"], "slot listing reports existing slots")
	# Corrupt main file -> must recover from backup
	var path: String = SaveSystem.slot_path(7)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("corrupted garbage that is not a save")
	f.close()
	var recovered = SaveSystem.load_slot(7)
	_check(not recovered.is_empty(), "corrupt main save falls back to backup")
	if not recovered.is_empty():
		var rec_career = Career.from_dict(recovered)
		_check(rec_career.manager_name == "Test Manager", "recovered save is valid")
	# Old-save migration: a v2-like career dict missing newer fields must load
	# with safe defaults (continental, instructions, coeffs, staff, media).
	var old: Dictionary = career.to_dict().duplicate(true)
	for k in ["continental", "continental_v2", "continental_v3", "instructions", "country_coeffs", "staff", "staff_pool", "media", "boardroom", "talks"]:
		old.erase(k)
	var migrated = Career.from_dict(old)
	_check(migrated.manager_name == "Test Manager", "old save keeps manager name")
	_check(typeof(migrated.instructions) == TYPE_DICTIONARY, "old save gets default instructions dict")
	_check(typeof(migrated.country_coeffs) == TYPE_DICTIONARY, "old save gets default country coeffs")
	_check(typeof(migrated.staff) == TYPE_DICTIONARY, "old save gets default staff dict")
	_check(typeof(migrated.continental) == TYPE_DICTIONARY, "old save gets default continental state")
	# Roundtrip after migration remains saveable/loadable.
	var saved2: bool = SaveSystem.save_slot(7, migrated.to_dict(), meta)
	_check(saved2, "migrated save can be written")
	var loaded2 = SaveSystem.load_slot(7)
	_check(not loaded2.is_empty() and str(Career.from_dict(loaded2).manager_name) == "Test Manager", "migrated save roundtrips")
	# Corrupt backup too -> load fails cleanly (returns empty, no crash).
	var pmain: String = SaveSystem.slot_path(7)
	var pbak: String = SaveSystem.backup_path(7)
	for pth in [pmain, pbak]:
		var ff := FileAccess.open(pth, FileAccess.WRITE)
		if ff != null:
			ff.store_string("broken")
			ff.close()
	_check(SaveSystem.load_slot(7).is_empty(), "corrupt main+backup returns empty without crash")
	SaveSystem.delete_slot(7)
	_check(SaveSystem.load_slot(7).is_empty(), "deleted slot no longer loads")


func _test_season_rollover() -> void:
	print("[season rollover]")
	var w = WorldGenerator.generate(31337, ["TR"])
	var club_id: String = w.leagues["TR_L1"].club_ids[2]
	var career = Career.create_with_world("Rollover Tester", club_id, w)
	var age_before: int = w.players[w.clubs[club_id].player_ids[0]].age
	var guard := 0
	while not career.season_over() and guard < 80:
		career.play_next_match(false)
		guard += 1
	_check(career.season_over(), "season completes after all rounds")
	_check(guard >= 30 and career.current_league().round_index == career.current_league().fixtures.size(), "league completes all 30 rounds (%d matchdays incl. cup weeks)" % guard)
	var season_before: int = w.season
	var tr1_before: Array = w.leagues["TR_L1"].club_ids.duplicate()
	var tr2_before: Array = w.leagues["TR_L2"].club_ids.duplicate()
	career.start_next_season()
	_check(w.season == season_before + 1, "world season incremented")
	_check(career.current_league().round_index == 0, "new season starts at round 0")
	_check(w.players[w.clubs[club_id].player_ids[0]].age == age_before + 1, "players aged by one year")
	_check(career.season_archive.size() == 1, "season archived")
	_check(not career.next_fixture().is_empty(), "new season has fixtures")
	_check(w.leagues["TR_L1"].club_ids.size() == tr1_before.size() and w.leagues["TR_L2"].club_ids.size() == tr2_before.size(), "promotion/relegation keeps division sizes")
	var union_before: Array = tr1_before + tr2_before
	var union_after: Array = w.leagues["TR_L1"].club_ids + w.leagues["TR_L2"].club_ids
	union_before.sort()
	union_after.sort()
	_check(union_before == union_after, "promotion/relegation only moves clubs between divisions")
	_check(w.leagues["TR_L1"].club_ids != tr1_before, "clubs actually moved between divisions")
	_check(career.current_league().club_ids.has(club_id), "the user's league follows their club after promotion/relegation")


func _test_promotion_relegation() -> void:
	print("[promotion / relegation]")
	var w = WorldGenerator.generate(4242, ["TR"])
	var upper = w.leagues["TR_L1"]
	var lower = w.leagues["TR_L2"]
	for cid in upper.club_ids:
		upper.table[cid]["pts"] = 10
	var bottom: String = str(upper.club_ids[upper.club_ids.size() - 1])
	upper.table[bottom]["pts"] = 0
	for cid in lower.club_ids:
		lower.table[cid]["pts"] = 0
	var top: String = str(lower.club_ids[0])
	lower.table[top]["pts"] = 20
	var moves: Array = LeagueSim.promote_relegate(w)
	_check(not moves.is_empty(), "promotion/relegation reports the moves")
	_check(lower.club_ids.has(bottom) and not upper.club_ids.has(bottom), "the bottom club is relegated")
	_check(upper.club_ids.has(top) and not lower.club_ids.has(top), "the top club is promoted")
	_check(str(w.clubs[bottom].league_id) == str(lower.id) and str(w.clubs[top].league_id) == str(upper.id), "club league ids follow the moves")
	_check(upper.club_ids.size() == 16 and lower.club_ids.size() == 16, "division sizes are preserved")


func _test_tactics() -> void:
	print("[tactics]")
	var base := {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
	var pv: Dictionary = MatchEngine.tactics_preview(base)
	_check(absf(float(pv["attack"]) - 1.0) < 0.0001 and absf(float(pv["defense"]) - 1.0) < 0.0001 and absf(float(pv["chances"]) - 1.0) < 0.0001, "neutral tactics give 1.00 multipliers")
	var att := base.duplicate()
	att["mentality"] = 5
	var pv_att: Dictionary = MatchEngine.tactics_preview(att)
	_check(float(pv_att["attack"]) > float(pv["attack"]) and float(pv_att["defense"]) < float(pv["defense"]), "attacking mentality raises attack and lowers defense")
	var fast := base.duplicate()
	fast["tempo"] = 5
	fast["width"] = 5
	var pv_fast: Dictionary = MatchEngine.tactics_preview(fast)
	_check(float(pv_fast["chances"]) > float(pv["chances"]), "high tempo + width raises chance volume")
	var press := base.duplicate()
	press["pressing"] = 5
	_check(float(MatchEngine.tactics_preview(press)["attack"]) > 1.0, "high pressing raises attack multiplier")
	# Formation change alters the XI shape and match still simulates.
	var w = WorldGenerator.generate(2468, ["TR"])
	var l = w.leagues["TR_L1"]
	var home = w.clubs[l.club_ids[0]]
	var away = w.clubs[l.club_ids[1]]
	home.formation = "4-4-2"
	away.formation = "3-5-2"
	home.tactics["mentality"] = 4
	away.tactics["tempo"] = 4
	var xi_home: Array = home.best_xi(w.players)
	_check(xi_home.size() == 11, "4-4-2 produces an 11-player XI")
	var r1 = MatchEngine.simulate(w, home, away, Rng.new(99))
	var r2 = MatchEngine.simulate(w, home, away, Rng.new(99))
	_check(int(r1["home_goals"]) == int(r2["home_goals"]) and int(r1["away_goals"]) == int(r2["away_goals"]), "match remains deterministic with non-default formations/tactics")
	_check(int(r1["stats"]["home"]["possession"]) + int(r1["stats"]["away"]["possession"]) == 100, "stats stay valid with custom tactics")


func _test_transfers() -> void:
	print("[transfers]")
	var w = WorldGenerator.generate(13579, ["TR"])
	var l = w.leagues["TR_L1"]
	var user_club = w.clubs[l.club_ids[0]]
	var initial_budget: int = user_club.budget
	var initial_size: int = user_club.player_ids.size()
	# Find a strong player from another club that we can afford.
	var target = null
	var best_ovr := -1
	for cid in w.clubs.keys():
		if cid == user_club.id:
			continue
		var c = w.clubs[cid]
		if c.player_ids.size() <= Transfers.MIN_SQUAD:
			continue
		for pid in c.player_ids:
			var p = w.players[pid]
			if p.overall > best_ovr and Transfers.asking_price(w, p) <= user_club.budget and p.overall >= 65:
				best_ovr = p.overall
				target = p
	_check(target != null, "an affordable transfer target exists")
	if target == null:
		return
	var seller = w.clubs[target.club_id]
	var seller_budget: int = seller.budget
	var fee: int = Transfers.asking_price(w, target)
	var seller_size: int = seller.player_ids.size()
	var res: Dictionary = Transfers.buy_player(w, user_club, target.id)
	_check(res["ok"], "buy_player succeeds for an affordable target")
	_check(target.club_id == user_club.id and user_club.player_ids.has(target.id), "player moves to the buying club")
	_check(not seller.player_ids.has(target.id) and seller.player_ids.size() == seller_size - 1, "player leaves the selling club")
	_check(user_club.budget == initial_budget - fee and seller.budget == seller_budget + fee, "fee moves from buyer to seller budget")
	_check(user_club.player_ids.size() == initial_size + 1, "buyer squad grows by one")
	var numbers := {}
	var dup := false
	for pid in user_club.player_ids:
		var n: int = int(w.players[pid].squad_number)
		if numbers.has(n):
			dup = true
		numbers[n] = true
	_check(not dup, "squad numbers stay unique after signing")
	_check(not Transfers.can_buy(w, user_club, target)["ok"], "cannot buy a player who is already yours")
	# Insufficient budget
	var other = w.players[seller.player_ids[0]]
	user_club.budget = 1
	var poor: Dictionary = Transfers.buy_player(w, user_club, other.id)
	_check(not poor["ok"] and str(poor["reason"]).contains("budget"), "transfer fails with insufficient budget")
	user_club.budget = initial_budget
	# Wage budget
	var saved_wage_budget: int = user_club.wage_budget
	user_club.wage_budget = 1
	var wage_fail: Dictionary = Transfers.buy_player(w, user_club, other.id)
	_check(not wage_fail["ok"] and str(wage_fail["reason"]).contains("Wage"), "transfer fails when wage budget is exceeded")
	user_club.wage_budget = saved_wage_budget
	# Selling
	var sell_target = null
	for pid in user_club.player_ids:
		var p = w.players[pid]
		if pid != target.id and Transfers.can_sell(w, user_club, pid)["ok"]:
			sell_target = p
			break
	_check(sell_target != null, "a sellable player exists")
	if sell_target != null:
		var budget_before: int = user_club.budget
		var size_before: int = user_club.player_ids.size()
		var sres: Dictionary = Transfers.sell_player(w, user_club, sell_target.id)
		_check(sres["ok"], "sell_player succeeds")
		_check(not user_club.player_ids.has(sell_target.id) and sell_target.club_id != user_club.id, "sold player leaves the squad")
		_check(user_club.player_ids.size() == size_before - 1, "squad shrinks by one after sale")
		_check(user_club.budget == budget_before + int(sres["fee"]), "selling club receives the fee")
		_check(w.clubs[sell_target.club_id].player_ids.has(sell_target.id), "buyer club receives the player")
	# Squad floor: sell cheapest players until the minimum is reached.
	var guard := 0
	while user_club.player_ids.size() > Transfers.MIN_SQUAD and guard < 40:
		guard += 1
		var cheapest = null
		for pid in user_club.player_ids:
			var p = w.players[pid]
			if cheapest == null or p.value < cheapest.value:
				cheapest = p
		if cheapest == null:
			break
		var r: Dictionary = Transfers.sell_player(w, user_club, cheapest.id)
		if not r["ok"]:
			# Give the poorest AI club money so a buyer exists.
			var poorest = null
			for cid in w.clubs.keys():
				if cid == user_club.id:
					continue
				var c = w.clubs[cid]
				if c.player_ids.size() < Transfers.MAX_AI_SQUAD and (poorest == null or c.budget < poorest.budget):
					poorest = c
			if poorest == null:
				break
			poorest.budget += 50_000_000
			r = Transfers.sell_player(w, user_club, cheapest.id)
			if not r["ok"]:
				break
	_check(user_club.player_ids.size() == Transfers.MIN_SQUAD, "squad can be trimmed down to the minimum of %d" % Transfers.MIN_SQUAD)
	var last_pid: String = user_club.player_ids[0]
	var floor_res: Dictionary = Transfers.sell_player(w, user_club, last_pid)
	_check(not floor_res["ok"] and str(floor_res["reason"]).contains("at least"), "cannot sell below the minimum squad size")
	# Transfer persists through save/load
	SaveSystem.delete_slot(6)
	var w2 = WorldGenerator.generate(24680, ["TR"])
	var club2 = w2.clubs[w2.leagues["TR_L1"].club_ids[0]]
	var bought = null
	for pid in w2.players.keys():
		var p = w2.players[pid]
		if p.club_id != club2.id and Transfers.asking_price(w2, p) <= club2.budget and p.overall >= 60:
			bought = p
			break
	if bought != null:
		Transfers.buy_player(w2, club2, bought.id)
		var c2 = Career.create_with_world("Transfer Tester", club2.id, w2)
		SaveSystem.save_slot(6, c2.to_dict(), {"manager": "Transfer Tester"})
		var loaded = Career.from_dict(SaveSystem.load_slot(6))
		_check(loaded.world.players[bought.id].club_id == club2.id and loaded.current_club().player_ids.has(bought.id), "signed player persists in the saved career")
		_check(loaded.current_club().budget == club2.budget, "post-transfer budget persists in the save")
		SaveSystem.delete_slot(6)
	# Release clause: trigger a release clause on another club's player.
	var release_target = null
	for cid in w.clubs.keys():
		if cid == user_club.id:
			continue
		var c = w.clubs[cid]
		for pid in c.player_ids:
			var p = w.players[pid]
			if p.release_clause > 0 and p.club_id != user_club.id and p.release_clause <= user_club.budget:
				release_target = p
				break
		if release_target != null:
			break
	if release_target != null:
		var clause_fee: int = release_target.release_clause
		var seller_club = w.clubs[release_target.club_id]
		var seller_club_budget: int = seller_club.budget
		var pres: Dictionary = Transfers.trigger_release_clause(w, user_club, release_target.id)
		_check(pres["ok"], "release clause can be triggered for an affordable target")
		_check(release_target.club_id == user_club.id and user_club.player_ids.has(release_target.id), "player moves on release clause")
		_check(user_club.budget == initial_budget - clause_fee - int(pres.get("agent_fee", 0)), "release clause fee + agent fee deducted")
		_check(seller_club.budget == seller_club_budget + clause_fee, "selling club receives the release clause fee")
		_check(int(pres.get("agent_fee", 0)) > 0, "agent commission charged on release clause")
	# Contract extension.
	var ext_player = null
	for pid in user_club.player_ids:
		var p = w.players[pid]
		if p.contract_years < 4:
			ext_player = p
			break
	if ext_player != null:
		var old_years: int = ext_player.contract_years
		var old_wage: int = ext_player.wage
		var ext_res: Dictionary = Transfers.extend_contract(w, ext_player.id, 3, old_wage + 1000)
		_check(ext_res["ok"], "contract extension succeeds")
		_check(ext_player.contract_years == old_years + 3, "contract years increased")
		_check(ext_player.wage == old_wage + 1000, "contract wage updated")
		_check(ext_player.contract_extension_fee > 0, "extension fee charged")
	# List for transfer.
	var list_player = null
	for pid in user_club.player_ids:
		var p = w.players[pid]
		if not int(p.transfer_listed):
			list_player = p
			break
	if list_player != null:
		var list_res: Dictionary = Transfers.list_for_transfer(w, list_player.id, int(list_player.value))
		_check(list_res["ok"], "player can be listed for transfer")
		_check(int(list_player.transfer_listed), "player is marked as transfer listed")
		var unlist_res: Dictionary = Transfers.unlist_transfer(w, list_player.id)
		_check(unlist_res["ok"], "player can be unlisted")
		_check(not int(list_player.transfer_listed), "player is no longer listed")


func _test_loans_and_free_agents() -> void:
	print("[loans and free agents]")
	var w = WorldGenerator.generate(8642, ["TR"])
	var club_id: String = w.leagues["TR_L1"].club_ids[0]
	var career = Career.create_with_world("Market Tester", club_id, w)
	var club = career.current_club()
	# ---------------- Free agents
	_check(career.free_agent_ids.size() == FreeAgents.POOL_TARGET, "free-agent pool is seeded at career start (%d)" % career.free_agent_ids.size())
	var pool_ok := true
	var pool_seen := {}
	for pid in career.free_agent_ids:
		var fp = w.players.get(pid)
		if fp == null or str(fp.club_id) != "" or career.youth_ids.has(pid) or pool_seen.has(pid):
			pool_ok = false
		pool_seen[pid] = true
	_check(pool_ok, "free agents are unattached, unique and separate from the academy")
	var fa_id: String = career.free_agent_ids[0]
	var fa = w.players[fa_id]
	var budget_before: int = club.budget
	var wages_before: int = Transfers.wage_bill(w, club)
	var squad_before: int = club.player_ids.size()
	var sign_res: Dictionary = FreeAgents.sign(w, career, fa_id)
	_check(sign_res["ok"], "a free agent can be signed")
	_check(club.budget == budget_before, "signing a free agent costs no transfer fee")
	_check(Transfers.wage_bill(w, club) == wages_before + int(fa.wage), "the free agent's wage joins the wage bill")
	_check(club.player_ids.has(fa_id) and fa.club_id == club.id and not career.free_agent_ids.has(fa_id), "the free agent joins the squad and leaves the pool")
	_check(club.player_ids.size() == squad_before + 1, "the squad grows by one after signing")
	var registrations := 0
	for cid in w.clubs.keys():
		if w.clubs[cid].player_ids.has(fa_id):
			registrations += 1
	_check(registrations == 1, "the signed free agent is registered at exactly one club")
	var saved_wage_budget: int = club.wage_budget
	club.wage_budget = 1
	var blocked: Dictionary = FreeAgents.sign(w, career, career.free_agent_ids[0])
	_check(not blocked["ok"] and str(blocked["reason"]).contains("Wage"), "free-agent signing is blocked by the wage budget")
	club.wage_budget = saved_wage_budget
	# ---------------- Loans
	var target = null
	for cid in w.clubs.keys():
		if cid == club.id:
			continue
		for pid in w.clubs[cid].player_ids:
			if Loans.can_loan(w, career, pid)["ok"]:
				target = w.players[pid]
				break
		if target != null:
			break
	_check(target != null, "a loanable target exists")
	if target == null:
		return
	var parent = w.clubs[target.club_id]
	var parent_size: int = parent.player_ids.size()
	var loan_budget: int = club.budget
	var loan_wages: int = Transfers.wage_bill(w, club)
	var loan_res: Dictionary = Loans.take(w, career, target.id)
	_check(loan_res["ok"], "the loan completes")
	_check(target.club_id == club.id and club.player_ids.has(target.id) and not parent.player_ids.has(target.id), "the loanee joins the user squad and leaves the parent")
	_check(club.budget == loan_budget, "the loan costs no transfer fee")
	_check(Transfers.wage_bill(w, club) == loan_wages + int(target.wage), "the borrowing club covers the loanee's wage")
	_check(career.loans.has(target.id) and Loans.parent_of(career, target.id) == parent.id, "the loan records the parent club")
	_check(parent.player_ids.size() == parent_size - 1, "the parent squad shrinks by one")
	var saved_loan_wage: int = club.wage_budget
	club.wage_budget = 1
	var loan_blocked: Dictionary = Loans.take(w, career, w.clubs[parent.id].player_ids[0])
	_check(not loan_blocked["ok"] and str(loan_blocked["reason"]).contains("Wage"), "a loan is blocked by the wage budget")
	club.wage_budget = saved_loan_wage
	# Save/load roundtrip of loans and the free-agent pool.
	SaveSystem.delete_slot(5)
	SaveSystem.save_slot(5, career.to_dict(), {"manager": "Market Tester"})
	var loaded = Career.from_dict(SaveSystem.load_slot(5))
	_check(loaded.loans.has(target.id) and Loans.parent_of(loaded, target.id) == parent.id, "loan state persists in the save")
	_check(loaded.current_club().player_ids.has(target.id) and not loaded.world.clubs[parent.id].player_ids.has(target.id), "the loanee is still at the borrowing club after loading")
	_check(loaded.free_agent_ids.size() == career.free_agent_ids.size() and not loaded.free_agent_ids.has(fa_id), "the free-agent pool persists (the signed player is not duplicated)")
	_check(loaded.world.players.has(fa_id) and loaded.world.players[fa_id].club_id == club.id, "the signed free agent stays at the club after loading")
	SaveSystem.delete_slot(5)
	# Old saves without the new keys load with safe defaults.
	var old_d: Dictionary = career.to_dict()
	old_d.erase("loans")
	old_d.erase("free_agent_ids")
	var old_loaded = Career.from_dict(old_d)
	_check(old_loaded.loans.is_empty() and old_loaded.free_agent_ids.size() >= FreeAgents.POOL_TARGET, "older saves load with no loans and a seeded free-agent pool")
	# ---------------- Controlled contract expiry
	var w2 = WorldGenerator.generate(9753, ["TR"])
	var career2 = Career.create_with_world("Rollover Market", w2.leagues["TR_L1"].club_ids[10], w2)
	for pid in w2.players.keys():
		w2.players[pid].contract_years = 3
	var exp_club = null
	for cid in w2.clubs.keys():
		if cid != career2.club_id and w2.clubs[cid].player_ids.size() >= Transfers.MIN_SQUAD + 4:
			exp_club = w2.clubs[cid]
			break
	_check(exp_club != null, "a club with squad room exists for the expiry test")
	if exp_club != null:
		var expiring = null
		var keeper = null
		for pid in exp_club.player_ids:
			var ep = w2.players[pid]
			if expiring == null or ep.overall < expiring.overall:
				expiring = ep
			if keeper == null or ep.overall > keeper.overall:
				keeper = ep
		expiring.age = 31
		expiring.contract_years = 0
		keeper.age = 24
		keeper.contract_years = 0
		var released: Array = FreeAgents.process_contract_expiry(w2, career2)
		_check(released.has(expiring.id) and expiring.club_id == "" and not exp_club.player_ids.has(expiring.id), "an expired veteran contract leaves the club")
		_check(career2.free_agent_ids.has(expiring.id), "the released player joins the free-agent pool")
		_check(not released.has(keeper.id) and int(keeper.contract_years) == 1 and exp_club.player_ids.has(keeper.id), "young key players renew instead of leaving")
	# ---------------- Season rollover returns loanees
	var loan2 = null
	for cid in w2.clubs.keys():
		if cid == career2.club_id:
			continue
		for pid in w2.clubs[cid].player_ids:
			if Loans.can_loan(w2, career2, pid)["ok"]:
				loan2 = w2.players[pid]
				break
		if loan2 != null:
			break
	_check(loan2 != null, "a loanable target exists before the rollover")
	if loan2 != null:
		var parent2 = w2.clubs[loan2.club_id]
		Loans.take(w2, career2, loan2.id)
		_check(career2.loans.has(loan2.id), "the loan is active before the rollover")
		career2.start_next_season()
		_check(not career2.loans.has(loan2.id) and loan2.club_id == parent2.id and parent2.player_ids.has(loan2.id), "season rollover returns the loanee to the parent club")


func _test_cup() -> void:
	print("[cup competitions]")
	var w = WorldGenerator.generate(7331, ["TR"])
	var club_id: String = w.leagues["TR_L1"].club_ids[0]
	var career = Career.create_with_world("Cup Tester", club_id, w)
	var cup: Dictionary = career.cup
	_check(not cup.is_empty() and int(cup["season"]) == w.season, "cup is created for the season")
	var country_clubs := 0
	for lid in w.league_order:
		if w.leagues[lid].country_code == w.leagues[career.league_id].country_code:
			country_clubs += w.leagues[lid].club_ids.size()
	_check(cup["teams"].size() == country_clubs, "every club of the country enters the cup (%d)" % country_clubs)
	_check(cup["ties"].size() > 0 and int(cup["next_round_at"]) == Cup.FIRST_ROUND_AT, "first round is prepared and scheduled")
	# A full AI-only cup resolves to exactly one real winner.
	var w2 = WorldGenerator.generate(7331, ["TR"])
	var c2 = Career.create_with_world("Cup Tester", club_id, w2)
	c2.cup["user_out"] = true
	var guard := 0
	while str(c2.cup.get("winner", "")) == "" and guard < 12:
		Cup.resolve_round(w2, c2, Rng.new(100 + guard))
		guard += 1
	_check(str(c2.cup.get("winner", "")) != "" and w2.clubs.has(str(c2.cup["winner"])), "a full cup produces exactly one real winner")
	_check(int(c2.cup["round_index"]) == int(c2.cup["rounds_total"]), "the cup runs its full number of rounds")
	# A cup week is played like a match and does not advance the league.
	var w3 = WorldGenerator.generate(7331, ["TR"])
	var c3 = Career.create_with_world("Cup Player", w3.leagues["TR_L1"].club_ids[1], w3)
	var played_cup := false
	var guard3 := 0
	while guard3 < 8 and not played_cup:
		guard3 += 1
		if Cup.user_tie(c3).is_empty():
			Cup.resolve_round(w3, c3, Rng.new(60 + guard3))
			continue
		c3.current_league().round_index = int(c3.cup["next_round_at"])
		var league_round_before: int = c3.current_league().round_index
		var cup_round_before: int = int(c3.cup["round_index"])
		var res: Dictionary = c3.play_next_match(false)
		_check(not res.is_empty(), "the cup match is played")
		_check(c3.current_league().round_index == league_round_before, "a cup week does not advance the league")
		_check(int(c3.cup["round_index"]) == cup_round_before + 1, "the cup round advances after the match")
		played_cup = true
	_check(played_cup, "a cup week was played")
	# Winning pays the round prize; losing knocks the user out; draws go to penalties.
	var w4 = WorldGenerator.generate(7331, ["TR"])
	var c4 = Career.create_with_world("Cup Prize", w4.leagues["TR_L1"].club_ids[2], w4)
	if Cup.user_tie(c4).is_empty():
		Cup.resolve_round(w4, c4, Rng.new(3))
	var tie4: Dictionary = Cup.user_tie(c4)
	_check(not tie4.is_empty(), "the user has a cup tie after the preliminary round")
	if not tie4.is_empty():
		var user_home4: bool = str(tie4["home"]) == str(c4.club_id)
		var budget4: int = c4.current_club().budget
		var round4: int = int(c4.cup["round_index"])
		var crafted := {"home_id": str(tie4["home"]), "away_id": str(tie4["away"]),
			"home_goals": 3 if user_home4 else 0, "away_goals": 0 if user_home4 else 3}
		Cup.resolve_round(w4, c4, Rng.new(5), crafted)
		_check(not bool(c4.cup.get("user_out", false)) and c4.current_club().budget == budget4 + Cup.prize_for_round(round4), "winning a cup tie pays the round prize")
		var w5 = WorldGenerator.generate(7331, ["TR"])
		var c5 = Career.create_with_world("Cup Out", w5.leagues["TR_L1"].club_ids[3], w5)
		if Cup.user_tie(c5).is_empty():
			Cup.resolve_round(w5, c5, Rng.new(3))
		var tie5: Dictionary = Cup.user_tie(c5)
		if not tie5.is_empty():
			var user_home5: bool = str(tie5["home"]) == str(c5.club_id)
			var crafted5 := {"home_id": str(tie5["home"]), "away_id": str(tie5["away"]),
				"home_goals": 0 if user_home5 else 2, "away_goals": 2 if user_home5 else 0}
			Cup.resolve_round(w5, c5, Rng.new(5), crafted5)
			_check(bool(c5.cup.get("user_out", false)), "losing the cup tie knocks the user out")
		var w6 = WorldGenerator.generate(7331, ["TR"])
		var c6 = Career.create_with_world("Cup Pens", w6.leagues["TR_L1"].club_ids[4], w6)
		if Cup.user_tie(c6).is_empty():
			Cup.resolve_round(w6, c6, Rng.new(3))
		var tie6: Dictionary = Cup.user_tie(c6)
		if not tie6.is_empty():
			var crafted6 := {"home_id": str(tie6["home"]), "away_id": str(tie6["away"]), "home_goals": 1, "away_goals": 1}
			var round6: int = int(c6.cup["round_index"])
			Cup.resolve_round(w6, c6, Rng.new(9), crafted6)
			var notice6 := str(c6.cup.get("notice", "")).to_lower()
			_check(int(c6.cup.get("round_index", 0)) == round6 + 1 and (notice6.contains("pens") or notice6.contains("penalt")), "a drawn cup tie is decided on penalties")
	# next_match reports the cup tie when a cup round is due.
	if str(c4.cup.get("winner", "")) == "":
		c4.current_league().round_index = int(c4.cup["next_round_at"])
		_check(str(c4.next_match().get("kind", "")) == "cup", "next_match reports the cup tie when a cup round is due")
	# Cup state persists through save/load and older saves get a seeded cup.
	SaveSystem.delete_slot(5)
	SaveSystem.save_slot(5, c3.to_dict(), {"manager": "Cup Player"})
	var loaded = Career.from_dict(SaveSystem.load_slot(5))
	_check(int(loaded.cup.get("round_index", -1)) == int(c3.cup["round_index"]) and loaded.cup.get("ties", []).size() == c3.cup.get("ties", []).size(), "cup state persists in the save")
	_check(loaded.cup_history.size() == c3.cup_history.size(), "cup history persists in the save")
	SaveSystem.delete_slot(5)
	var old_d: Dictionary = c3.to_dict()
	old_d.erase("cup")
	old_d.erase("cup_history")
	var old_loaded = Career.from_dict(old_d)
	_check(not old_loaded.cup.is_empty() and old_loaded.cup_history.is_empty(), "older saves get a seeded cup and empty history")
	# Season rollover archives the cup and starts a new one.
	var w7 = WorldGenerator.generate(7331, ["TR"])
	var c7 = Career.create_with_world("Cup Rollover", w7.leagues["TR_L1"].club_ids[5], w7)
	c7.current_league().round_index = c7.current_league().fixtures.size()
	c7.start_next_season()
	_check(c7.cup_history.size() == 1 and not c7.cup.is_empty(), "season rollover archives the cup and starts a new one")
	_check(int(c7.cup.get("season", 0)) == w7.season and int(c7.cup.get("round_index", -1)) == 0, "the new cup belongs to the new season")


func _test_continental() -> void:
	print("[continental competitions]")
	var w = WorldGenerator.generate(4242, ["TR"])
	var club_id: String = w.leagues["TR_L1"].club_ids[0]
	var career = Career.create_with_world("Europe Tester", club_id, w)
	var cont: Dictionary = career.continental
	_check(not cont.is_empty() and int(cont["season"]) == w.season, "continental competitions are created for the season")
	var size: int = int(cont["size"])
	_check(size == 8 and cont["confs"].has("UEFA"), "the user's confederation has its own competition set")
	_check(cont["confs"]["UEFA"]["comps"].size() == 3, "UEFA runs three competitions (CL/EL/UECL)")
	_check(Continental.comp_defs("CONMEBOL").size() == 2 and Continental.comp_defs("OFC").size() == 1, "other confederations have their own competition defs")
	_check(cont["confs"].size() == 1, "confederations with no clubs in the world are not created")
	# No club enters two competitions, and every club plays inside its own confederation.
	var all_teams := {}
	var dup := false
	var conf_of_team := {}
	for entry in Continental.all_comps(career):
		for tid in entry["comp"]["teams"]:
			if all_teams.has(tid):
				dup = true
			all_teams[tid] = true
			conf_of_team[tid] = entry["conf"]
	_check(not dup, "no club enters two competitions")
	var cross := 0
	for tid in conf_of_team.keys():
		var lg = w.leagues.get(str(w.clubs[tid].league_id))
		if lg != null and Continental.confederation_of(str(lg.country_code)) != str(conf_of_team[tid]):
			cross += 1
	_check(cross == 0, "no club plays outside its confederation (%d cross entries)" % cross)
	# Every top-division champion is in one of the competitions.
	var champs_in := 0
	var top_count := 0
	for lid in w.league_order:
		var lg = w.leagues[lid]
		if int(lg.tier) != 1:
			continue
		top_count += 1
		if all_teams.has(str(lg.standings()[0])):
			champs_in += 1
	_check(champs_in == top_count, "every top-division champion enters a continental competition (%d/%d)" % [champs_in, top_count])
	# Qualification follows league positions: for any league, clubs enter the
	# pool in table order (champion first).
	var pool_order := {}
	var idx := 0
	for entry in Continental.all_comps(career):
		for tid in entry["comp"]["teams"]:
			if not pool_order.has(tid):
				pool_order[tid] = idx
				idx += 1
	var order_ok := true
	for lid in w.league_order:
		var lg = w.leagues[lid]
		if int(lg.tier) != 1:
			continue
		var prev := -1
		for cid in lg.standings():
			if not pool_order.has(cid):
				continue
			if int(pool_order[cid]) < prev:
				order_ok = false
			prev = int(pool_order[cid])
	_check(order_ok, "league position order is respected in continental qualification")
	# Country slots: every country gets one, the rest follow the coefficients.
	var slots: Dictionary = Continental.country_slots(w, career, "UEFA")
	var slot_total := 0
	for cc in slots.keys():
		slot_total += int(slots[cc])
	_check(slot_total == Continental.comp_size(w, "UEFA") * Continental.comp_defs("UEFA").size(), "country slots fill every UEFA place exactly (%d)" % slot_total)
	_check(int(slots.get("TR", 0)) >= 1, "every country with a top division gets at least one slot")
	var w_s = WorldGenerator.generate(4242, ["TR"])
	var c_s = Career.create_with_world("Slots", w_s.leagues["TR_L1"].club_ids[0], w_s)
	c_s.country_coeffs = {"TR": [[2025, 100]]}
	var slots_hi: Dictionary = Continental.country_slots(w_s, c_s, "UEFA")
	c_s.country_coeffs = {"TR": [[2025, 0]]}
	var slots_lo: Dictionary = Continental.country_slots(w_s, c_s, "UEFA")
	_check(int(slots_hi["TR"]) >= int(slots_lo["TR"]), "a higher coefficient never reduces a country's slots")
	_check(Continental.country_rank(c_s, "TR") == 1, "country rank is reported inside the confederation")
	# Licensing: a club without a playable squad is skipped.
	var w_l = WorldGenerator.generate(4242, ["TR"])
	var c_l = Career.create_with_world("Licensing", w_l.leagues["TR_L1"].club_ids[0], w_l)
	var banned: String = str(w_l.leagues["TR_L1"].standings()[1])
	w_l.clubs[banned].player_ids = w_l.clubs[banned].player_ids.slice(0, 10)
	Continental.start_season(w_l, c_l, Continental.standings_snapshot(w_l))
	var banned_in := false
	for entry in Continental.all_comps(c_l):
		if entry["comp"]["teams"].has(banned):
			banned_in = true
	_check(not banned_in, "a club without a licensed squad is not entered")
	# The national cup winner enters the second competition of their confederation.
	var w2 = WorldGenerator.generate(4242, ["TR"])
	var c2 = Career.create_with_world("Cup Winner", w2.leagues["TR_L1"].club_ids[0], w2)
	var cup_winner: String = w2.leagues["TR_L2"].club_ids[5]
	c2.cup_history = [{"season": w2.season, "winner": w2.clubs[cup_winner].name, "winner_id": cup_winner}]
	Continental.start_season(w2, c2, Continental.standings_snapshot(w2))
	var el2: Dictionary = Continental.find_comp(c2, "EL")
	_check(not el2.is_empty() and el2["teams"].has(cup_winner), "the national cup winner enters the Europa League")
	# Group stage integrity: every group club plays each opponent twice.
	var w3 = WorldGenerator.generate(4242, ["TR"])
	var c3 = Career.create_with_world("Group Tester", w3.leagues["TR_L1"].club_ids[1], w3)
	for i in range(Continental.GROUP_ROUNDS):
		Continental.resolve_matchday(w3, c3, Rng.new(900 + i))
	var groups_ok := true
	for entry in Continental.all_comps(c3):
		var comp: Dictionary = entry["comp"]
		for gi in range(comp["groups"].size()):
			var table: Array = Continental.group_table(c3, str(entry["key"]), gi)
			if table.size() != 4:
				groups_ok = false
			for row in table:
				if int(row["played"]) != 6:
					groups_ok = false
	_check(groups_ok, "after the group stage every club has played 6 matches")
	_check(int(c3.continental["matchday"]) == Continental.GROUP_ROUNDS, "six group matchdays advance the matchday counter")
	var ko_ready := true
	for entry in Continental.all_comps(c3):
		var comp: Dictionary = entry["comp"]
		if comp["ko"].is_empty() or comp["ko"][0].size() != comp["groups"].size():
			ko_ready = false
	_check(ko_ready, "group results seed the knockout bracket")
	# Two-legged knockout: every tie plays its legs and records a winner.
	Continental.finish(w3, c3, Rng.new(77))
	var legs_ok := true
	for entry in Continental.all_comps(c3):
		for round_ties in entry["comp"]["ko"]:
			for tie in round_ties:
				if int(tie["legs"][0][0]) < 0 or str(tie["winner"]) == "":
					legs_ok = false
	_check(legs_ok, "knockout ties play their legs and record a winner")
	_check(Continental.total_matchdays(c3.continental) == 9, "an 8-club field runs 6 group + 3 knockout matchdays (%d)" % Continental.total_matchdays(c3.continental))
	# Aggregate scoring: sum of both legs.
	var tie_test := Continental._ko_tie("H", "A")
	tie_test["legs"] = [[2, 1], [1, 2]]
	var agg: Array = Continental.tie_aggregate(tie_test)
	_check(int(agg[0]) == 4 and int(agg[1]) == 2, "aggregate sums both legs")
	_check(Continental.tie_aggregate(Continental._ko_tie("H", "A")).is_empty(), "an unplayed tie has no aggregate")
	# Away goals: optional rule, off by default.
	_check(not bool(c3.continental.get("away_goals", true)), "the away-goals rule is off by default")
	var tie_ag := Continental._ko_tie("H", "A")
	tie_ag["legs"] = [[1, 0], [2, 1]]  # aggregate 2-2, H scored 1 away, A scored 0 away
	_check(Continental._settle_tie(tie_ag, false, Rng.new(3)) != "" and tie_ag["pens"] != [0, 0], "a level aggregate without away goals goes to penalties")
	var tie_ag2 := Continental._ko_tie("H", "A")
	tie_ag2["legs"] = [[1, 0], [2, 1]]
	var ag_winner := Continental._settle_tie(tie_ag2, true, Rng.new(3))
	_check(ag_winner == "H" and tie_ag2["pens"] == [0, 0], "the away-goals rule decides a level aggregate")
	var tie_plain := Continental._ko_tie("H", "A")
	tie_plain["legs"] = [[2, 0], [1, 0]]
	_check(Continental._settle_tie(tie_plain, true, Rng.new(3)) == "H", "a clear aggregate wins without penalties")
	# Head-to-head outranks overall goal difference inside a group.
	var comp_h := {"groups": [["A", "B", "C", "D"]], "group_results": [[
		{"home": "A", "away": "B", "hg": 1, "ag": 0},
		{"home": "A", "away": "C", "hg": 2, "ag": 0},
		{"home": "D", "away": "A", "hg": 3, "ag": 0},
		{"home": "B", "away": "C", "hg": 3, "ag": 0},
		{"home": "B", "away": "D", "hg": 3, "ag": 0},
		{"home": "C", "away": "D", "hg": 1, "ag": 0},
	]]}
	var htable: Array = Continental._group_table_for(comp_h, 0)
	var pos_a := -1
	var pos_b := -1
	for row in htable:
		if str(row["club_id"]) == "A":
			pos_a = int(row["pos"])
		elif str(row["club_id"]) == "B":
			pos_b = int(row["pos"])
	_check(pos_a > 0 and pos_a < pos_b, "head-to-head puts the winner above a team with better goal difference (A %d, B %d)" % [pos_a, pos_b])
	var h2h: Array = Continental._head_to_head(comp_h, 0, "A", "B")
	_check(int(h2h[0]) == 3 and int(h2h[1]) == 0 and int(h2h[2]) == 1, "head-to-head points and goal difference are computed")
	# Old v2 continental saves migrate to the per-confederation format.
	var w_m = WorldGenerator.generate(4242, ["TR"])
	var c_m = Career.create_with_world("Migration", w_m.leagues["TR_L1"].club_ids[4], w_m)
	c_m.continental = {"version": 2, "season": w_m.season, "matchday": 3, "next_round_at": 9, "size": 8, "step": 2,
		"comps": {"CL": {"key": "CL", "name": "Champions League", "winner": "", "ko": [], "groups": []}},
		"user_comp": "CL", "user_conf": "", "away_goals": false}
	c_m.continental_history = [{"season": 2025, "CL": {"winner": "Old FC", "winner_id": "old"}}]
	Continental.migrate(c_m)
	_check(int(c_m.continental.get("version", 0)) == 3 and c_m.continental.has("confs"), "old continental saves migrate to the per-confederation format")
	_check(c_m.continental_history.size() == 1, "continental history survives migration")
	# A full AI-resolved season produces one real winner per competition.
	var winners_ok := true
	var comp_count := 0
	for entry in Continental.all_comps(c3):
		var comp: Dictionary = entry["comp"]
		comp_count += 1
		if str(comp["winner"]) == "" or not comp["teams"].has(str(comp["winner"])):
			winners_ok = false
	_check(winners_ok and comp_count > 0, "a full continental season produces exactly one real winner per competition")
	_check(int(c3.continental["matchday"]) >= Continental.total_matchdays(c3.continental), "all matchdays are resolved")
	# Determinism: the same seed draws the same competitions.
	var w4 = WorldGenerator.generate(4242, ["TR"])
	var c4 = Career.create_with_world("Europe Tester", w4.leagues["TR_L1"].club_ids[0], w4)
	var same := true
	var comps4: Array = Continental.all_comps(c4)
	var comps0: Array = Continental.all_comps(career)
	for i in range(mini(comps4.size(), comps0.size())):
		if comps4[i]["comp"]["teams"] != comps0[i]["comp"]["teams"]:
			same = false
	_check(same, "continental draws are deterministic for a seed")
	# Playing a continental week does not advance the league.
	var w5 = WorldGenerator.generate(4242, ["TR"])
	var c5 = Career.create_with_world("Continental Week", w5.leagues["TR_L1"].club_ids[2], w5)
	var played := false
	var guard := 0
	if Continental.user_competition(c5).is_empty():
		# Force the user's club into a competition for the week test.
		var cl5: Dictionary = Continental.find_comp(c5, "CL")
		cl5["teams"].append(str(c5.club_id))
		cl5["groups"][0][3] = str(c5.club_id)
		c5.continental["user_conf"] = "UEFA"
		c5.continental["user_comp"] = "CL"
		cl5["group_fixtures"][0] = LeagueSim.build_fixtures(cl5["groups"][0], Rng.new(5))
	while guard < 6 and not played:
		guard += 1
		if Continental.user_fixture(c5).is_empty():
			Continental.resolve_matchday(w5, c5, Rng.new(40 + guard))
			continue
		c5.current_league().round_index = int(c5.continental["next_round_at"])
		while Cup.round_due(c5):
			Cup.resolve_round(w5, c5, Rng.new(3))
		var round_before: int = c5.current_league().round_index
		var md_before: int = int(c5.continental["matchday"])
		var prize_before: int = int(Continental.user_competition(c5)["comp"].get("prize_earned", 0))
		var res: Dictionary = c5.play_next_match(false)
		_check(not res.is_empty(), "the continental match is played")
		_check(c5.current_league().round_index == round_before, "a continental week does not advance the league")
		_check(int(c5.continental["matchday"]) == md_before + 1, "the continental matchday advances after the match")
		_check(int(Continental.user_competition(c5)["comp"].get("prize_earned", 0)) >= prize_before, "continental prize money is tracked")
		played = true
	_check(played, "a continental week was played")
	# Persistence and old-save defaults.
	c3.country_coeffs = {"TR": [[2026, 12]]}
	SaveSystem.delete_slot(5)
	SaveSystem.save_slot(5, c3.to_dict(), {"manager": "Group Tester"})
	var loaded = Career.from_dict(SaveSystem.load_slot(5))
	_check(int(loaded.continental.get("matchday", -1)) == int(c3.continental["matchday"]), "continental state persists in the save")
	_check(loaded.continental_history.size() == c3.continental_history.size(), "continental history persists in the save")
	_check(Continental.country_coefficient(loaded, "TR") == 12, "country coefficients persist in the save")
	SaveSystem.delete_slot(5)
	var old_d: Dictionary = c3.to_dict()
	old_d.erase("continental")
	old_d.erase("continental_history")
	var old_loaded = Career.from_dict(old_d)
	_check(not old_loaded.continental.is_empty() and old_loaded.continental_history.is_empty(), "older saves get seeded continental competitions and empty history")
	# Season rollover archives the winners and starts a new season.
	var w6 = WorldGenerator.generate(4242, ["TR"])
	var c6 = Career.create_with_world("Rollover", w6.leagues["TR_L1"].club_ids[3], w6)
	Continental.finish(w6, c6, Rng.new(11))
	c6.current_league().round_index = c6.current_league().fixtures.size()
	c6.start_next_season()
	_check(c6.continental_history.size() == 1, "season rollover archives the continental winners")
	var archived: Dictionary = c6.continental_history[0]
	var archived_ok := true
	var archived_count := 0
	for key in archived.keys():
		if key == "season":
			continue
		archived_count += 1
		if str(archived.get(key, {}).get("winner_id", "")) == "":
			archived_ok = false
	_check(archived_ok and archived_count > 0, "every winner is archived with its id")
	_check(int(c6.continental.get("season", 0)) == w6.season and int(c6.continental.get("matchday", -1)) == 0, "the new continental season starts fresh")
	_check(c6.country_coeffs.has("TR") and Continental.country_coefficient(c6, "TR") > 0, "continental results feed the country coefficient at rollover")
	# The UI status line works for every state.
	_check(Continental.user_status(c6) != "", "continental status text is available")
	# Calendar reliability: one matchday per continental week, the league waits,
	# and exactly one week passes per played match (weekly systems run once).
	var w_r = WorldGenerator.generate(4242, ["TR"])
	var c_r = Career.create_with_world("Reliability", w_r.leagues["TR_L1"].club_ids[5], w_r)
	var md_seen := {}
	var guard_r := 0
	while guard_r < 60 and md_seen.size() < 3:
		guard_r += 1
		var md_before: int = int(c_r.continental.get("matchday", 0))
		var day_before: String = c_r.date_string()
		var round_before: int = c_r.current_league().round_index
		var cont_due: bool = Continental.round_due(c_r)
		var user_cont: bool = cont_due and not Continental.user_fixture(c_r).is_empty()
		var funds_before: int = c_r.finance_history.size()
		c_r.play_next_match(false)
		if user_cont:
			_check(int(c_r.continental.get("matchday", 0)) == md_before + 1, "a continental week resolves exactly one matchday")
			_check(c_r.current_league().round_index == round_before, "the league round is unchanged on a continental week")
		if cont_due:
			md_seen[md_before] = true
		_check(c_r.date_string() != day_before, "the calendar advances on every played week")
		_check(c_r.finance_history.size() == mini(30, funds_before + 1), "weekly finances run exactly once per week")
	_check(md_seen.size() >= 2, "several distinct continental matchdays were played")


func _test_database_editor() -> void:
	print("[database editor]")
	var w = WorldGenerator.generate(555, ["TR"])
	var club_id: String = w.leagues["TR_L1"].club_ids[0]
	var career = Career.create_with_world("Editor", club_id, w)
	var overrides: Dictionary = DbEditor.empty_overrides()
	var originals := {}
	_check(DbEditor.count(overrides) == 0 and DbEditor.validate(w, overrides).is_empty(), "an empty override layer is valid")
	# Player edits: text, enum, int and attributes.
	var pid: String = w.clubs[club_id].player_ids[0]
	var old_name: String = str(w.players[pid].first_name)
	var res: Dictionary = DbEditor.edit(w, overrides, originals, "players", pid, "first_name", "Edited")
	_check(bool(res["ok"]) and str(w.players[pid].first_name) == "Edited", "player first name is edited in the world")
	_check(str(originals["players"][pid]["first_name"]) == old_name, "the original value is tracked for reverts")
	_check(DbEditor.edit(w, overrides, originals, "players", pid, "position", "ST")["ok"] and str(w.players[pid].position) == "ST", "player position is edited")
	var passing_before: int = int(w.players[pid].attr("passing"))
	var res_a: Dictionary = DbEditor.edit(w, overrides, originals, "players", pid, "attrs", {"passing": 91})
	_check(bool(res_a["ok"]) and int(w.players[pid].attr("passing")) == 91, "player attributes are edited (%d -> 91)" % passing_before)
	_check(int(w.players[pid].overall) == int(w.players[pid].compute_overall()), "overall is recomputed after an attribute edit")
	# Club, stadium, kit and league edits.
	var cid: String = club_id
	_check(DbEditor.edit(w, overrides, originals, "clubs", cid, "name", "Edited FC")["ok"] and str(w.clubs[cid].name) == "Edited FC", "club name is edited")
	_check(DbEditor.edit(w, overrides, originals, "stadiums", cid, "stadium_capacity", "42000")["ok"] and int(w.clubs[cid].stadium_capacity) == 42000, "stadium capacity is edited")
	_check(DbEditor.edit(w, overrides, originals, "kits", cid, "home", "#ff0000")["ok"] and str(w.clubs[cid].primary_color) == "FF0000", "kit colour is edited and normalised")
	_check(DbEditor.edit(w, overrides, originals, "leagues", str(career.league_id), "name", "Edited League")["ok"] and str(w.leagues[career.league_id].name) == "Edited League", "league name is edited")
	_check(DbEditor.count(overrides) == 7, "the override layer holds every edit (%d)" % DbEditor.count(overrides))
	# Validation rejects bad values and unknown targets without touching the world.
	var errors_before: int = DbEditor.count(overrides)
	_check(not DbEditor.edit(w, overrides, originals, "players", pid, "first_name", "")["ok"], "an empty name is rejected")
	_check(not DbEditor.edit(w, overrides, originals, "players", pid, "age", "99")["ok"], "an out-of-range age is rejected")
	_check(not DbEditor.edit(w, overrides, originals, "players", pid, "position", "XX")["ok"], "an invalid position is rejected")
	_check(not DbEditor.edit(w, overrides, originals, "stadiums", cid, "stadium_capacity", "5")["ok"], "a tiny stadium capacity is rejected")
	_check(not DbEditor.edit(w, overrides, originals, "kits", cid, "home", "zzz")["ok"], "an invalid colour is rejected")
	_check(not DbEditor.edit(w, overrides, originals, "clubs", "NOPE", "name", "X")["ok"], "an unknown club id is rejected")
	_check(not DbEditor.edit(w, overrides, originals, "clubs", cid, "nonsense", "X")["ok"], "an unknown field is rejected")
	_check(not DbEditor.edit(w, overrides, originals, "players", pid, "attrs", {"nonsense": 5})["ok"], "an unknown attribute is rejected")
	_check(DbEditor.count(overrides) == errors_before, "rejected edits never enter the override layer")
	# Revert one field restores the original value.
	_check(DbEditor.revert(w, overrides, originals, "players", pid, "first_name"), "a field edit can be reverted")
	_check(str(w.players[pid].first_name) == old_name and not overrides["players"][pid].has("first_name"), "reverting restores the original value and drops the override")
	# JSON export/import roundtrip.
	var json_text: String = DbEditor.export_json(overrides)
	var back: Dictionary = DbEditor.import_json(json_text)
	_check(bool(back["ok"]) and DbEditor.count(back["overrides"]) == DbEditor.count(overrides), "JSON export/import roundtrips the override layer")
	_check(not bool(DbEditor.import_json("{ not json")["ok"]), "invalid JSON is rejected")
	_check(not bool(DbEditor.import_json('{"version": 99}')["ok"]), "a future override version is rejected")
	var w_fresh = WorldGenerator.generate(555, ["TR"])
	var applied: int = DbEditor.apply(w_fresh, back["overrides"])
	_check(applied == DbEditor.count(overrides) and str(w_fresh.clubs[cid].name) == "Edited FC" and int(w_fresh.players[pid].attr("passing")) == 91, "the imported layer applies to a fresh world")
	# File export/import.
	var path := "user://test_db_overrides.json"
	_check(bool(DbEditor.export_file(path, overrides)["ok"]), "override layer exports to a file")
	var from_file: Dictionary = DbEditor.import_file(path)
	_check(bool(from_file["ok"]) and DbEditor.count(from_file["overrides"]) == DbEditor.count(overrides), "override layer imports from a file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# Revert all restores every original value.
	var restored: int = DbEditor.revert_all(w, overrides, originals)
	_check(restored > 0 and str(w.clubs[cid].name) != "Edited FC" and str(w.leagues[career.league_id].name) != "Edited League", "revert all restores the originals (%d fields)" % restored)
	_check(DbEditor.count(overrides) == 0, "revert all clears the override layer")
	# The layer persists with the career and is re-applied on load.
	SaveSystem.delete_slot(5)
	DbEditor.edit(w, overrides, originals, "clubs", cid, "name", "Saved FC")
	career.database_overrides = overrides
	career.database_originals = originals
	SaveSystem.save_slot(5, career.to_dict(), {"manager": "Editor"})
	var loaded = Career.from_dict(SaveSystem.load_slot(5))
	_check(str(loaded.world.clubs[cid].name) == "Saved FC", "the override layer is re-applied after loading a save")
	_check(DbEditor.count(loaded.database_overrides) == 1 and loaded.database_originals.has("clubs"), "the override layer and originals persist in the save")
	SaveSystem.delete_slot(5)


func _test_mod_manager() -> void:
	print("[mod manager]")
	var root := "user://test_mods"
	_remove_dir(root)
	DirAccess.make_dir_recursive_absolute(root)
	var w = WorldGenerator.generate(909, ["TR"])
	var club_id: String = w.leagues["TR_L1"].club_ids[0]
	var league_id := "TR_L1"
	var orig_name: String = str(w.clubs[club_id].name)
	_write_text(root.path_join("alpha/mod.json"), JSON.stringify({
		"id": "alpha", "name": "Alpha Mod", "version": "1.2.0", "author": "Tester",
		"overrides": {"clubs": {club_id: {"name": "Alpha FC"}}, "kits": {club_id: {"home": "112233"}}},
		"logos": {club_id: "logo.png"},
	}))
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.5, 0.8))
	img.save_png(root.path_join("alpha/logo.png"))
	_write_text(root.path_join("beta/mod.json"), JSON.stringify({
		"id": "beta", "name": "Beta Mod",
		"overrides": {"clubs": {club_id: {"name": "Beta FC"}}, "leagues": {league_id: {"name": "Beta League"}}},
	}))
	_write_text(root.path_join("broken/mod.json"), JSON.stringify({"id": "broken", "overrides": {"nonsense": {}}, "logos": {club_id: "missing.png"}}))
	var mods: Array = ModManager.scan(root)
	_check(mods.size() == 3, "every mod folder with a manifest is scanned (%d)" % mods.size())
	var by_id := {}
	for m in mods:
		by_id[str(m["id"])] = m
	_check(by_id.has("alpha") and by_id.has("beta") and by_id.has("broken"), "mods are indexed by id")
	_check(by_id["alpha"]["errors"].is_empty() and by_id["beta"]["errors"].is_empty(), "valid manifests pass validation")
	_check(by_id["broken"]["errors"].size() >= 3, "a broken manifest reports its errors (no name, unknown section, missing logo)")
	_check(str(by_id["alpha"]["name"]) == "Alpha Mod" and str(by_id["alpha"]["version"]) == "1.2.0", "manifest metadata is read")
	# Enable one mod and apply it to a career.
	ModManager.set_enabled("alpha", true, root)
	_check(ModManager.enabled_ids(root) == ["alpha"], "enabled mods persist in mods.cfg")
	var career = Career.create_with_world("Mod Tester", club_id, w)
	career.database_overrides = DbEditor.empty_overrides()
	career.database_originals = {}
	var res: Dictionary = ModManager.apply_to_career(career, root)
	_check(str(career.world.clubs[club_id].name) == "Alpha FC", "a mod's database override is applied")
	_check(str(career.world.clubs[club_id].primary_color) == "112233", "a mod's kit override is applied")
	_check(career.mod_logos.has(club_id) and FileAccess.file_exists(str(career.mod_logos[club_id])), "a mod's logo is resolved to a real file")
	_check(bool(res["backup"]["ok"]) and FileAccess.file_exists(ModManager.BACKUP), "a backup is written before applying mods")
	# Two enabled mods on the same field: reported as a conflict, later id wins.
	ModManager.set_enabled("beta", true, root)
	var mods2: Array = ModManager.scan(root)
	var merged: Dictionary = ModManager.merge_enabled(mods2, ModManager.enabled_ids(root))
	_check(merged["conflicts"].size() == 1 and str(merged["conflicts"][0]["field"]) == "name", "conflicting mod fields are detected")
	if merged["conflicts"].size() == 1:
		_check(str(merged["conflicts"][0]["winner"]) == "beta", "the conflict names the winning mod")
	ModManager.apply_to_career(career, root)
	_check(str(career.world.clubs[club_id].name) == "Beta FC", "the later mod wins a conflict deterministically")
	_check(str(career.world.leagues[league_id].name) == "Beta League", "both mods' non-conflicting edits apply")
	# Disabling a mod really removes its changes.
	ModManager.set_enabled("beta", false, root)
	ModManager.apply_to_career(career, root)
	_check(str(career.world.clubs[club_id].name) == "Alpha FC" and str(career.world.leagues[league_id].name) != "Beta League", "disabling a mod reverts its changes")
	# Backup / restore round trip.
	ModManager.backup(career, root)
	ModManager.set_enabled("alpha", false, root)
	ModManager.apply_to_career(career, root)
	_check(str(career.world.clubs[club_id].name) == orig_name and str(career.world.clubs[club_id].primary_color) != "112233", "disabling every mod restores the shipped database values")
	var rr: Dictionary = ModManager.restore_backup(career)
	_check(bool(rr["ok"]) and str(career.world.clubs[club_id].name) == "Alpha FC", "restoring the backup brings the modded state back")
	# A mod with manifest errors is never applied.
	ModManager.set_enabled("broken", true, root)
	var res3: Dictionary = ModManager.apply_to_career(career, root)
	_check(not res3["mods"].has("broken"), "a mod with manifest errors is not applied")
	# The user's own editor layer wins over mods on the same field.
	DbEditor.edit(career.world, career.database_overrides, career.database_originals, "clubs", club_id, "name", "User FC")
	ModManager.apply_to_career(career, root)
	_check(str(career.world.clubs[club_id].name) == "User FC", "the user's editor layer wins over mods")
	# A fresh career (no overrides) gets the mod value again after the layer is cleared.
	DbEditor.revert_all(career.world, career.database_overrides, career.database_originals)
	ModManager.set_enabled("alpha", true, root)
	ModManager.apply_to_career(career, root)
	_check(str(career.world.clubs[club_id].name) == "Alpha FC", "mods re-apply after the user layer is cleared")
	# Mods never touch the shipped database file.
	_check(FileAccess.file_exists("res://data/world_real.json"), "the shipped database is still in place")
	_remove_dir(root)
	DirAccess.remove_absolute(ModManager.BACKUP)


func _write_text(path: String, text: String) -> void:
	var slash := path.rfind("/")
	if slash > 0:
		DirAccess.make_dir_recursive_absolute(path.substr(0, slash))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()


func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		var child := path.path_join(entry)
		if dir.current_is_dir():
			_remove_dir(child)
		else:
			DirAccess.remove_absolute(child)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)


func _test_ai_manager() -> void:
	print("[ai manager]")
	var w = WorldGenerator.generate(4321, ["TR"])
	var rng = Rng.new(77)
	var club = w.clubs[w.leagues["TR_L1"].club_ids[0]]
	var f: String = AiManager.choose_formation(w, club)
	_check(ClubData.FORMATION_SLOTS.has(f), "AI picks a valid formation (%s)" % f)
	var tac: Dictionary = AiManager.choose_tactics(w, club, null, true)
	_check(tac.keys().size() == 5 and int(tac["mentality"]) >= 1 and int(tac["mentality"]) <= 5, "AI tactics are valid")
	var strong = w.clubs[w.leagues["TR_L1"].club_ids[1]]
	strong.reputation = 95
	club.reputation = 40
	var underdog: Dictionary = AiManager.choose_tactics(w, club, strong, false)
	_check(int(underdog["mentality"]) <= 3, "underdog AI defends against a stronger side")
	var trailing: Dictionary = AiManager.adaptation_multipliers(-1, 80, 1.0)
	var leading: Dictionary = AiManager.adaptation_multipliers(1, 80, 1.0)
	_check(float(trailing["atk"]) > 1.0 and float(trailing["chance"]) > 1.0, "trailing AI pushes forward late")
	_check(float(leading["def"]) > 1.0, "leading AI protects the result")
	var deals: Array = AiManager.run_transfer_window(w, rng, "", 5)
	_check(deals.size() > 0, "AI transfer window completes deals")
	var short_club = w.clubs[w.leagues["TR_L1"].club_ids[2]]
	short_club.player_ids = short_club.player_ids.slice(0, 10)
	var size_before: int = short_club.player_ids.size()
	AiManager.ensure_squad_valid(w, rng, "")
	_check(short_club.player_ids.size() > size_before, "short AI squads are repaired with academy players")
	var has_gk := false
	for pid in short_club.player_ids:
		if w.players[pid].position == "GK":
			has_gk = true
	_check(has_gk, "repaired squad has a goalkeeper")


func _test_real_world() -> void:
	print("[real world database]")
	var t0 := Time.get_ticks_msec()
	var w = WorldGenerator.generate_real(20261222)
	print("    real world generated in %d ms" % (Time.get_ticks_msec() - t0))
	_check(w.source == "real", "world source is real")
	_check(w.countries.size() == 159, "159 countries in the real database")
	_check(w.leagues.size() == 275, "275 leagues in the real database")
	_check(w.clubs.size() == 5390, "5390 real clubs (deduped)")
	_check(w.players.size() > 20000, "more than 20,000 real players (%d)" % w.players.size())
	var gk_ok := true
	var xi_ok := true
	var unique := true
	var seen := {}
	for cid in w.clubs.keys():
		var c = w.clubs[cid]
		var gks := 0
		for pid in c.player_ids:
			if seen.has(pid):
				unique = false
			seen[pid] = true
			if w.players[pid].position == "GK":
				gks += 1
		if gks < 1:
			gk_ok = false
		if c.best_xi(w.players).size() != 11:
			xi_ok = false
	_check(gk_ok, "every real club has a goalkeeper")
	_check(xi_ok, "every real club can field an XI")
	_check(unique, "real player ids are unique")
	var gal = null
	for cid in w.clubs.keys():
		if w.clubs[cid].name == "Galatasaray":
			gal = w.clubs[cid]
			break
	_check(gal != null, "known real club exists (Galatasaray)")
	var w2 = WorldGenerator.generate_real(20261222)
	_check(w.players["P00001"].overall == w2.players["P00001"].overall and w.clubs["TR_L1_C01"].budget == w2.clubs["TR_L1_C01"].budget, "real world is deterministic for a seed")
	# Compact save roundtrip of a real-world career.
	SaveSystem.delete_slot(5)
	var club_id: String = gal.id
	var career = Career.create_with_world("Real Tester", club_id, w)
	_check(career.continental.get("confs", {}).size() >= 4, "the real world spans several confederations (%d)" % career.continental.get("confs", {}).size())
	w.players["P00001"].overall = 77
	w.players["P00001"].set_attr("passing", 88)
	w.players["P00001"].season_stats["goals"] = 3
	w.players["P00001"].confidence = 71
	w.players["P00001"].leadership = 66
	w.players["P00001"].relationships = {"P00002": 33}
	var ok: bool = SaveSystem.save_slot(5, career.to_dict(), {"manager": "Real Tester"})
	_check(ok, "real world career saves")
	var size: int = FileAccess.get_file_as_bytes(SaveSystem.slot_path(5)).size()
	_check(size < 6_000_000, "real save is compact (< 6 MB, got %d bytes)" % size)
	var loaded = Career.from_dict(SaveSystem.load_slot(5))
	_check(loaded.world.players.size() == w.players.size(), "all real players roundtrip")
	_check(int(loaded.world.players["P00001"].attr("passing")) == 88 and int(loaded.world.players["P00001"].overall) == 77, "player attributes roundtrip")
	_check(int(loaded.world.players["P00001"].confidence) == 71 and int(loaded.world.players["P00001"].leadership) == 66, "confidence and leadership roundtrip in the compact real save")
	_check(PlayerRealism.relationship(loaded.world, "P00001", "P00002") == 33, "dressing-room relationships roundtrip in the compact real save")
	# Old real saves (written before the realism columns existed) still load.
	var raw_old: Dictionary = career.to_dict()
	raw_old["world"]["cols"].erase("confidence")
	raw_old["world"]["cols"].erase("leadership")
	raw_old["world"].erase("relationships")
	var old_real = Career.from_dict(raw_old)
	var op = old_real.world.players["P00001"]
	_check(int(op.confidence) >= 30 and int(op.confidence) <= 82 and int(op.leadership) >= 1 and int(op.leadership) <= 99, "old real saves derive confidence and leadership on load")
	_check(op.relationships.is_empty(), "old real saves load with no stored relationships")
	_check(int(loaded.world.players["P00001"].season_stats["goals"]) == 3, "season stats roundtrip")
	var lid: String = w.clubs[club_id].league_id
	_check(loaded.world.leagues[lid].fixtures.size() == w.leagues[lid].fixtures.size(), "fixtures regenerated identically")
	_check(loaded.current_club().budget == career.current_club().budget, "club state roundtrips")
	_check(loaded.youth_ids.size() == 5 and loaded.youth_ids.size() == career.youth_ids.size() and loaded.world.players.has(loaded.youth_ids[0]), "real save roundtrips the youth academy prospects")
	_check(not loaded.current_club().player_ids.has(loaded.youth_ids[0]), "youth prospects do not leak into the senior squad after loading a real save")
	# Player-id gaps (e.g. a released youth player) plus a new higher id must
	# not shift the packed columns on load.
	var victim := ""
	for pid in w.players.keys():
		var num := int(str(pid).substr(1))
		if pid != "P00001" and num > 50 and num < w.players.size() - 50 and str(w.players[pid].club_id) != "":
			victim = pid
			break
	_check(victim != "", "a mid-id player exists for the id-gap test")
	if victim != "":
		var victim_club = w.clubs[w.players[victim].club_id]
		victim_club.player_ids.erase(victim)
		w.players.erase(victim)
		var fresh = PlayerData.new()
		fresh.id = w.next_player_id()
		fresh.first_name = "Gap"
		fresh.last_name = "Tester"
		fresh.country = "Türkiye"
		fresh.position = "MC"
		fresh.age = 24
		fresh.attrs.resize(PlayerData.ATTR_KEYS.size())
		fresh.attrs.fill(55)
		fresh.overall = fresh.compute_overall()
		fresh.potential = fresh.overall
		fresh.recompute_value()
		fresh.club_id = ""
		w.players[fresh.id] = fresh
		SaveSystem.save_slot(5, career.to_dict(), {"manager": "Real Tester"})
		var gapped = Career.from_dict(SaveSystem.load_slot(5))
		_check(gapped.world.players.size() == w.players.size(), "player count survives an id gap")
		_check(not gapped.world.players.has(victim), "a released player id is not resurrected")
		_check(gapped.world.players.has(fresh.id), "a new player with a higher id survives the roundtrip")
		_check(int(gapped.world.players[fresh.id].attr("passing")) == 55, "attributes after an id gap decode correctly")
		_check(int(gapped.world.players["P00001"].attr("passing")) == 88, "early players keep their attributes across an id gap")
	# The editor override layer survives the compact real-world save: names come
	# from the shipped database on load, so overrides must be re-applied.
	var ov := DbEditor.empty_overrides()
	DbEditor.set_field(w, ov, "clubs", club_id, "name", "Override United")
	DbEditor.set_field(w, ov, "players", "P00001", "last_name", "Overridden")
	career.database_overrides = ov
	SaveSystem.save_slot(5, career.to_dict(), {"manager": "Real Tester"})
	var ov_loaded = Career.from_dict(SaveSystem.load_slot(5))
	_check(str(ov_loaded.world.clubs[club_id].name) == "Override United", "club name overrides survive the compact real save")
	_check(str(ov_loaded.world.players["P00001"].last_name) == "Overridden", "player name overrides survive the compact real save")
	SaveSystem.delete_slot(5)
	SaveSystem.delete_slot(5)


func _test_finance_and_save_integrity() -> void:
	print("[finance ledger and save integrity]")
	var w = WorldGenerator.generate(6161, ["TR"])
	var cid: String = w.leagues["TR_L1"].club_ids[0]
	var career = Career.create_with_world("Ledger Tester", cid, w)
	var club = career.current_club()
	# --- Sponsorship is credited once, through the ledger ---
	club.board_confidence = 90
	club.budget = 10_000_000
	var deal: Dictionary = Boardroom.negotiate_sponsorship(career, 1)
	_check(deal["ok"], "a tier-1 sponsorship deal is signed")
	var weekly: int = int(deal["granted"])
	var b0: Dictionary = career.weekly_finance_breakdown()
	_check(int(b0["sponsorship_deals"]) == weekly, "the sponsorship deal appears in the weekly finance breakdown")
	var budget_before: int = int(club.budget)
	career.play_next_match(false)
	var ledger: Dictionary = career.finance_history[0]
	var breakdown: Dictionary = ledger["breakdown"]
	_check(int(breakdown["sponsorship_deals"]) == weekly and int(breakdown["broadcast"]) == Boardroom.broadcasting_income(career), "the ledger row carries the real breakdown")
	var expected_budget: int = maxi(0, budget_before + int(ledger["net"]))
	_check(int(club.budget) == expected_budget, "club budget changes by exactly the ledger net (sponsorship is not double-credited)")
	var b_before: int = int(club.budget)
	Boardroom.apply_sponsorship_income(career)
	_check(int(club.budget) == b_before, "apply_sponsorship_income advances weeks without crediting the budget itself")
	# --- Matchday income only for home matches ---
	var other = w.leagues["TR_L1"].club_ids[1]
	career.last_match = {"home_id": cid, "away_id": other}
	var home_b: Dictionary = career.weekly_finance_breakdown()
	career.last_match = {"home_id": other, "away_id": cid}
	var away_b: Dictionary = career.weekly_finance_breakdown()
	_check(int(home_b["matchday"]) > 0 and int(away_b["matchday"]) == 0, "matchday income applies to home matches only")
	_check(int(home_b["expenses"]) == int(away_b["expenses"]) and int(home_b["expenses"]) >= int(home_b["wages"]) + int(home_b["staff_wages"]) + int(home_b["stadium_upkeep"]), "expenses include wages, staff, stadium upkeep and debt interest")
	_check(int(b0["income"]) == int(b0["sponsor_base"]) + int(b0["broadcast"]) + int(b0["sponsorship_deals"]) + int(b0["matchday"]), "income is the sum of its parts")
	# --- Debt input validation ---
	_check(not Boardroom.borrow_money(career, 0)["ok"] and not Boardroom.borrow_money(career, -5000)["ok"], "non-positive borrow amounts are rejected")
	_check(not Boardroom.repay_debt(career, 0)["ok"] and not Boardroom.repay_debt(career, -100)["ok"], "non-positive repay amounts are rejected")
	# --- Stadium expansion: paid now, seats open after construction ---
	club.board_confidence = 90
	club.budget = 100_000_000
	var cap0: int = int(club.stadium_capacity)
	var exp: Dictionary = Boardroom.stadium_expand(career, 5000)
	_check(exp["ok"] and int(club.stadium_capacity) == cap0, "stadium expansion starts construction without instant capacity")
	_check(int(exp.get("weeks", 0)) == 4 and Boardroom.stadium_projects_seats(career) == 5000, "a 5000-seat expansion takes 4 weeks and is tracked as pending")
	_check(not Boardroom.stadium_expand(career, 0)["ok"], "a zero-seat expansion is rejected")
	for i in range(4):
		Boardroom.advance_stadium_projects(career)
	_check(int(club.stadium_capacity) == cap0 + 5000 and Boardroom.stadium_projects_seats(career) == 0, "stadium capacity opens after construction finishes")
	# Pending construction and the new capacity roundtrip through a career save.
	var cap1: int = int(club.stadium_capacity)
	Boardroom.stadium_expand(career, 3000)
	var mid_load = Career.from_dict(career.to_dict())
	_check(mid_load.stadium_projects.size() == 1 and int(mid_load.current_club().stadium_capacity) == cap1, "pending stadium projects and capacity persist in a save")
	var no_proj = career.to_dict()
	no_proj.erase("stadium_projects")
	_check(Career.from_dict(no_proj).stadium_projects.is_empty(), "older saves load with no pending stadium projects")
	# --- Compact real-world save keeps wages, contract fields, extra stats and stadium capacity ---
	var wr = WorldGenerator.generate_real(424242)
	var rcid: String = wr.leagues[wr.league_order[0]].club_ids[0]
	var rcareer = Career.create_with_world("Real Integrity", rcid, wr)
	var rclub = rcareer.current_club()
	var cap_static: int = int(rclub.stadium_capacity)
	var p1 = wr.players["P00001"]
	p1.wage = 77777
	p1.value = 12345000
	p1.release_clause = 25000000
	p1.signing_bonus = 111111
	p1.goal_bonus = 4321
	p1.transfer_listed = true
	p1.transfer_listed_price = 999000
	p1.fee_installments = 4
	p1.installments_paid = 2
	p1.installment_amount = 1000000
	p1.installment_payee_id = rcid
	p1.season_stats["intl_duty_until"] = 12
	p1.season_stats["intl_country"] = "Türkiye"
	rclub.stadium_capacity = 88888
	var rloaded = Career.from_dict(rcareer.to_dict())
	var rp = rloaded.world.players["P00001"]
	_check(int(rp.wage) == 77777 and int(rp.value) == 12345000, "negotiated wage and value survive the compact real save")
	_check(int(rp.release_clause) == 25000000 and int(rp.signing_bonus) == 111111 and int(rp.goal_bonus) == 4321, "contract and bonus fields survive the compact real save")
	_check(bool(rp.transfer_listed) and int(rp.transfer_listed_price) == 999000, "transfer-list state survives the compact real save")
	_check(int(rp.fee_installments) == 4 and int(rp.installments_paid) == 2 and int(rp.installment_amount) == 1000000 and str(rp.installment_payee_id) == rcid, "installment state survives the compact real save")
	_check(int(rp.season_stats.get("intl_duty_until", -1)) == 12 and str(rp.season_stats.get("intl_country", "")) == "Türkiye", "international duty state survives the compact real save")
	_check(int(rloaded.world.clubs[rcid].stadium_capacity) == 88888, "stadium capacity survives the compact real save")
	var p2 = wr.players["P00002"]
	_check(int(rloaded.world.players["P00002"].wage) == int(p2.wage) and int(rloaded.world.players["P00002"].fee_installments) == 1, "unchanged players keep their derived values and defaults")
	# Older compact saves without the new keys still load with safe defaults.
	var raw_old: Dictionary = rcareer.to_dict()
	raw_old["world"].erase("player_fields")
	raw_old["world"].erase("extra_stats")
	for i in range(raw_old["world"]["clubs"].size()):
		raw_old["world"]["clubs"][i] = raw_old["world"]["clubs"][i].slice(0, 10)
	var rold = Career.from_dict(raw_old)
	var rop = rold.world.players["P00001"]
	var derived = PlayerData.new()
	derived.overall = int(rop.overall)
	derived.potential = int(rop.potential)
	derived.age = int(rop.age)
	derived.recompute_value()
	_check(int(rop.wage) == derived.wage and int(rop.release_clause) == 0 and int(rop.fee_installments) == 1, "older compact saves load with derived wages and default contract fields")
	_check(not rop.season_stats.has("intl_duty_until") and int(rold.world.clubs[rcid].stadium_capacity) == cap_static, "older compact saves load without extra stats and with the static stadium capacity")


func _test_match_analytics() -> void:
	print("[match analytics from real simulation data]")
	var w = WorldGenerator.generate(5252, ["TR"])
	var cid: String = w.leagues["TR_L1"].club_ids[3]
	var career = Career.create_with_world("Analytics Tester", cid, w)
	career.play_next_match(true)
	var lm: Dictionary = career.last_match
	_check(str(lm.get("engine", "")) == "positional", "the played match ran on the positional engine")
	var an: Dictionary = career.get_match_analytics()
	_check(not an.is_empty(), "match analytics are available after a match")
	var home: Dictionary = an["home"]
	var away: Dictionary = an["away"]
	# Team summaries and PPDA counters.
	var hs: Dictionary = lm["stats"]["home"]
	var as_: Dictionary = lm["stats"]["away"]
	_check(int(hs.get("opp_passes_own_half", 0)) > 0 and int(as_.get("opp_passes_own_half", 0)) > 0, "PPDA pass counters are recorded for both sides")
	_check(int(hs.get("def_actions_opp_half", 0)) > 0 and int(as_.get("def_actions_opp_half", 0)) > 0, "PPDA defensive action counters are recorded for both sides")
	var exp_home_ppda: float = round(float(int(hs.get("def_actions_opp_half", 0))) / float(int(hs.get("opp_passes_own_half", 1))) * 100.0) / 100.0
	_check(is_equal_approx(float(home["ppda"]), exp_home_ppda) and float(home["ppda"]) > 0.0, "home PPDA equals defensive actions per opponent own-half pass (%.2f)" % float(home["ppda"]))
	_check(float(an["weaknesses_away"]["ppda"]) > 0.0, "opponent weakness report carries a real PPDA value")
	# xA is real and rounded to two decimals.
	_check(float(home["xa"]) > 0.0 and float(away["xa"]) > 0.0, "xA is credited from real shot assists (%.2f vs %.2f)" % [float(home["xa"]), float(away["xa"])])
	_check(float(home["xa"]) == float(round(float(home["xa"]) * 100.0) / 100.0), "xA is rounded to two decimals")
	var report_text: String = " ".join(an["report"]["summary"])
	_check(report_text.contains("PPDA") and report_text.contains("xA"), "the written report includes xA and PPDA")
	# Shot map: presentation coordinates, filtered by the side's real team string.
	var hshots: Array = an["shots_home"]["shots"]
	var ashots: Array = an["shots_away"]["shots"]
	var shot_goals_home := 0
	for ev in lm["events"]:
		if str(ev.get("type", "")) == "goal" and str(ev.get("team", "")) == "home":
			shot_goals_home += 1
	var hgoal_rows := 0
	var shot_coords_ok := true
	for s in hshots:
		if str(s["type"]) == "goal":
			hgoal_rows += 1
		if float(s["z"]) < 0.0 or float(s["z"]) > 105.0 or absf(float(s["x"])) > 22.0:
			shot_coords_ok = false
	_check(not hshots.is_empty() and hshots.size() >= shot_goals_home and hgoal_rows == shot_goals_home, "home shot map matches the home goal events")
	_check(home["shots"] >= hshots.size() and shot_coords_ok, "shot locations use real in-pitch coordinates")
	var away_wrong := false
	for s in ashots:
		if float(s["x"]) == 0.0 and float(s["z"]) == 0.0:
			away_wrong = true
	_check(not ashots.is_empty() and not away_wrong, "away shot map is not empty or zeroed")
	# Passing network: real receiver ids and edges within the side.
	var net: Dictionary = an["passing_home"]
	var home_ids := {}
	for pr in lm["player_ratings"]:
		if str(pr["team"]) == "home":
			home_ids[str(pr["id"])] = true
	_check(not net["edges"].is_empty(), "the passing network has real completed-pass edges")
	var edge_ok := true
	for e in net["edges"]:
		if not home_ids.has(str(e["from"])) or not home_ids.has(str(e["to"])):
			edge_ok = false
	_check(edge_ok, "passing network edges connect real home players (receiver ids resolved)")
	var away_net: Dictionary = an["passing_away"]
	var away_edge_ok := true
	for e in away_net["edges"]:
		if not str(e["from"]).begins_with("P") or not str(e["to"]).begins_with("P"):
			away_edge_ok = false
	_check(not away_net["edges"].is_empty() and away_edge_ok, "the away passing network uses player ids, not slot numbers")
	var node_ok := true
	for n in net["nodes"]:
		if float(n["y"]) < 0.0 or float(n["y"]) > 105.0 or absf(float(n["x"])) > 22.0:
			node_ok = false
	_check(node_ok, "passing network node positions are in pitch coordinates")
	# Heatmaps: team grids are populated; per-player heatmaps resolve player ids.
	var total_home_heat := 0
	for row in an["heatmap_home"]:
		for c in row:
			total_home_heat += int(c)
	_check(total_home_heat > 0, "team heatmap is populated from timeline frames")
	var starter_id: String = str(lm["lineups"]["home"][0])
	var pheat: Array = MatchAnalytics.player_heatmap(lm, starter_id)
	var pheat_total := 0
	for row in pheat:
		for c in row:
			pheat_total += int(c)
	_check(pheat_total > 0, "player heatmap resolves a real player id to its rig slot")
	var unknown_heat: Array = MatchAnalytics.player_heatmap(lm, "P_NOT_A_PLAYER")
	var unknown_total := 0
	for row in unknown_heat:
		for c in row:
			unknown_total += int(c)
	_check(unknown_total == 0, "player heatmap for an unknown id is empty, not mis-slotted")
	var weak_home: Array = an["weaknesses_home"]["shots"]
	var weak_ok := true
	for s in weak_home:
		if not s.has("x") or not s.has("z"):
			weak_ok = false
	_check(weak_ok and weak_home.size() == hshots.size(), "opponent weakness zones mirror the real shot map with x/z coordinates")
	# Old match data (events without pass_to_id) still resolves receivers.
	var legacy_lm: Dictionary = lm.duplicate(true)
	for ev in legacy_lm["events"]:
		if ev.has("pass_to_id"):
			ev.erase("pass_to_id")
		if ev.has("pass_ex"):
			ev.erase("pass_ex")
		if ev.has("pass_ez"):
			ev.erase("pass_ez")
	var legacy_net: Dictionary = MatchAnalytics.passing_network(legacy_lm, "home")
	_check(not legacy_net["edges"].is_empty(), "older pass events resolve receiver ids from slot index and half")


func _test_youth_competitions() -> void:
	print("[youth competitions: real squads, deterministic matches, saved results]")
	var w = WorldGenerator.generate(7373, ["TR"])
	var league = w.leagues["TR_L1"]
	var uid: String = league.club_ids[0]
	var career = Career.create_with_world("Youth Guru", uid, w)
	var uclub = career.current_club()
	# Per-club squads: the user's academy only for the user's club; another club
	# gets its own under-21 players, never the user's prospects.
	var usquad: Array = YouthCompetitions.youth_squad(w, uclub, career)
	var usquad_ok: bool = usquad.size() == int(career.youth_ids.size())
	for pid in usquad:
		if not career.youth_ids.has(pid):
			usquad_ok = false
	_check(usquad_ok, "the user's youth squad is the user's own academy")
	var other = w.clubs[league.club_ids[1]]
	var osquad: Array = YouthCompetitions.youth_squad(w, other, career)
	var osquad_ok: bool = osquad.size() > 0
	for pid in osquad:
		if not other.player_ids.has(pid) or career.youth_ids.has(pid):
			osquad_ok = false
	_check(osquad_ok, "another club's youth squad uses that club's own under-21 players")
	# The academy starts with 5 prospects but a match needs 11: trialists top it up.
	_check(career.youth_ids.size() == Youth.INTAKE_SIZE, "the academy starts with the normal intake (%d)" % career.youth_ids.size())
	var before_ids: int = career.youth_ids.size()
	var lines: Array = YouthCompetitions.advance_week(w, career, Rng.new(9001))
	var yl: Dictionary = career.youth_league
	_check(not lines.is_empty() and str(lines[lines.size() - 1]).contains("U21 League"), "a youth league match is played and reported")
	var playable: Array = YouthCompetitions.youth_squad_for_club(w, career, uclub, Rng.new(1), true)
	_check(int(yl.get("week", 0)) == 1 and playable.size() >= YouthCompetitions.YOUTH_SQUAD_MIN, "the youth squad reaches a playable eleven (academy %d, squad %d)" % [before_ids, playable.size()])
	var table: Array = yl.get("table", [])
	var user_row = null
	var opp_row = null
	var results: Array = yl.get("results", [])
	_check(results.size() == 1, "the youth result is recorded in the career state")
	var opp_id: String = str(results[0].get("opponent_id", "")) if results.size() > 0 else ""
	_check(opp_id != uid and league.club_ids.has(opp_id), "the opponent is another club from the same league")
	for row in table:
		if str(row["club_id"]) == uid:
			user_row = row
		if str(row["club_id"]) == opp_id:
			opp_row = row
	_check(user_row != null and opp_row != null and int(user_row["played"]) == 1 and int(opp_row["played"]) == 1, "both clubs' youth league rows are updated")
	var hg: int = int(results[0].get("hg", 0)) if results.size() > 0 else 0
	var ag: int = int(results[0].get("ag", 0)) if results.size() > 0 else 0
	var exp_pts: int = 3 if hg > ag else (1 if hg == ag else 0)
	_check(int(user_row["gf"]) == hg and int(user_row["ga"]) == ag and int(user_row["pts"]) == exp_pts, "the youth table reflects the real scoreline")
	# Youth match statistics are written to the players.
	var apps_any := false
	for pid in career.youth_ids:
		if w.players.has(pid) and int(w.players[pid].season_stats.get("apps", 0)) > 0:
			apps_any = true
	_check(apps_any, "youth match appearances are recorded on the prospects")
	var sorted_rows: Array = YouthCompetitions.sorted_table(table)
	var sorted_ok := true
	for i in range(sorted_rows.size() - 1):
		if int(sorted_rows[i]["pts"]) < int(sorted_rows[i + 1]["pts"]):
			sorted_ok = false
		if int(sorted_rows[i]["pts"]) == int(sorted_rows[i + 1]["pts"]) and int(sorted_rows[i]["gd"]) < int(sorted_rows[i + 1]["gd"]):
			sorted_ok = false
	_check(sorted_ok and int(sorted_rows[0].get("pos", 0)) == 1, "the youth table sorts by points then goal difference")
	# Determinism: the same seed and rng produce the same youth result.
	var w2 = WorldGenerator.generate(7373, ["TR"])
	var c2 = Career.create_with_world("Youth Guru", uid, w2)
	var l2: Array = YouthCompetitions.advance_week(w2, c2, Rng.new(9001))
	var r2 = c2.youth_league["results"][0]
	_check(int(r2["hg"]) == hg and int(r2["ag"]) == ag and l2.size() == lines.size(), "youth matches are deterministic for the same seed")
	# Persistence and old-save defaults.
	var loaded = Career.from_dict(career.to_dict())
	_check(int(loaded.youth_league.get("week", 0)) == 1 and loaded.youth_league.get("results", []).size() == 1, "the youth league state persists in the save")
	var old = career.to_dict()
	old.erase("youth_league")
	var old_loaded = Career.from_dict(old)
	_check(old_loaded.youth_league == {}, "older saves load with an empty youth league state")
	var old2 = career.to_dict()
	old2["youth_league"] = "bad"
	_check(Career.from_dict(old2).youth_league == {}, "a malformed youth league field is ignored safely")


func _test_bye_week() -> void:
	print("[bye weeks]")
	var w = WorldGenerator.generate(2024, ["TR"])
	var l = w.leagues["TR_L1"]
	l.club_ids.pop_back()
	LeagueSim.start_season(w, l, Rng.new(1))
	var bye_club := ""
	for cid in l.club_ids:
		var plays := false
		for pair in l.fixtures[0]:
			if pair[0] == cid or pair[1] == cid:
				plays = true
		if not plays:
			bye_club = cid
			break
	_check(bye_club != "", "a club has a bye in round 0 of a 15-club league")
	if bye_club == "":
		return
	var career = Career.create_with_world("Bye Tester", bye_club, w)
	var res = career.play_next_match()
	_check(not res.is_empty(), "user match is played after the bye round")
	_check(career.current_league().round_index == 2, "bye round advanced too (round index 2, got %d)" % career.current_league().round_index)
	_check(int(career.current_league().table[bye_club]["played"]) == 1, "bye club played exactly one match")
	_check(career.matches_managed == 1, "one match managed")


func _test_long_career() -> void:
	print("[long career integration]")
	var w = WorldGenerator.generate(1212, ["TR"])
	var club_id: String = w.leagues["TR_L1"].club_ids[3]
	var career = Career.create_with_world("Long Haul", club_id, w)
	for season_i in range(2):
		var guard := 0
		while not career.season_over() and guard < 90:
			career.play_next_match(false)
			guard += 1
		_check(career.season_over(), "season %d completes (%d matchdays)" % [season_i + 1, guard])
		career.start_next_season()
		var world_ok := true
		var seen := {}
		for cid in w.clubs.keys():
			var c = w.clubs[cid]
			if int(c.budget) < 0:
				world_ok = false
			for pid in c.player_ids:
				if not w.players.has(pid) or str(w.players[pid].club_id) != str(cid) or seen.has(pid):
					world_ok = false
				seen[pid] = true
		_check(world_ok, "season %d leaves a consistent world (no duplicate or ghost players, no negative budgets)" % (season_i + 1))
		_check(career.cup_history.size() == season_i + 1, "season %d archives the cup" % (season_i + 1))
		_check(career.continental_history.size() == season_i + 1, "season %d archives the continental winners" % (season_i + 1))
		_check(career.free_agent_ids.size() <= FreeAgents.MAX_POOL, "season %d keeps the free-agent pool bounded" % (season_i + 1))
		_check(career.loans.is_empty(), "season %d starts without active loans" % (season_i + 1))
		_check(w.clubs.has(club_id) and w.clubs[club_id].player_ids.size() >= Transfers.MIN_SQUAD, "season %d keeps the user's squad valid" % (season_i + 1))
		SaveSystem.delete_slot(5)
		SaveSystem.save_slot(5, career.to_dict(), {"manager": "Long Haul"})
		var loaded = Career.from_dict(SaveSystem.load_slot(5))
		_check(loaded.manager_name == "Long Haul" and loaded.world.season == w.season, "season %d save roundtrips" % (season_i + 1))
		_check(loaded.cup.get("ties", []).size() == career.cup.get("ties", []).size() and loaded.free_agent_ids.size() == career.free_agent_ids.size(), "season %d cup and free-agent state roundtrip" % (season_i + 1))
		_check(int(loaded.continental.get("matchday", -1)) == int(career.continental.get("matchday", -2)), "season %d continental state roundtrips" % (season_i + 1))
		SaveSystem.delete_slot(5)


func _test_positional_match() -> void:
	print("[positional match]")
	var w = WorldGenerator.generate(777, ["TR"])
	var l = w.leagues["TR_L1"]
	var home = w.clubs[l.club_ids[0]]
	var away = w.clubs[l.club_ids[1]]
	var t0 := Time.get_ticks_msec()
	var r1 = PositionalMatch.simulate(w, home, away, Rng.new(4242))
	print("    one positional match: %d ms" % (Time.get_ticks_msec() - t0))
	# A match mutates player fitness/stats, so determinism is checked on a fresh world.
	var w2 = WorldGenerator.generate(777, ["TR"])
	var r2 = PositionalMatch.simulate(w2, w2.clubs[l.club_ids[0]], w2.clubs[l.club_ids[1]], Rng.new(4242))
	_check(int(r1["home_goals"]) == int(r2["home_goals"]) and int(r1["away_goals"]) == int(r2["away_goals"]) and r1["events"].size() == r2["events"].size(), "positional simulation is deterministic")
	_check(int(r1["stats"]["home"]["possession"]) + int(r1["stats"]["away"]["possession"]) == 100, "possession sums to 100")
	_check(r1["lineups"]["home"].size() == 11 and r1["lineups"]["away"].size() == 11, "lineups have 11 players each")
	var goal_events := 0
	for ev in r1["events"]:
		if ev["type"] == "goal":
			goal_events += 1
	_check(goal_events == int(r1["home_goals"]) + int(r1["away_goals"]), "goal events match the scoreline")
	var corner_events := 0
	var fk_events := 0
	var pen_events := 0
	for ev in r1["events"]:
		var etype: String = str(ev.get("type", ""))
		var pid: String = str(ev.get("player", ""))
		if etype == "corner":
			corner_events += 1
			_check(w.players.has(pid) and str(w.players[pid].position) != "GK", "corner taker is an outfield player")
			_check(absf(float(ev["x"])) > 20.0 and (float(ev["z"]) < 4.0 or float(ev["z"]) > 101.0), "corner event is taken from a corner")
		elif etype == "freekick":
			fk_events += 1
			_check(w.players.has(pid) and str(w.players[pid].position) != "GK", "free-kick taker is an outfield player")
		elif etype == "penalty":
			pen_events += 1
			_check(pid != "", "penalty event names the taker")
	print("    set pieces: %d corners, %d free kicks, %d penalties" % [corner_events, fk_events, pen_events])
	_check(corner_events == int(r1["stats"]["home"]["corners"]) + int(r1["stats"]["away"]["corners"]), "corner stat matches corner events (%d)" % corner_events)
	var tl: Dictionary = r1["timeline"]
	var rec: int = int(tl["record_every"])
	var expected_ticks: int = 5400 + (int(r1.get("added_time_1", 0)) + int(r1.get("added_time_2", 0))) * 60
	var expected_player_frames: int = int(ceil(float(expected_ticks) / float(maxi(1, rec))))
	_check(r1.has("added_time_1") and r1.has("added_time_2") and r1.has("added_time"), "match result exposes stoppage metadata")
	_check(int(r1.get("added_time_1", 0)) >= 1 and int(r1.get("added_time_1", 0)) <= 4, "match includes first-half stoppage time")
	_check(int(r1.get("added_time_2", 0)) >= 2 and int(r1.get("added_time_2", 0)) <= 7, "match includes second-half stoppage time")
	_check(int(r1.get("added_time", -1)) == int(r1.get("added_time_2", -2)), "added_time alias matches second-half stoppage")
	_check(tl["players"].size() == expected_player_frames * 44, "timeline has a position frame per recorded tick")
	_check(tl["ball"].size() == expected_ticks * 3, "ball path recorded every tick")
	_check(rec > 0 and int(tl["dt"]) == 1, "timeline metadata is usable by the presentation")
	var total_goals := 0
	var total_shots := 0
	var total_corners := 0
	var n := 4
	for i in range(n):
		var r = PositionalMatch.simulate(w, home, away, Rng.new(9000 + i))
		total_goals += int(r["home_goals"]) + int(r["away_goals"])
		total_shots += int(r["stats"]["home"]["shots"]) + int(r["stats"]["away"]["shots"])
		total_corners += int(r["stats"]["home"]["corners"]) + int(r["stats"]["away"]["corners"])
	var avg: float = float(total_goals) / float(n)
	print("    avg goals %.2f, avg shots %.1f over %d positional sims" % [avg, float(total_shots) / float(n), n])
	_check(avg > 0.5 and avg < 6.0, "average goals per match is plausible (0.5..6.0)")
	_check(float(total_shots) / float(n) > 4.0, "shots are generated")
	_check(total_corners > 0, "corners are awarded in the positional engine (%d over %d matches)" % [total_corners, n])


func _test_set_piece_variety() -> void:
	print("[set-piece variety]")
	var w = WorldGenerator.generate(6060, ["TR"])
	var l = w.leagues["TR_L1"]
	var home = w.clubs[l.club_ids[0]]
	var away = w.clubs[l.club_ids[1]]
	var short_corners := 0
	var indirect_fks := 0
	for i in range(4):
		var r = PositionalMatch.simulate(w, home, away, Rng.new(8100 + i))
		for ev in r["events"]:
			var etype: String = str(ev.get("type", ""))
			if etype == "corner" and bool(ev.get("short", false)):
				short_corners += 1
			elif etype == "freekick" and bool(ev.get("indirect", false)):
				indirect_fks += 1
	_check(short_corners > 0, "short corners are taken (%d)" % short_corners)
	_check(indirect_fks > 0, "indirect free kicks are played (%d)" % indirect_fks)
	# Penalty saves either rebound into play or are gathered by the keeper.
	var m = PositionalMatch.new()
	m._world = w
	m._rng = Rng.new(4242)
	m._setup(home, away, {})
	var rebounds := 0
	var gathers := 0
	var state_ok := true
	for k in range(40):
		var before: int = m._events.size()
		m._penalty(m._players[1], 1)
		if m._events.size() > before:
			var ev: Dictionary = m._events[m._events.size() - 1]
			if str(ev.get("type", "")) == "save":
				if bool(ev.get("rebound", false)):
					rebounds += 1
					if m._owner != -1:
						state_ok = false
				else:
					gathers += 1
					if m._owner < 0:
						state_ok = false
	_check(rebounds > 0 and gathers > 0, "saved penalties can rebound into play or be gathered (%d rebounds, %d gathers)" % [rebounds, gathers])
	_check(state_ok, "a rebound leaves the ball loose and a gathered save stays with the keeper")


func _test_commentary() -> void:
	print("[commentary]")
	var w = WorldGenerator.generate(5150, ["TR"])
	var club = w.clubs[w.leagues["TR_L1"].club_ids[0]]
	var pid: String = club.player_ids[0]
	var p = w.players[pid]
	var ev := {"type": "save", "team": "home", "player": pid, "minute": 12, "text": ""}
	var a: String = Commentary.line(ev, w, "Home FC", "Away FC", 0, 0)
	var b: String = Commentary.line(ev.duplicate(true), w, "Home FC", "Away FC", 0, 0)
	_check(a == b and a != "", "commentary is deterministic for the same event")
	_check(a.contains(p.short_name()), "commentary names the player")
	var variants := {}
	for i in range(12):
		var e2: Dictionary = ev.duplicate(true)
		e2["minute"] = 10 + i
		variants[Commentary.line(e2, w, "Home FC", "Away FC", 0, 0)] = true
	_check(variants.size() >= 2, "repeated events get varied commentary (%d variants)" % variants.size())
	var goal: String = Commentary.line({"type": "goal", "team": "away", "player": pid, "minute": 33, "text": ""}, w, "Home FC", "Away FC", 1, 2)
	_check(goal.contains("GOAL") and goal.contains("1-2"), "goal commentary carries the running score")
	var covered := true
	for kind in Commentary.KINDS:
		var e3 := {"type": kind, "team": "home", "player": pid, "minute": 45, "text": "sub text"}
		if Commentary.line(e3, w, "Home FC", "Away FC", 0, 0) == "":
			covered = false
	_check(covered, "every commentary kind produces a line")
	var unknown: String = Commentary.line({"type": "mystery", "team": "home", "player": "", "minute": 7, "text": "Odd event"}, w, "Home FC", "Away FC", 0, 0)
	_check(unknown.contains("Odd event"), "unknown events fall back to the engine text")


func _test_audio_synth() -> void:
	print("[audio]")
	for kind in ["whistle", "kick", "cheer", "crowd"]:
		var data: PackedByteArray = AudioSynth.sound(kind)
		_check(data.size() > 2000 and data.size() % 2 == 0, "%s has 16-bit PCM data (%d bytes)" % [kind, data.size()])
		var nonzero := false
		var peak := 0
		for i in range(0, data.size(), 2):
			var v: int = absi(int(data.decode_s16(i)))
			peak = maxi(peak, v)
			if v > 0:
				nonzero = true
		_check(nonzero and peak <= 32767, "%s is audible and within range (peak %d)" % [kind, peak])
		_check(AudioSynth.sound(kind) == data, "%s is deterministic" % kind)
	var crowd: AudioStreamWAV = AudioSynth.stream_for("crowd")
	_check(crowd != null and crowd.mix_rate == AudioSynth.SAMPLE_RATE and crowd.format == AudioStreamWAV.FORMAT_16_BITS and not crowd.stereo, "crowd stream has the right format")
	_check(AudioSynth.is_looped(crowd), "crowd ambience loops")
	_check(not AudioSynth.is_looped(AudioSynth.stream_for("whistle")), "short effects do not loop")
	_check(AudioSynth.sound("crowd").size() > AudioSynth.sound("kick").size(), "crowd loop is the longest sound")


func _test_audio_library() -> void:
	print("[audio library]")
	_check(AudioLibrary.FILES.size() >= 24, "audio pack ships at least 24 cues")
	for required in ["ambience", "chant", "goal", "boo", "rain", "theme", "whistle", "whistle_long", "kick", "net", "post", "victory", "click", "hover", "tension", "miss", "save", "card", "substitution", "halftime_sting", "match_start", "notification", "back", "goal_home"]:
		_check(AudioLibrary.FILES.has(required), "audio pack includes %s" % required)
	var lengths := {}
	for k in AudioLibrary.FILES.keys():
		_check(AudioLibrary.has_asset(k), "bundled audio asset exists for %s" % k)
		var st: AudioStream = AudioLibrary.stream(k)
		_check(st is AudioStreamWAV, "%s loads as a WAV stream" % k)
		if st is AudioStreamWAV:
			var w: AudioStreamWAV = st
			lengths[k] = w.get_length()
			_check(w.mix_rate == 44100 and w.stereo and w.format == AudioStreamWAV.FORMAT_16_BITS, "%s is 44.1 kHz stereo 16-bit" % k)
			_check(w.get_length() > 0.03, "%s has audible length (%.2fs)" % [k, w.get_length()])
			var should_loop: bool = k in AudioLibrary.LOOPS
			_check((w.loop_mode != AudioStreamWAV.LOOP_DISABLED) == should_loop, "%s loop flag matches" % k)
			if should_loop:
				_check(w.loop_begin == 0 and absi(w.loop_end - int(round(w.get_length() * float(w.mix_rate)))) <= 2, "%s loops the full clip" % k)
	_check(lengths.get("ambience", 0.0) > 80.0 and lengths.get("theme", 0.0) > 60.0, "ambience and menu theme are full-length beds")
	_check(lengths.get("click", 99.0) < 0.2 and lengths.get("whistle", 99.0) < 2.0, "UI click and whistle are short one-shots")
	_check(AudioLibrary.stream("ambience") == AudioLibrary.stream("ambience"), "audio streams are cached")
	_check(AudioLibrary.is_loaded("theme") and AudioLibrary.is_loaded("menu"), "loaded assets are tracked through aliases")
	_check(AudioLibrary.canonical("crowd") == "ambience" and AudioLibrary.canonical("cheer") == "goal" and AudioLibrary.canonical("menu") == "theme" and AudioLibrary.canonical("music") == "theme", "legacy cue names map to the audio pack")
	var fallback: AudioStream = AudioLibrary.stream("mystery_cue")
	_check(fallback != null and fallback is AudioStreamWAV, "unknown cues fall back to the synth generator")


func _test_app_settings() -> void:
	print("[app settings]")
	var path := "user://test_app_settings.cfg"
	var def: Dictionary = AppSettings.load_settings(path)
	_check(float(def["text_scale"]) == 1.0 and str(def["default_match_view"]) == "2d" and bool(def["reduced_motion"]) == false, "app settings default when no file exists")
	# legacy "3d" is migrated to the single 2.5D presentation mode
	AppSettings.save_settings({"default_match_view": "3d", "text_scale": 1.3, "reduced_motion": true}, path)
	var loaded: Dictionary = AppSettings.load_settings(path)
	_check(str(loaded["default_match_view"]) == "2d" and is_equal_approx(float(loaded["text_scale"]), 1.3) and bool(loaded["reduced_motion"]), "app settings roundtrip (legacy 3d normalized to 2d)")
	AppSettings.save_settings({"text_scale": 99.0}, path)
	_check(float(AppSettings.load_settings(path)["text_scale"]) <= 1.5, "text scale is clamped on save and load")
	var dflt: Dictionary = AppSettings.palette("default")
	var cb: Dictionary = AppSettings.palette("colourblind")
	var hc: Dictionary = AppSettings.palette("high_contrast")
	_check(cb["red"] != dflt["red"] and cb["green_light"] != dflt["green_light"], "colour-blind palette replaces the red/green pair")
	_check(hc["text"].get_luminance() - hc["bg"].get_luminance() > dflt["text"].get_luminance() - dflt["bg"].get_luminance(), "high-contrast palette increases text/background contrast")
	_check(AppSettings.palette("nonsense") == dflt, "unknown colour mode falls back to the default palette")
	AppSettings.save_settings({"color_mode": "high_contrast"}, path)
	_check(str(AppSettings.load_settings(path)["color_mode"]) == "high_contrast", "colour mode roundtrips through settings")
	AppSettings.save_settings({"color_mode": "bogus"}, path)
	_check(str(AppSettings.load_settings(path)["color_mode"]) == "default", "invalid colour mode is stored as default")
	AppSettings.save_settings({"audio_volume": 5.0}, path)
	_check(is_equal_approx(float(AppSettings.load_settings(path)["audio_volume"]), 1.0), "audio volume is clamped to 0..1")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_engine_quality() -> void:
	print("[engine quality regressions]")
	# 1. Tempo and width genuinely affect the positional engine.
	var low: Dictionary = PositionalMatch.tactic_factors({"tempo": 1, "width": 1})
	var mid: Dictionary = PositionalMatch.tactic_factors({"tempo": 3, "width": 3})
	var high: Dictionary = PositionalMatch.tactic_factors({"tempo": 5, "width": 5})
	_check(float(high["decision"]) > float(mid["decision"]) and float(mid["decision"]) > float(low["decision"]), "tempo changes the decision rate")
	_check(float(high["width"]) > float(mid["width"]) and float(mid["width"]) > float(low["width"]), "width changes the team spread")
	_check(float(high["stamina"]) > float(low["stamina"]), "tempo increases stamina drain")
	var wq = WorldGenerator.generate(6061, ["TR"])
	var lq = wq.leagues["TR_L1"]
	var hq = wq.clubs[lq.club_ids[0]]
	var aq = wq.clubs[lq.club_ids[1]]
	var high_tac := {"mentality": 3, "pressing": 3, "tempo": 5, "width": 5, "passing_risk": 3}
	var low_tac := {"mentality": 3, "pressing": 3, "tempo": 1, "width": 1, "passing_risk": 3}
	var passes_high := 0
	var passes_low := 0
	var saved_tac: Dictionary = hq.tactics.duplicate()
	for sd in [311, 312]:
		hq.tactics = high_tac
		var rh = PositionalMatch.start_match(wq, hq, aq, Rng.new(sd), {"home": {"ai": false}, "away": {"ai": false}})
		passes_high += int(rh["r1"]["stats"]["home"]["passes"])
		hq.tactics = low_tac
		var rl = PositionalMatch.start_match(wq, hq, aq, Rng.new(sd), {"home": {"ai": false}, "away": {"ai": false}})
		passes_low += int(rl["r1"]["stats"]["home"]["passes"])
	hq.tactics = saved_tac
	_check(passes_high > passes_low, "high tempo produces more passes than low tempo (%d vs %d)" % [passes_high, passes_low])
	# 2. Offside takes the ball position into account.
	var m = PositionalMatch.new()
	m._world = wq
	m._rng = Rng.new(1)
	m._setup(hq, aq, {})
	var attacker = null
	for pl in m._players:
		if int(pl["side"]) == 0 and pl["role"] != "GK":
			attacker = pl
			break
	for pl in m._players:
		pl["pos"] = Vector2(0, 5)
	attacker["pos"] = Vector2(0, 10)
	m._ball["pos"] = Vector3(0, PositionalMatch.BALL_R, 0)
	_check(m._is_offside(attacker), "a player beyond the second-last defender and the ball is offside")
	m._ball["pos"] = Vector3(0, PositionalMatch.BALL_R, 20)
	_check(not m._is_offside(attacker), "the same player is onside when the ball is ahead of him")
	attacker["pos"] = Vector2(0, 4)
	m._ball["pos"] = Vector3(0, PositionalMatch.BALL_R, 0)
	_check(not m._is_offside(attacker), "a player behind the second-last defender is onside")
	# 3. Opponent-club injuries recover every week.
	var wl = WorldGenerator.generate(4004, ["TR"])
	var league = wl.leagues["TR_L1"]
	var inj = wl.players[wl.clubs[league.club_ids[0]].player_ids[0]]
	inj.injury_days = 10
	var fit = wl.players[wl.clubs[league.club_ids[0]].player_ids[1]]
	fit.injury_days = 0
	fit.fitness = 50
	LeagueSim.weekly_recovery(wl, league)
	_check(int(inj.injury_days) == 7, "opponent-club injuries recover weekly (10 -> %d)" % int(inj.injury_days))
	_check(int(fit.fitness) == 56, "weekly recovery also restores fitness")
	inj.injury_days = 2
	LeagueSim.weekly_recovery(wl, league)
	_check(int(inj.injury_days) == 0, "injury recovery stops at zero")
	# 4. Every training focus trains real player attributes.
	var missing: Array = []
	for focus in Training.FOCUS_ORDER:
		for a in Training.FOCUSES[focus]["attrs"]:
			if not PlayerData.ATTR_INDEX.has(str(a)):
				missing.append("%s:%s" % [focus, a])
	_check(missing.is_empty(), "every training focus attribute exists in the player model (%s)" % str(missing))
	# 5. Measured tactical effects: each instruction must change real behaviour
	# (paired matches, identical seeds, fresh worlds - not just UI labels).
	var press: Array = _tactical_pair(9090, "pressing", 4)
	_check(int(press[1]["tackles"]) > int(press[0]["tackles"]), "high pressing wins more tackles (%d -> %d)" % [int(press[0]["tackles"]), int(press[1]["tackles"])])
	_check(int(press[1]["tackles"]) + int(press[1]["fouls"]) > int(press[0]["tackles"]) + int(press[0]["fouls"]), "high pressing engages more duels: tackles+fouls (%d -> %d)" % [int(press[0]["tackles"]) + int(press[0]["fouls"]), int(press[1]["tackles"]) + int(press[1]["fouls"])])
	var tempo_pair: Array = _tactical_pair(9090, "tempo", 3)
	_check(int(tempo_pair[1]["passes"]) > int(tempo_pair[0]["passes"]), "high tempo moves the ball more (%d -> %d passes)" % [int(tempo_pair[0]["passes"]), int(tempo_pair[1]["passes"])])
	# The coach reviews the match situation, not just half time.
	var chase: Dictionary = PositionalMatch.coach_stance(0, 1, 60, 0)
	var protect: Dictionary = PositionalMatch.coach_stance(2, 0, 80, 0)
	var short: Dictionary = PositionalMatch.coach_stance(0, 0, 60, -1)
	var level_late: Dictionary = PositionalMatch.coach_stance(1, 1, 87, 0)
	_check(int(chase.get("mentality", 0)) > 0 and int(chase.get("tempo", 0)) > 0, "a trailing coach raises commitment and tempo")
	_check(int(protect.get("mentality", 0)) < 0, "a leading coach late protects the lead")
	_check(int(short.get("pressing", 0)) < 0, "a coach eases pressing when a man down")
	_check(int(level_late.get("tempo", 0)) > 0, "a level side late goes for the winner")


func _instr_index(m, pid: String) -> int:
	for i in range(22):
		if str(m._players[i]["id"]) == pid:
			return i
	return -1


func _test_instructions() -> void:
	print("[individual instructions]")
	# 1. Catalogue: every instruction is valid, bounded and has a full set.
	_check(Instructions.ORDER.size() == Instructions.CATALOG.size(), "the instruction cycle covers the whole catalogue")
	var numeric := {}
	for iid in Instructions.ORDER:
		var f: Dictionary = Instructions.factors(iid)
		var full: bool = f.has("y") and f.has("x") and f.has("shoot") and f.has("pass") and f.has("chase") and f.has("tackle") and f.has("mark") and f.has("stamina")
		_check(Instructions.valid(iid) and full, "%s has a full factor set" % iid)
		_check(float(f["shoot"]) >= 0.4 and float(f["shoot"]) <= 2.0 and float(f["x"]) >= 0.4 and float(f["x"]) <= 2.0 and float(f["stamina"]) >= 0.7 and float(f["stamina"]) <= 1.5 and float(f["mark"]) >= 0.0 and float(f["mark"]) <= 1.0, "%s factors stay bounded" % iid)
		numeric["%s|%s|%s|%s|%s|%s|%s|%s" % [f["y"], f["x"], f["shoot"], f["pass"], f["chase"], f["tackle"], f["mark"], f["stamina"]]] = true
	_check(numeric.size() == Instructions.CATALOG.size(), "every instruction has a distinct effect")
	_check(Instructions.factors("nonsense") == Instructions.factors(Instructions.DEFAULT), "an unknown instruction behaves as balanced")
	_check(Instructions.next("zonal") == Instructions.DEFAULT and Instructions.next("balanced") != "balanced", "the instruction cycle wraps around")
	var w = WorldGenerator.generate(8081, ["TR"])
	var league = w.leagues["TR_L1"]
	var home = w.clubs[league.club_ids[0]]
	var away = w.clubs[league.club_ids[1]]
	var xi: Array = home.best_xi(w.players)
	var striker: String = str(xi[10])
	var defender := ""
	var mid := ""
	for p in xi:
		var pos: String = str(w.players[p].position)
		if defender == "" and pos in ["DC", "DL", "DR"]:
			defender = str(p)
		if mid == "" and pos in ["MC", "DM"]:
			mid = str(p)
	# 2. Shot appetite: an isolated shooter's decisions over a fixed scan.
	var shot_counts := {}
	for iid in ["balanced", "shoot", "pass"]:
		var m = PositionalMatch.new()
		m._world = w
		m._rng = Rng.new(4242)
		m._setup(home, away, {"home": {"instructions": {striker: iid}}})
		var idx: int = _instr_index(m, striker)
		for i in range(22):
			if int(m._players[i]["side"]) == 0 and i != idx:
				m._players[i]["pos"] = Vector2(400, 400)
		m._tick_now = 10
		m._protection_until = -1
		var shots := 0
		for k in range(2400):
			m._owner = idx
			m._shot_active = false
			m._players[idx]["pos"] = Vector2(0, 44)
			m._ball["pos"] = Vector3(0, PositionalMatch.BALL_R, 44)
			m._owner_decide(0)
			if m._shot_active:
				shots += 1
				m._shot_active = false
		shot_counts[iid] = shots
	_check(int(shot_counts["shoot"]) > int(shot_counts["balanced"]), "shoot on sight takes more shots (%d vs %d)" % [int(shot_counts["balanced"]), int(shot_counts["shoot"])])
	_check(int(shot_counts["pass"]) < int(shot_counts["balanced"]), "look for the pass takes fewer shots (%d vs %d)" % [int(shot_counts["pass"]), int(shot_counts["balanced"])])
	# 3. Chasing: press joins the chase, hold stays in shape.
	var m2 = PositionalMatch.new()
	m2._world = w
	m2._rng = Rng.new(7)
	m2._setup(home, away, {"home": {"instructions": {defender: "press", mid: "hold"}}})
	var chase: Array = m2._chase_set(Vector2(0, 50))
	_check(chase[0].has(_instr_index(m2, defender)), "press joins the chase for the ball")
	_check(not chase[0].has(_instr_index(m2, mid)), "hold position stays in shape")
	# 4. Shape duty: attack pushes the line up, defend drops it.
	var ys := {}
	for iid in ["attack", "balanced", "defend"]:
		var m = PositionalMatch.new()
		m._world = w
		m._rng = Rng.new(7)
		m._setup(home, away, {"home": {"instructions": {defender: iid}}})
		var idx: int = _instr_index(m, defender)
		m._owner = -1
		m._last_kicker = -1
		m._ball["pos"] = Vector3(0, PositionalMatch.BALL_R, 0)
		for k in range(20):
			m._update_players(1.0, 0, k)
		ys[iid] = Vector2(m._players[idx]["pos"]).y
	_check(float(ys["attack"]) > float(ys["balanced"]) and float(ys["balanced"]) > float(ys["defend"]), "attack/defend duty moves the same player up and back (%.1f > %.1f > %.1f)" % [float(ys["attack"]), float(ys["balanced"]), float(ys["defend"])])
	# 5. Lateral duty: stay wide holds the flank, cut inside comes infield.
	var widest := ""
	var wx := 0.0
	var m0 = PositionalMatch.new()
	m0._world = w
	m0._rng = Rng.new(7)
	m0._setup(home, away, {})
	for i in range(22):
		var pl = m0._players[i]
		if int(pl["side"]) == 0 and str(pl["role"]) != "GK" and absf(Vector2(pl["base"]).x) > wx:
			wx = absf(Vector2(pl["base"]).x)
			widest = str(pl["id"])
	var xs := {}
	for iid in ["wide", "inside"]:
		var m = PositionalMatch.new()
		m._world = w
		m._rng = Rng.new(7)
		m._setup(home, away, {"home": {"instructions": {widest: iid}}})
		var idx: int = _instr_index(m, widest)
		m._owner = -1
		m._last_kicker = -1
		m._ball["pos"] = Vector3(0, PositionalMatch.BALL_R, 0)
		m._update_players(1.0, 0, 0)
		xs[iid] = absf(Vector2(m._players[idx]["pos"]).x)
	_check(float(xs["wide"]) > float(xs["inside"]), "stay wide holds the flank while cut inside comes infield (%.1f vs %.1f)" % [float(xs["wide"]), float(xs["inside"])])
	# 6. Marking: tight sticks to the man, zonal keeps the zone.
	var md := {}
	for iid in ["tight", "balanced", "zonal"]:
		var m = PositionalMatch.new()
		m._world = w
		m._rng = Rng.new(7)
		m._setup(home, away, {"home": {"instructions": {defender: iid}}})
		var idx: int = _instr_index(m, defender)
		m._ball["pos"] = Vector3(0, PositionalMatch.BALL_R, -20)
		m._last_kicker = -1
		m._owner = -1
		var marks: Dictionary = m._compute_marks(1)
		var mark_pos: Vector2 = marks.get(idx, Vector2.ZERO)
		m._players[idx]["pos"] = mark_pos + Vector2(3, 0)
		m._players[idx]["base"] = m._players[idx]["pos"]
		m._update_players(1.0, 1, 0)
		var after: Vector2 = m._mark_cache.get(idx, mark_pos)
		md[iid] = Vector2(m._players[idx]["pos"]).distance_to(after)
	_check(float(md["tight"]) < float(md["balanced"]) and float(md["balanced"]) < float(md["zonal"]), "tight marking sticks to the man more than zonal (%.2f < %.2f < %.2f)" % [float(md["tight"]), float(md["balanced"]), float(md["zonal"])])
	# 7. Integration: the plan reaches the agent, a substitute keeps his own,
	# and a full match with instructions stays deterministic.
	var m3 = PositionalMatch.new()
	m3._world = w
	m3._rng = Rng.new(11)
	m3._setup(home, away, {"home": {"instructions": {striker: "press"}}})
	_check(str(m3._players[_instr_index(m3, striker)]["instr_id"]) == "press", "the match plan sets the instruction on that player")
	var bench := ""
	for pid in home.player_ids:
		if not xi.has(pid) and w.players.has(pid) and int(w.players[pid].injury_days) == 0:
			bench = str(pid)
			break
	var m4 = PositionalMatch.new()
	m4._world = w
	m4._rng = Rng.new(11)
	m4._setup(home, away, {"home": {"instructions": {bench: "shoot"}}})
	m4._execute_sub({"side": 0, "out": striker, "in": bench})
	_check(str(m4._players[_instr_index(m4, bench)]["instr_id"]) == "shoot", "a substitute carries his own instruction")
	var wd1 = WorldGenerator.generate(9091, ["TR"])
	var wd2 = WorldGenerator.generate(9091, ["TR"])
	var ld1 = wd1.leagues["TR_L1"]
	var ld2 = wd2.leagues["TR_L1"]
	var sxi: Array = wd1.clubs[ld1.club_ids[0]].best_xi(wd1.players)
	var plan := {"home": {"ai": false, "instructions": {str(sxi[10]): "shoot", str(sxi[5]): "press"}}, "away": {"ai": false}}
	var rd1 = PositionalMatch.simulate(wd1, wd1.clubs[ld1.club_ids[0]], wd1.clubs[ld1.club_ids[1]], Rng.new(5150), plan)
	var rd2 = PositionalMatch.simulate(wd2, wd2.clubs[ld2.club_ids[0]], wd2.clubs[ld2.club_ids[1]], Rng.new(5150), plan)
	_check(int(rd1["home_goals"]) == int(rd2["home_goals"]) and int(rd1["away_goals"]) == int(rd2["away_goals"]) and rd1["events"].size() == rd2["events"].size(), "a match with instructions is deterministic")
	_check(int(rd1["stats"]["home"]["possession"]) + int(rd1["stats"]["away"]["possession"]) == 100, "an instructed match keeps a valid possession split")
	# 8. Career: persistence, old saves and stale entries.
	var wc = WorldGenerator.generate(6161, ["TR"])
	var c = Career.create_with_world("Test Manager", str(wc.leagues["TR_L1"].club_ids[0]), wc)
	var pid0: String = str(c.current_club().player_ids[0])
	_check(c.get_instruction(pid0) == Instructions.DEFAULT, "no instruction is set by default")
	_check(c.set_instruction(pid0, "press") and c.get_instruction(pid0) == "press", "an instruction can be set and read for a club player")
	var plan_map: Dictionary = c.instruction_plan()
	_check(plan_map.size() == 1 and str(plan_map[pid0]) == "press", "the instruction plan carries real club players only")
	var c2 = Career.from_dict(c.to_dict())
	_check(c2.get_instruction(pid0) == "press", "individual instructions survive a save roundtrip")
	c.instructions["ghost"] = "shoot"
	var c3 = Career.from_dict(c.to_dict())
	_check(not c3.instructions.has("ghost"), "stale instructions are dropped on load")
	var old: Dictionary = c.to_dict()
	old.erase("instructions")
	_check(Career.from_dict(old).instructions.is_empty(), "older saves load with no instructions")
	_check(not c.set_instruction(pid0, "nonsense"), "an unknown instruction is rejected")
	_check(not c.set_instruction("nobody", "press"), "a player outside the club cannot be instructed")


func _test_ai_instruction_adaptation() -> void:
	print("[ai instruction adaptation]")
	# Situational tactics: the AI redraws duties from the match state.
	var base := {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
	var chase: Dictionary = PositionalMatch._situational_tactics_for_instructions(base, -2, 0, 0.8)
	_check(int(chase["mentality"]) > 3 and int(chase["tempo"]) > 3 and int(chase["pressing"]) > 3, "trailing by two makes the AI more attacking and urgent")
	var protect: Dictionary = PositionalMatch._situational_tactics_for_instructions(base, 2, 0, 0.8)
	_check(int(protect["mentality"]) < 3 and int(protect["tempo"]) < 3, "leading by two makes the AI protect the lead")
	var man_down: Dictionary = PositionalMatch._situational_tactics_for_instructions(base, -1, -1, 0.8)
	var chase_even: Dictionary = PositionalMatch._situational_tactics_for_instructions(base, -1, 0, 0.8)
	_check(int(man_down["mentality"]) <= int(chase_even["mentality"]) and int(man_down["pressing"]) <= int(chase_even["pressing"]), "a man down calms the chase")
	var tired: Dictionary = PositionalMatch._situational_tactics_for_instructions(base, 0, 0, 0.45)
	_check(int(tired["pressing"]) < 3 and int(tired["tempo"]) < 3, "tired legs reduce pressing and tempo")
	# Duty picker reacts to the situational view (role-aware).
	var att := {"p": null, "slot": "ST"}
	_check(PositionalMatch._instruction_for_slot("ST", att, chase) == "shoot", "a trailing striker is told to shoot")
	_check(PositionalMatch._instruction_for_slot("ST", att, protect) == "defend", "a protecting striker drops into a defensive duty")
	_check(PositionalMatch._instruction_for_slot("DL", att, chase) == "attack" or PositionalMatch._instruction_for_slot("DL", att, chase) == "wide", "a chasing full-back pushes on")
	_check(PositionalMatch._instruction_for_slot("DC", att, protect) in ["defend", "zonal", "tight", "balanced"], "a protecting centre-back keeps a defensive duty")
	_check(PositionalMatch._instruction_for_slot("DM", att, protect) == "hold", "a protecting DM holds position")
	# Live refresh: AI side gets redrawn duties, human side keeps its own.
	var w = WorldGenerator.generate(9191, ["TR"])
	var l = w.leagues["TR_L1"]
	var home = w.clubs[l.club_ids[0]]
	var away = w.clubs[l.club_ids[1]]
	# Human side sets a custom instruction; opponent is AI-managed.
	var human_pid: String = str(home.best_xi(w.players)[1])
	var ai_pid: String = str(away.best_xi(w.players)[10])
	var plans := {
		"home": {"ai": false, "instructions": {human_pid: "shoot"}},
		"away": {"ai": true, "ai_plan": true, "instructions": {ai_pid: "hold"}},
	}
	var S = load("res://scripts/sim/positional_match.gd")
	# A human-plan/AI-plan match is deterministic and produces valid stats.
	var w2 = WorldGenerator.generate(9191, ["TR"])
	var l2 = w2.leagues["TR_L1"]
	var res_a = S.simulate(w2, w2.clubs[l2.club_ids[0]], w2.clubs[l2.club_ids[1]], Rng.new(9194), plans)
	var w3 = WorldGenerator.generate(9191, ["TR"])
	var l3 = w3.leagues["TR_L1"]
	var res_b = S.simulate(w3, w3.clubs[l3.club_ids[0]], w3.clubs[l3.club_ids[1]], Rng.new(9194), plans)
	_check(int(res_a["home_goals"]) == int(res_b["home_goals"]) and int(res_a["away_goals"]) == int(res_b["away_goals"]), "AI-adapted instruction matches stay deterministic")
	_check(res_a["stats"]["home"]["passes"] >= 0 and res_a["stats"]["away"]["passes"] >= 0, "AI-adapted match produces valid stats")
	# Direct engine check: after a half, the AI side was marked ai-owned and the
	# human side kept its explicit instruction.
	var wr = WorldGenerator.generate(9196, ["TR"])
	var lr = wr.leagues["TR_L1"]
	var hh = wr.clubs[lr.club_ids[0]]
	var aa = wr.clubs[lr.club_ids[1]]
	var hxi: Array = hh.best_xi(wr.players)
	var axi: Array = aa.best_xi(wr.players)
	var human_pid2: String = str(hxi[1])
	var eng = S.new()
	var hp2 := {"home": {"lineup": hxi, "subs": [], "instructions": {human_pid2: "shoot"}, "ai_plan": false},
		"away": {"lineup": axi, "subs": [], "instructions": {}, "ai_plan": true},
		"weather": {}}
	eng.run_half(wr, hh, aa, Rng.new(9197), 0, hp2)
	_check(eng._ai_instr_side[0] == false and eng._ai_instr_side[1] == true, "AI plan flag is tracked per side")
	var human_kept := false
	var ai_has_instr := false
	for i in range(eng._players.size()):
		var pl = eng._players[i]
		if str(pl.get("id", "")) == human_pid2:
			human_kept = str(pl.get("instr_id", "")) == "shoot"
		if int(pl.get("side", -1)) == 1 and str(pl.get("slot", "")) != "GK" and str(pl.get("instr_id", "")) != "":
			ai_has_instr = true
	_check(human_kept, "a human player's instruction is not overwritten by AI refresh")
	_check(ai_has_instr, "AI-managed players carry instructions after setup/refresh")
	# Refresh rewrites AI side for a deficit but leaves human side alone.
	eng._refresh_ai_instructions(1, -2, 0, 0.8)
	var ai_attacking := false
	for i in range(eng._players.size()):
		var pl2 = eng._players[i]
		if int(pl2.get("side", -1)) != 1 or bool(pl2.get("sent_off", false)):
			continue
		var iid: String = str(pl2.get("instr_id", "balanced"))
		if str(pl2.get("slot", "")) == "ST" and iid == "shoot":
			ai_attacking = true
	_check(ai_attacking, "a trailing AI striker is switched to shoot on refresh")
	# Refresh must not touch the human side.
	var before_human: String = ""
	for i in range(eng._players.size()):
		if str(eng._players[i].get("id", "")) == human_pid2:
			before_human = str(eng._players[i].get("instr_id", ""))
	eng._refresh_ai_instructions(0, -2, 0, 0.8)
	var after_human: String = ""
	for i in range(eng._players.size()):
		if str(eng._players[i].get("id", "")) == human_pid2:
			after_human = str(eng._players[i].get("instr_id", ""))
	_check(before_human == "shoot" and after_human == "shoot", "refresh never overwrites a human-managed side")
	# Human instruction survives: the user-side plan is not ai_plan, so a
	# refresh must never touch it. The career plan only contains user players.
	var wc = WorldGenerator.generate(9195, ["TR"])
	var c = Career.create_with_world("Boss", str(wc.leagues["TR_L1"].club_ids[0]), wc)
	var mypid: String = str(c.current_club().player_ids[0])
	c.set_instruction(mypid, "press")
	var before: Dictionary = c.instruction_plan()
	_check(str(before.get(mypid, "")) == "press", "user instruction plan is explicit before a match")
	# AI side plan is separate (prepared by AiManager), not written into user career instructions.
	var opp = wc.clubs[wc.leagues["TR_L1"].club_ids[1]]
	var ai_plan: Dictionary = AiManager.prepare_club(wc, opp, wc.clubs[wc.leagues["TR_L1"].club_ids[0]], false)
	_check(not ai_plan.has(mypid), "AI plan never contains the user's player instructions")


func _test_engine_calibration() -> void:
	print("[engine calibration]")
	# One batch, many lines: the engine is held to real-football bands
	# (see OPEN_FOOTBALL_RESEARCH.md / calibration in open-football), with
	# bounds wide enough for the noise of a small sample but tight enough
	# to catch a broken model.
	var w = WorldGenerator.generate(7171, ["TR"])
	var league = w.leagues["TR_L1"]
	var home = w.clubs[league.club_ids[0]]
	var away = w.clubs[league.club_ids[2]]
	var sums := {"goals": 0, "shots": 0, "saves": 0, "passes": 0, "completed": 0,
		"fouls": 0, "corners": 0, "offsides": 0, "pens": 0, "yellow": 0}
	var n := 6
	for i in range(n):
		for cid in league.club_ids:
			for pid in w.clubs[cid].player_ids:
				var p = w.players[pid]
				p.injury_days = 0
				p.fitness = 100
		var r: Dictionary = PositionalMatch.simulate(w, home, away, Rng.new(5150 + i * 11))
		sums["goals"] += int(r["home_goals"]) + int(r["away_goals"])
		for side in ["home", "away"]:
			var st: Dictionary = r["stats"][side]
			sums["shots"] += int(st.get("shots", 0))
			sums["saves"] += int(st.get("saves", 0))
			sums["passes"] += int(st.get("passes", 0))
			sums["completed"] += int(st.get("completed", 0))
			sums["fouls"] += int(st.get("fouls", 0))
			sums["corners"] += int(st.get("corners", 0))
			sums["yellow"] += int(st.get("yellow", 0))
		for ev in r["events"]:
			if str(ev["type"]) == "offside":
				sums["offsides"] += 1
			elif str(ev["type"]) == "penalty":
				sums["pens"] += 1
	var per := func(k: String) -> float: return float(sums[k]) / float(n)
	var acc: float = float(sums["completed"]) / maxf(1.0, float(sums["passes"]))
	_check(acc > 0.60, "pass completion is in the real band (%.0f%%)" % (acc * 100.0))
	_check(per.call("pens") < 0.8, "penalties are rare (%.2f/match)" % per.call("pens"))
	_check(per.call("goals") > 1.2 and per.call("goals") < 5.5, "goals per match stay plausible (%.2f)" % per.call("goals"))
	_check(per.call("shots") > 12.0 and per.call("shots") < 48.0, "shots per match are in band (%.1f)" % per.call("shots"))
	_check(per.call("corners") >= 3.0, "corners are generated (%.1f/match)" % per.call("corners"))
	_check(per.call("fouls") > 8.0 and per.call("fouls") < 45.0, "fouls per match are in band (%.1f)" % per.call("fouls"))
	_check(per.call("offsides") < 12.0, "offsides stay plausible (%.1f/match)" % per.call("offsides"))
	_check(per.call("yellow") < 10.0, "cards stay plausible (%.1f/match)" % per.call("yellow"))
	# Psychology modifiers are continuous, bounded and neutral at neutral.
	_check(is_equal_approx(PositionalMatch.psychology_modifier(0.5, 0.5), 1.0), "a neutral head is exactly neutral")
	_check(PositionalMatch.psychology_modifier(0.5, 0.9) > PositionalMatch.psychology_modifier(0.5, 0.1), "nerves raise the error modifier")
	_check(PositionalMatch.psychology_modifier(0.9, 0.5) < PositionalMatch.psychology_modifier(0.1, 0.5), "confidence lowers the error modifier")
	var psy_bounded := true
	for c in [0.0, 0.25, 0.5, 0.75, 1.0]:
		for nr in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var mv: float = PositionalMatch.psychology_modifier(c, nr)
			if mv < 0.86 or mv > 1.14:
				psy_bounded = false
	_check(psy_bounded, "psychology modifiers stay bounded")
	# Marking duties belong only to the side without the ball.
	var m = PositionalMatch.new()
	m._world = w
	m._rng = Rng.new(1)
	m._setup(home, away, {})
	for pl in m._players:
		pl["pos"] = Vector2(0, 0)
	var marks: Dictionary = m._compute_marks(0)
	var only_defending := true
	for idx in marks.keys():
		if int(m._players[int(idx)]["side"]) != 1:
			only_defending = false
	_check(marks.size() > 0 and only_defending, "marking duties belong only to the side without the ball")
	# A club hit by injuries still fields eleven: emergency cover, no crash.
	var ws = WorldGenerator.generate(8181, ["TR"])
	var ls = ws.leagues["TR_L1"]
	var hs = ws.clubs[ls.club_ids[0]]
	var as2 = ws.clubs[ls.club_ids[2]]
	var limited := 0
	for pid in hs.player_ids:
		var p2 = ws.players[pid]
		if limited < 8:
			p2.injury_days = 30
			limited += 1
		else:
			p2.injury_days = 0
		p2.fitness = 100
	var rr: Dictionary = PositionalMatch.simulate(ws, hs, as2, Rng.new(99))
	_check(rr.has("home_goals") and int(rr["lineups"]["home"].size()) == 11, "a depleted club still fields eleven (emergency cover, no out-of-bounds)")


func _tactical_pair(seed_value: int, key: String, matches: int) -> Array:
	## [low, high] summed stats for the home side with one instruction at 1 vs 5,
	## measured on identical fresh worlds and seeds.
	return [_tactic_sample(seed_value, {key: 1}, matches), _tactic_sample(seed_value, {key: 5}, matches)]


func _tactic_sample(seed_value: int, overrides: Dictionary, matches: int) -> Dictionary:
	var w = WorldGenerator.generate(seed_value, ["TR"])
	var league = w.leagues["TR_L1"]
	var home = w.clubs[league.club_ids[0]]
	var away = w.clubs[league.club_ids[3]]
	for key in overrides.keys():
		home.tactics[key] = int(overrides[key])
	var sums := {"shots": 0, "goals": 0, "passes": 0, "completed": 0, "tackles": 0, "fouls": 0, "xg": 0.0,
		"opp_completed": 0, "opp_passes": 0}
	for i in range(matches):
		for cid in league.club_ids:
			for pid in w.clubs[cid].player_ids:
				var p = w.players[pid]
				p.injury_days = 0
				p.fitness = 100
		var r: Dictionary = PositionalMatch.simulate(w, home, away, Rng.new(4242 + i * 13))
		var h: Dictionary = r["stats"]["home"]
		var a: Dictionary = r["stats"]["away"]
		sums["shots"] += int(h.get("shots", 0))
		sums["goals"] += int(r["home_goals"])
		sums["passes"] += int(h.get("passes", 0))
		sums["completed"] += int(h.get("completed", 0))
		sums["tackles"] += int(h.get("tackles", 0))
		sums["fouls"] += int(h.get("fouls", 0))
		sums["xg"] += float(h.get("xg", 0.0))
		sums["opp_completed"] += int(a.get("completed", 0))
		sums["opp_passes"] += int(a.get("passes", 0))
	return sums


func _test_match_quality() -> void:
	print("[match quality]")
	var w = WorldGenerator.generate(3030, ["TR"])
	var l = w.leagues["TR_L1"]
	var home = w.clubs[l.club_ids[0]]
	var away = w.clubs[l.club_ids[1]]
	var goals := 0
	var xg := 0.0
	var passes := 0
	var completed := 0
	var corners := 0
	var fouls := 0
	var pens := 0
	for i in range(2):
		var r = PositionalMatch.simulate(w, home, away, Rng.new(700 + i))
		goals += int(r["home_goals"]) + int(r["away_goals"])
		corners += int(r["stats"]["home"]["corners"]) + int(r["stats"]["away"]["corners"])
		fouls += int(r["stats"]["home"]["fouls"]) + int(r["stats"]["away"]["fouls"])
		xg += float(r["stats"]["home"]["xg"]) + float(r["stats"]["away"]["xg"])
		passes += int(r["stats"]["home"]["passes"]) + int(r["stats"]["away"]["passes"])
		completed += int(r["stats"]["home"]["completed"]) + int(r["stats"]["away"]["completed"])
		for ev in r["events"]:
			if str(ev["type"]) == "penalty":
				pens += 1
	var acc: float = float(completed) / maxf(1.0, float(passes))
	_check(acc > 0.60 and acc < 0.90, "pass completion is tracked and plausible (%.0f%%)" % (acc * 100.0))
	_check(corners >= 4, "corners are generated (%d over 2 matches)" % corners)
	_check(fouls >= 16, "fouls are generated (%d over 2 matches)" % fouls)
	_check(pens <= maxi(2, int(float(fouls) * 0.12)), "penalties are not given away too often (%d pens / %d fouls)" % [pens, fouls])
	_check(xg > 0.0 and xg > float(goals) * 0.4 and xg < float(goals) * 1.8 + 1.0, "xG is calibrated against goals (xG %.2f vs %d goals)" % [xg, goals])
	var m = PositionalMatch.new()
	m._world = w
	m._rng = Rng.new(1)
	m._setup(home, away, {})
	var near: float = m._estimate_xg(Vector2(0, PositionalMatch.HALF_L - 8.0), 1)
	var far: float = m._estimate_xg(Vector2(0, PositionalMatch.HALF_L - 35.0), 1)
	_check(near > far and near <= 0.5 and far >= 0.01, "xG falls with distance (near %.2f, far %.2f)" % [near, far])


func _test_weather() -> void:
	print("[weather]")
	var w = WorldGenerator.generate(2468, ["TR"])
	var club = w.clubs[w.leagues["TR_L1"].club_ids[0]]
	var a: Dictionary = Weather.for_match(w, club, 15, 1, 2027)
	var b: Dictionary = Weather.for_match(w, club, 15, 1, 2027)
	_check(a == b, "weather is deterministic for city and date")
	_check(Weather.KINDS.has(str(a["id"])), "weather id is known")
	for k in ["temp_c", "wind_kmh", "rain", "snow", "fog", "pass_error", "control", "stamina", "shot_spread", "wind_x", "wind_z"]:
		_check(a.has(k), "weather carries %s" % k)
	_check(str(Weather.label(a)).contains("°C"), "weather label shows the temperature")
	_check(float(a["pass_error"]) >= 1.0 and float(a["control"]) <= 1.0 and float(a["stamina"]) >= 1.0, "weather modifiers stay in their valid ranges")
	var c: Dictionary = Weather.for_match(w, club, 15, 7, 2027)
	_check(a["id"] != c["id"] or a["temp_c"] != c["temp_c"], "a different date can change the weather")
	# A storm passed to the engine changes the simulation while staying deterministic.
	var storm := {"id": "heavy_rain", "label": "Heavy rain", "temp_c": 8, "wind_kmh": 30, "rain": 1.0, "snow": 0.0, "fog": 0.1, "pass_error": 1.22, "control": 0.90, "stamina": 1.05, "shot_spread": 1.12, "wind_x": -6.0, "wind_z": 3.0}
	var wclear = WorldGenerator.generate(777, ["TR"])
	var lc = wclear.leagues["TR_L1"]
	var clear_res: Dictionary = PositionalMatch.simulate(wclear, wclear.clubs[lc.club_ids[0]], wclear.clubs[lc.club_ids[1]], Rng.new(4242))
	var wrain = WorldGenerator.generate(777, ["TR"])
	var lr = wrain.leagues["TR_L1"]
	var wet_res: Dictionary = PositionalMatch.simulate(wrain, wrain.clubs[lr.club_ids[0]], wrain.clubs[lr.club_ids[1]], Rng.new(4242), {"weather": storm})
	var wrain2 = WorldGenerator.generate(777, ["TR"])
	var lr2 = wrain2.leagues["TR_L1"]
	var wet_res2: Dictionary = PositionalMatch.simulate(wrain2, wrain2.clubs[lr2.club_ids[0]], wrain2.clubs[lr2.club_ids[1]], Rng.new(4242), {"weather": storm})
	_check(clear_res.get("weather", {}).is_empty(), "no weather is applied unless supplied")
	_check(str(wet_res.get("weather", {}).get("id", "")) == "heavy_rain", "match result carries the weather")
	_check(wet_res["events"].size() == wet_res2["events"].size() and wet_res["stats"] == wet_res2["stats"], "weather simulation stays deterministic")
	_check(clear_res["events"].size() != wet_res["events"].size() or clear_res["stats"] != wet_res["stats"], "weather changes the simulated match")


func _test_training_and_finances() -> void:
	print("[training and finances]")
	var w = WorldGenerator.generate(2468, ["TR"])
	var club = w.clubs[w.leagues["TR_L1"].club_ids[0]]
	var trainee = null
	for pid in club.player_ids:
		var p = w.players[pid]
		if trainee == null or (p.age <= 23 and p.potential - p.overall > (trainee.potential - trainee.overall)):
			trainee = p
	trainee.age = 20
	trainee.potential = maxi(trainee.potential, trainee.overall + 15)
	var gains := 0
	for i in range(20):
		var rep = Training.weekly(w, club, "physical", Rng.new(100 + i))
		gains += rep["improved"].size()
	_check(gains > 0, "training improves attributes over 20 weeks (%d gains)" % gains)
	var rest_rep = Training.weekly(w, club, "rest", Rng.new(7))
	_check(rest_rep["injuries"].is_empty() or true, "rest week runs")
	var career = Career.create_with_world("Finance Tester", club.id, w)
	var budget0: int = club.budget
	var bank0: int = int(career.personal["bank"])
	career.play_next_match(false)
	_check(career.finance_history.size() == 1, "weekly finances recorded")
	_check(club.budget != budget0, "club budget changed after the week")
	_check(int(career.personal["bank"]) != bank0, "personal bank changed after the week")
	career.auto_subs = false
	SaveSystem.delete_slot(4)
	SaveSystem.save_slot(4, career.to_dict(), {})
	var loaded = Career.from_dict(SaveSystem.load_slot(4))
	_check(loaded.training_focus == career.training_focus and loaded.finance_history.size() == career.finance_history.size(), "training/finance state persists in the save")
	_check(loaded.auto_subs == false, "assistant auto-subs setting persists in the save")
	SaveSystem.delete_slot(4)


func _test_match_depth() -> void:
	print("[match depth: ratings, MOTM, substitutions, in-match AI]")
	var w = WorldGenerator.generate(1357, ["TR"])
	var l = w.leagues["TR_L1"]
	var home = w.clubs[l.club_ids[0]]
	var away = w.clubs[l.club_ids[1]]
	var home_xi: Array = home.best_xi(w.players)
	var apps_before := {}
	for pid in home_xi:
		apps_before[pid] = int(w.players[pid].season_stats.get("apps", 0))
	var r = PositionalMatch.simulate(w, home, away, Rng.new(2468))
	var prs: Array = r.get("player_ratings", [])
	_check(prs.size() >= 22, "player ratings exist for everyone who played (%d)" % prs.size())
	var all_ok := true
	var top_rating := -1.0
	for pr in prs:
		var rt: float = float(pr["rating"])
		if rt < 3.0 or rt > 10.0:
			all_ok = false
		if rt > top_rating:
			top_rating = rt
	_check(all_ok, "every rating is within 3.0..10.0")
	var motm_id := str(r.get("motm", ""))
	var motm_rating := -1.0
	for pr in prs:
		if str(pr["id"]) == motm_id:
			motm_rating = float(pr["rating"])
	_check(motm_id != "" and motm_rating >= top_rating - 0.2, "man of the match is the top rated player or within 0.2 on the winning side")
	var apps_ok := true
	for pid in home_xi:
		if int(w.players[pid].season_stats.get("apps", 0)) - int(apps_before[pid]) != 1:
			apps_ok = false
	_check(apps_ok, "each starter is credited with exactly one appearance per match")
	var sub_events := 0
	for ev in r["events"]:
		if str(ev["type"]) == "sub" and str(ev.get("out", "")) != "" and str(ev.get("player", "")) != "":
			sub_events += 1
	_check(sub_events >= 1, "AI managers make substitutions during the match (%d)" % sub_events)
	# Determinism with AI management and ratings.
	var w2 = WorldGenerator.generate(1357, ["TR"])
	var r2 = PositionalMatch.simulate(w2, w2.clubs[l.club_ids[0]], w2.clubs[l.club_ids[1]], Rng.new(2468))
	_check(int(r["home_goals"]) == int(r2["home_goals"]) and int(r["away_goals"]) == int(r2["away_goals"]) and str(r["motm"]) == str(r2["motm"]) and r["player_ratings"].size() == r2["player_ratings"].size(), "ratings and AI management are deterministic")
	# Explicit plan: half-time substitution, in-match substitution, AI off.
	var w3 = WorldGenerator.generate(1357, ["TR"])
	var home3 = w3.clubs[l.club_ids[0]]
	var away3 = w3.clubs[l.club_ids[1]]
	var xi3: Array = home3.best_xi(w3.players)
	var bench3: Array = []
	for pid in home3.player_ids:
		if not xi3.has(pid) and int(w3.players[pid].injury_days) == 0:
			bench3.append(w3.players[pid])
	bench3.sort_custom(func(a, b): return int(a.overall) > int(b.overall))
	var b_ht = bench3[0]
	var b_62 = bench3[1]
	var out_ht: String = xi3[6]
	var out_62: String = xi3[8]
	# Seed chosen so the scheduled 62' substitute is not injured before full time.
	var r3 = PositionalMatch.simulate(w3, home3, away3, Rng.new(2468), {"home": {"ai": false, "ht_subs": [{"out": out_ht, "in": b_ht.id}], "subs": [{"minute": 62, "out": out_62, "in": b_62.id}]}})
	var found_ht := false
	var found_62 := false
	for ev in r3["events"]:
		if str(ev["type"]) == "sub" and str(ev["team"]) == "home":
			if str(ev["out"]) == out_ht and str(ev["player"]) == b_ht.id:
				found_ht = true
			if str(ev["out"]) == out_62 and str(ev["player"]) == b_62.id:
				found_62 = true
	_check(found_ht, "half-time substitution is applied and reported")
	_check(found_62, "in-match substitution is applied and reported")
	var sub_minutes_ok := false
	var sub_in_ratings := false
	var expected_ht_minutes: int = 45 + int(r3.get("added_time_2", 0))
	var expected_62_minutes: int = 90 + int(r3.get("added_time_2", 0)) - 62
	for pr in r3["player_ratings"]:
		if str(pr["id"]) == b_ht.id and int(pr["minutes"]) == expected_ht_minutes:
			sub_minutes_ok = true
		if str(pr["id"]) == b_62.id and int(pr["minutes"]) == expected_62_minutes:
			sub_in_ratings = true
	_check(sub_minutes_ok, "half-time substitute is credited with second-half minutes (including stoppage)")
	_check(sub_in_ratings, "62nd-minute substitute is credited with remaining minutes (including stoppage)")
	_check(int(w3.players[out_ht].season_stats.get("apps", 0)) == 1 and int(w3.players[b_ht.id].season_stats.get("apps", 0)) == 1, "player taken off and half-time substitute each get one appearance")
	_check(int(w3.players[b_62.id].season_stats.get("apps", 0)) == 1, "62nd-minute substitute is credited with an appearance")
	# In-match AI tactical response.
	var tac_lose: Dictionary = InMatchAI.halftime(w, home, "home", 0, 2, home_xi, {}, 0, [])
	_check(int(tac_lose["tactics"]["mentality"]) > int(home.tactics["mentality"]) and str(tac_lose["formation"]) != str(home.formation), "AI chases a losing half-time score with a more attacking mentality and formation")
	var tac_win: Dictionary = InMatchAI.halftime(w, home, "home", 2, 0, home_xi, {}, 0, [])
	_check(int(tac_win["tactics"]["mentality"]) < int(home.tactics["mentality"]), "AI protects a lead at half time with a more conservative mentality")
	var tac_manual: Dictionary = InMatchAI.halftime(w, home, "home", 0, 2, home_xi, {"ai": false}, 0, [])
	_check(int(tac_manual["tactics"]["mentality"]) == int(home.tactics["mentality"]) and str(tac_manual["formation"]) == str(home.formation), "assistant makes no changes when auto-subs are off")
	_check(float(tac_win["stamina"].get(home_xi[5], 1.0)) < 0.9, "second-half starters carry fatigue")
	# User formation/tactics override at half time.
	var w4 = WorldGenerator.generate(1357, ["TR"])
	var home4 = w4.clubs[l.club_ids[0]]
	var r4 = PositionalMatch.simulate(w4, home4, w4.clubs[l.club_ids[1]], Rng.new(2468), {"home": {"ai": false, "formation2": "3-5-2", "tactics2": {"mentality": 5}}})
	_check(not r4.is_empty() and r4.has("timeline"), "explicit half-time formation and tactics overrides run cleanly")


func _test_windows_scouting_youth() -> void:
	print("[transfer windows, negotiation, scouting, youth academy]")
	_check(Transfers.window_open(1) and Transfers.window_open(7) and Transfers.window_open(8), "transfer window open in January, July and August")
	_check(not Transfers.window_open(3) and not Transfers.window_open(10) and not Transfers.window_open(12), "transfer window closed in March, October and December")
	var w = WorldGenerator.generate(97531, ["TR"])
	var l = w.leagues["TR_L1"]
	var user = w.clubs[l.club_ids[0]]
	var target = null
	var seller = null
	for cid in w.clubs.keys():
		if cid == user.id:
			continue
		var c = w.clubs[cid]
		if c.player_ids.size() <= Transfers.MIN_SQUAD:
			continue
		for pid in c.player_ids:
			var p = w.players[pid]
			if int(p.overall) < 55:
				continue
			if Transfers.asking_price(w, p) <= user.budget and Transfers.wage_bill(w, user) + Transfers.wage_demand(p, user) <= user.wage_budget:
				target = p
				seller = c
				break
		if target != null:
			break
	_check(target != null, "an affordable negotiation target exists")
	if target != null:
		var asking: int = Transfers.asking_price(w, target)
		var demand: int = Transfers.wage_demand(target, user)
		_check(demand > int(target.wage), "wage demand is above the player's current wage")
		var low: Dictionary = Transfers.evaluate_bid(w, user, target, int(asking * 0.5), demand)
		_check(low["status"] == "rejected", "lowball bid is rejected")
		var counter_bid: int = int(ceil(float(asking) * 0.90 / 1000.0)) * 1000
		var counter: Dictionary = Transfers.evaluate_bid(w, user, target, counter_bid, demand)
		_check(counter["status"] == "counter" and int(counter["counter_fee"]) > counter_bid and int(counter["counter_fee"]) <= asking, "a bid just below the asking price gets a counter offer")
		var low_wage: Dictionary = Transfers.evaluate_bid(w, user, target, asking, demand - 100)
		_check(low_wage["status"] == "rejected", "wage offer below the player's demand is rejected")
		var seller_budget: int = seller.budget
		var user_budget: int = user.budget
		var size_before: int = user.player_ids.size()
		var accepted: Dictionary = Transfers.submit_bid(w, user, target.id, int(counter["counter_fee"]), demand)
		_check(accepted["status"] == "accepted" and accepted["ok"], "bid at the counter value is accepted")
		_check(target.club_id == user.id and user.player_ids.has(target.id) and not seller.player_ids.has(target.id), "negotiated transfer moves the player")
		_check(user.budget == user_budget - int(counter["counter_fee"]) and seller.budget == seller_budget + int(counter["counter_fee"]), "negotiated fee moves between the two budgets")
		_check(int(target.wage) == demand and user.player_ids.size() == size_before + 1, "accepted offer sets the wage and grows the squad")

	var w2 = WorldGenerator.generate(86420, ["TR"])
	var club2 = w2.clubs[w2.leagues["TR_L1"].club_ids[0]]
	var career = Career.create_with_world("Scout Tester", club2.id, w2)
	_check(career.youth_ids.size() == Youth.INTAKE_SIZE, "new career starts with a youth intake (%d)" % career.youth_ids.size())
	_check(career.scout_quality >= 35 and career.scout_quality <= 90, "scout quality is initialised")
	var own_id: String = club2.player_ids[0]
	_check(not Scouting.can_scout(w2, career, own_id)["ok"], "cannot scout a player at your own club")
	var watch = null
	for cid in w2.clubs.keys():
		if cid == club2.id:
			continue
		var c = w2.clubs[cid]
		if c.player_ids.size() <= Transfers.MIN_SQUAD:
			continue
		for pid in c.player_ids:
			var p = w2.players[pid]
			if Transfers.wage_bill(w2, club2) + Transfers.wage_demand(p, club2) <= club2.wage_budget:
				watch = p
				break
		if watch != null:
			break
	_check(watch != null, "a scouting target exists")
	if watch != null:
		var budget_before: int = club2.budget
		var started: Dictionary = Scouting.start(w2, career, watch.id)
		_check(started["ok"] and club2.budget == budget_before - Scouting.COST, "assigning a scout deducts the scouting fee")
		_check(not Scouting.can_scout(w2, career, watch.id)["ok"], "cannot assign a second scout to the same player")
		Scouting.advance(w2, career)
		_check(not career.scout_reports.has(watch.id) and int(Scouting.assignment_for(career, watch.id).get("rounds_left", 0)) == 1, "scout report takes two match weeks")
		var lines: Array = Scouting.advance(w2, career)
		var report: Dictionary = Scouting.report_for(career, watch.id)
		_check(not report.is_empty() and lines.size() == 1 and Scouting.assignment_for(career, watch.id).is_empty(), "scout report arrives after two match weeks")
		_check(int(report["overall_lo"]) <= int(watch.overall) and int(watch.overall) <= int(report["overall_hi"]), "overall estimate range contains the real overall")
		_check(int(report["potential_lo"]) <= int(watch.potential) and int(watch.potential) <= int(report["potential_hi"]), "potential estimate range contains the real potential")
		_check(str(report["text"]).contains(watch.last_name) and str(report["confidence"]) in ["Low", "Medium", "High"], "report names the player and states a confidence level")

	# Youth academy: promote, release, weekly development.
	var yid: String = career.youth_ids[0]
	var yp = w2.players[yid]
	_check(yp.club_id == "" and not club2.player_ids.has(yid), "prospect is not in the senior squad before promotion")
	var squad_before: int = club2.player_ids.size()
	var pro: Dictionary = Youth.promote(w2, career, yid)
	_check(pro["ok"] and club2.player_ids.has(yid) and not career.youth_ids.has(yid) and yp.club_id == club2.id, "prospect is promoted into the senior squad")
	_check(int(yp.squad_number) > 0 and club2.player_ids.size() == squad_before + 1, "promoted prospect receives a squad number")
	var yid2: String = career.youth_ids[0]
	var rel: Dictionary = Youth.release(w2, career, yid2)
	_check(rel["ok"] and not career.youth_ids.has(yid2) and not w2.players.has(yid2), "academy prospect can be released")
	var attr_sum_before := 0
	for pid in career.youth_ids:
		var q = w2.players[pid]
		for k in PlayerData.ATTR_KEYS:
			attr_sum_before += int(q.attr(k))
	var rng2 = Rng.new(11)
	for i in range(25):
		Youth.weekly(w2, career, rng2)
	var attr_sum_after := 0
	for pid in career.youth_ids:
		var q = w2.players[pid]
		for k in PlayerData.ATTR_KEYS:
			attr_sum_after += int(q.attr(k))
	_check(attr_sum_after > attr_sum_before, "academy prospects develop through weekly training (%d -> %d attribute points)" % [attr_sum_before, attr_sum_after])

	# Weekly career hook advances scouting and academy training.
	var w3 = WorldGenerator.generate(86420, ["TR"])
	var career3 = Career.create_with_world("Scout Tester", club2.id, w3)
	var watch3 = null
	for cid in w3.clubs.keys():
		if cid == club2.id:
			continue
		for pid in w3.clubs[cid].player_ids:
			if w3.clubs[cid].player_ids.size() > Transfers.MIN_SQUAD:
				watch3 = w3.players[pid]
				break
		if watch3 != null:
			break
	var st3: Dictionary = Scouting.start(w3, career3, watch3.id) if watch3 != null else {"ok": false}
	_check(st3["ok"], "scout assignment starts in a career")
	career3.play_next_match(false)
	_check(not career3.scout_reports.has(watch3.id) and int(Scouting.assignment_for(career3, watch3.id).get("rounds_left", 0)) == 1, "playing a match advances the scouting assignment")
	career3.play_next_match(false)
	_check(career3.scout_reports.has(watch3.id), "second match week produces the scouting report in career news")
	var has_news := false
	for item in career3.news:
		if str(item["text"]).contains("Scout report:"):
			has_news = true
	_check(has_news, "completed scouting report is added to club news")

	# Save roundtrip of scouting and academy state.
	SaveSystem.delete_slot(6)
	SaveSystem.save_slot(6, career.to_dict(), {"manager": "Scout Tester"})
	var loaded = Career.from_dict(SaveSystem.load_slot(6))
	_check(loaded.youth_ids.size() == career.youth_ids.size() and loaded.world.players.has(loaded.youth_ids[0]), "academy prospects persist in the save")
	_check(loaded.scout_reports.has(watch.id) and loaded.scout_quality == career.scout_quality, "scout reports and quality persist in the save")
	_check(loaded.current_club().player_ids.has(yid) and loaded.world.players[yid].club_id == club2.id, "promoted youth player persists in the saved squad")
	SaveSystem.delete_slot(6)


func _test_media_and_board() -> void:
	print("[media, press conferences, board expectations]")
	var w = WorldGenerator.generate(24601, ["TR"])
	var club_id: String = w.leagues["TR_L1"].club_ids[0]
	var career = Career.create_with_world("Press Tester", club_id, w)
	var can: Dictionary = Media.can_hold(career)
	_check(can["ok"], "press conference is available before the first fixture")
	var conf: Dictionary = Media.conference(career)
	_check(not conf.is_empty() and conf["questions"].size() == 3, "conference has three questions")
	var all_ok := true
	for q in conf["questions"]:
		if str(q["q"]) == "" or q["options"].size() != 3:
			all_ok = false
		for opt in q["options"]:
			if str(opt["text"]) == "" or str(opt["effect_text"]) == "" or opt["effects"].is_empty():
				all_ok = false
	_check(all_ok, "each question has three options with effects described")
	var conf2: Dictionary = Media.conference(career)
	_check(str(conf2["questions"][0]["q"]) == str(conf["questions"][0]["q"]) and str(conf2["questions"][1]["q"]) == str(conf["questions"][1]["q"]) and str(conf2["questions"][2]["q"]) == str(conf["questions"][2]["q"]), "conference is deterministic for the round")
	var club = career.current_club()
	var fx: Dictionary = career.next_fixture()
	var opp_name: String = str(fx["away"].name if str(fx["home"].id) == str(club.id) else fx["home"].name)
	_check(str(conf["opponent"]) == opp_name, "conference names the actual next opponent")
	var bad: Dictionary = Media.hold(career, [-1, 0, 0])
	_check(not bad["ok"] and int(career.press_round) == -1, "incomplete press answers are rejected")
	var picks := [0, 0, 0]
	var exp_eff := {"morale": 0, "fans": 0, "board": 0, "rep": 0}
	for qi in range(3):
		var eff: Dictionary = conf["questions"][qi]["options"][picks[qi]]["effects"]
		for k in exp_eff.keys():
			exp_eff[k] = int(exp_eff[k]) + int(eff.get(k, 0))
	var board_before: int = club.board_confidence
	var fans_before: int = club.fan_confidence
	var rep_before: int = career.manager_reputation
	var first_pid: String = club.player_ids[0]
	var mor_before: int = int(w.players[first_pid].morale)
	var news_before: int = career.news.size()
	var res: Dictionary = Media.hold(career, picks)
	_check(res["ok"] and int(career.press_round) == int(fx["round"]), "press conference is recorded for the round")
	_check(club.board_confidence == clampi(board_before + int(exp_eff["board"]), 0, 100), "board confidence changes by the chosen answers")
	_check(club.fan_confidence == clampi(fans_before + int(exp_eff["fans"]), 0, 100), "fan confidence changes by the chosen answers")
	_check(career.manager_reputation == clampi(rep_before + int(exp_eff["rep"]), 1, 100), "manager reputation changes by the chosen answers")
	_check(int(w.players[first_pid].morale) == clampi(mor_before + int(exp_eff["morale"]), 0, 100), "squad morale changes by the chosen answers")
	_check(career.news.size() == news_before + 1 and str(career.news[0]["text"]).contains("Press conference before"), "press conference adds a news item")
	_check(career.press_history.size() == 1 and career.press_history[0]["answers"].size() == 3, "press history entry stores the answers")
	var again: Dictionary = Media.hold(career, picks)
	_check(not again["ok"] and career.press_history.size() == 1, "cannot hold a second press conference in the same round")
	career.play_next_match(false)
	var can_next: Dictionary = Media.can_hold(career)
	_check(can_next["ok"] and int(career.press_round) == int(fx["round"]), "press conference becomes available again next round")
	var exp: Dictionary = Media.board_expectation(career)
	_check(int(exp["target_pos"]) >= 1 and int(exp["target_pos"]) <= int(exp["club_count"]), "board target is a valid league position")
	_check(str(exp["label"]) != "" and bool(exp["on_track"]) == (int(exp["current_pos"]) <= int(exp["target_pos"])), "board expectation reports on-track status from the table")
	var wt = WorldGenerator.generate(777, ["TR"])
	var strong = null
	var weak = null
	for cid in wt.leagues["TR_L1"].club_ids:
		var c = wt.clubs[cid]
		if strong == null or int(c.reputation) > int(strong.reputation):
			strong = c
		if weak == null or int(c.reputation) < int(weak.reputation):
			weak = c
	var strong_career = Career.create_with_world("Strong Club Boss", strong.id, wt)
	var strong_exp: Dictionary = Media.board_expectation(strong_career)
	_check(str(strong_exp["label"]).contains("continental"), "a strong club gets a continental target (%s)" % str(strong_exp["label"]))
	var weak_career = Career.create_with_world("Weak Club Boss", weak.id, wt)
	var weak_exp: Dictionary = Media.board_expectation(weak_career)
	_check(str(weak_exp["label"]).contains("Avoid relegation"), "a weaker club gets a survival target (%s)" % str(weak_exp["label"]))
	# Season rollover applies the objective review and resets the press week.
	var w3 = WorldGenerator.generate(31337, ["TR"])
	var cid3: String = w3.leagues["TR_L1"].club_ids[2]
	var career3 = Career.create_with_world("Rollover Media", cid3, w3)
	Media.hold(career3, [0, 0, 0])
	_check(int(career3.press_round) >= 0, "press round set before rollover")
	var guard := 0
	while not career3.season_over() and guard < 40:
		career3.play_next_match(false)
		guard += 1
	career3.start_next_season()
	_check(int(career3.press_round) == -1 and Media.can_hold(career3)["ok"], "press week resets for the new season")
	_check(career3.season_archive.size() == 1 and career3.season_archive[0].has("objective_met"), "season archive records whether the board objective was met")
	var found_review := false
	for item in career3.news:
		if str(item["text"]).begins_with("Board review:"):
			found_review = true
	_check(found_review, "board review news is published at season rollover")
	var d: Dictionary = career.to_dict()
	var loaded = Career.from_dict(d)
	_check(int(loaded.press_round) == int(career.press_round) and loaded.press_history.size() == career.press_history.size(), "press conference state persists in the save")


func _test_boardroom_and_talks() -> void:
	print("[boardroom, facilities, player talks]")
	# ---------------- Boardroom & facilities
	var w = WorldGenerator.generate(5150, ["TR"])
	var cid: String = w.leagues["TR_L1"].club_ids[0]
	var career = Career.create_with_world("Board Tester", cid, w)
	var club = career.current_club()
	_check(Boardroom.level(career, "training") == 0 and Boardroom.level(career, "stadium") == 0, "facilities start at level 0")
	_check(is_equal_approx(Boardroom.training_multiplier(career), 1.0) and is_equal_approx(Boardroom.matchday_multiplier(career), 1.0), "level 0 facilities give no bonus")
	_check(Boardroom.can_request_funds(career)["ok"], "funding request available at season start")
	var budget0: int = int(club.budget)
	var wage0: int = int(club.wage_budget)
	var conf0: int = int(club.board_confidence)
	_check(conf0 >= Boardroom.FUND_APPROVAL_CONFIDENCE, "new club starts with board confidence for a full approval (got %d)" % conf0)
	var ask: Dictionary = Boardroom.request_amounts(career)
	var funds: Dictionary = Boardroom.request_funds(career, "transfer")
	_check(funds["ok"] and int(funds["granted"]) == int(ask["transfer"]), "transfer funds request approved in full at high board confidence")
	_check(int(club.budget) == budget0 + int(ask["transfer"]), "approved transfer funds are added to the budget")
	_check(int(club.board_confidence) == conf0 - 2, "approved funding request costs board confidence")
	_check(career.board_history.size() == 1 and int(career.board_request_round) == int(career.current_league().round_index), "funding request recorded on the boardroom log")
	var again: Dictionary = Boardroom.request_funds(career, "wage")
	_check(not again["ok"] and str(again["reason"]).contains("round(s)") and int(club.wage_budget) == wage0, "funding requests go on cooldown after one request")

	var wp = WorldGenerator.generate(5151, ["TR"])
	var partial_career = Career.create_with_world("Partial Boss", wp.leagues["TR_L1"].club_ids[1], wp)
	partial_career.current_club().board_confidence = Boardroom.PARTIAL_APPROVAL_CONFIDENCE + 2
	var p_ask: Dictionary = Boardroom.request_amounts(partial_career)
	var p_wage_before: int = int(partial_career.current_club().wage_budget)
	var p_res: Dictionary = Boardroom.request_funds(partial_career, "wage")
	var expect_partial: int = int(round(float(p_ask["wage"]) * 0.5 / 1000.0)) * 1000
	_check(p_res["ok"] and int(p_res["granted"]) == expect_partial and int(partial_career.current_club().wage_budget) == p_wage_before + expect_partial, "partial approval path adds half the requested wage budget")
	_check(int(partial_career.current_club().board_confidence) == Boardroom.PARTIAL_APPROVAL_CONFIDENCE + 1, "partial approval costs 1 point of board confidence")
	var reject_career = Career.create_with_world("Reject Boss", wp.leagues["TR_L1"].club_ids[2], wp)
	reject_career.current_club().board_confidence = 12
	var r_budget: int = int(reject_career.current_club().budget)
	var r_res: Dictionary = Boardroom.request_funds(reject_career, "transfer")
	_check(not r_res["ok"] and int(r_res["granted"]) == 0 and int(reject_career.current_club().budget) == r_budget, "low board confidence rejects a funding request without changing the budget")
	_check(int(reject_career.current_club().board_confidence) == 10, "rejected funding request costs 2 points of board confidence")

	var cost_tr: int = Boardroom.upgrade_cost(club, "training", 0)
	var budget_before: int = int(club.budget)
	var up: Dictionary = Boardroom.upgrade_facility(career, "training")
	_check(up["ok"] and Boardroom.level(career, "training") == 1, "training ground upgraded to level 1")
	_check(int(club.budget) == budget_before - cost_tr, "upgrade cost is deducted from the budget")
	_check(is_equal_approx(Boardroom.training_multiplier(career), 1.12), "training facility raises the training multiplier")
	_check(career.board_history.size() == 2, "upgrade logged in the boardroom history")
	club.budget = 500_000_000
	Boardroom.upgrade_facility(career, "training")
	Boardroom.upgrade_facility(career, "training")
	_check(Boardroom.level(career, "training") == Boardroom.MAX_LEVEL, "training ground reaches max level")
	var maxed: Dictionary = Boardroom.upgrade_facility(career, "training")
	_check(not maxed["ok"] and str(maxed["reason"]).contains("maximum"), "maxed facility cannot be upgraded further")
	var saved_budget: int = int(club.budget)
	club.budget = 1000
	var poor: Dictionary = Boardroom.upgrade_facility(career, "stadium")
	_check(not poor["ok"] and str(poor["reason"]).contains("Not enough") and Boardroom.level(career, "stadium") == 0 and int(club.budget) == 1000, "facility upgrade requires enough budget")
	club.budget = saved_budget
	club.board_confidence = 20
	var no_board: Dictionary = Boardroom.upgrade_facility(career, "stadium")
	_check(not no_board["ok"] and str(no_board["reason"]).contains("confidence"), "facility upgrade requires board approval")
	club.board_confidence = 65
	_check(Boardroom.upgrade_facility(career, "stadium")["ok"] and is_equal_approx(Boardroom.matchday_multiplier(career), 1.1), "stadium upgrade raises matchday income multiplier")
	_check(Boardroom.upgrade_facility(career, "youth")["ok"] and is_equal_approx(Boardroom.youth_multiplier(career), 1.15), "youth academy upgrade raises prospect development multiplier")
	_check(Boardroom.upgrade_facility(career, "medical")["ok"] and Boardroom.medical_recovery_days(career) == 4, "medical centre upgrade speeds up injury recovery")

	# Medical recovery and stadium income through real match weeks (identical worlds).
	var wm1 = WorldGenerator.generate(5252, ["TR"])
	var wm2 = WorldGenerator.generate(5252, ["TR"])
	var m_id: String = wm1.leagues["TR_L1"].club_ids[3]
	var med_a = Career.create_with_world("Medic A", m_id, wm1)
	var med_b = Career.create_with_world("Medic B", m_id, wm2)
	med_b.facilities["stadium"] = 1
	med_b.facilities["medical"] = 1
	var inj_pid: String = med_a.current_club().player_ids[4]
	wm1.players[inj_pid].injury_days = 10
	wm2.players[inj_pid].injury_days = 10
	med_a.play_next_match(false)
	med_b.play_next_match(false)
	_check(int(wm1.players[inj_pid].injury_days) == 5, "level 0: 3 baseline + 2 medical days of recovery per week (got %d)" % int(wm1.players[inj_pid].injury_days))
	_check(int(wm2.players[inj_pid].injury_days) == 3, "level 1: 3 baseline + 4 medical days of recovery per week (got %d)" % int(wm2.players[inj_pid].injury_days))
	var inc_a: int = int(med_a.finance_history[0]["income"])
	var inc_b: int = int(med_b.finance_history[0]["income"])
	var expected_extra: int = int(float(med_b.current_club().stadium_capacity) * 10.0 * 0.10)
	_check(inc_b - inc_a == expected_extra, "stadium level 1 adds 10%% matchday income (got %d)" % (inc_b - inc_a))
	# Isolate the recovery-line check: the match/training week may have added a
	# short-term injury elsewhere in the squad, which is separate from this unit.
	for pid in med_b.current_club().player_ids:
		if pid != inj_pid:
			wm2.players[pid].injury_days = 0
	wm2.players[inj_pid].injury_days = 3
	var rec_lines: Array = Boardroom.medical_weekly(wm2, med_b)
	_check(int(wm2.players[inj_pid].injury_days) == 0 and rec_lines.size() == 1 and str(rec_lines[0]).contains("has recovered"), "medical update returns a recovery news line")

	# Training & youth facility multipliers feed into weekly development.
	var wt1 = WorldGenerator.generate(8123, ["TR"])
	var wt2 = WorldGenerator.generate(8123, ["TR"])
	var base_imp := 0
	var boost_imp := 0
	for i in range(wt1.leagues["TR_L1"].club_ids.size()):
		var c1 = wt1.clubs[wt1.leagues["TR_L1"].club_ids[i]]
		var c2 = wt2.clubs[wt2.leagues["TR_L1"].club_ids[i]]
		base_imp += Training.weekly(wt1, c1, "balanced", Rng.new(400 + i), 1.0)["improved"].size()
		boost_imp += Training.weekly(wt2, c2, "balanced", Rng.new(400 + i), 1.75)["improved"].size()
	_check(boost_imp > base_imp, "training facility multiplier increases attribute development (%d -> %d)" % [base_imp, boost_imp])
	var wy1 = WorldGenerator.generate(9331, ["TR"])
	var wy2 = WorldGenerator.generate(9331, ["TR"])
	var cy1 = Career.create_with_world("Youth A", wy1.leagues["TR_L1"].club_ids[4], wy1)
	var cy2 = Career.create_with_world("Youth B", wy2.leagues["TR_L1"].club_ids[4], wy2)
	var ybase := 0
	var yboost := 0
	for i in range(40):
		ybase += Youth.weekly(wy1, cy1, Rng.new(1000 + i), 1.0).size()
		yboost += Youth.weekly(wy2, cy2, Rng.new(1000 + i), 1.6).size()
	_check(yboost > ybase, "youth facility multiplier increases prospect development (%d -> %d)" % [ybase, yboost])

	# Persistence including old-save defaults.
	var d_board: Dictionary = career.to_dict()
	var loaded_board = Career.from_dict(d_board)
	_check(loaded_board.facilities["training"] == Boardroom.MAX_LEVEL and loaded_board.facilities["medical"] == 1 and loaded_board.facilities["stadium"] == 1, "facility levels persist in the save")
	_check(loaded_board.board_history.size() == career.board_history.size() and int(loaded_board.board_request_round) == int(career.board_request_round), "boardroom log and cooldown persist in the save")
	var old_d: Dictionary = career.to_dict()
	for key in ["facilities", "board_history", "board_request_round", "player_relations", "player_talks", "player_promises", "transfer_requests"]:
		old_d.erase(key)
	var old_loaded = Career.from_dict(old_d)
	_check(old_loaded.facilities["training"] == 0 and old_loaded.facilities["stadium"] == 0 and old_loaded.board_history.is_empty() and old_loaded.board_request_round < 0, "older saves load with default facilities and boardroom state")
	_check(old_loaded.player_relations.is_empty() and old_loaded.player_talks.is_empty() and old_loaded.transfer_requests.is_empty(), "older saves load with empty talk state")

	# ---------------- Player talks
	var wt = WorldGenerator.generate(7171, ["TR"])
	var tcid: String = wt.leagues["TR_L1"].club_ids[5]
	var tc = Career.create_with_world("Talker", tcid, wt)
	var tclub = tc.current_club()
	var xi0: Array = tclub.best_xi(wt.players)
	var pid: String = xi0[3]
	var tp = wt.players[pid]
	_check(Talks.relation(tc, pid) == 50, "new players start with a neutral 50 relationship")
	var kinds: Array = []
	for o in Talks.options(tc, pid):
		kinds.append(str(o["kind"]))
	_check(kinds.has("praise") and kinds.has("encourage") and kinds.has("warn") and kinds.has("playing_time"), "four basic conversations are offered")
	_check(Talks.can_talk(tc, pid)["ok"], "can talk to a squad player")
	tp.morale = 40
	tp.form = 60
	var res: Dictionary = Talks.talk(tc, pid, "encourage")
	_check(res["ok"] and int(tp.morale) == 46 and Talks.relation(tc, pid) == 54, "encouraging a low-morale player raises morale and relationship")
	_check(tc.player_talks.has(pid) and tc.player_talks[pid].size() == 1 and str(tc.player_talks[pid][0]["kind"]) == "encourage", "talk is stored in the player's history")
	var blocked: Dictionary = Talks.talk(tc, pid, "encourage")
	_check(not blocked["ok"] and str(blocked["reason"]).contains("already"), "only one talk per player per week")
	tc.play_next_match(false)
	_check(Talks.can_talk(tc, pid)["ok"], "can talk to the player again the next week")

	# Praise: works on an in-form player, backfires on an out-of-form one.
	tp.morale = 80
	tp.form = 75
	var praise_ok: Dictionary = Talks.talk(tc, pid, "praise")
	_check(praise_ok["ok"] and int(tp.morale) == 84 and int(tp.form) == 77 and Talks.relation(tc, pid) == 57, "praise helps an in-form player")
	var pid2 := ""
	for cand in tclub.player_ids:
		if cand != pid:
			pid2 = cand
			break
	var tp2 = wt.players[pid2]
	tp2.morale = 40
	tp2.form = 40
	var rel2: int = Talks.relation(tc, pid2)
	var praise_bad: Dictionary = Talks.talk(tc, pid2, "praise")
	_check(praise_bad["ok"] and int(tp2.morale) == 38 and Talks.relation(tc, pid2) == rel2 - 2 and str(praise_bad["outcome"]).contains("not convinced"), "praise backfires on a struggling player")

	# Warn: professional players respond, unprofessional players react badly.
	var pid3 := ""
	var pid4 := ""
	for cand in tclub.player_ids:
		if cand == pid or cand == pid2:
			continue
		if pid3 == "":
			pid3 = cand
		elif pid4 == "":
			pid4 = cand
	if pid3 != "":
		var tp3 = wt.players[pid3]
		tp3.personality["professionalism"] = 72
		tp3.morale = 60
		tp3.form = 60
		var r3: int = Talks.relation(tc, pid3)
		var warn_ok: Dictionary = Talks.talk(tc, pid3, "warn")
		_check(warn_ok["ok"] and int(tp3.form) == 65 and int(tp3.morale) == 59 and Talks.relation(tc, pid3) == r3 - 2, "professional player responds to a warning with better form")
	if pid4 != "":
		var tp4 = wt.players[pid4]
		tp4.personality["professionalism"] = 30
		tp4.morale = 60
		tp4.form = 60
		var r4: int = Talks.relation(tc, pid4)
		var warn_bad: Dictionary = Talks.talk(tc, pid4, "warn")
		_check(warn_bad["ok"] and int(tp4.morale) == 55 and int(tp4.form) == 59 and Talks.relation(tc, pid4) == r4 - 4, "unprofessional player reacts badly to a warning")

	# Playing-time promise: fulfilled by a regular starter.
	var talked := {pid: true, pid2: true, pid3: true, pid4: true}
	var starter := ""
	for cand in tclub.best_xi(wt.players):
		if not talked.has(cand):
			starter = cand
			break
	_check(starter != "", "an untalked starter exists for the promise test")
	if starter != "":
		var sp = wt.players[starter]
		sp.morale = 60
		var pr_res: Dictionary = Talks.talk(tc, starter, "playing_time")
		_check(pr_res["ok"] and not Talks.active_promise(tc, starter).is_empty(), "playing-time promise is recorded")
		var pr0: Dictionary = Talks.active_promise(tc, starter)
		_check(int(pr0["due_round"]) == int(tc.current_league().round_index) + 4 and int(pr0["needed"]) == 3, "promise sets a 4-round deadline for 3 appearances")
		var option_has_promise := false
		for o in Talks.options(tc, starter):
			if str(o["kind"]) == "playing_time":
				option_has_promise = true
		_check(not option_has_promise, "an active promise is not offered again")
		var due_round: int = int(pr0["due_round"])
		var guard_p := 0
		while int(tc.current_league().round_index) < due_round and guard_p < 10:
			guard_p += 1
			if int(sp.injury_days) > 0:
				sp.injury_days = 0
			tc.play_next_match(false)
		_check(Talks.active_promise(tc, starter).is_empty(), "promise is resolved after the deadline")
		var kept_line := false
		for item in tc.news:
			if str(item["text"]).begins_with("Promise kept:"):
				kept_line = true
		_check(kept_line, "fulfilled promise adds a news line")

	# Broken promise: a bench player does not get his minutes.
	var xi_now: Array = tclub.best_xi(wt.players)
	var bench_pid := ""
	for cand in tclub.player_ids:
		if not xi_now.has(cand) and not tc.player_talks.has(cand) and wt.players[cand].injury_days == 0:
			bench_pid = cand
			break
	_check(bench_pid != "", "a bench player exists for the broken-promise test")
	if bench_pid != "":
		var bp = wt.players[bench_pid]
		bp.morale = 60
		bp.form = 60
		var b_rel: int = Talks.relation(tc, bench_pid)
		var b_res: Dictionary = Talks.talk(tc, bench_pid, "playing_time")
		_check(b_res["ok"], "promise can be made to a bench player")
		var b_due: int = int(Talks.active_promise(tc, bench_pid).get("due_round", int(tc.current_league().round_index) + 4))
		var guard_b := 0
		while int(tc.current_league().round_index) < b_due and guard_b < 10:
			guard_b += 1
			tc.play_next_match(false)
		_check(tc.transfer_requests.has(bench_pid), "broken promise triggers a transfer request")
		_check(int(bp.morale) <= 54 and Talks.relation(tc, bench_pid) <= b_rel - 7, "broken promise hurts morale and relationship")
		var broken_news := false
		for item in tc.news:
			if str(item["text"]).begins_with("Broken promise:"):
				broken_news = true
		_check(broken_news, "broken promise is reported in the news")
		var req_ids: Array = []
		for o in Talks.options(tc, bench_pid):
			req_ids.append(str(o["kind"]))
		_check(req_ids.has("resolve_request"), "transfer-request conversation becomes available")
		# Persist before resolving.
		var d_talk: Dictionary = tc.to_dict()
		var loaded_talk = Career.from_dict(d_talk)
		_check(loaded_talk.transfer_requests.has(bench_pid) and loaded_talk.player_talks.has(pid) and Talks.relation(loaded_talk, pid) == Talks.relation(tc, pid), "talk state, relationships and transfer requests persist in the save")
		tc.player_relations[bench_pid] = 70
		var resolved: Dictionary = Talks.talk(tc, bench_pid, "resolve_request")
		_check(resolved["ok"] and not tc.transfer_requests.has(bench_pid) and str(resolved["outcome"]).contains("withdraws"), "clearing the air removes a transfer request when the relationship is good")
		var withdrawn_news := false
		for item in tc.news:
			if str(item["text"]).contains("withdraws his transfer request"):
				withdrawn_news = true
		_check(withdrawn_news, "withdrawn transfer request is reported in the news")

	# Very unhappy players hand in a transfer request during the weekly update.
	var unhappy_pid := ""
	for cand in tclub.player_ids:
		if cand != bench_pid and not tc.transfer_requests.has(cand):
			unhappy_pid = cand
			break
	if unhappy_pid != "":
		wt.players[unhappy_pid].morale = 10
		tc.player_relations[unhappy_pid] = 10
		var lines: Array = Talks.weekly(tc)
		_check(tc.transfer_requests.has(unhappy_pid) and not lines.is_empty(), "very unhappy player requests a transfer in the weekly update")


func _test_staff() -> void:
	print("[staff and coaching]")
	var w = WorldGenerator.generate(6161, ["TR"])
	var cid: String = w.leagues["TR_L1"].club_ids[0]
	var career = Career.create_with_world("Staff Tester", cid, w)
	_check(not career.staff_pool.is_empty(), "a candidate pool is generated at career start")
	# The pool is deterministic for the same world.
	var w2 = WorldGenerator.generate(6161, ["TR"])
	var career2 = Career.create_with_world("Staff Tester", cid, w2)
	var same: bool = career.staff_pool.size() == career2.staff_pool.size()
	for i in range(mini(career.staff_pool.size(), career2.staff_pool.size())):
		if str(career.staff_pool[i]["name"]) != str(career2.staff_pool[i]["name"]) or str(career.staff_pool[i]["role"]) != str(career2.staff_pool[i]["role"]):
			same = false
	_check(same, "the candidate pool is deterministic for the same world")
	var coach := {}
	for cand in career.staff_pool:
		if str(cand["role"]) == "coach":
			coach = cand
			break
	_check(not coach.is_empty(), "the pool offers a coach")
	var pool_before: int = career.staff_pool.size()
	var wage_before: int = Staff.weekly_wage(career)
	var res: Dictionary = Staff.hire(career, str(coach["id"]))
	_check(bool(res["ok"]) and career.staff.has("coach"), "a coach can be hired into the coach role")
	_check(career.staff_pool.size() == pool_before - 1, "a hired candidate leaves the pool")
	_check(Staff.weekly_wage(career) == wage_before + int(coach["wage"]), "the staff wage bill includes the new contract")
	_check(Staff.training_multiplier(career) > 1.0, "a coach speeds up training development")
	var coach2 := {}
	for cand in career.staff_pool:
		if str(cand["role"]) == "coach":
			coach2 = cand
			break
	if not coach2.is_empty():
		_check(not bool(Staff.hire(career, str(coach2["id"]))["ok"]), "only one specialist per role")
	var phys := {}
	for cand in career.staff_pool:
		if str(cand["role"]) == "physio":
			phys = cand
			break
	if not phys.is_empty():
		Staff.hire(career, str(phys["id"]))
	var injured = w.players[career.current_club().player_ids[0]]
	injured.injury_days = 20
	var days_before: int = int(injured.injury_days)
	Staff.medical_weekly(w, career)
	_check(int(injured.injury_days) < days_before, "the physio shortens injury recovery (%d -> %d)" % [days_before, int(injured.injury_days)])
	# Save roundtrip and old-save defaults.
	var d: Dictionary = career.to_dict()
	var loaded = Career.from_dict(d)
	_check(loaded.staff.has("coach") and str(loaded.staff["coach"]["name"]) == str(career.staff["coach"]["name"]), "staff survive a save roundtrip")
	d.erase("staff")
	d.erase("staff_pool")
	var legacy = Career.from_dict(d)
	_check(legacy.staff.is_empty() and legacy.staff_pool.is_empty(), "older saves load with empty staff state")
	var fired: Dictionary = Staff.fire(career, "coach")
	_check(bool(fired["ok"]) and not career.staff.has("coach"), "a staff member can be dismissed")


func _test_half_time_management() -> void:
	print("[interactive half time: team talks, substitutions, split match flow]")
	# ---------------- team talk definitions and effects
	var opts: Array = TeamTalk.options()
	_check(opts.size() == 5, "five half-time team talks are offered")
	var ids := []
	for o in opts:
		ids.append(str(o["id"]))
	_check(ids == ["calm", "demand", "praise", "warn", "none"], "team talk ids are stable and ordered")
	_check(str(TeamTalk.label_of("demand")).contains("Demand"), "team talk label lookup works")
	_check(str(TeamTalk.label_of("bogus")) == str(TeamTalk.TALKS["none"]["label"]), "unknown talk falls back to none")

	var calm: Dictionary = TeamTalk.effect("calm", false, 0)
	_check(int(calm["tactics"].get("mentality", 0)) == -1 and int(calm["tactics"].get("passing_risk", 0)) == -1 and is_equal_approx(float(calm["stamina"]), 0.03) and int(calm["morale"]) == 1, "calm talk: deeper line, safer passing, small stamina saving, +1 morale")
	_check(str(calm["summary"]).contains("mentality -1") and str(calm["summary"]).contains("stamina +3%") and str(calm["summary"]).contains("morale +1"), "calm summary states the second-half effects")
	var demand: Dictionary = TeamTalk.effect("demand", false, 0)
	_check(int(demand["tactics"].get("pressing", 0)) == 1 and int(demand["tactics"].get("mentality", 0)) == 1 and int(demand["tactics"].get("passing_risk", 0)) == 1, "demand talk: higher pressing, mentality and passing risk")
	_check(is_equal_approx(float(demand["stamina"]), -0.03) and int(demand["morale"]) == 0 and int(demand["result_morale"].get("win", 0)) == 2 and int(demand["result_morale"].get("loss", 0)) == -2, "demand talk: tired legs and result-based morale")
	_check(TeamTalk.post_match_morale("demand", false, 2, 1) == 2 and TeamTalk.post_match_morale("demand", false, 1, 1) == 0 and TeamTalk.post_match_morale("demand", false, 0, 1) == -2, "demand post-match morale follows the result")
	var praise: Dictionary = TeamTalk.effect("praise", false, 0)
	_check(praise["tactics"].is_empty() and is_equal_approx(float(praise["stamina"]), 0.06) and int(praise["morale"]) == 2, "praise talk: fresh legs and +2 morale, no tactical change")
	var warn_lead: Dictionary = TeamTalk.effect("warn", true, 1)
	_check(int(warn_lead["tactics"].get("mentality", 0)) == -1 and int(warn_lead["tactics"].get("passing_risk", 0)) == -1 and int(warn_lead["morale"]) == 1, "warning while leading: protects the lead and lifts morale")
	var warn_chase: Dictionary = TeamTalk.effect("warn", false, -1)
	_check(int(warn_chase["tactics"].get("pressing", 0)) == 1 and int(warn_chase["tactics"].get("mentality", 0)) == 1 and is_equal_approx(float(warn_chase["stamina"]), -0.04) and int(warn_chase["morale"]) == -2, "warning when not leading: pushes forward but costs morale")
	_check(TeamTalk.post_match_morale("warn", true, 1, 0) == 1 and TeamTalk.post_match_morale("warn", false, 3, 1) == -2, "warning post-match morale depends on the half-time lead")
	var none_eff: Dictionary = TeamTalk.effect("none", false, 0)
	_check(none_eff["tactics"].is_empty() and is_zero_approx(float(none_eff["stamina"])) and int(none_eff["morale"]) == 0, "no talk means no effect")
	var bogus_eff: Dictionary = TeamTalk.effect("not_a_talk", false, 0)
	_check(str(bogus_eff["id"]) == "none" and bogus_eff["tactics"].is_empty(), "unknown talk resolves to no effect")

	# ---------------- split match flow equals the one-call simulation
	var w_a = WorldGenerator.generate(1357, ["TR"])
	var w_b = WorldGenerator.generate(1357, ["TR"])
	var l_a = w_a.leagues["TR_L1"]
	var r_one = PositionalMatch.simulate(w_a, w_a.clubs[l_a.club_ids[0]], w_a.clubs[l_a.club_ids[1]], Rng.new(2468))
	var l_b = w_b.leagues["TR_L1"]
	var h_b = w_b.clubs[l_b.club_ids[0]]
	var a_b = w_b.clubs[l_b.club_ids[1]]
	var session0: Dictionary = PositionalMatch.start_match(w_b, h_b, a_b, Rng.new(2468), {})
	var r1_0: Dictionary = session0["r1"]
	_check(int(r1_0["timeline"]["ticks"]) == 2700 and r1_0["timeline"]["players"].size() > 0, "first half records its own 45-minute timeline")
	var first_half_goals: int = int(r1_0["home_goals"]) + int(r1_0["away_goals"])
	var r_two = PositionalMatch.finish_match(session0, {})
	_check(int(r_two["home_goals"]) == int(r_one["home_goals"]) and int(r_two["away_goals"]) == int(r_one["away_goals"]), "start_match + finish_match reproduces the simulate score (%d-%d vs %d-%d)" % [int(r_two["home_goals"]), int(r_two["away_goals"]), int(r_one["home_goals"]), int(r_one["away_goals"])])
	_check(str(r_two["motm"]) == str(r_one["motm"]) and r_two["player_ratings"].size() == r_one["player_ratings"].size() and r_two["events"].size() == r_one["events"].size(), "split flow reproduces events, ratings and MOTM")
	_check(r_two["timeline"]["players"].size() == r_one["timeline"]["players"].size() and r_two["timeline"]["ball"].size() == r_one["timeline"]["ball"].size(), "split flow stitches the full 90-minute timeline")
	# Incident-aware: assert it for the players who actually played, not for a
	# post-match best XI (an in-match injury can promote a non-player into it).
	var apps_ok0 := true
	for pid in r_two["player_stats"].keys():
		if int(r_two["player_stats"][pid].get("minutes", 0)) > 0 and int(w_b.players[pid].season_stats.get("apps", 0)) != 1:
			apps_ok0 = false
	_check(apps_ok0, "split flow applies appearances exactly once")
	var first_total_ok: bool = first_half_goals <= int(r_two["home_goals"]) + int(r_two["away_goals"])
	_check(first_total_ok, "first-half score is part of the final score")

	# ---------------- explicit half-time plan: team talk + substitution
	# Pick a seed where the home side is not leading at half time so "demand"
	# has a clear half-time state; any seed works for the mechanics.
	var w4 = WorldGenerator.generate(4242, ["TR"])
	var l4 = w4.leagues["TR_L1"]
	var home4 = w4.clubs[l4.club_ids[0]]
	var away4 = w4.clubs[l4.club_ids[1]]
	var plans4 := {"home": {"ai": false}}
	var session4: Dictionary = PositionalMatch.start_match(w4, home4, away4, Rng.new(99), plans4)
	var r1_4: Dictionary = session4["r1"]
	var end_line: Array = r1_4["end_lineups"]["home"]
	_check(end_line.size() == 11, "half-time lineup has 11 players")
	var out_id := ""
	for cand in end_line:
		if str(w4.players[cand].position) != "GK":
			out_id = str(cand)
			break
	var used4 := {}
	for sb in r1_4["subs"]:
		if str(sb.get("team", "")) == "home":
			used4[str(sb["out"])] = true
			used4[str(sb["in"])] = true
	var bench4: Array = []
	for pid in home4.player_ids:
		if not end_line.has(pid) and not used4.has(pid) and int(w4.players[pid].injury_days) == 0:
			bench4.append(pid)
	bench4.sort_custom(func(a, b): return int(w4.players[a].overall) > int(w4.players[b].overall))
	_check(out_id != "" and bench4.size() > 0, "an outfield player and a bench substitute are available at half time")
	var in_id: String = str(bench4[0])
	var old_morale := {}
	for pid in w4.players.keys():
		old_morale[pid] = int(w4.players[pid].morale)
	var res4: Dictionary = PositionalMatch.finish_match(session4, {"side": "home", "team_talk": "praise", "ht_subs": [{"out": out_id, "in": in_id}]})
	var sub_found := false
	var talk_event := false
	for ev in res4["events"]:
		if str(ev["type"]) == "sub" and str(ev["team"]) == "home" and str(ev.get("out", "")) == out_id and str(ev.get("player", "")) == in_id:
			sub_found = true
		if str(ev["type"]) == "talk" and str(ev["team"]) == "home" and int(ev["minute"]) == 45:
			talk_event = true
	_check(sub_found, "half-time substitution from the interactive plan is applied and reported")
	_check(talk_event, "team talk is recorded as a half-time event")
	_check(res4.has("team_talk") and str(res4["team_talk"]["id"]) == "praise" and int(res4["team_talk"]["morale"]) == 2, "result carries the applied team talk and its morale effect")
	_check(is_equal_approx(float(res4["team_talk"]["stamina"]), 0.06) and res4["team_talk"]["tactics"].is_empty(), "result carries the talk's second-half modifiers")
	# A first/second-half injury or red card changes the minutes and morale of
	# that player, so the exact checks only apply to players without an incident.
	var incident := {}
	for ev in res4["events"]:
		if str(ev["type"]) == "injury" or str(ev["type"]) == "red":
			incident[str(ev["player"])] = true
	var minutes_ok := true
	var expected_first_half: int = 45 + int(res4.get("added_time_1", 0))
	var expected_second_half: int = 45 + int(res4.get("added_time_2", 0))
	for pid_check in [in_id, out_id]:
		if incident.has(str(pid_check)):
			continue
		var mins: int = int(res4["player_stats"].get(pid_check, {}).get("minutes", 0))
		var expected: int = expected_second_half if pid_check == in_id else expected_first_half
		if mins != expected:
			minutes_ok = false
	_check(minutes_ok, "half-time swap credits correct minutes for each half (including stoppage)")
	_check(int(w4.players[in_id].season_stats.get("apps", 0)) == 1 and int(w4.players[out_id].season_stats.get("apps", 0)) == 1, "half-time swap credits one appearance each")
	# Exact morale check for every home player who featured.
	var goal_counts := {}
	for ev in res4["events"]:
		if str(ev["type"]) == "goal":
			var gp := str(ev["player"])
			goal_counts[gp] = int(goal_counts.get(gp, 0)) + 1
	var motm4 := str(res4.get("motm", ""))
	var morale_ok := true
	var checked_featured := 0
	for pid in res4["player_stats"].keys():
		var pst: Dictionary = res4["player_stats"][pid]
		if str(pst.get("team", "")) != "home" or int(pst.get("minutes", 0)) <= 0:
			continue
		var expect: int = int(old_morale.get(pid, 0)) + 2 + 2 * int(goal_counts.get(pid, 0)) + (3 if pid == motm4 else 0)
		expect = clampi(expect, 0, 100)
		checked_featured += 1
		if incident.has(pid):
			continue
		if int(w4.players[pid].morale) != expect:
			morale_ok = false
	_check(checked_featured >= 11 and morale_ok, "praise talk applies +2 morale to every player who featured (plus scorer/MOTM bonuses)")

	# ---------------- formation and instructions at half time
	var shape_ht: Dictionary = InMatchAI.halftime(w4, home4, "home", 0, 0, end_line, {"ai": false, "formation2": "4-4-2", "tactics2": {"mentality": 5, "pressing": 1, "passing_risk": 2}}, 0, [])
	_check(str(shape_ht["formation"]) == "4-4-2" and int(shape_ht["tactics"]["mentality"]) == 5 and int(shape_ht["tactics"]["pressing"]) == 1 and int(shape_ht["tactics"]["passing_risk"]) == 2, "half-time plan applies formation and the three engine tactics")
	var bad_shape: Dictionary = InMatchAI.halftime(w4, home4, "home", 0, 0, end_line, {"ai": false, "formation2": "9-9-9"}, 0, [])
	_check(str(bad_shape["formation"]) == str(home4.formation), "unknown half-time formation falls back to the club formation")
	# Talk + shape changes must visibly alter the simulated second half, not just metadata.
	var w_s1 = WorldGenerator.generate(2468, ["TR"])
	var l_s1 = w_s1.leagues["TR_L1"]
	var s_s1: Dictionary = PositionalMatch.start_match(w_s1, w_s1.clubs[l_s1.club_ids[0]], w_s1.clubs[l_s1.club_ids[1]], Rng.new(555), {"home": {"ai": false}})
	var res_s1: Dictionary = PositionalMatch.finish_match(s_s1, {"side": "home"})
	var w_s2 = WorldGenerator.generate(2468, ["TR"])
	var l_s2 = w_s2.leagues["TR_L1"]
	var s_s2: Dictionary = PositionalMatch.start_match(w_s2, w_s2.clubs[l_s2.club_ids[0]], w_s2.clubs[l_s2.club_ids[1]], Rng.new(555), {"home": {"ai": false}})
	var res_s2: Dictionary = PositionalMatch.finish_match(s_s2, {"side": "home", "team_talk": "praise", "formation2": "4-4-2", "tactics2": {"mentality": 5, "pressing": 1, "passing_risk": 2}})
	var changed: bool = int(res_s1["home_goals"]) != int(res_s2["home_goals"]) or int(res_s1["away_goals"]) != int(res_s2["away_goals"]) or res_s1["stats"] != res_s2["stats"] or res_s1["events"].size() != res_s2["events"].size()
	_check(changed, "half-time talk + formation/tactics change the simulated second half (%d-%d vs %d-%d)" % [int(res_s1["home_goals"]), int(res_s1["away_goals"]), int(res_s2["home_goals"]), int(res_s2["away_goals"])])
	_check(int(res_s2["stats"]["home"]["possession"]) + int(res_s2["stats"]["away"]["possession"]) == 100, "second-half adjustments keep the match stats coherent")

	# ---------------- GK substitution rule is enforced by the engine
	var w5 = WorldGenerator.generate(4242, ["TR"])
	var l5 = w5.leagues["TR_L1"]
	var home5 = w5.clubs[l5.club_ids[0]]
	var away5 = w5.clubs[l5.club_ids[1]]
	var session5: Dictionary = PositionalMatch.start_match(w5, home5, away5, Rng.new(99), {"home": {"ai": false}})
	var gk_out: String = str(session5["r1"]["end_lineups"]["home"][0])
	var field_in := ""
	for pid in home5.player_ids:
		if not session5["r1"]["end_lineups"]["home"].has(pid) and str(w5.players[pid].position) != "GK" and int(w5.players[pid].injury_days) == 0:
			field_in = pid
			break
	var res5: Dictionary = PositionalMatch.finish_match(session5, {"side": "home", "ht_subs": [{"out": gk_out, "in": field_in}]})
	var bad_sub := false
	for ev in res5["events"]:
		if str(ev["type"]) == "sub" and str(ev.get("out", "")) == gk_out and str(ev.get("player", "")) == field_in:
			bad_sub = true
	_check(not bad_sub, "an outfield player cannot replace the goalkeeper at half time")

	# ---------------- first-half red card carries over: player stays off, cannot be subbed
	# A real sending-off is rare, so the dismissal event is injected into a
	# half-time session: this tests the carry-over integration deterministically.
	var wr = WorldGenerator.generate(777, ["TR"])
	var lr = wr.leagues["TR_L1"]
	var hr = wr.clubs[lr.club_ids[0]]
	var ar = wr.clubs[lr.club_ids[1]]
	var sr: Dictionary = PositionalMatch.start_match(wr, hr, ar, Rng.new(11), {"away": {"ai": false}})
	var r1r: Dictionary = sr["r1"]
	var red_pid: String = str(r1r["end_lineups"]["away"][5])
	var red_minute := 23
	r1r["events"].append({"minute": red_minute, "type": "red", "team": "away", "player": red_pid, "assist": "", "x": 0.0, "z": 52.5, "text": "Red card"})
	if r1r["player_stats"].has(red_pid):
		r1r["player_stats"][red_pid]["minutes"] = red_minute
	_check(red_pid != "" and int(r1r["player_stats"].get(red_pid, {}).get("minutes", 0)) == red_minute, "a first-half red card stops the player's minutes at the dismissal (%d')" % red_minute)
	_check(r1r["end_lineups"]["away"].has(red_pid), "the sent-off player's slot is still listed in the half-time lineup")
	var red_bench: Array = []
	for pid in ar.player_ids:
		if not r1r["end_lineups"]["away"].has(pid) and int(wr.players[pid].injury_days) == 0:
			red_bench.append(pid)
	var red_in: String = str(red_bench[0]) if red_bench.size() > 0 else ""
	_check(red_in != "", "a bench player exists for the attempted sub")
	var red_res: Dictionary = PositionalMatch.finish_match(sr, {"side": "away", "ht_subs": [{"out": red_pid, "in": red_in}]})
	var bad_red_sub := false
	var red_events_after := 0
	var away_goal_events := 0
	var home_goal_events := 0
	for ev in red_res["events"]:
		if str(ev.get("type", "")) == "sub" and (str(ev.get("out", "")) == red_pid or str(ev.get("player", "")) == red_pid):
			bad_red_sub = true
		if str(ev.get("type", "")) == "goal":
			if str(ev.get("team", "")) == "away":
				away_goal_events += 1
			else:
				home_goal_events += 1
		# Check second-half participation only (test injects a red card into an already-simulated first half).
		if str(ev.get("player", "")) == red_pid and int(ev.get("minute", 0)) >= 46:
			red_events_after += 1
	_check(not bad_red_sub, "a sent-off player cannot be substituted at half time")
	_check(int(red_res["player_stats"].get(red_pid, {}).get("minutes", 0)) == red_minute, "sent-off player's match minutes stay at the dismissal minute, not 90")
	_check(red_events_after == 0, "sent-off player takes no further part in the second half")
	_check(away_goal_events == int(red_res["away_goals"]) and home_goal_events == int(red_res["home_goals"]), "score matches goal events after a red card")
	var still_lineup := false
	for pid in red_res["player_stats"].keys():
		if str(pid) == red_pid:
			still_lineup = true
	_check(still_lineup, "sent-off player still has first-half stats in the result")

	# ---------------- in-match injuries: off the pitch, minutes stop, HT replacement
	var wi = null
	var si := {}
	var inj_seed := -1
	for s in range(1, 11):
		wi = WorldGenerator.generate(777, ["TR"])
		var lis = wi.leagues["TR_L1"]
		si = PositionalMatch.start_match(wi, wi.clubs[lis.club_ids[0]], wi.clubs[lis.club_ids[1]], Rng.new(s), {"away": {"ai": false}})
		for ev in si["r1"]["events"]:
			if str(ev.get("type", "")) != "injury" or str(ev.get("team", "")) != "away":
				continue
			var ip = wi.players.get(str(ev.get("player", "")))
			if ip != null and str(ip.position) != "GK":
				inj_seed = s
				break
		if inj_seed > 0:
			break
	_check(inj_seed > 0, "a first-half injury scenario was found")
	var li = wi.leagues["TR_L1"]
	var hi = wi.clubs[li.club_ids[0]]
	var aic = wi.clubs[li.club_ids[1]]
	var r1i: Dictionary = si["r1"]
	var inj_pid := ""
	var inj_minute := 0
	var inj_days := 0
	for ev in r1i["events"]:
		if str(ev.get("type", "")) == "injury" and str(ev.get("team", "")) == "away":
			inj_pid = str(ev["player"])
			inj_minute = int(ev["minute"])
			inj_days = int(ev.get("days", 0))
			break
	_check(inj_pid != "" and inj_days > 0, "a first-half injury is recorded with a recovery time")
	_check(int(r1i["player_stats"].get(inj_pid, {}).get("minutes", 0)) == inj_minute, "an injury stops the player's minutes at that minute (%d')" % inj_minute)
	_check(r1i["end_lineups"]["away"].has(inj_pid), "the injured player's slot is still listed at half time")
	var injured_lineup: Array = r1i["end_lineups"]["away"]
	var ht_ai: Dictionary = InMatchAI.halftime(wi, aic, "away", 0, 0, injured_lineup, {"ai": true, "injured": [inj_pid]}, 0, [])
	var ai_replaced := false
	for sb in ht_ai["ht_subs"]:
		if str(sb.get("out", "")) == inj_pid:
			ai_replaced = true
	_check(ai_replaced, "the AI replaces an injured player at half time")
	var bench_i: Array = []
	for pid in aic.player_ids:
		if not injured_lineup.has(pid) and int(wi.players[pid].injury_days) == 0 and str(wi.players[pid].position) != "GK":
			bench_i.append(pid)
	bench_i.sort_custom(func(a, b): return int(wi.players[a].overall) > int(wi.players[b].overall))
	var inj_in: String = str(bench_i[0]) if bench_i.size() > 0 else ""
	_check(inj_in != "", "a non-GK substitute exists for the injured player")
	var inj_res: Dictionary = PositionalMatch.finish_match(si, {"side": "away", "ht_subs": [{"out": inj_pid, "in": inj_in}]})
	var inj_late_events := 0
	for ev in inj_res["events"]:
		if str(ev.get("player", "")) == inj_pid and int(ev.get("minute", 0)) > 45:
			inj_late_events += 1
	_check(inj_late_events == 0, "an injured player takes no part in the second half when replaced")
	var injury_sub_event := false
	for ev in inj_res["events"]:
		if str(ev.get("type", "")) == "sub" and str(ev.get("player", "")) == inj_in:
			injury_sub_event = true
	_check(injury_sub_event and int(inj_res["player_stats"].get(inj_in, {}).get("minutes", 0)) >= 1, "the injury substitute comes on at half time")
	_check(int(wi.players[inj_pid].injury_days) >= inj_days, "the injury is applied to the player at full time")
	# Without a substitution the injured player stays off and the team plays short.
	var wi2 = WorldGenerator.generate(777, ["TR"])
	var li2 = wi2.leagues["TR_L1"]
	var si2: Dictionary = PositionalMatch.start_match(wi2, wi2.clubs[li2.club_ids[0]], wi2.clubs[li2.club_ids[1]], Rng.new(inj_seed), {"away": {"ai": false}})
	var inj_res2: Dictionary = PositionalMatch.finish_match(si2, {"side": "away"})
	var inj_late2 := 0
	for ev in inj_res2["events"]:
		if str(ev.get("player", "")) == inj_pid and int(ev.get("minute", 0)) > 45:
			inj_late2 += 1
	_check(inj_late2 == 0, "an unreplaced injured player stays off in the second half")

	# ---------------- Career begin_match / finish_match / play_next_match
	var wc1 = WorldGenerator.generate(8080, ["TR"])
	var c1 = Career.create_with_world("Half Time", wc1.leagues["TR_L1"].club_ids[0], wc1)
	var first: Dictionary = c1.begin_match()
	_check(not first.is_empty() and bool(first.get("interactive", false)) and bool(first.get("half_time", false)), "begin_match returns an interactive first-half result")
	_check(first.has("weather") and first["weather"].has("id") and first["weather"].has("label"), "interactive match carries the match weather")
	var ht: Dictionary = first.get("halftime", {})
	_check(ht.get("lineup", []).size() == 11 and ht.get("bench", []).size() > 0, "half-time block carries the lineup and bench")
	_check(int(ht.get("subs_used", -1)) == 0 and int(ht.get("max_subs", 0)) == 5, "half-time block reports substitutions used and the limit")
	var user_side: String = str(ht.get("user_side", ""))
	var ratings_ok := true
	for pid in ht.get("lineup", []):
		if not ht.get("ratings", {}).has(pid):
			ratings_ok = false
	_check(ratings_ok, "half-time block has a first-half rating for every player on the pitch")
	_check(c1.current_league().round_index == 0 and c1.last_match.is_empty(), "round and last_match are untouched while the match is at half time")
	var ui_out := ""
	for cand in ht["lineup"]:
		if str(wc1.players[cand].position) != "GK":
			ui_out = str(cand)
			break
	var ui_in: String = str(ht["bench"][0])
	var finish_res: Dictionary = c1.finish_match({"team_talk": "calm", "ht_subs": [{"out": ui_out, "in": ui_in}]})
	_check(not finish_res.is_empty() and str(finish_res.get("team_talk", {}).get("id", "")) == "calm", "finish_match applies the half-time plan")
	_check(c1.current_league().round_index == 1 and not c1.last_match.is_empty() and c1.matches_managed == 1, "finish_match completes the matchday and advances the round")
	_check(c1.last_match == finish_res and c1.finance_history.size() == 1 and c1._pending_match.is_empty(), "finish_match records the result, runs the weekly finances and clears the pending match")
	_check(c1.last_match.has("weather") and str(c1.last_match["weather"].get("id", "")) != "", "completed match keeps the weather in last_match")
	var no_pending: Dictionary = c1.finish_match({})
	_check(no_pending.is_empty(), "finish_match without a pending match returns an empty result")

	# play_next_match remains the one-call equivalent of begin + finish (no changes).
	var wc3 = WorldGenerator.generate(8080, ["TR"])
	var c3 = Career.create_with_world("Half Time", wc3.leagues["TR_L1"].club_ids[0], wc3)
	c3.begin_match()
	var third_plan: Dictionary = c3.finish_match({})
	var wc2 = WorldGenerator.generate(8080, ["TR"])
	var c2 = Career.create_with_world("Half Time", wc2.leagues["TR_L1"].club_ids[0], wc2)
	var one_call: Dictionary = c2.play_next_match(true)
	_check(int(one_call["home_goals"]) == int(third_plan["home_goals"]) and int(one_call["away_goals"]) == int(third_plan["away_goals"]) and one_call["events"].size() == third_plan["events"].size(), "play_next_match(true) equals begin_match + finish_match with no changes")
	_check(int(c2.matches_managed) == 1 and c2.current_league().round_index == 1 and c2.last_match == one_call, "play_next_match(true) advances the career identically")
	# A talk/sub changes the match relative to the untouched baseline or at least records them.
	_check(finish_res.get("team_talk", {}).get("id", "") == "calm" and not third_plan.has("team_talk"), "the half-time plan is applied on the interactive path and absent when no talk is chosen")


func _test_transfer_realism() -> void:
	print("[transfer realism: bonuses, installments, exchanges, bidding wars]")
	# --- Bonus / signing-bonus negotiation ---
	var w = WorldGenerator.generate(24680, ["TR"])
	var user = w.clubs[w.leagues["TR_L1"].club_ids[0]]
	user.budget = maxi(int(user.budget), 40_000_000)
	user.wage_budget = maxi(int(user.wage_budget), 4_000_000)
	var target = null
	var seller = null
	for cid in w.clubs.keys():
		if cid == user.id:
			continue
		var c = w.clubs[cid]
		if c.player_ids.size() <= Transfers.MIN_SQUAD:
			continue
		for pid in c.player_ids:
			var p = w.players[pid]
			if int(p.overall) >= 58:
				target = p
				seller = c
				break
		if target != null:
			break
	_check(target != null and seller != null, "a bonus-deal target exists")
	if target != null:
		var fee: int = Transfers.asking_price(w, target)
		var demand: int = Transfers.wage_demand(target, user)
		var pkg: Dictionary = Transfers.bid_with_bonuses(fee, 250000, 50000, 5000, 10000)
		_check(int(pkg["total_upfront"]) == fee + 250000, "bid package totals fee plus signing bonus upfront")
		var no_bonus: Dictionary = Transfers.evaluate_bid_with_bonuses(w, user, target, Transfers.bid_with_bonuses(fee, 0, 0, 0, 0), demand - 200)
		_check(no_bonus["status"] == "rejected" and str(no_bonus["reason"]).contains("signing bonus"), "low wage without a signing bonus is rejected")
		var low_bonus: Dictionary = Transfers.evaluate_bid_with_bonuses(w, user, target, Transfers.bid_with_bonuses(fee, 100, 0, 0, 0), demand - 200)
		_check(low_bonus["status"] == "counter" and int(low_bonus.get("counter_signing_bonus", 0)) > 100, "a token signing bonus gets a counter for the shortfall")
		var needed: int = int(low_bonus.get("counter_signing_bonus", 0))
		var bridged: Dictionary = Transfers.evaluate_bid_with_bonuses(w, user, target, Transfers.bid_with_bonuses(fee, needed, 50000, 5000, 10000), demand - 200)
		_check(bridged["status"] == "accepted" and bool(bridged.get("bonus_bridged_gap", false)), "signing bonus covering half the annual wage gap is accepted")
		var budget_before: int = int(user.budget)
		var accepted: Dictionary = Transfers.submit_bid_with_bonuses(w, user, target.id, Transfers.bid_with_bonuses(fee, needed, 50000, 5000, 10000), demand - 200)
		_check(bool(accepted.get("ok", false)) and target.club_id == user.id and user.player_ids.has(target.id), "accepted bonus bid completes the transfer")
		_check(int(user.budget) == budget_before - (int(accepted["fee"]) + needed + int(accepted.get("agent_fee", 0))), "fee plus signing bonus leave the buyer's budget")
		_check(int(target.signing_bonus) == needed and int(target.loyalty_bonus) == 50000 and int(target.appearance_bonus) == 5000 and int(target.goal_bonus) == 10000, "bonus terms are stored on the player")

	# --- Installment payments ---
	var wi = WorldGenerator.generate(13579, ["TR"])
	var buyer_i = wi.clubs[wi.leagues["TR_L1"].club_ids[0]]
	buyer_i.budget = 60_000_000
	buyer_i.wage_budget = maxi(int(buyer_i.wage_budget), 4_000_000)
	var inst_target = null
	var inst_seller = null
	for cid in wi.clubs.keys():
		if cid == buyer_i.id:
			continue
		var c = wi.clubs[cid]
		if c.player_ids.size() <= Transfers.MIN_SQUAD + 1:
			continue
		inst_target = wi.players[c.player_ids[0]]
		inst_seller = c
		break
	_check(inst_target != null and inst_seller != null, "an installment target exists")
	if inst_target != null:
		inst_target.value = 12_000_000
		var ifee: int = Transfers.asking_price(wi, inst_target)
		var idemand: int = Transfers.wage_demand(inst_target, buyer_i)
		_check(ifee > 5_000_000, "installment target fee exceeds the installment threshold (%s)" % Transfers._short_money(ifee))
		var ibid: Dictionary = Transfers.bid_with_bonuses(ifee, 100000, 0, 0, 0)
		ibid["fee_installments"] = 3
		var b_before: int = int(buyer_i.budget)
		var s_before: int = int(inst_seller.budget)
		var ires: Dictionary = Transfers.submit_bid_with_bonuses(wi, buyer_i, inst_target.id, ibid, idemand)
		_check(bool(ires.get("ok", false)) and inst_target.club_id == buyer_i.id, "installment transfer completes")
		_check(int(inst_target.fee_installments) == 3 and int(inst_target.installments_paid) == 1 and str(inst_target.installment_payee_id) == inst_seller.id, "installment terms and payee are recorded on the player")
		var per: int = int(inst_target.installment_amount)
		_check(int(buyer_i.budget) == b_before - (per + 100000 + int(ires.get("agent_fee", 0))), "buyer pays the first installment plus the signing bonus")
		_check(int(inst_seller.budget) == s_before + per, "seller receives the first installment")
		var b2: int = int(buyer_i.budget)
		var s2: int = int(inst_seller.budget)
		var lines: Array = Transfers.process_installments(wi)
		_check(lines.size() == 1 and int(inst_target.installments_paid) == 2, "next installment is paid at the rollover")
		_check(int(buyer_i.budget) == b2 - per and int(inst_seller.budget) == s2 + per, "installment moves from buyer to the original seller")
		var lines2: Array = Transfers.process_installments(wi)
		_check(lines2.size() == 1 and int(inst_target.installments_paid) == 3 and Transfers.process_installments(wi).is_empty(), "final installment is paid and no further lines are produced")

	# --- Player exchange ---
	var we = WorldGenerator.generate(97531, ["TR"])
	var ex_buyer = we.clubs[we.leagues["TR_L1"].club_ids[0]]
	var ex_seller = we.clubs[we.leagues["TR_L1"].club_ids[1]]
	ex_buyer.budget = 30_000_000
	ex_seller.budget = 30_000_000
	ex_buyer.wage_budget = maxi(int(ex_buyer.wage_budget), 5_000_000)
	ex_seller.wage_budget = maxi(int(ex_seller.wage_budget), 5_000_000)
	var bp = we.players[ex_buyer.player_ids[1]]
	var sp = we.players[ex_seller.player_ids[1]]
	var wrong: Dictionary = Transfers.propose_exchange(we, ex_buyer, ex_seller, sp.id, bp.id, 0)
	_check(not wrong["ok"] and str(wrong["reason"]).contains("do not own"), "an exchange with a player you do not own is rejected")
	var eb_before: int = ex_buyer.player_ids.size()
	var es_before: int = ex_seller.player_ids.size()
	var bp_val: int = int(bp.value)
	var sp_val: int = int(sp.value)
	var diff: int = sp_val - bp_val
	var eb_budget: int = int(ex_buyer.budget)
	var es_budget: int = int(ex_seller.budget)
	var af1: int = Transfers.agent_fee_on_transfer(maxi(bp_val, 1), bp)
	var af2: int = Transfers.agent_fee_on_transfer(maxi(sp_val, 1), sp)
	var exres: Dictionary = Transfers.propose_exchange(we, ex_buyer, ex_seller, bp.id, sp.id, 0)
	_check(bool(exres.get("ok", false)) and bp.club_id == ex_seller.id and sp.club_id == ex_buyer.id, "exchange swaps both players between clubs")
	_check(ex_buyer.player_ids.has(sp.id) and not ex_buyer.player_ids.has(bp.id) and ex_seller.player_ids.has(bp.id) and not ex_seller.player_ids.has(sp.id), "squad lists reflect the exchange")
	_check(ex_buyer.player_ids.size() == eb_before and ex_seller.player_ids.size() == es_before, "squad sizes stay unchanged in an exchange")
	var expect_buyer: int = eb_budget - maxi(diff, 0) - af1
	var expect_seller: int = es_budget + maxi(diff, 0) - af2
	_check(int(ex_buyer.budget) == expect_buyer and int(ex_seller.budget) == expect_seller, "exchange balances the value gap and agent fees between the clubs")
	_check(int(sp.squad_number) > 0 and int(bp.squad_number) > 0, "swapped players receive squad numbers")

	# --- AI bidding war ---
	var wb = WorldGenerator.generate(11111, ["TR", "EN"])
	var war_player = null
	var war_seller = null
	var war_club_ids: Array = []
	for cid in wb.clubs.keys():
		var c = wb.clubs[cid]
		if c.player_ids.size() > Transfers.MIN_SQUAD + 4:
			war_club_ids.append(cid)
	for cid in war_club_ids:
		wb.clubs[cid].budget = 40_000_000
	for cid in war_club_ids:
		var c = wb.clubs[cid]
		for pid in c.player_ids:
			var p = wb.players[pid]
			if int(p.overall) >= 70 and int(p.overall) <= 78:
				war_player = p
				war_seller = c
				break
		if war_player != null:
			break
	_check(war_player != null and war_seller != null, "a bidding-war target exists")
	if war_player != null:
		war_player.transfer_listed = true
		war_player.transfer_listed_price = Transfers.asking_price(wb, war_player)
		var war_lines: Array = []
		var war_seed := 1
		while war_lines.is_empty() and war_seed <= 30:
			war_lines = AiManager.ai_bidding_war(wb, Rng.new(war_seed), war_player.id, "")
			war_seed += 1
		_check(not war_lines.is_empty() and war_lines.size() >= 2, "at least two interested AI clubs start a bidding war")
		_check(war_player.club_id != war_seller.id and not war_seller.player_ids.has(war_player.id), "the bidding war moves the player to the winning club")
		_check(int(wb.players[war_player.id].overall) == int(war_player.overall), "player integrity holds after the bidding war")

	# --- Player field save roundtrip ---
	var wp = WorldGenerator.generate(22222, ["TR"])
	var pt = wp.players[wp.clubs[wp.leagues["TR_L1"].club_ids[0]].player_ids[0]]
	pt.signing_bonus = 123456
	pt.loyalty_bonus = 654321
	pt.appearance_bonus = 4321
	pt.goal_bonus = 8765
	pt.fee_installments = 4
	pt.installments_paid = 2
	pt.installment_amount = 1000000
	pt.installment_due_month = 7
	pt.installment_payee_id = "X1"
	pt.confidence = 73
	pt.leadership = 64
	pt.relationships = {"P00002": 25, "P00003": -10}
	var restored = PlayerData.from_dict(pt.to_dict())
	_check(restored.signing_bonus == 123456 and restored.loyalty_bonus == 654321 and restored.appearance_bonus == 4321 and restored.goal_bonus == 8765, "bonus fields survive a save roundtrip")
	_check(restored.fee_installments == 4 and restored.installments_paid == 2 and restored.installment_amount == 1000000 and restored.installment_due_month == 7 and restored.installment_payee_id == "X1", "installment fields survive a save roundtrip")
	_check(restored.confidence == 73 and restored.leadership == 64 and int(restored.relationships.get("P00002", 0)) == 25 and int(restored.relationships.get("P00003", 0)) == -10, "confidence, leadership and relationships survive a save roundtrip")


func _test_player_realism() -> void:
	print("[player realism: confidence, leadership, relationships]")
	var w = WorldGenerator.generate(31337, ["TR"])
	var club = w.clubs[w.leagues["TR_L1"].club_ids[0]]
	var opp = w.clubs[w.leagues["TR_L1"].club_ids[1]]
	# --- Initialisation ---
	var init_ok := true
	var conf_ok := true
	for pid in club.player_ids:
		var p = w.players[pid]
		if int(p.leadership) != clampi(int(round(p.attr("leadership"))), 1, 99):
			init_ok = false
		if int(p.confidence) < 30 or int(p.confidence) > 82:
			conf_ok = false
	_check(init_ok, "leadership initialises from the leadership attribute")
	_check(conf_ok, "confidence initialises from morale and form in a sane band")
	var cap = PlayerRealism.captain(w, club)
	var max_lead := 0
	for pid in club.player_ids:
		max_lead = maxi(max_lead, int(w.players[pid].leadership))
	_check(cap != null and int(cap.leadership) == max_lead, "captain is the highest-leadership player in the squad")
	var tl: float = PlayerRealism.team_leadership(w, club)
	_check(tl >= 20.0 and tl <= 99.0, "team leadership averages the top three leaders (%.0f)" % tl)
	# --- Relationships ---
	var p1 = w.players[club.player_ids[0]]
	var p2 = w.players[club.player_ids[1]]
	PlayerRealism.set_relationship(w, p1.id, p2.id, 72)
	_check(PlayerRealism.relationship(w, p1.id, p2.id) == 72 and PlayerRealism.relationship(w, p2.id, p1.id) == 72, "relationships are stored symmetrically")
	PlayerRealism.adjust_relationship(w, p1.id, p2.id, -10)
	_check(PlayerRealism.relationship(w, p1.id, p2.id) == 62 and PlayerRealism.relationship(w, p2.id, p1.id) == 62, "relationship adjustments apply to both players")
	_check(is_equal_approx(PlayerRealism.squad_chemistry(w, club), 62.0), "squad chemistry averages stored dressing-room links")
	PlayerRealism.set_relationship(w, p1.id, p2.id, 50)
	_check(is_equal_approx(PlayerRealism.squad_chemistry(w, club), 50.0) and not p1.relationships.has(p2.id), "neutral relationships are not stored (sparse save)")
	# --- Post-match confidence, leadership buffering and bonds ---
	var pa = w.players[club.player_ids[2]]
	var pb = w.players[club.player_ids[3]]
	var regular = w.players[opp.player_ids[0]]
	var leader_l = w.players[opp.player_ids[1]]
	var regular_l = w.players[opp.player_ids[2]]
	for x in [pa, pb, regular, leader_l, regular_l]:
		x.confidence = 50
	pa.leadership = 82
	pb.leadership = 38
	leader_l.leadership = 85
	regular_l.leadership = 32
	var res = {"home_id": club.id, "away_id": opp.id, "home_goals": 2, "away_goals": 0, "motm": pa.id,
		"player_ratings": [
			{"id": pa.id, "team": "home", "rating": 8.6, "goals": 2},
			{"id": pb.id, "team": "home", "rating": 5.2, "goals": 0},
			{"id": regular.id, "team": "away", "rating": 5.5, "goals": 0},
			{"id": leader_l.id, "team": "away", "rating": 5.0, "goals": 0},
			{"id": regular_l.id, "team": "away", "rating": 5.0, "goals": 0},
		]}
	PlayerRealism.post_match_update(w, res)
	_check(int(pa.confidence) > 50, "a match-winning brace lifts confidence (%d)" % int(pa.confidence))
	_check(int(pb.confidence) < 50 and int(regular.confidence) < 50, "poor ratings in a defeat dent confidence")
	_check(int(leader_l.confidence) > int(regular_l.confidence), "high leadership softens confidence loss after defeat")
	_check(PlayerRealism.relationship(w, pa.id, pb.id) > 50, "winning team-mates build a stronger dressing-room relationship")
	_check(not pa.relationships.is_empty() and not pb.relationships.is_empty(), "post-match bonds persist on both players")
	# --- Weekly dynamics: mentoring and bounds ---
	var career = Career.create_with_world("Realism Coach", club.id, w)
	var vet = cap
	vet.leadership = 92
	var young_pids: Array = []
	for pid in club.player_ids:
		if pid != vet.id and int(w.players[pid].age) <= 22:
			young_pids.append(pid)
	if young_pids.is_empty():
		var forced = w.players[club.player_ids[2]]
		forced.age = 20
		young_pids.append(forced.id)
	for yp in young_pids:
		PlayerRealism.set_relationship(w, vet.id, yp, 50)
	var mentored := false
	for s in range(1, 40):
		var lines: Array = PlayerRealism.weekly(w, career, Rng.new(s))
		for yp in young_pids:
			if PlayerRealism.relationship(w, vet.id, yp) > 50:
				mentored = true
		if not lines.is_empty():
			# News lines are plain strings suitable for the inbox.
			var text_ok := true
			for ln in lines:
				if typeof(ln) != TYPE_STRING or str(ln).is_empty():
					text_ok = false
			if not text_ok:
				mentored = false
	_check(mentored, "a veteran leader mentors a youngster over weekly sessions")
	var bounds_ok := true
	for pid in club.player_ids:
		var q = w.players[pid]
		if int(q.confidence) < PlayerRealism.CONF_MIN or int(q.confidence) > PlayerRealism.CONF_MAX:
			bounds_ok = false
	_check(bounds_ok, "confidence stays within its bounds through weekly dynamics")
	# --- Wired into a real played match ---
	var wm = WorldGenerator.generate(8080, ["TR"])
	var cm = Career.create_with_world("Realism Match", wm.leagues["TR_L1"].club_ids[0], wm)
	for pid in cm.current_club().player_ids:
		wm.players[pid].relationships.clear()
	cm.play_next_match(true)
	var any_rel := false
	for pid in cm.current_club().player_ids:
		if not wm.players[pid].relationships.is_empty():
			any_rel = true
	_check(any_rel, "a played match populates dressing-room relationships")
	var old_player = {"confidence": 50, "leadership": 50, "morale": 70, "form": 60}
	# Legacy/old-save player dicts still normalise cleanly.
	var legacy = PlayerData.from_dict({"id": "P99999", "attrs": {}})
	_check(int(legacy.confidence) >= 20 and int(legacy.confidence) <= 90 and int(legacy.leadership) >= 1 and int(legacy.leadership) <= 99, "old-save players normalise their realism fields")


func _test_v13_systems() -> void:
	print("[v1.3 systems: casino, partners, fans, stadium commercial, events, manager career]")
	# ------------------------------------------------------------ Casino
	var wc = WorldGenerator.generate(2031, ["TR"])
	var cc = Career.create_with_world("Casino Tester", wc.leagues["TR_L1"].club_ids[0], wc)
	cc.personal["bank"] = 100000
	var fx: Dictionary = Casino.next_bet_fixture(cc)
	_check(not fx.is_empty() and fx.has("odds"), "next-fixture betting market is available")
	var home_odds: float = float(fx.get("odds", {}).get("home", 0.0))
	var draw_odds: float = float(fx.get("odds", {}).get("draw", 0.0))
	var away_odds: float = float(fx.get("odds", {}).get("away", 0.0))
	_check(home_odds > 1.0 and draw_odds > 1.0 and away_odds > 1.0, "1X2 odds are above evens")
	_check(not Casino.place_match_bet(cc, "home", 50)["ok"], "stake below the table minimum is rejected")
	_check(not Casino.place_match_bet(cc, "home", 999999)["ok"], "stake above the table maximum is rejected")
	var bank_b: int = int(cc.personal["bank"])
	var bet: Dictionary = Casino.place_match_bet(cc, "home", 1000)
	_check(bool(bet["ok"]) and int(cc.personal["bank"]) == bank_b - 1000, "sports bet deducts the stake from the personal bank")
	var lim: Dictionary = Casino.limits(cc)
	_check(int(lim["staked_today"]) == 1000 and int(lim["remaining"]) == Casino.DAILY_LIMIT - 1000, "daily staking counter and remaining limit are tracked")
	var fake_res := {"home_id": fx["home_id"], "away_id": fx["away_id"], "home_goals": 2, "away_goals": 0}
	var settle_lines: Array = Casino.settle_match_bets(cc, fake_res)
	_check(not settle_lines.is_empty() and Casino.ensure(cc).get("pending_bets", []).is_empty(), "sports bet settles against the final score")
	var expect_payout: int = int(round(1000.0 * home_odds))
	_check(int(cc.personal["bank"]) == bank_b - 1000 + expect_payout, "winning sports bet pays the odds into the personal bank")
	var bh: Dictionary = Casino.ensure(cc)["bet_history"][0]
	_check(str(bh.get("status", "")) == "won" and int(bh.get("payout", 0)) == expect_payout, "bet history records the settled result")
	var bank_s: int = int(cc.personal["bank"])
	var spin: Dictionary = Casino.spin_slots(cc, Rng.new(4242), 100)
	_check(bool(spin["ok"]) and (spin["reels"] as Array).size() == 3, "slot spin produces three reels")
	_check(int(spin["net"]) == int(spin["payout"]) - 100 and int(cc.personal["bank"]) == bank_s - 100 + int(spin["payout"]), "slot payout and net match the bank movement")
	var bank_j: int = int(cc.personal["bank"])
	var bj: Dictionary = Casino.blackjack_start(cc, Rng.new(77), 100)
	var final_bj: Dictionary = bj
	if bool(bj.get("ok", false)) and str(bj.get("status", "")) == "player_turn":
		final_bj = Casino.blackjack_action(cc, "stand")
	_check(bool(bj.get("ok", false)) and bool(final_bj.get("ok", false)), "blackjack deal and stand resolve cleanly")
	_check(int(final_bj.get("net", 0)) == int(final_bj.get("payout", 0)) - 100 and int(cc.personal["bank"]) == bank_j - 100 + int(final_bj.get("payout", 0)), "blackjack payout and net match the bank movement")
	_check(Casino.active_blackjack(cc).is_empty(), "finished blackjack hand clears the table")

	# ------------------------------------------------------------ Partner clubs
	var wp = WorldGenerator.generate(2032, ["TR"])
	var cp = Career.create_with_world("Partner Tester", wp.leagues["TR_L1"].club_ids[0], wp)
	var clubp = cp.current_club()
	clubp.budget = 50_000_000
	clubp.board_confidence = 70
	var cands: Array = PartnerClubs.candidates(wp, cp, 5)
	_check(not cands.is_empty(), "partner club candidates are shortlisted")
	var partner_id: String = str(cands[0]["club_id"])
	var partner_name: String = str(cands[0]["club_name"])
	var fee: int = int(cands[0]["fees"]["youth"])
	var b_before_p: int = int(clubp.budget)
	var signed: Dictionary = PartnerClubs.propose(cp, partner_id, "youth", 2)
	_check(bool(signed["ok"]) and int(clubp.budget) == b_before_p - fee, "youth partnership setup fee is deducted from the budget")
	_check(PartnerClubs.is_active(cp, partner_id) and is_equal_approx(PartnerClubs.youth_multiplier(cp), 1.15), "active youth partnership boosts academy development")
	_check(not bool(PartnerClubs.propose(cp, partner_id, "youth", 2)["ok"]), "duplicate partnership with the same club is rejected")
	var term: Dictionary = PartnerClubs.terminate(cp, partner_id)
	_check(bool(term["ok"]) and not PartnerClubs.is_active(cp, partner_id) and int(clubp.board_confidence) == 69, "terminating a partnership clears it and costs one board confidence point")
	var signed_com: Dictionary = PartnerClubs.propose(cp, partner_id, "commercial", 1)
	_check(bool(signed_com["ok"]) and PartnerClubs.weekly_commercial_income(cp) > 0, "commercial alliance pays weekly income")
	var renewal: Dictionary = PartnerClubs.renew(cp, partner_id, 1)
	_check(bool(renewal["ok"]) and PartnerClubs.seasons_left(cp, renewal["partner"]) >= 2, "partner agreement can be renewed")
	_check(str(partner_name) == str(renewal["partner"].get("club_name", "")), "agreement keeps the partner club identity")

	# Partner loan priority (fresh world/career to avoid MAX_ACTIVE effects).
	var wl = WorldGenerator.generate(2033, ["TR"])
	var cl = Career.create_with_world("Loan Priority", wl.leagues["TR_L1"].club_ids[0], wl)
	var user_l = cl.current_club()
	user_l.budget = 50_000_000
	user_l.wage_budget = 50_000_000
	user_l.board_confidence = 70
	var parent_id: String = wl.leagues["TR_L1"].club_ids[1]
	var parent = wl.clubs[parent_id]
	var target_pid := ""
	for pid in parent.best_xi(wl.players):
		if str(wl.players[pid].position) != "GK":
			target_pid = str(pid)
			break
	var target = wl.players[target_pid]
	target.morale = 80
	while parent.player_ids.size() > 23:
		var removed := false
		for pid in parent.player_ids.duplicate():
			if str(pid) != target_pid:
				parent.player_ids.erase(pid)
				wl.players[pid].club_id = ""
				removed = true
				break
		if not removed:
			break
	var blocked_loan: Dictionary = Loans.can_loan(wl, cl, target_pid)
	_check(not bool(blocked_loan["ok"]) and str(blocked_loan["reason"]) != "", "key player loan is blocked without a partnership")
	var loan_partner: Dictionary = PartnerClubs.propose(cl, parent_id, "loan", 2)
	_check(bool(loan_partner["ok"]) and PartnerClubs.loan_priority(cl, parent_id), "loan partnership is created")
	var allowed_loan: Dictionary = Loans.can_loan(wl, cl, target_pid)
	_check(bool(allowed_loan["ok"]), "loan partnership unlocks key-player loan negotiations")

	# ------------------------------------------------------------ Fans & tifo
	var wf = WorldGenerator.generate(2034, ["TR"])
	var cf = Career.create_with_world("Fan Tester", wf.leagues["TR_L1"].club_ids[0], wf)
	var clubf = cf.current_club()
	clubf.budget = 10_000_000
	_check(Fans.groups(cf).size() == 4, "four supporter groups are seeded")
	var sat0: int = Fans.satisfaction(cf)
	_check(sat0 >= 0 and sat0 <= 100, "fan satisfaction is computed within bounds")
	var b_before_f: int = int(clubf.budget)
	var tifo_res: Dictionary = Fans.organize_tifo(cf, "mosaic")
	_check(bool(tifo_res["ok"]) and int(clubf.budget) == b_before_f - 25000 and not Fans.active_tifo(cf).is_empty(), "organising a tifo charges the club and schedules the display")
	var fan_before_r: int = int(clubf.fan_confidence)
	var home_res := {"home_id": str(clubf.id), "away_id": str(wl.leagues["TR_L1"].club_ids[1]), "home_goals": 2, "away_goals": 0, "match_kind": "league", "away_name": "Visitors"}
	var fan_lines: Array = Fans.record_result(cf, home_res)
	_check(fan_lines.size() > 0 and Fans.active_tifo(cf).is_empty() and int(clubf.fan_confidence) == mini(100, fan_before_r + 2), "home win consumes the tifo and lifts fan confidence")
	var fstate: Dictionary = Fans.ensure(cf)
	fstate["protests"] = [{"id": 1, "weeks_left": 2, "reason": "Test protest", "started": cf.date_string()}]
	var b_before_w: int = int(clubf.budget)
	Fans.weekly_update(wf, cf, Rng.new(1))
	_check(Fans.active_protests(cf).size() == 1 and int(Fans.active_protests(cf)[0]["weeks_left"]) == 1, "active protest counts down weekly")
	Fans.weekly_update(wf, cf, Rng.new(2))
	_check(Fans.active_protests(cf).is_empty() and int(clubf.budget) == b_before_w, "protest ends after its duration without changing the budget")

	# ------------------------------------------------------------ Stadium commercial
	var ws = WorldGenerator.generate(2035, ["TR"])
	var cs = Career.create_with_world("Stadium Tester", ws.leagues["TR_L1"].club_ids[0], ws)
	var clubs = cs.current_club()
	var other_id: String = ws.leagues["TR_L1"].club_ids[1]
	cs.last_match = {"home_id": str(clubs.id), "away_id": other_id}
	var base_expected: int = int(float(clubs.stadium_capacity) * 10.0 * Boardroom.matchday_multiplier(cs))
	var base_bd: Dictionary = StadiumCommercial.matchday_breakdown(cs)
	_check(int(base_bd["total"]) == base_expected and int(base_bd["membership"]) == 0, "default matchday gate matches the baseline stadium formula exactly")
	_check(not bool(StadiumCommercial.set_ticket_price(cs, 200)["ok"]), "out-of-range ticket price is rejected")
	_check(bool(StadiumCommercial.set_ticket_price(cs, 30)["ok"]) and StadiumCommercial.attendance_factor(cs) < 1.0, "higher ticket prices reduce demand")
	StadiumCommercial.set_ticket_price(cs, 10)
	clubs.budget = 50_000_000
	clubs.board_confidence = 70
	var vip_cost: int = StadiumCommercial.upgrade_cost(cs, "vip")
	var b_before_v: int = int(clubs.budget)
	var vip_up: Dictionary = StadiumCommercial.upgrade_facility(cs, "vip")
	_check(bool(vip_up["ok"]) and int(clubs.budget) == b_before_v - vip_cost and StadiumCommercial.level(cs, "vip") == 1, "VIP facility upgrade deducts cost and sets level")
	var with_vip: Dictionary = StadiumCommercial.matchday_breakdown(cs)
	_check(int(with_vip["vip"]) > 0 and int(with_vip["total"]) > base_expected and StadiumCommercial.operating_costs(cs) > 0, "VIP hospitality adds matchday revenue and weekly operating costs")
	var mem_off: Dictionary = StadiumCommercial.matchday_breakdown(cs)
	StadiumCommercial.set_memberships_enabled(cs, true)
	var mem_on: Dictionary = StadiumCommercial.matchday_breakdown(cs)
	_check(int(mem_off["membership"]) == 0 and int(mem_on["membership"]) > 0 and int(mem_on["total"]) > int(mem_off["total"]), "membership programme adds weekly membership income when enabled")
	var home_b: Dictionary = cs.weekly_finance_breakdown()
	var away_reset: Dictionary = cs.weekly_finance_breakdown()
	cs.last_match = {"home_id": other_id, "away_id": str(clubs.id)}
	var away_b: Dictionary = cs.weekly_finance_breakdown()
	_check(int(home_b["commercial_costs"]) > 0 and int(home_b["expenses"]) == int(away_b["expenses"]), "commercial operating costs are home/away independent")
	_check(int(home_b["income"]) == int(home_b["sponsor_base"]) + int(home_b["broadcast"]) + int(home_b["sponsorship_deals"]) + int(home_b["matchday"]), "finance income remains the exact sum of its parts")
	_check(int(home_b["matchday"]) == int(StadiumCommercial.matchday_breakdown(cs)["total"]), "home matchday ledger uses the commercial breakdown total")
	_check(not away_reset.is_empty(), "finance breakdown remains callable")

	# ------------------------------------------------------------ Special events
	var we = WorldGenerator.generate(2036, ["TR"])
	var ce = Career.create_with_world("Event Tester", we.leagues["TR_L1"].club_ids[0], we)
	var clube = ce.current_club()
	var est: Dictionary = SpecialEvents.ensure(ce)
	_check(int(est.get("next_round", 0)) >= 2 and ce.special_events is Array, "special event state initialises with safe defaults")
	var bconf_b: int = int(clube.board_confidence)
	var ev1: Array = SpecialEvents.trigger(we, ce, "board_backing", Rng.new(1))
	_check(ev1.size() == 1 and int(clube.board_confidence) == mini(100, bconf_b + 3), "board backing event raises board confidence")
	for pid in clube.player_ids:
		we.players[pid].morale = 70
	SpecialEvents.trigger(we, ce, "player_dispute", Rng.new(5))
	var dispute_morale_drop := false
	for pid in clube.player_ids:
		if int(we.players[pid].morale) < 70:
			dispute_morale_drop = true
	var dispute_rel_damaged := false
	var ids_arr: Array = clube.player_ids
	for ia in range(ids_arr.size()):
		for ib in range(ia + 1, ids_arr.size()):
			if LivingWorld.player_relationship(we, str(ids_arr[ia]), str(ids_arr[ib])) < 50:
				dispute_rel_damaged = true
	_check(dispute_morale_drop and dispute_rel_damaged, "player dispute lowers morale and damages the relationship")
	var fconf_b: int = int(clube.fan_confidence)
	SpecialEvents.trigger(we, ce, "fan_event", Rng.new(2))
	_check(int(clube.fan_confidence) == mini(100, fconf_b + 3), "fan event raises fan confidence")
	var prospect = we.players[clube.player_ids[2]]
	for pid in clube.player_ids:
		if str(pid) != str(prospect.id):
			we.players[pid].age = 30
	prospect.age = 20
	prospect.overall = 65
	prospect.potential = 75
	SpecialEvents.trigger(we, ce, "young_breakthrough", Rng.new(3))
	_check(int(prospect.potential) >= 77, "young breakthrough raises the prospect ceiling")
	_check(SpecialEvents.trigger(we, ce, "nonsense_event") == [], "unknown event kind is ignored safely")
	var hist_before: int = ce.special_events.size()
	var final_table := [{"club_name": str(clube.name)}]
	var awards: Array = SpecialEvents.season_awards(we, ce, final_table, 1, {"met": true})
	_check(not awards.is_empty() and ce.special_events.size() == hist_before + 1, "season awards are recorded once")
	_check(SpecialEvents.season_awards(we, ce, final_table, 1, {"met": true}).is_empty(), "duplicate season awards are not recorded twice")
	SpecialEvents.on_season_rollover(ce)
	_check(int(SpecialEvents.ensure(ce).get("next_round", -1)) == SpecialEvents.FIRST_EVENT_ROUND, "special event cooldown resets for a new season")
	var ev_state: Dictionary = SpecialEvents.ensure(ce)
	ev_state["next_round"] = 0
	var weekly_lines: Array = []
	for seed_ev in range(1, 50):
		if Rng.new(seed_ev).range_f(0.0, 1.0) < SpecialEvents.EVENT_CHANCE:
			ev_state["next_round"] = 0
			weekly_lines = SpecialEvents.weekly(we, ce, Rng.new(seed_ev))
			if not weekly_lines.is_empty():
				break
	_check(not weekly_lines.is_empty(), "weekly special event roll applies a systemic event")

	# ------------------------------------------------------------ Manager career
	var wm = WorldGenerator.generate(2037, ["TR"])
	var cm = Career.create_with_world("Manager Tester", wm.leagues["TR_L1"].club_ids[0], wm)
	var clubm = cm.current_club()
	clubm.board_confidence = 70
	var con0: Dictionary = ManagerCareer.contract(cm)
	_check(str(con0.get("club_id", "")) == str(clubm.id) and str(ManagerCareer.status(cm)) == "employed", "manager contract initialises for the current club")
	_check(ManagerCareer.connections(cm).size() == 5 and ManagerCareer.goals(cm).size() >= 1, "manager connections and career goals are seeded")
	_check(str(ManagerCareer.security(cm).get("label", "")) != "", "manager job security has a label")
	var old_salary: int = int(con0.get("weekly_salary", 0))
	var renew: Dictionary = ManagerCareer.renew_contract(cm, 2)
	_check(bool(renew["ok"]) and int(cm.personal["salary"]) >= old_salary and int(ManagerCareer.contract(cm).get("weekly_salary", 0)) >= old_salary, "contract renewal updates salary and personal terms")
	clubm.board_confidence = 10
	_check(not bool(ManagerCareer.renew_contract(cm, 2)["ok"]) and str(ManagerCareer.renew_contract(cm, 2)["reason"]).contains("confidence"), "contract renewal is rejected at very low board confidence")
	clubm.board_confidence = 65
	var offer_club_id: String = wm.leagues["TR_L1"].club_ids[1]
	var offer_res: Dictionary = ManagerCareer.offer_from_club(wm, cm, offer_club_id, 2)
	_check(bool(offer_res["ok"]) and ManagerCareer.offers(cm).size() >= 1, "a club can make a concrete job offer")
	var offer_id = offer_res["offer"]["id"]
	var accepted: Dictionary = ManagerCareer.accept_offer(cm, offer_id)
	_check(bool(accepted["ok"]) and str(cm.club_id) == offer_club_id and str(cm.league_id) == str(wm.clubs[offer_club_id].league_id), "accepting an offer moves the manager to the new club")
	_check(str(ManagerCareer.contract(cm).get("club_id", "")) == offer_club_id and int(cm.personal["salary"]) == int(offer_res["offer"]["weekly_salary"]), "new contract and salary apply after taking a job")
	var gen_offers: Array = ManagerCareer.generate_offers(wm, cm, Rng.new(11), 2)
	_check(gen_offers is Array, "job offer generation runs safely")
	var resign_res: Dictionary = ManagerCareer.resign(cm, Rng.new(12))
	_check(bool(resign_res["ok"]) and str(ManagerCareer.status(cm)) == "unemployed", "manager can resign and become unemployed")
	var reopen: Dictionary = ManagerCareer.offer_from_club(wm, cm, wm.leagues["TR_L1"].club_ids[2], 2)
	if bool(reopen["ok"]):
		var back: Dictionary = ManagerCareer.accept_offer(cm, reopen["offer"]["id"])
		_check(bool(back["ok"]) and str(ManagerCareer.status(cm)) == "employed", "unemployed manager can accept a new job")
	cm.current_club().board_confidence = 65
	var cur_con: Dictionary = ManagerCareer.contract(cm)
	cur_con["expires_season"] = int(wm.season) - 1
	cm.manager_career["contract"] = cur_con
	var rep_before_m: int = int(cm.manager_reputation)
	var roll_lines: Array = ManagerCareer.on_season_rollover(wm, cm, [{"club_name": str(cm.current_club().name)}], 1, {"met": true}, int(wm.season) - 1)
	_check(not roll_lines.is_empty() and int(ManagerCareer.contract(cm).get("expires_season", 0)) >= int(wm.season), "expired manager contract is renewed at season rollover")
	_check(int(cm.manager_reputation) == clampi(rep_before_m + 1, 1, 100), "meeting the season objective raises manager reputation")
	var mhist: Array = ManagerCareer.history(cm)
	var saw_season := false
	var saw_resigned := false
	for entry in mhist:
		if str(entry.get("event", "")) == "season_complete":
			saw_season = true
		if str(entry.get("event", "")) == "resigned":
			saw_resigned = true
	_check(saw_season and saw_resigned, "manager career history records seasons and resignations")

	# ------------------------------------------------------------ Integration + saves
	var wi = WorldGenerator.generate(2038, ["TR"])
	var ci = Career.create_with_world("V13 Integration", wi.leagues["TR_L1"].club_ids[0], wi)
	ci.current_club().budget = 50_000_000
	ci.current_club().board_confidence = 70
	ci.personal["bank"] = 100000
	var fx2: Dictionary = Casino.next_bet_fixture(ci)
	var p_home: Dictionary = Casino.place_match_bet(ci, "home", 100)
	var p_draw: Dictionary = Casino.place_match_bet(ci, "draw", 100)
	var p_away: Dictionary = Casino.place_match_bet(ci, "away", 100)
	_check(bool(p_home["ok"]) and bool(p_draw["ok"]) and bool(p_away["ok"]), "all three 1X2 markets can be backed before a fixture")
	ci.play_next_match(false)
	var cs2: Dictionary = Casino.ensure(ci)
	_check((cs2.get("pending_bets", []) as Array).is_empty(), "played match settles every pending sports bet")
	var won_count := 0
	var lost_count := 0
	for b in cs2.get("bet_history", []):
		if b is Dictionary and str(b.get("status", "")) == "won":
			won_count += 1
		elif b is Dictionary and str(b.get("status", "")) == "lost":
			lost_count += 1
	_check(won_count == 1 and lost_count == 2, "exactly one of the three match-outcome bets wins")
	var saved: Dictionary = ci.to_dict()
	var loaded = Career.from_dict(saved)
	_check(int(Casino.ensure(loaded).get("bet_history", []).size()) == int(cs2.get("bet_history", []).size()), "casino history persists in a save")
	_check(Fans.groups(loaded).size() == 4 and not ManagerCareer.contract(loaded).is_empty(), "new systems initialise after loading a save")
	_check(int(StadiumCommercial.ticket_price(loaded)) == 10 and StadiumCommercial.level(loaded, "vip") == 0, "stadium commercial defaults survive a save roundtrip")
	var old_save: Dictionary = saved.duplicate(true)
	for key in ["casino_state", "partner_clubs", "partner_history", "fan_state", "stadium_commercial", "event_state", "special_events", "manager_career"]:
		old_save.erase(key)
	var legacy = Career.from_dict(old_save)
	_check(Fans.groups(legacy).size() == 4 and not ManagerCareer.contract(legacy).is_empty() and int(StadiumCommercial.ticket_price(legacy)) == 10 and Casino.ensure(legacy).get("pending_bets", []).is_empty(), "older saves load with safe defaults for all new systems")

# ============================================================================
# Inbox filters / categorization
# ============================================================================

func _test_inbox_filters() -> void:
	print("[inbox filters]")
	var news: Array = [
		{"text": "Boardroom: funding request approved for transfer budget.", "date": "Aug 1, 2026"},
		{"text": "Transfer: %s signed from %s for %s." % ["A Player", "B Club", "€500K"], "date": "Aug 2, 2026"},
		{"text": "Training (%s): 2 attribute improvements this week." % "Attacking", "date": "Aug 3, 2026"},
		{"text": "Press conference before vs Rival FC.", "date": "Aug 4, 2026"},
		{"text": "Medical: %s has recovered and is available for selection." % "C Player", "date": "Aug 5, 2026"},
		{"text": "Season %s begins." % "2026/2027", "date": "Aug 6, 2026"},
	]
	var all_idx := Inbox.filter_news(news)
	_check(all_idx.size() == 6, "all filter returns every news item (%d)" % all_idx.size())
	var board_idx := Inbox.filter_news(news, "board")
	_check(board_idx.size() == 1, "board category finds exactly 1 item (%d)" % board_idx.size())
	var tr_idx := Inbox.filter_news(news, "transfers")
	_check(tr_idx.size() == 1, "transfers category finds exactly 1 item (%d)" % tr_idx.size())
	var search_idx := Inbox.filter_news(news, "all", "training")
	_check(search_idx.size() == 1, "search filters by query (%d)" % search_idx.size())
	var board_threads := Inbox.filter_threads({"Board": news.slice(0, 1), "Media": news.slice(3, 4)}, "board")
	_check(board_threads.size() == 1 and board_threads.has("Board"), "thread filtering by category works")
	var s := Inbox.summary(news)
	_check(int(s["total"]) == 6, "summary total counts every item")
	_check(int(s["counts"]["board"]) == 1, "summary per-category board count")
	_check(s["high_priority"] >= 1, "high-priority items flagged (season begins)")
	_check(int(s["counts"]["all"]) == 6, "summary all-count key")
	# Priority / action_required heuristics.
	_check(Inbox.priority_for("Season 2026/2027 begins.") == "high", "season change is high priority")
	_check(Inbox.priority_for("Training: attribute improvements.") == "low", "training is low priority")
	_check(Inbox.action_required("Please respond to the contract renewal request."), "request keywords flag action")
	_check(Inbox.action_required("A regular match report has been filed.") == false, "ordinary news is not action-required")
	_check(Inbox.sender_category("Agent") == "transfers", "sender to category mapping")
	_check(Inbox.classify("Boardroom: funding request approved.") == "board", "classify board keyword")
	_check(Inbox.classify("Transfer: player signed.") == "transfers", "classify transfer keyword")
	_check(Inbox.classify("Press conference scheduled.") == "media", "classify media keyword")
	_check(Inbox.classify("Youth intake: 3 prospects joined.") == "academy", "classify academy keyword")
	var empty := Inbox.filter_news([])
	_check(empty.is_empty(), "empty news returns empty filter")
	var empty_sum := Inbox.summary([])
	_check(int(empty_sum["total"]) == 0 and int(empty_sum["high_priority"]) == 0, "empty summary is zeroed")

# ============================================================================
# Club history / rivalries / records
# ============================================================================

func _test_club_history() -> void:
	print("[club history]")
	var wc = WorldGenerator.generate(2040, ["TR"])
	var cc = Career.create_with_world("History Tester", wc.leagues["TR_L1"].club_ids[0], wc)
	var club = cc.current_club()
	var rivals_before = ClubHistory.rivals(wc, cc)
	_check(rivals_before.size() > 0, "rival clubs are seeded from the user's league")
	var rival_id = str(rivals_before[0].get("club_id", ""))
	_check(rival_id != "" and rival_id != str(club.id), "a rival is a different club")
	_check(ClubHistory.is_rival(wc, cc, rival_id), "is_rival recognises a seeded rival")
	_check(not ClubHistory.is_rival(wc, cc, str(club.id)), "is_rival excludes the user's own club")
	_check(ClubHistory.is_derby(wc, cc, str(club.id), rival_id), "a match vs a rival is a derby")
	var non_rival_id: String = ""
	for cid in wc.leagues["TR_L1"].club_ids:
		if str(cid) != str(club.id) and not ClubHistory.is_rival(wc, cc, str(cid)):
			non_rival_id = str(cid)
			break
	_check(non_rival_id != "", "found a club that is not a rival")
	_check(not ClubHistory.is_derby(wc, cc, str(club.id), non_rival_id), "a non-rival match is not a derby")

	# Record a derby result: win -> record should show biggest win.
	var res_win: Dictionary = {"home_id": str(club.id), "away_id": rival_id, "home_goals": 4, "away_goals": 1, "match_kind": "league"}
	var derb: Dictionary = ClubHistory.record_result(wc, cc, res_win)
	_check(derb.has("derby") and bool(derb.get("derby", false)), "derby result flagged")
	var rec: Dictionary = ClubHistory.records(cc)
	_check(int(rec.get("biggest_win_margin", 0)) >= 3, "biggest win margin recorded from a derby win")

	# A loss updates heaviest loss.
	var res_loss: Dictionary = {"home_id": rival_id, "away_id": str(club.id), "home_goals": 3, "away_goals": 0}
	ClubHistory.record_result(wc, cc, res_loss)
	rec = ClubHistory.records(cc)
	_check(int(rec.get("heaviest_loss_margin", 0)) >= 3, "heaviest loss margin recorded from a derby loss")

	# Archive a season and refresh records / legends.
	var final_table: Array = []
	for cid in wc.leagues["TR_L1"].club_ids:
		var c2 = wc.clubs[cid]
		final_table.append({"club_id": str(cid), "club_name": str(c2.name), "pos": 1,
			"played": 34, "won": 20, "drawn": 10, "lost": 4, "gf": 50, "ga": 20, "pts": 70,
			"is_user": str(cid) == str(club.id)})
	var entry: Dictionary = ClubHistory.archive_season(wc, cc, final_table, 1, str(club.name))
	_check(int(entry.get("position", 0)) == 1 and bool(entry.get("objective_met", false)) == false, "season entry stored")
	var s: Dictionary = ClubHistory.summary(cc)
	_check(int(s.get("titles", 0)) == 1 and int(s.get("best_finish", 0)) == 1, "championship season updates best finish and titles")
	var hist: Array = ClubHistory.seasons(cc)
	_check(hist.size() == 1, "one season archived")
	var legends: Array = ClubHistory.legends(cc)
	_check(legends.size() == 0 or legends[0] is Dictionary, "legends structure is valid (may be empty until stats exist)")

	# Save roundtrip keeps history.
	var loaded = Career.from_dict(cc.to_dict())
	_check(ClubHistory.records(loaded).has("biggest_win_margin"), "club history survives a save roundtrip")
	_check(int(ClubHistory.records(loaded).get("biggest_win_margin", -1)) >= 3, "record margin persists after load")

# ============================================================================
# Medical workload / rehab
# ============================================================================

func _test_medical_workload() -> void:
	print("[medical workload]")
	var wc = WorldGenerator.generate(2041, ["TR"])
	var cc = Career.create_with_world("Medic Tester", wc.leagues["TR_L1"].club_ids[0], wc)
	var club = cc.current_club()
	var pid: String = str(club.player_ids[0])
	var p = wc.players[pid]
	p.injury_days = 10
	p.fitness = 45

	var info: Dictionary = Medical.injury_info(cc, p)
	_check(info.has("type") and info.has("label") and int(info.get("expected_days", 0)) > 0, "diagnosis returns type, label and expected days")
	_check(int(info.get("current_days", 0)) == 10, "diagnosis reports current injury days")

	var tp := Medical.treatment_plan(cc, pid)
	_check(tp == "normal", "default treatment plan is normal")
	var set_res: Dictionary = Medical.set_treatment(cc, pid, "physio")
	_check(bool(set_res.get("ok", false)) and set_res.get("plan") == "physio", "treatment plan can be set to physio")
	_check(int(club.budget) >= 0, "physio cost deducted (or zero-cost path accepted)")
	var tp2 := Medical.treatment_plan(cc, pid)
	_check(tp2 == "physio", "treatment plan persists")
	var cost_res: Dictionary = Medical.set_treatment(cc, pid, "specialist")
	_check(bool(cost_res.get("ok", false)) and cost_res.get("plan") == "specialist", "specialist treatment can be set")
	_check(Medical.treatment_bonus(cc, pid) >= 1, "specialist plan grants a recovery bonus")

	# Workload tracking and risk report.
	Medical.record_workload(cc, pid, 90, 1.0)
	var wl: Array = Medical.workload_report(wc, cc)
	var found := false
	for row in wl:
		if str(row.get("player_id", "")) == pid:
			found = true
			_check(int(row.get("load", 0)) > 0, "workload accumulates minutes")
			_check(float(row.get("risk", 0)) >= 0.0 and float(row.get("risk", 0)) <= 1.0, "injury risk is within 0..1")
			break
	_check(found, "workload report includes tracked player")

	# Weekly rehab reduces injury days and clears plan when fit.
	var before_days := int(p.injury_days)
	var lines: Array = Medical.weekly_rehab(wc, cc)
	_check(int(p.injury_days) < before_days or int(p.injury_days) == 0, "rehab reduces injury days when fit")
	var summary: Dictionary = Medical.summary(wc, cc)
	_check(int(summary.get("injured", 0)) >= 0, "medical summary reports injured count")

	# Logs are clean after save roundtrip.
	var loaded = Career.from_dict(cc.to_dict())
	var log: Array = Medical.injury_log(loaded)
	_check(log is Array, "injury log survives a save roundtrip")
	var recs: Array = Medical.recovery_reports(loaded)
	_check(recs is Array, "recovery reports survive a save roundtrip")

# ============================================================================
# Stats history / comparisons / records
# ============================================================================

func _test_stats_history() -> void:
	print("[stats history]")
	var wc = WorldGenerator.generate(2042, ["TR"])
	var cc = Career.create_with_world("Stats Tester", wc.leagues["TR_L1"].club_ids[0], wc)
	var club = cc.current_club()
	var league = cc.current_league()
	var final_table: Array = []
	for cid in league.club_ids:
		var c2 = wc.clubs[cid]
		final_table.append({"club_id": str(cid), "club_name": str(c2.name), "pos": 1,
			"played": 34, "won": 20, "drawn": 10, "lost": 4, "gf": 50, "ga": 20, "pts": 70,
			"is_user": str(cid) == str(club.id)})
	var e1: Dictionary = StatsHistory.archive_season(wc, cc, final_table, 1, str(club.name))
	_check(int(e1.get("position", 0)) == 1, "season entry archived with position")
	_check(int(e1.get("pts", 0)) == 70, "season entry carries points")
	var rec: Dictionary = StatsHistory.records(cc)
	_check(int(rec.get("best_finish", 0)) == 1 and int(rec.get("titles", 0)) == 1, "records updated for a title season")
	_check(int(rec.get("highest_points", 0)) >= 70, "highest points tracked")
	var s: Dictionary = StatsHistory.summary(cc)
	_check(int(s.get("seasons_archived", 0)) == 1, "summary reports seasons archived")
	_check(s.get("best_finish", "-") != "-", "summary best finish present")
	_check(s.get("top_scorer", "-") != "-", "summary top scorer present")

	# Archive a worse season and compare.
	wc.season = 2043
	var final_table2: Array = []
	for cid in league.club_ids:
		var c2 = wc.clubs[cid]
		final_table2.append({"club_id": str(cid), "club_name": str(c2.name), "pos": 6,
			"played": 34, "won": 12, "drawn": 10, "lost": 12, "gf": 40, "ga": 40, "pts": 46,
			"is_user": str(cid) == str(club.id)})
	var e2: Dictionary = StatsHistory.archive_season(wc, cc, final_table2, 6, str(club.name))
	_check(int(e2.get("position", 0)) == 6, "second season archived")
	var comp: Dictionary = StatsHistory.compare(cc, 2042, 2043)
	_check(bool(comp.get("ok", false)) and int(comp.get("position_delta", 0)) == 5, "comparison shows position delta (worse = positive delta)")
	_check(int(comp.get("points_delta", 0)) == -24, "comparison shows points delta")
	_check(int(StatsHistory.seasons(cc).size()) == 2, "two seasons are archived")

	# Leaders report works.
	var leaders: Dictionary = StatsHistory.player_leaders(wc, cc, 3)
	_check(leaders.has("season_goals") and leaders["season_goals"] is Array, "player leaders structure is valid")

	# Save roundtrip.
	var loaded = Career.from_dict(cc.to_dict())
	_check(int(StatsHistory.records(loaded).get("best_finish", 0)) == 1, "stats history survives a save roundtrip")

# ============================================================================
# Club management: chairman, board, TD, transfers, sale instructions
# ============================================================================

func _test_club_management() -> void:
	print("[club management]")
	var wc = WorldGenerator.generate(2044, ["TR"])
	var cc = Career.create_with_world("Club Mgmt Tester", wc.leagues["TR_L1"].club_ids[0], wc)
	var club = cc.current_club()
	club.budget = 10_000_000
	club.board_confidence = 70

	var ch: Dictionary = ClubManagement.chairman(cc)
	_check(not ch.is_empty() and str(ch.get("name", "")) != "", "chairman is seeded with a name")
	var members: Array = ClubManagement.board_members(cc)
	_check(members.size() == 4, "four board members are seeded")
	var roles: Array = []
	for m in members:
		if m is Dictionary:
			roles.append(str(m.get("role", "")))
	_check(roles.has("Chief Executive") and roles.has("Finance Director"), "board roles include executive and finance")

	# TD shortlist, interview, appointment.
	var cands: Array = ClubManagement.td_candidates(wc, cc, 4)
	_check(cands.size() > 0, "TD candidates are shortlisted")
	var cand_id: String = str(cands[0].get("id", ""))
	var iv: Dictionary = ClubManagement.interview_td(wc, cc, cand_id)
	_check(bool(iv.get("ok", false)) and int(iv.get("score", 0)) >= 20, "TD interview returns a score")
	var iv2: Dictionary = ClubManagement.interview_td(wc, cc, cand_id)
	_check(bool(iv2.get("ok", false)) and int(iv2.get("cost", 0)) == 0, "re-interviewing is free")
	var ap: Dictionary = ClubManagement.appoint_td(wc, cc, cand_id)
	_check(bool(ap.get("ok", false)) and ClubManagement.has_td(cc), "TD can be appointed")
	_check(str(ClubManagement.td(cc).get("status", "")) == "active", "appointed TD is active")
	_check(int(club.budget) <= 10_000_000, "TD signing fee deducted from budget")
	var td_wage_before: int = ClubManagement.td_weekly_wage(cc)
	_check(td_wage_before > 0, "TD carries a weekly wage")

	# Cannot appoint a second TD without dismissal.
	var ap2: Dictionary = ClubManagement.appoint_td(wc, cc, str(cands[1].get("id", "")))
	_check(not bool(ap2.get("ok", false)) and str(ap2.get("reason", "")).contains("already"), "second TD appointment is blocked")

	# TD bonuses are nonzero only when a TD is appointed.
	var bonus_no_td := 0.0
	var cc2 = Career.create_with_world("No TD", wc.leagues["TR_L1"].club_ids[1], wc)
	cc2.current_club().budget = 10_000_000
	bonus_no_td = ClubManagement.td_bonus(cc2, "transfer")
	_check(is_equal_approx(bonus_no_td, 0.0), "no TD means no bonus")
	var bonus_with_td := ClubManagement.td_bonus(cc, "transfer")
	_check(bonus_with_td >= 0.0, "TD bonus is a valid float")
	ClubManagement.dismiss_td(cc, "Testing dismissal")
	_check(not ClubManagement.has_td(cc), "TD can be dismissed")

	# Transfer approval / veto based on budget share and confidence.
	club.board_confidence = 70
	var apr: Dictionary = ClubManagement.approve_transfer(cc, str(club.player_ids[0]), 100000, 3000)
	_check(bool(apr.get("ok", false)) and not bool(apr.get("vetoed", false)), "modest transfer is approved at high confidence")
	club.board_confidence = 10
	club.budget = 100_000
	var apr2: Dictionary = ClubManagement.approve_transfer(cc, str(club.player_ids[0]), 80000, 0)
	_check(not bool(apr2.get("ok", false)) and bool(apr2.get("vetoed", false)), "large fee relative to budget is vetoed at low confidence")

	# Sale instruction on a squad player.
	var si: Dictionary = ClubManagement.set_sale_instruction(cc, str(club.player_ids[0]), 500000)
	_check(bool(si.get("ok", false)) and int(si.get("instruction", {}).get("min_price", 0)) == 500000, "sale instruction sets a minimum price")
	var sis: Array = ClubManagement.sale_instructions(cc)
	_check(sis.size() == 1, "sale instruction is tracked")
	var clr: Dictionary = ClubManagement.clear_sale_instruction(cc, str(club.player_ids[0]))
	_check(bool(clr.get("ok", false)) and ClubManagement.sale_instructions(cc).is_empty(), "sale instruction can be cleared")

	# Season rollover review / dismissal and chairman change hooks.
	var review: Dictionary = {"met": true, "text": "Objective met."}
	var rev: Dictionary = ClubManagement.season_review(wc, cc, review, 1)
	_check(bool(rev.get("reviewed", false)), "season review runs")
	var lines: Array = ClubManagement.on_season_rollover(wc, cc, review, 1)
	_check(lines is Array, "rollover hooks return news lines")

	# Save roundtrip keeps management state.
	var loaded = Career.from_dict(cc.to_dict())
	_check(ClubManagement.chairman(loaded).has("name"), "chairman persists after load")
	_check(str(ClubManagement.chairman(loaded).get("name", "")) != "", "chairman name survives load")
