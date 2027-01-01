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
	"MC", "MC", "MC", "ML", "ML", "MR", "MR", "AMC", "AML", "AML", "AMR", "ST"]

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
		if typeof(ldef) != TYPE_DICTIONARY:
			continue
		var strength := int(ldef.get("strength", 70))
		for cdef in ldef.get("clubs", []):
			if typeof(cdef) != TYPE_DICTIONARY:
				continue
			var cid := str(cdef.get("id", ""))
			if cid.is_empty():
				continue
			var rep := int(cdef.get("reputation", 50))
			_real_club_ids.append(cid)
			var players_arr = cdef.get("players", [])
			if typeof(players_arr) != TYPE_ARRAY:
				continue
			for e in players_arr:
				if typeof(e) != TYPE_ARRAY or e.size() < 6:
					_real_players.append(["Unknown", "Player", "", "MC", 0, 24, cid, rep, strength])
					continue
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
		var leagues_raw = src.get("leagues", [])
		if typeof(leagues_raw) == TYPE_ARRAY:
			for ldef in leagues_raw:
				if typeof(ldef) != TYPE_DICTIONARY:
					continue
				var clubs_raw = ldef.get("clubs", [])
				if typeof(clubs_raw) != TYPE_ARRAY:
					continue
				clubs += clubs_raw.size()
				for cdef in clubs_raw:
					if typeof(cdef) == TYPE_DICTIONARY:
						var parr = cdef.get("players", [])
						if typeof(parr) == TYPE_ARRAY:
							players += parr.size()
		var countries_raw = src.get("countries", [])
		_real_summary = {
			"countries": countries_raw.size() if typeof(countries_raw) == TYPE_ARRAY else 0,
			"leagues": leagues_raw.size() if typeof(leagues_raw) == TYPE_ARRAY else 0,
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
	if src.is_empty():
		push_warning("WorldGenerator.generate_real: real world source is missing or invalid.")
		return world
	var countries_raw = src.get("countries", [])
	world.countries = countries_raw.duplicate(true) if typeof(countries_raw) == TYPE_ARRAY else []
	var player_counter := 0
	var leagues_raw = src.get("leagues", [])
	if typeof(leagues_raw) != TYPE_ARRAY:
		return world
	for ldef in leagues_raw:
		if typeof(ldef) != TYPE_DICTIONARY:
			continue
		var league_id := str(ldef.get("id", ""))
		if league_id.is_empty():
			var n: int = world.leagues.size() + 1
			league_id = "L_%d" % n
			while world.leagues.has(league_id) or world.league_order.has(league_id):
				n += 1
				league_id = "L_%d" % n
		if world.leagues.has(league_id) or world.league_order.has(league_id):
			push_warning("WorldGenerator.generate_real: duplicate league id '%s', skipping." % league_id)
			continue
		var league = LeagueData.new()
		league.id = league_id
		league.name = str(ldef.get("name", league.id))
		league.country = str(ldef.get("country", ""))
		league.country_code = str(ldef.get("country_code", ""))
		league.tier = maxi(1, int(ldef.get("tier", 1)))
		league.season = world.season
		league.strength = clampi(int(ldef.get("strength", 70)), 1, 100)
		var league_club_defs: Array = []
		var clubs_raw = ldef.get("clubs", [])
		if typeof(clubs_raw) != TYPE_ARRAY:
			clubs_raw = []
		for cdef in clubs_raw:
			if typeof(cdef) != TYPE_DICTIONARY:
				continue
			var club = ClubData.new()
			var base_cid := str(cdef.get("id", ""))
			if base_cid.is_empty():
				continue
			var cid := base_cid
			var dup_n := 2
			while world.clubs.has(cid):
				cid = "%s_%d" % [base_cid, dup_n]
				dup_n += 1
			club.id = cid
			club.name = str(cdef.get("name", club.id))
			club.short_name = str(cdef.get("short", ""))
			if club.short_name.is_empty():
				club.short_name = _short_name(club.name)
			club.city = str(cdef.get("city", ""))
			club.country = league.country
			club.league_id = league.id
			club.reputation = _real_reputation_anchor(club.name, league.id, int(cdef.get("reputation", 50)))
			club.budget = maxi(2_000_000, int(pow(float(club.reputation), 2.2) * 4000.0))
			club.wage_budget = int(club.budget * 0.02)
			club.stadium_name = str(cdef.get("stadium", ""))
			club.stadium_capacity = maxi(1000, int(cdef.get("capacity", 5000)))
			var colors_raw = cdef.get("colors", [])
			if typeof(colors_raw) == TYPE_ARRAY and colors_raw.size() > 0:
				club.primary_color = str(colors_raw[0])
			if typeof(colors_raw) == TYPE_ARRAY and colors_raw.size() > 1:
				club.secondary_color = str(colors_raw[1])
			club.tactics = {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
			club.board_confidence = 65
			club.fan_confidence = 65
			world.clubs[club.id] = club
			league.club_ids.append(club.id)
			league_club_defs.append(cdef)
		# Normalize compressed reputation ranges so leagues don't feel flat.
		_normalize_league_reputations(world, league)
		_reapply_real_reputation_anchors(world, league)
		# Generate players after final reputations so squad strength matches club level.
		# RNG consumption order is preserved per club: formation pick, then players.
		for i in range(league.club_ids.size()):
			var cid := str(league.club_ids[i])
			if not world.clubs.has(cid):
				continue
			var club = world.clubs[cid]
			var cdef: Dictionary = league_club_defs[i] if i < league_club_defs.size() and typeof(league_club_defs[i]) == TYPE_DICTIONARY else {}
			club.formation = ClubData.FORMATIONS[nr.randi_range(0, ClubData.FORMATIONS.size() - 1)]
			# Budget may have been adjusted by normalization; keep it consistent.
			club.budget = maxi(2_000_000, int(pow(float(club.reputation), 2.2) * 4000.0))
			var wage_bill := 0
			var players_raw = cdef.get("players", [])
			var n_players: int = players_raw.size() if typeof(players_raw) == TYPE_ARRAY else 0
			for _j in range(n_players):
				player_counter += 1
				var p = _make_real_player(player_counter, seed_value, club, league.strength, nr)
				if p == null:
					continue
				world.players[p.id] = p
				club.player_ids.append(p.id)
			# Normalize squad numbers/positions and guarantee minimal GK coverage.
			_ensure_squad_sanity(club, world, nr)
			for pid in club.player_ids:
				if world.players.has(str(pid)):
					wage_bill += int(world.players[str(pid)].wage)
			# Make sure every club can comfortably pay its real squad.
			club.wage_budget = maxi(int(club.budget * 0.02), int(float(wage_bill) * 1.6))
		world.leagues[league.id] = league
		world.league_order.append(league.id)
	for lid in world.league_order:
		LeagueSim.start_season(world, world.leagues[lid], Rng.new(LeagueSim.fixture_seed(seed_value, world.season, lid)))
	return world


static func _make_real_player(id: int, seed_value: int, club, league_strength: int, nr: RandomNumberGenerator) -> PlayerData:
	var idx: int = id - 1
	var entry: Array = _real_players[idx] if idx >= 0 and idx < _real_players.size() else ["Free", "Agent", "", "MC", 0, 24, "", 50, 70]
	var p = PlayerData.new()
	p.id = "P%05d" % id
	p.first_name = str(entry[0]) if entry.size() > 0 else "Unknown"
	p.last_name = str(entry[1]) if entry.size() > 1 else "Player"
	p.country = str(entry[2]) if entry.size() > 2 else ""
	var raw_pos := str(entry[3]) if entry.size() > 3 else "MC"
	p.position = raw_pos if PlayerData.POSITION_WEIGHTS.has(raw_pos) else "MC"
	p.squad_number = maxi(0, int(entry[4]) if entry.size() > 4 else 0)
	p.age = clampi(int(entry[5]) if entry.size() > 5 else 24, 15, 45)
	p.club_id = club.id
	var tr: Dictionary = _traits(seed_value, id)
	p.foot = str(tr.get("foot", "Right"))
	p.personality = tr.get("personality", {"ambition": 50, "loyalty": 50, "temperament": 50, "professionalism": 50})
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
	var safe_clubs_per_league: int = clampi(clubs_per_league, 2, 30)
	var country_defs: Array = []
	if country_codes.is_empty():
		country_defs = Names.COUNTRIES
	else:
		for code in country_codes:
			var cdef: Dictionary = Names.country_by_code(str(code))
			if cdef.is_empty():
				continue
			country_defs.append(cdef)
	if country_defs.is_empty():
		country_defs = Names.COUNTRIES

	for cdef in country_defs:
		var code: String = str(cdef.get("code", "XX"))
		world.countries.append({"code": code, "name": str(cdef.get("name", code))})
		var leagues_def_raw = cdef.get("leagues", [])
		var leagues_def: Array = leagues_def_raw if typeof(leagues_def_raw) == TYPE_ARRAY else []
		for league_def in leagues_def:
			if typeof(league_def) != TYPE_DICTIONARY:
				continue
			var tier: int = maxi(1, int(league_def.get("tier", 1)))
			var league_id := "%s_L%d" % [code, tier]
			var league = LeagueData.new()
			league.id = league_id
			league.name = str(league_def.get("name", "%s League %d" % [code, tier]))
			league.country = str(cdef.get("name", code))
			league.country_code = code
			league.tier = tier
			league.season = world.season
			league.strength = 72 if tier == 1 else 58

			var raw_cities_raw = cdef.get("cities", [])
			var raw_cities: Array = raw_cities_raw if typeof(raw_cities_raw) == TYPE_ARRAY else []
			var cities: Array = raw_cities.duplicate()
			if cities.is_empty():
				cities = [str(cdef.get("name", "City"))]
			rng.shuffle(cities)
			for ci in range(safe_clubs_per_league):
				var city: String = str(cities[ci % cities.size()])
				var club = ClubData.new()
				club.id = "%s_C%02d" % [league_id, ci + 1]
				var suffixes_raw = cdef.get("suffixes", ["FC"])
				var suffixes: Array = suffixes_raw if typeof(suffixes_raw) == TYPE_ARRAY else ["FC"]
				club.name = _unique_club_name(city, suffixes, used_club_names, rng, ci)
				club.short_name = _short_name(club.name)
				club.city = city
				club.country = str(cdef.get("name", code))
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
				club.formation = rng.pick(ClubData.FORMATIONS)
				club.tactics = {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
				club.board_confidence = 65
				club.fan_confidence = 65

				# Squad generation
				var numbers: Array = []
				for n in range(1, 100):
					numbers.append(n)
				rng.shuffle(numbers)
				var next_num := 0
				for pos in SQUAD_TEMPLATE:
					player_counter += 1
					var p = _make_player(player_counter, pos, club, cdef, rng)
					p.squad_number = int(numbers[next_num]) if next_num < numbers.size() else next_num + 1
					next_num += 1
					world.players[p.id] = p
					club.player_ids.append(p.id)
				_ensure_squad_sanity(club, world, rng)

				world.clubs[club.id] = club
				league.club_ids.append(club.id)

			world.leagues[league_id] = league
			world.league_order.append(league_id)

	for lid in world.league_order:
		LeagueSim.start_season(world, world.leagues[lid], Rng.new(LeagueSim.fixture_seed(seed_value, world.season, lid)))
	return world


static func _unique_club_name(city: String, suffixes: Array, used: Dictionary, rng, idx: int) -> String:
	var safe_suffixes: Array = suffixes.duplicate() if typeof(suffixes) == TYPE_ARRAY else []
	if safe_suffixes.is_empty():
		safe_suffixes = ["FC"]
	var order: Array = safe_suffixes.duplicate()
	rng.shuffle(order)
	for s in order:
		var candidate := "%s %s" % [city, str(s)]
		if not used.has(candidate):
			used[candidate] = true
			return candidate
	var base := "%s %s" % [city, str(order[0])]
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
	var anchors := _real_reputation_anchors()
	if anchors.has(club_name):
		return int(anchors[club_name])
	return fallback


static func _real_reputation_anchors() -> Dictionary:
	return {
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


static func _reapply_real_reputation_anchors(world, league) -> void:
	## Normalization can flatten anchored clubs; restore known anchors while
	## keeping budgets/wage floors consistent.
	var anchors := _real_reputation_anchors()
	for cid in league.club_ids:
		if not world.clubs.has(cid):
			continue
		var c = world.clubs[cid]
		if not anchors.has(c.name):
			continue
		c.reputation = int(anchors[c.name])
		c.budget = maxi(2_000_000, int(pow(float(c.reputation), 2.2) * 4000.0))
		# Preserve the wage-bill-based floor already computed for the real squad.
		c.wage_budget = maxi(int(c.budget * 0.02), int(c.wage_budget))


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


static func _resolve_nr(rng_like) -> RandomNumberGenerator:
	if rng_like is RandomNumberGenerator:
		return rng_like
	if rng_like != null and typeof(rng_like) == TYPE_OBJECT:
		var inner = rng_like.get("_rng")
		if inner is RandomNumberGenerator:
			return inner
	return null


static func _ensure_squad_sanity(club, world, rng_like = null) -> void:
	## Normalizes positions/numbers and guarantees minimal GK coverage using
	## existing players only (no fabricated names/players).
	if club == null:
		return
	var nr := _resolve_nr(rng_like)
	var seen_numbers := {}
	var gk_count := 0
	var valid_positions: Dictionary = PlayerData.POSITION_WEIGHTS
	for pid in club.player_ids:
		var pid_str := str(pid)
		if pid_str.is_empty() or not world.players.has(pid_str):
			continue
		var p = world.players[pid_str]
		if p == null:
			continue
		if not valid_positions.has(str(p.position)):
			p.position = "MC"
		p.age = clampi(int(p.age), 15, 45)
		var num := int(p.squad_number)
		if num <= 0 or seen_numbers.has(num):
			var candidate := 1
			while seen_numbers.has(candidate):
				candidate += 1
			num = candidate
			p.squad_number = num
		seen_numbers[num] = true
		if str(p.position) == "GK":
			gk_count += 1
	# Ensure at least one goalkeeper by converting an existing outfield player.
	if gk_count == 0 and club.player_ids.size() > 0:
		var target_pid := ""
		for pid in club.player_ids:
			var pid_str := str(pid)
			if pid_str.is_empty() or not world.players.has(pid_str):
				continue
			target_pid = pid_str
			break
		if target_pid != "":
			var p = world.players[target_pid]
			p.position = "GK"
			var target := clampf(float(p.overall), 35.0, 90.0)
			var local_nr := nr
			if local_nr == null:
				local_nr = RandomNumberGenerator.new()
				local_nr.seed = int(hash(target_pid))
			p.attrs = _make_attrs_r("GK", target, local_nr)
			p.overall = p.compute_overall()
			p.potential = maxi(int(p.potential), p.overall)
			p.recompute_value()
			gk_count = 1
	# Ensure a second GK exists when squad is large enough (swap, don't create).
	if gk_count < 2 and club.player_ids.size() >= 18:
		for pid in club.player_ids:
			var pid_str := str(pid)
			if pid_str.is_empty() or not world.players.has(pid_str):
				continue
			var p = world.players[pid_str]
			if str(p.position) == "GK":
				continue
			p.position = "GK"
			var target2 := clampf(float(p.overall), 35.0, 90.0)
			var local_nr2 := nr
			if local_nr2 == null:
				local_nr2 = RandomNumberGenerator.new()
				local_nr2.seed = int(hash(pid_str + "_gk2"))
			p.attrs = _make_attrs_r("GK", target2, local_nr2)
			p.overall = p.compute_overall()
			p.potential = maxi(int(p.potential), p.overall)
			p.recompute_value()
			gk_count += 1
			break


static func _make_player(id: int, pos: String, club, cdef: Dictionary, rng) -> PlayerData:
	var p = PlayerData.new()
	p.id = "P%05d" % id
	var first_names_raw = cdef.get("first", ["Alex"])
	var last_names_raw = cdef.get("last", ["Player"])
	var first_names: Array = first_names_raw if typeof(first_names_raw) == TYPE_ARRAY else ["Alex"]
	var last_names: Array = last_names_raw if typeof(last_names_raw) == TYPE_ARRAY else ["Player"]
	if first_names.is_empty():
		first_names = ["Alex"]
	if last_names.is_empty():
		last_names = ["Player"]
	p.first_name = str(rng.pick(first_names))
	p.last_name = str(rng.pick(last_names))
	p.country = str(cdef.get("name", ""))
	var safe_pos := pos if PlayerData.POSITION_WEIGHTS.has(pos) else "MC"
	p.position = safe_pos
	p.club_id = club.id
	p.foot = "Left" if rng.chance(0.24) else "Right"
	p.age = rng.range_i(17, 34)
	p.personality = {
		"ambition": rng.range_i(20, 90),
		"loyalty": rng.range_i(20, 90),
		"temperament": rng.range_i(20, 90),
		"professionalism": rng.range_i(25, 95),
	}

	var rep := float(club.reputation) if club != null else 50.0
	var target: float = 30.0 + rep * 0.55 + rng.range_f(-7.0, 9.0)
	target = clampf(target, 32.0, 90.0)
	p.attrs = _make_attrs(safe_pos, target, rng)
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

	# Market value (EUR) and wage derived from overall, age and potential.
	p.recompute_value()
	p.contract_years = rng.range_i(1, 5)
	p.morale = rng.range_i(55, 85)
	p.form = rng.range_i(45, 75)
	p.fitness = 100
	p.leadership = PlayerRealism.initial_leadership(p)
	p.confidence = PlayerRealism.initial_confidence(p)
	return p


static func _pos_mask(pos: String) -> PackedByteArray:
	var safe_pos := pos if PlayerData.POSITION_WEIGHTS.has(pos) else "MC"
	if not _pos_masks.has(safe_pos):
		var weights: Dictionary = PlayerData.POSITION_WEIGHTS.get(safe_pos, PlayerData.POSITION_WEIGHTS["MC"])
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
		_pos_masks[safe_pos] = mask
	return _pos_masks[safe_pos]


static func _make_attrs(pos: String, target: float, rng) -> PackedByteArray:
	var nr: RandomNumberGenerator = null
	if rng != null and typeof(rng) == TYPE_OBJECT:
		nr = _resolve_nr(rng)
		if nr == null and rng.get("_rng") is RandomNumberGenerator:
			nr = rng._rng
	return _make_attrs_r(pos, target, nr)


static func _make_attrs_r(pos: String, target: float, nr: RandomNumberGenerator) -> PackedByteArray:
	var safe_pos := pos if PlayerData.POSITION_WEIGHTS.has(pos) else "MC"
	var mask := _pos_mask(safe_pos)
	var out := PackedByteArray()
	out.resize(PlayerData.ATTR_KEYS.size())
	var is_gk: bool = safe_pos == "GK"
	var local_nr := nr
	if local_nr == null:
		local_nr = RandomNumberGenerator.new()
		local_nr.seed = int(hash("%s:%s" % [safe_pos, str(target)]))
	for i in range(PlayerData.ATTR_KEYS.size()):
		var m: int = mask[i]
		var v := 0.0
		if m == 0:
			v = target + local_nr.randf_range(-7.0, 7.0)
		elif m == 1:
			if is_gk:
				v = target - 5.0 + local_nr.randf_range(-6.0, 6.0)
			else:
				v = target - 55.0 + local_nr.randf_range(-8.0, 8.0)
		elif is_gk:
			v = target - 15.0 + local_nr.randf_range(-8.0, 8.0)
		else:
			v = target - 10.0 + local_nr.randf_range(-8.0, 8.0)
		out[i] = clampi(int(round(v)), 5, 99)
	return out
