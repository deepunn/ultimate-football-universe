extends RefCounted
## League simulation: fixtures, round simulation, standings and season rollover.

const Rng = preload("res://scripts/core/rng.gd")
const MatchEngine = preload("res://scripts/sim/match_engine.gd")


static func build_fixtures(club_ids: Array, rng) -> Array:
	## Double round-robin (circle method). Returns rounds of [home_id, away_id] pairs.
	var ids: Array = club_ids.duplicate()
	rng.shuffle(ids)
	var n: int = ids.size()
	if n < 2:
		return []
	if n % 2 == 1:
		ids.append("BYE")
		n += 1
	var half: int = n - 1
	var rotation: Array = ids.duplicate()
	var first_half: Array = []
	for r in range(half):
		var round_pairs: Array = []
		for i in range(int(n / 2)):
			var a: String = rotation[i]
			var b: String = rotation[n - 1 - i]
			if a == "BYE" or b == "BYE":
				continue
			if r % 2 == 0:
				round_pairs.append([a, b])
			else:
				round_pairs.append([b, a])
		first_half.append(round_pairs)
		var last = rotation[n - 1]
		for i in range(n - 1, 1, -1):
			rotation[i] = rotation[i - 1]
		rotation[1] = last
	var second_half: Array = []
	for r in range(half):
		var rp: Array = []
		for pair in first_half[r]:
			rp.append([pair[1], pair[0]])
		second_half.append(rp)
	return first_half + second_half


static func fixture_seed(seed_value: int, season: int, league_id: String) -> int:
	return seed_value * 7 + season * 7919 + hash(league_id)


static func start_season(world, league, rng, fast_forward: bool = false, reset_player_stats: bool = true) -> void:
	if league == null:
		return
	league.round_index = 0
	league.season = world.season
	league.init_table()
	var club_ids: Array = league.club_ids if league.club_ids != null else []
	league.fixtures = build_fixtures(club_ids, rng)
	# Clear season stats for all players (including free agents), not only those
	# currently rostered in this league's clubs. Skipped in fast-forward mode
	# (test scenarios) because iterating 100K+ players per league is too slow.
	if reset_player_stats and not fast_forward:
		for pid in world.players.keys():
			var p = world.players.get(pid)
			if p == null:
				continue
			p.season_stats = {"apps": 0, "goals": 0, "assists": 0}


static func simulate_round(world, league, rng, user_result: Dictionary = {}) -> Array:
	## Simulates the current round. If user_result is provided it replaces the
	## simulated result for that exact fixture. Returns all match results.
	var results: Array = []
	if league == null or league.is_season_over():
		return results
	var fixtures: Array = league.fixtures if league.fixtures != null else []
	if league.round_index < 0 or league.round_index >= fixtures.size():
		return results
	var round_pairs: Array = fixtures[league.round_index]
	for pair in round_pairs:
		if pair == null or pair.size() < 2:
			continue
		var home = world.clubs.get(pair[0])
		var away = world.clubs.get(pair[1])
		if home == null or away == null:
			continue
		var res: Dictionary
		if not user_result.is_empty() and str(user_result.get("home_id", "")) == home.id and str(user_result.get("away_id", "")) == away.id:
			res = user_result
		else:
			res = MatchEngine.simulate(world, home, away, rng)
		league.apply_result(home.id, away.id, int(res["home_goals"]), int(res["away_goals"]))
		results.append(res)
	league.round_index += 1
	# Weekly recovery for everyone: fitness returns and injuries heal for AI
	# clubs too (the user's squad additionally benefits from the medical centre).
	weekly_recovery(world, league)
	return results


static func weekly_recovery(world, league) -> void:
	## One week of rest for every player in a league: fitness returns and
	## injuries heal (3 days per week, plus the user's medical centre bonus
	## applied separately by Boardroom.medical_weekly).
	if league == null or league.club_ids == null:
		return
	for cid in league.club_ids:
		var club = world.clubs.get(cid)
		if club == null or club.player_ids == null:
			continue
		for pid in club.player_ids:
			var p = world.players.get(pid)
			if p == null:
				continue
			# Older or less naturally fit players recover a touch slower.
			var recovery: int = 6
			var nat_fit: int = int(p.attr("natural_fitness"))
			if nat_fit <= 0:
				nat_fit = 50
			if p.age >= 32 or nat_fit < 45:
				recovery = 5
			elif p.age <= 24 and nat_fit >= 65:
				recovery = 7
			if int(p.injury_days) > 0:
				# Injured players heal over time but regain match fitness more slowly.
				p.injury_days = maxi(0, int(p.injury_days) - 3)
				p.fitness = mini(100, int(p.fitness) + maxi(3, recovery - 2))
			else:
				p.fitness = mini(100, int(p.fitness) + 6)


