extends SceneTree
## Headless test runner for the UFU core.
## Run: godot --headless --path godot --script res://tests/run_tests.gd

const Rng = preload("res://scripts/core/rng.gd")
const Names = preload("res://scripts/data/names.gd")
const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const LeagueSim = preload("res://scripts/sim/league_sim.gd")
const MatchEngine = preload("res://scripts/sim/match_engine.gd")
const Career = preload("res://scripts/core/career.gd")
const SaveSystem = preload("res://scripts/core/save_system.gd")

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
	_test_rng()
	_test_world()
	_test_match_engine()
	_test_league_sim()
	_test_career_and_save()
	_test_season_rollover()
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
	SaveSystem.delete_slot(7)
	_check(SaveSystem.load_slot(7).is_empty(), "deleted slot no longer loads")


func _test_season_rollover() -> void:
	print("[season rollover]")
	var w = WorldGenerator.generate(31337, ["TR"])
	var club_id: String = w.leagues["TR_L1"].club_ids[2]
	var career = Career.create_with_world("Rollover Tester", club_id, w)
	var age_before: int = w.players[w.clubs[club_id].player_ids[0]].age
	var guard := 0
	while not career.season_over() and guard < 40:
		career.play_next_match()
		guard += 1
	_check(career.season_over(), "season completes after all rounds")
	_check(guard == 30, "season took 30 matchdays")
	var season_before: int = w.season
	career.start_next_season()
	_check(w.season == season_before + 1, "world season incremented")
	_check(career.current_league().round_index == 0, "new season starts at round 0")
	_check(w.players[w.clubs[club_id].player_ids[0]].age == age_before + 1, "players aged by one year")
	_check(career.season_archive.size() == 1, "season archived")
	_check(not career.next_fixture().is_empty(), "new season has fixtures")
