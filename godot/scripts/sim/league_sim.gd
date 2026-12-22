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
		for i in range(n / 2):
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


static func start_season(world, league, rng) -> void:
	league.round_index = 0
	league.season = world.season
	league.init_table()
	league.fixtures = build_fixtures(league.club_ids, rng)
	for cid in league.club_ids:
		if not world.clubs.has(cid):
			continue
		for pid in world.clubs[cid].player_ids:
			if world.players.has(pid):
				var p = world.players[pid]
				p.season_stats = {"apps": 0, "goals": 0, "assists": 0}


static func simulate_round(world, league, rng, user_result: Dictionary = {}) -> Array:
	## Simulates the current round. If user_result is provided it replaces the
	## simulated result for that exact fixture. Returns all match results.
	var results: Array = []
	if league.is_season_over():
		return results
	var round_pairs: Array = league.fixtures[league.round_index]
	for pair in round_pairs:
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
	# Weekly recovery for everyone.
	for cid in league.club_ids:
		if not world.clubs.has(cid):
			continue
		for pid in world.clubs[cid].player_ids:
			if world.players.has(pid):
				var p = world.players[pid]
				p.fitness = mini(100, p.fitness + 6)
	return results


static func advance_season(world, rng) -> void:
	## Ages players, applies development/decline, resets morale, starts new seasons.
	world.season += 1
	for pid in world.players.keys():
		var p = world.players[pid]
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
		p.attrs["natural_fitness"] = clampi(int(p.attrs.get("natural_fitness", 50)), 5, 99)
		p.overall = p.compute_overall()
		# Recompute value with current overall/age.
		var age_factor := 1.0
		if p.age <= 23:
			age_factor = 1.25
		elif p.age <= 28:
			age_factor = 1.0
		elif p.age <= 31:
			age_factor = 0.7
		elif p.age <= 34:
			age_factor = 0.4
		else:
			age_factor = 0.2
		var pot_factor := 1.0 + float(p.potential - p.overall) * 0.015
		p.value = int(pow(float(p.overall), 3.0) * 20.0 * age_factor * pot_factor / 5000.0) * 5000
	for lid in world.league_order:
		start_season(world, world.leagues[lid], Rng.new(world.seed_value + world.season * 7919 + hash(lid)))


static func _grow_player(p, points: int, rng) -> void:
	var w: Dictionary = p.pos_weights()
	var pool: Array = []
	var weights: Array = []
	for key in w.keys():
		pool.append(key)
		weights.append(float(w[key]))
	for i in range(points):
		# Prefer position-relevant attributes.
		var key: String = pool[rng.weighted_index(weights)]
		p.attrs[key] = clampi(int(p.attrs.get(key, 50)) + 1, 5, 99)


static func _decline_player(p, rng) -> void:
	var phys: Array = ["pace", "acceleration", "stamina", "agility", "balance", "jumping"]
	for i in range(rng.range_i(1, 3)):
		var key: String = rng.pick(phys)
		p.attrs[key] = clampi(int(p.attrs.get(key, 50)) - 1, 5, 99)