static func advance_season(world, rng, fast_forward: bool = false) -> void:
	## Ages players, applies development/decline, resets morale, starts new seasons.
	# Lower divisions can have more rounds than the user's league: finish them
	# so every table is final before promotion/relegation.
	for lid in world.league_order:
		var lg = world.leagues.get(lid)
		if lg == null:
			continue
		if fast_forward:
			# Skip remaining match simulations; mark all divisions as season over
			# for fast test scenarios. Promotion/relegation still runs on the
			# current tables.
			lg.round_index = lg.fixtures.size() if typeof(lg.fixtures) == TYPE_ARRAY else 0
			continue
		var guard := 0
		while not lg.is_season_over() and guard < 200:
			var before_round := int(lg.round_index)
			simulate_round(world, lg, Rng.new(world.seed_value * 97 + lg.season * 131 + lg.round_index * 7919 + hash(lid)))
			if int(lg.round_index) == before_round:
				break
			guard += 1
	promote_relegate(world)
	world.season += 1
	if not fast_forward:
		for pid in world.players.keys():
			var p = world.players.get(pid)
			if p == null:
				continue
			p.age += 1
			# Development toward potential while young; decline after 31.
			if p.age <= 27:
				if p.overall < p.potential:
					var growth: int = 1 + (1 if p.personality.get("professionalism", 50) > 65 and rng.chance(0.5) else 0)
					_grow_player(p, growth, rng)
			elif p.age >= 32:
				_decline_player(p, rng)
			if p.contract_years > 0:
				p.contract_years -= 1
			p.morale = rng.range_i(55, 85)
			p.form = rng.range_i(45, 70)
			p.fitness = 100
			p.injury_days = 0
			p.season_stats = {"apps": 0, "goals": 0, "assists": 0}
			p.set_attr("natural_fitness", int(p.attr("natural_fitness")))
			p.overall = p.compute_overall()
			p.recompute_value()
	for lid in world.league_order:
		var lg = world.leagues.get(lid)
		if lg == null:
			continue
		# Player season stats are already reset once above; avoid repeating per league.
		start_season(world, lg, Rng.new(fixture_seed(world.seed_value, world.season, lid)), fast_forward, false)


static func promote_relegate(world) -> Array:
	## Swaps the bottom three of each division with the top three of the
	## division below it, within the same country. Returns the moves made.
	var by_country := {}
	for lid in world.league_order:
		var lg = world.leagues.get(lid)
		if lg == null:
			continue
		var cc: String = str(lg.country_code)
		if not by_country.has(cc):
			by_country[cc] = []
		by_country[cc].append(lg)
	var moves: Array = []
	for cc in by_country.keys():
		var leagues: Array = by_country[cc]
		if leagues.size() < 2:
			continue
		leagues.sort_custom(func(a, b):
			if int(a.tier) != int(b.tier):
				return int(a.tier) < int(b.tier)
			return str(a.id) < str(b.id))
		for k in range(leagues.size() - 1):
			var upper = leagues[k]
			var lower = leagues[k + 1]
			if upper == null or lower == null:
				continue
			if upper.club_ids == null or lower.club_ids == null:
				continue
			if int(lower.tier) <= int(upper.tier):
				continue
			var n: int = mini(3, mini(int(upper.club_ids.size() / 2), int(lower.club_ids.size() / 2)))
			if n <= 0:
				continue
			var final_up: Array = upper.standings()
			var final_low: Array = lower.standings()
			if final_up == null or final_low == null:
				continue
			if final_up.size() < n or final_low.size() < n:
				n = mini(final_up.size(), final_low.size())
				n = mini(n, 3)
				if n <= 0:
					continue
			var down: Array = final_up.slice(final_up.size() - n)
			var up: Array = final_low.slice(0, n)
			# Prevent accidental overlap (defensive).
			var moved := {}
			for cid in down:
				var id_str := str(cid)
				if moved.has(id_str):
					continue
				moved[id_str] = true
				upper.club_ids.erase(cid)
				if not lower.club_ids.has(cid):
					lower.club_ids.append(cid)
				if world.clubs.has(cid):
					world.clubs[cid].league_id = lower.id
			for cid in up:
				var id_str := str(cid)
				if moved.has(id_str):
					continue
				moved[id_str] = true
				lower.club_ids.erase(cid)
				if not upper.club_ids.has(cid):
					upper.club_ids.append(cid)
				if world.clubs.has(cid):
					world.clubs[cid].league_id = upper.id
			moves.append({"country": cc, "from": upper.id, "to": lower.id, "relegated": down, "promoted": up})
	return moves


static func _grow_player(p, points: int, rng) -> void:
	var w: Dictionary = p.pos_weights()
	var pool: Array = []
	var weights: Array = []
	for key in w.keys():
		pool.append(key)
		weights.append(float(w[key]))
	if pool.is_empty():
		return
	for i in range(points):
		# Prefer position-relevant attributes.
		var idx: int = rng.weighted_index(weights)
		if idx < 0 or idx >= pool.size():
			idx = 0
		var key: String = pool[idx]
		p.set_attr(key, int(p.attr(key)) + 1)


static func _decline_player(p, rng) -> void:
	var phys: Array = ["pace", "acceleration", "stamina", "agility", "balance", "jumping"]
	for i in range(rng.range_i(1, 3)):
		var key: String = rng.pick(phys)
		p.set_attr(key, int(p.attr(key)) - 1)
