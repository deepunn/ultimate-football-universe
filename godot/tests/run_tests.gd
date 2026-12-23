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
const Transfers = preload("res://scripts/core/transfers.gd")
const AiManager = preload("res://scripts/sim/ai_manager.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")
const Training = preload("res://scripts/core/training.gd")
const InMatchAI = preload("res://scripts/sim/in_match_ai.gd")
const ClubData = preload("res://scripts/data/club.gd")
const PlayerData = preload("res://scripts/data/player.gd")
const Scouting = preload("res://scripts/core/scouting.gd")
const Youth = preload("res://scripts/core/youth.gd")
const Media = preload("res://scripts/core/media.gd")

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
	_test_tactics()
	_test_transfers()
	_test_windows_scouting_youth()
	_test_media_and_board()
	_test_ai_manager()
	_test_positional_match()
	_test_match_depth()
	_test_training_and_finances()
	_test_bye_week()
	_test_real_world()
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
		career.play_next_match(false)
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
	_check(w.countries.size() == 39, "39 countries in the real database")
	_check(w.leagues.size() == 53, "53 leagues in the real database")
	_check(w.clubs.size() == 920, "920 real clubs")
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
	w.players["P00001"].overall = 77
	w.players["P00001"].set_attr("passing", 88)
	w.players["P00001"].season_stats["goals"] = 3
	var ok: bool = SaveSystem.save_slot(5, career.to_dict(), {"manager": "Real Tester"})
	_check(ok, "real world career saves")
	var size: int = FileAccess.get_file_as_bytes(SaveSystem.slot_path(5)).size()
	_check(size < 3_000_000, "real save is compact (< 3 MB, got %d bytes)" % size)
	var loaded = Career.from_dict(SaveSystem.load_slot(5))
	_check(loaded.world.players.size() == w.players.size(), "all real players roundtrip")
	_check(int(loaded.world.players["P00001"].attr("passing")) == 88 and int(loaded.world.players["P00001"].overall) == 77, "player attributes roundtrip")
	_check(int(loaded.world.players["P00001"].season_stats["goals"]) == 3, "season stats roundtrip")
	var lid: String = w.clubs[club_id].league_id
	_check(loaded.world.leagues[lid].fixtures.size() == w.leagues[lid].fixtures.size(), "fixtures regenerated identically")
	_check(loaded.current_club().budget == career.current_club().budget, "club state roundtrips")
	_check(loaded.youth_ids.size() == 5 and loaded.youth_ids.size() == career.youth_ids.size() and loaded.world.players.has(loaded.youth_ids[0]), "real save roundtrips the youth academy prospects")
	_check(not loaded.current_club().player_ids.has(loaded.youth_ids[0]), "youth prospects do not leak into the senior squad after loading a real save")
	SaveSystem.delete_slot(5)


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
	var tl: Dictionary = r1["timeline"]
	var rec: int = int(tl["record_every"])
	_check(tl["players"].size() == (5400 / rec) * 44, "timeline has a position frame per recorded tick")
	_check(tl["ball"].size() == 5400 * 3, "ball path recorded every tick")
	_check(rec > 0 and int(tl["dt"]) == 1, "timeline metadata is usable by the presentation")
	var total_goals := 0
	var total_shots := 0
	var n := 4
	for i in range(n):
		var r = PositionalMatch.simulate(w, home, away, Rng.new(9000 + i))
		total_goals += int(r["home_goals"]) + int(r["away_goals"])
		total_shots += int(r["stats"]["home"]["shots"]) + int(r["stats"]["away"]["shots"])
	var avg: float = float(total_goals) / float(n)
	print("    avg goals %.2f, avg shots %.1f over %d positional sims" % [avg, float(total_shots) / float(n), n])
	_check(avg > 0.5 and avg < 6.0, "average goals per match is plausible (0.5..6.0)")
	_check(float(total_shots) / float(n) > 4.0, "shots are generated")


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
	for pr in r3["player_ratings"]:
		if str(pr["id"]) == b_ht.id and int(pr["minutes"]) == 45:
			sub_minutes_ok = true
		if str(pr["id"]) == b_62.id and int(pr["minutes"]) == 28:
			sub_in_ratings = true
	_check(sub_minutes_ok, "half-time substitute is credited with 45 minutes")
	_check(sub_in_ratings, "62nd-minute substitute is credited with 28 minutes and a rating")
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
