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
const PlayerRealism = preload("res://scripts/core/player_realism.gd")

const SQUAD_TEMPLATE := ["GK", "GK", "DC", "DC", "DC", "DC", "DL", "DL", "DR", "DR", "DM", "DM",
	"MC", "MC", "MC", "MC", "AMC", "AMC", "AML", "AML", "AMR", "ST", "ST", "ST"]

const KIT_COLORS := ["1B5E3B", "B71C1C", "1A237E", "F9A825", "4A148C", "00695C", "E65100", "37474F",
	"0D47A1", "880E4F", "2E7D32", "5D4037", "C62828", "283593", "00838F", "6A1B9A"]

const STADIUM_SUFFIXES := ["Arena", "Stadium", "Park", "Stadyumu", "Stadion", "Stadio", "Stade"]

const REAL_DATA_PATH := "res://data/world_real.json"
static var _real_source: Dictionary = {}
static var _real_ready := false
static var _real_summary: Dictionary = {}
static var _real_players: Array = []    # idx -> [first, last, nat, pos, num, base_age, club_id, club_rep, league_strength]
static var _real_club_ids: Array = []
static var _pos_masks := {}


static func real_source() -> Dictionary:
	## Parses the shipped real-world database once and caches the raw structure.
	if _real_source.is_empty():
		var txt := FileAccess.get_file_as_string(REAL_DATA_PATH)
		var parsed = JSON.parse_string(txt)
		if typeof(parsed) == TYPE_DICTIONARY:
			_real_source = parsed
	return _real_source


static func _ensure_real_index() -> void:
	if _real_ready:
		return
	var src := real_source()
	_real_players.clear()
	_real_club_ids.clear()
	for ldef in src.get("leagues", []):
		var strength := int(ldef.get("strength", 70))
		for cdef in ldef.get("clubs", []):
			var cid := str(cdef["id"])
			var rep := int(cdef.get("reputation", 50))
			_real_club_ids.append(cid)
			for e in cdef.get("players", []):
				_real_players.append([str(e[0]), str(e[1]), str(e[2]), str(e[3]), int(e[4]), int(e[5]), cid, rep, strength])
	_real_ready = true


static func real_player_count() -> int:
	_ensure_real_index()
	return _real_players.size()


static func real_world_available() -> bool:
	return not real_source().is_empty()


static func real_summary() -> Dictionary:
	## Cached counts of the shipped database for menu/dashboard labels.
	if _real_summary.is_empty():
		var src := real_source()
		var clubs := 0
		var players := 0
		for ldef in src.get("leagues", []):
			clubs += ldef.get("clubs", []).size()
			for cdef in ldef.get("clubs", []):
				players += cdef.get("players", []).size()
		_real_summary = {
			"countries": src.get("countries", []).size(),
			"leagues": src.get("leagues", []).size(),
			"clubs": clubs, "players": players,
		}
	return _real_summary


static func _traits(seed_value: int, idx: int) -> Dictionary:
	## Deterministic per-player traits derived from the world seed and player index.
	var h: int = (seed_value * 1103515245 + idx * 2654435761 + 12345) & 0x7FFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	h = h ^ (h >> 16)
	return {
		"foot": "Left" if (h % 100) < 23 else "Right",
		"personality": {
			"ambition": 20 + ((h >> 3) % 71),
			"loyalty": 20 + ((h >> 9) % 71),
			"temperament": 20 + ((h >> 15) % 71),
			"professionalism": 25 + ((h >> 21) % 71),
		},
	}


