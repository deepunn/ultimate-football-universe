extends RefCounted
## Deterministic fictional football world generator.
## Real country names, fictional clubs, cities, staff and players.

const Rng = preload("res://scripts/core/rng.gd")
const Names = preload("res://scripts/data/names.gd")
const WorldData = preload("res://scripts/data/world.gd")
const ClubData = preload("res://scripts/data/club.gd")
const PlayerData = preload("res://scripts/data/player.gd")
const LeagueData = preload("res://scripts/data/league.gd")
const LeagueSim = preload("res://scripts/sim/league_sim.gd")

const SQUAD_TEMPLATE := ["GK", "GK", "DC", "DC", "DC", "DC", "DL", "DL", "DR", "DR", "DM", "DM",
	"MC", "MC", "MC", "MC", "AMC", "AMC", "AML", "AML", "AMR", "ST", "ST", "ST"]

const KIT_COLORS := ["1B5E3B", "B71C1C", "1A237E", "F9A825", "4A148C", "00695C", "E65100", "37474F",
	"0D47A1", "880E4F", "2E7D32", "5D4037", "C62828", "283593", "00838F", "6A1B9A"]

const STADIUM_SUFFIXES := ["Arena", "Stadium", "Park", "Stadyumu", "Stadion", "Stadio", "Stade"]