static func generate_real(seed_value: int) -> WorldData:
	## Builds the playable world from the shipped real clubs/players database.
	## Names, squads, ages, stadiums and colours are real; attributes, form,
	## finances and value are derived deterministically from the seed.
	var src := real_source()
	_ensure_real_index()
	var rng = Rng.new(seed_value)
	var nr: RandomNumberGenerator = rng._rng
	var world = WorldData.new()
	world.seed_value = seed_value
	world.season = int(src.get("season", 2026))
	world.source = "real"
	world.countries = src.get("countries", []).duplicate(true)
	var player_counter := 0
	for ldef in src.get("leagues", []):
		var league = LeagueData.new()
		league.id = str(ldef["id"])
		league.name = str(ldef["name"])
		league.country = str(ldef["country"])
		league.country_code = str(ldef["country_code"])
		league.tier = int(ldef["tier"])
		league.season = world.season
		league.strength = int(ldef.get("strength", 70))
		for cdef in ldef.get("clubs", []):
			var club = ClubData.new()
			club.id = str(cdef["id"])
			club.name = str(cdef["name"])
			club.short_name = str(cdef.get("short", ""))
			if club.short_name.is_empty():
				club.short_name = _short_name(club.name)
			club.city = str(cdef.get("city", ""))
			club.country = league.country
			club.league_id = league.id
			club.reputation = _real_reputation_anchor(str(cdef.get("name", "")), league.id, int(cdef.get("reputation", 50)))
			club.budget = maxi(2_000_000, int(pow(float(club.reputation), 2.2) * 4000.0))
			club.wage_budget = int(club.budget * 0.02)
			club.stadium_name = str(cdef.get("stadium", ""))
			club.stadium_capacity = maxi(1000, int(cdef.get("capacity", 5000)))
			var colors: Array = cdef.get("colors", [])
			if colors.size() > 0:
				club.primary_color = str(colors[0])
			if colors.size() > 1:
				club.secondary_color = str(colors[1])
			club.formation = ClubData.FORMATIONS[nr.randi_range(0, ClubData.FORMATIONS.size() - 1)]
			club.tactics = {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
			club.board_confidence = 65
			club.fan_confidence = 65
			var wage_bill := 0
			var n_players: int = cdef.get("players", []).size()
			for _i in range(n_players):
				player_counter += 1
				var p = _make_real_player(player_counter, seed_value, club, league.strength, nr)
				world.players[p.id] = p
				club.player_ids.append(p.id)
				wage_bill += p.wage
			# Make sure every club can comfortably pay its real squad.
			club.wage_budget = maxi(int(club.budget * 0.02), int(float(wage_bill) * 1.6))
			world.clubs[club.id] = club
			league.club_ids.append(club.id)
		# Normalize compressed reputation ranges so leagues don't feel flat.
		_normalize_league_reputations(world, league)
		world.leagues[league.id] = league
		world.league_order.append(league.id)
	for lid in world.league_order:
		LeagueSim.start_season(world, world.leagues[lid], Rng.new(LeagueSim.fixture_seed(seed_value, world.season, lid)))
	return world


static func _make_real_player(id: int, seed_value: int, club, league_strength: int, nr: RandomNumberGenerator) -> PlayerData:
	var entry: Array = _real_players[id - 1]
	var p = PlayerData.new()
	p.id = "P%05d" % id
	p.first_name = entry[0]
	p.last_name = entry[1]
	p.country = entry[2]
	p.position = entry[3]
	p.squad_number = entry[4]
	p.age = entry[5]
	p.club_id = club.id
	var tr: Dictionary = _traits(seed_value, id)
	p.foot = tr["foot"]
	p.personality = tr["personality"]
	# Current ability from club reputation, league strength and age curve.
	var base: float = 22.0 + 0.58 * float(club.reputation) + 0.06 * float(league_strength)
	var age_adj := 0.0
	if p.age <= 20:
		age_adj = -3.5
	elif p.age <= 23:
		age_adj = -1.5
	elif p.age <= 30:
		age_adj = 1.0
	elif p.age <= 34:
		age_adj = 0.0
	else:
		age_adj = -2.0
	var target: float = clampf(base + age_adj + nr.randf_range(-7.5, 7.5), 28.0, 92.0)
	p.attrs = _make_attrs_r(p.position, target, nr)
	p.overall = p.compute_overall()
	var upside := 0
	if p.age <= 20:
		upside = nr.randi_range(8, 20)
	elif p.age <= 23:
		upside = nr.randi_range(5, 14)
	elif p.age <= 27:
		upside = nr.randi_range(2, 8)
	elif p.age <= 30:
		upside = nr.randi_range(0, 3)
	p.potential = clampi(p.overall + upside, p.overall, 96)
	p.recompute_value()
	p.contract_years = nr.randi_range(1, 5)
	p.morale = nr.randi_range(55, 85)
	p.form = nr.randi_range(45, 75)
	p.fitness = 100
	p.leadership = PlayerRealism.initial_leadership(p)
	p.confidence = PlayerRealism.initial_confidence(p)
	return p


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


static func _normalize_league_reputations(world, league) -> void:
	## Some source leagues have a compressed reputation range (everyone 58-70),
	## which makes table/match outcomes feel samey. Stretch gently around the
	## mean while preserving order and anchored clubs.
	var reps: Array = []
	for cid in league.club_ids:
		if world.clubs.has(cid):
			reps.append(float(world.clubs[cid].reputation))
	if reps.size() < 4:
		return
	var rmin: float = reps[0]
	var rmax: float = reps[0]
	var sum := 0.0
	for r in reps:
		rmin = minf(rmin, r)
		rmax = maxf(rmax, r)
		sum += r
	var mean: float = sum / float(reps.size())
	var spread: float = rmax - rmin
	# Only fix obviously compressed leagues; leave healthy spreads alone.
	if spread >= 18.0:
		return
	var target_spread: float = 20.0
	var scale: float = target_spread / maxf(spread, 1.0)
	# Keep within a sensible band relative to league strength.
	var floor_r: float = clampf(mean - 14.0, 35.0, 85.0)
	var ceil_r: float = clampf(mean + 14.0, 45.0, 96.0)
	for cid in league.club_ids:
		if not world.clubs.has(cid):
			continue
		var c = world.clubs[cid]
		var nr: float = mean + (float(c.reputation) - mean) * scale
		c.reputation = clampi(int(round(nr)), int(floor_r), int(ceil_r))
		# Keep budget consistent with the adjusted reputation.
		c.budget = maxi(2_000_000, int(pow(float(c.reputation), 2.2) * 4000.0))
		c.wage_budget = maxi(int(c.budget * 0.02), int(c.wage_budget))


static func _real_reputation_anchor(club_name: String, league_id: String, fallback: int) -> int:
	## Fixes obvious reputation outliers in the shipped real-world snapshot so
	## famous/original clubs keep believable proportions. Only anchors clubs
	## that are clearly wrong; others keep the data value.
	var anchors := {
		"Tottenham Hotspur": 91, "Chelsea": 89, "Liverpool": 93, "Manchester City": 95,
		"Manchester United": 92, "Arsenal": 94, "Newcastle United": 84, "Aston Villa": 84,
		"West Ham United": 80, "Brighton & Hove Albion": 81, "Brentford": 74, "Bournemouth": 73,
		"Crystal Palace": 76, "Fulham": 76, "Everton": 77, "Nottingham Forest": 77,
		"Wolverhampton Wanderers": 78, "Leicester City": 78, "Southampton": 74,
		"Ipswich Town": 72, "Leeds United": 76, "Sunderland": 72, "Burnley": 74,
		"Sheffield United": 73, "Coventry City": 68, "Hull City": 68,
		"FC Barcelona": 95, "Barcelona": 95, "Real Madrid": 96, "Atlético Madrid": 90,
		"Atletico Madrid": 90, "Sevilla": 84, "Real Sociedad": 82, "Athletic Club": 82,
		"Villarreal": 83, "Valencia": 80, "Real Betis": 81,
		"Bayern München": 96, "Bayern Munich": 96, "Borussia Dortmund": 90, "Bayer Leverkusen": 88,
		"RB Leipzig": 86, "Eintracht Frankfurt": 82, "VfB Stuttgart": 82,
		"Juventus": 91, "Inter": 92, "Inter Milan": 92, "AC Milan": 91, "Milan": 91,
		"Napoli": 89, "Roma": 85, "AS Roma": 85, "Lazio": 83, "Atalanta": 84,
		"Paris Saint-Germain": 94, "PSG": 94, "Olympique de Marseille": 84, "Marseille": 84,
		"Olympique Lyonnais": 82, "Lyon": 82, "AS Monaco": 83, "Monaco": 83, "Lille": 81,
		"Ajax": 86, "PSV": 84, "Feyenoord": 82,
		"Benfica": 86, "FC Porto": 86, "Porto": 86, "Sporting CP": 85, "Sporting": 85,
		"Celtic": 78, "Rangers": 78,
		"Galatasaray": 84, "Fenerbahçe": 83, "Fenerbahce": 83, "Beşiktaş": 80, "Besiktas": 80,
		"Trabzonspor": 76,
		"Al Hilal": 84, "Al-Hilal": 84, "Al Nassr": 83, "Al-Nassr": 83, "Al Ahli": 82, "Al-Ahli Saudi FC": 82,
		"Inter Miami": 78, "LA Galaxy": 74,
	}
	if anchors.has(club_name):
		return int(anchors[club_name])
	return fallback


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
	p.leadership = PlayerRealism.initial_leadership(p)
	p.confidence = PlayerRealism.initial_confidence(p)
	return p


static func _pos_mask(pos: String) -> PackedByteArray:
	if not _pos_masks.has(pos):
		var weights: Dictionary = PlayerData.POSITION_WEIGHTS[pos]
		var mask := PackedByteArray()
		mask.resize(PlayerData.ATTR_KEYS.size())
		var gk_keys: Array = PlayerData.GK_KEYS
		for i in range(PlayerData.ATTR_KEYS.size()):
			var key: String = PlayerData.ATTR_KEYS[i]
			if weights.has(key):
				mask[i] = 0
			elif key in gk_keys:
				mask[i] = 1
			else:
				mask[i] = 2
		_pos_masks[pos] = mask
	return _pos_masks[pos]


static func _make_attrs(pos: String, target: float, rng) -> PackedByteArray:
	return _make_attrs_r(pos, target, rng._rng)


static func _make_attrs_r(pos: String, target: float, nr: RandomNumberGenerator) -> PackedByteArray:
	var mask := _pos_mask(pos)
	var out := PackedByteArray()
	out.resize(PlayerData.ATTR_KEYS.size())
	var is_gk: bool = pos == "GK"
	for i in range(PlayerData.ATTR_KEYS.size()):
		var m: int = mask[i]
		var v := 0.0
		if m == 0:
			v = target + nr.randf_range(-7.0, 7.0)
		elif m == 1:
			if is_gk:
				v = target - 5.0 + nr.randf_range(-6.0, 6.0)
			else:
				v = target - 55.0 + nr.randf_range(-8.0, 8.0)
		elif is_gk:
			v = target - 15.0 + nr.randf_range(-8.0, 8.0)
		else:
			v = target - 10.0 + nr.randf_range(-8.0, 8.0)
		out[i] = clampi(int(round(v)), 5, 99)
	return out