static func generate(seed_value: int, country_codes: Array = [], clubs_per_league: int = 16) -> WorldData:
	var rng = Rng.new(seed_value)
	var world = WorldData.new()
	world.seed_value = seed_value
	world.season = 2026
	var player_counter := 0
	var used_club_names := {}
	var country_defs: Array = []
	if country_codes.is_empty():
		country_defs = Names.COUNTRIES
	else:
		for code in country_codes:
			country_defs.append(Names.country_by_code(code))

	for cdef in country_defs:
		var code: String = cdef["code"]
		world.countries.append({"code": code, "name": cdef["name"]})
		for league_def in cdef["leagues"]:
			var tier: int = int(league_def["tier"])
			var league_id := "%s_L%d" % [code, tier]
			var league = LeagueData.new()
			league.id = league_id
			league.name = str(league_def["name"])
			league.country = str(cdef["name"])
			league.country_code = code
			league.tier = tier
			league.season = world.season

			var cities: Array = cdef["cities"].duplicate()
			rng.shuffle(cities)
			for ci in range(clubs_per_league):
				var city: String = cities[ci % cities.size()]
				var club = ClubData.new()
				club.id = "%s_C%02d" % [league_id, ci + 1]
				club.name = _unique_club_name(city, cdef["suffixes"], used_club_names, rng, ci)
				club.short_name = _short_name(club.name)
				club.city = city
				club.country = str(cdef["name"])
				club.league_id = league_id
				if tier == 1:
					club.reputation = rng.range_i(58, 84)
				else:
					club.reputation = rng.range_i(36, 58)
				club.budget = int(pow(float(club.reputation), 2.2) * 4000.0)
				club.wage_budget = int(club.budget * 0.02)
				club.stadium_capacity = 5000 + club.reputation * club.reputation * 4 + rng.range_i(0, 3000)
				var st_prefix = rng.pick(Names.STADIUM_PREFIXES)
				var st_suffix = STADIUM_SUFFIXES[clampi(tier - 1, 0, STADIUM_SUFFIXES.size() - 1)]
				club.stadium_name = "%s %s" % [st_prefix, st_suffix]
				club.primary_color = rng.pick(KIT_COLORS)
				club.secondary_color = "FFFFFF" if rng.chance(0.6) else "D4AF37"
				club.formation = rng.pick(["4-3-3", "4-4-2", "4-2-3-1", "3-5-2"])
				club.tactics = {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
				club.board_confidence = 65
				club.fan_confidence = 65

				# Squad generation
				var numbers: Array = []
				for n in range(1, 36):
					numbers.append(n)
				rng.shuffle(numbers)
				var next_num := 0
				for pos in SQUAD_TEMPLATE:
					player_counter += 1
					var p = _make_player(player_counter, pos, club, cdef, rng)
					p.squad_number = numbers[next_num]
					next_num += 1
					world.players[p.id] = p
					club.player_ids.append(p.id)

				world.clubs[club.id] = club
				league.club_ids.append(club.id)

			world.leagues[league_id] = league
			world.league_order.append(league_id)

	for lid in world.league_order:
		LeagueSim.start_season(world, world.leagues[lid], Rng.new(seed_value + hash(lid)))
	return world


static func _unique_club_name(city: String, suffixes: Array, used: Dictionary, rng, idx: int) -> String:
	var order: Array = suffixes.duplicate()
	rng.shuffle(order)
	for s in order:
		var candidate := "%s %s" % [city, s]
		if not used.has(candidate):
			used[candidate] = true
			return candidate
	var base := "%s %s" % [city, order[0]]
	var n := 2
	while used.has("%s %d" % [base, n]):
		n += 1
	var final_name := "%s %d" % [base, n]
	used[final_name] = true
	return final_name


static func _short_name(full: String) -> String:
	var words := full.split(" ", false)
	var out := ""
	for w in words:
		if out.length() >= 4:
			break
		out += w.substr(0, 1).to_upper()
	if out.is_empty():
		out = full.substr(0, 3).to_upper()
	return out


static func _make_player(id: int, pos: String, club, cdef: Dictionary, rng) -> PlayerData:
	var p = PlayerData.new()
	p.id = "P%05d" % id
	p.first_name = rng.pick(cdef["first"])
	p.last_name = rng.pick(cdef["last"])
	p.country = str(cdef["name"])
	p.position = pos
	p.club_id = club.id
	p.foot = "Left" if rng.chance(0.24) else "Right"
	p.age = rng.range_i(17, 34)
	p.personality = {
		"ambition": rng.range_i(20, 90),
		"loyalty": rng.range_i(20, 90),
		"temperament": rng.range_i(20, 90),
		"professionalism": rng.range_i(25, 95),
	}

	var target: float = 30.0 + float(club.reputation) * 0.55 + rng.range_f(-7.0, 9.0)
	target = clampf(target, 32.0, 90.0)
	p.attrs = _make_attrs(pos, target, rng)
	p.overall = p.compute_overall()

	# Potential: younger players have more room to grow.
	var upside := 0
	if p.age <= 23:
		upside = rng.range_i(4, 16)
	elif p.age <= 27:
		upside = rng.range_i(1, 8)
	elif p.age <= 30:
		upside = rng.range_i(0, 3)
	p.potential = clampi(p.overall + upside, p.overall, 95)

	# Market value (EUR), age curve and potential premium.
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
	var raw_value := pow(float(p.overall), 3.0) * 20.0 * age_factor * pot_factor
	p.value = int(raw_value / 5000.0) * 5000
	p.wage = max(500, int(p.value * 0.002 / 100.0) * 100)
	p.contract_years = rng.range_i(1, 5)
	p.morale = rng.range_i(55, 85)
	p.form = rng.range_i(45, 75)
	p.fitness = 100
	return p


static func _make_attrs(pos: String, target: float, rng) -> Dictionary:
	var weights: Dictionary = PlayerData.POSITION_WEIGHTS[pos]
	var attrs := {}
	for group in PlayerData.ATTR_GROUPS.keys():
		for key in PlayerData.ATTR_GROUPS[group]:
			var v := 0.0
			if weights.has(key):
				v = target + rng.range_f(-7.0, 7.0)
			elif group == "goalkeeping":
				if pos == "GK":
					v = target - 5.0 + rng.range_f(-6.0, 6.0)
				else:
					v = target - 55.0 + rng.range_f(-8.0, 8.0)
			elif pos == "GK":
				v = target - 15.0 + rng.range_f(-8.0, 8.0)
			else:
				v = target - 10.0 + rng.range_f(-8.0, 8.0)
			attrs[key] = clampi(int(round(v)), 5, 99)
	return attrs
