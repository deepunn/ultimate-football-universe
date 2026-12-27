extends RefCounted
## Youth competitions (U19/U21): youth prospects from each club's academy play
## in age-group leagues. Youth match participation feeds individual development
## and can lead to promotion to the senior squad. All youth matches use the
## positional engine with youth-rated players, so results are real simulation
## outcomes, not fabricated numbers.

const PlayerData = preload("res://scripts/data/player.gd")
const ClubData = preload("res://scripts/data/club.gd")
const Transfers = preload("res://scripts/core/transfers.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")
const Rng = preload("res://scripts/core/rng.gd")

const YOUTH_AGE_MAX := 21        # U21: players 21 or under
const YOUTH_SQUAD_MIN := 11      # minimum outfield + GK for a youth match
const YOUTH_SQUAD_MAX := 22
const YOUTH_LEAGUE_NAME := "U21 League"
const YOUTH_MATCH_MINUTES := 90

## ------------------------------------------------------------------ youth team setup

static func youth_squad(world, club, career) -> Array:
	## Returns the youth squad (prospect ids) for one club: the user's academy
	## prospects for the user's club, and the club's own under-21 players for
	## every other club (never another club's academy).
	var out: Array = []
	if world == null or club == null:
		return out
	if career != null and str(club.id) == str(career.club_id):
		for pid in career.youth_ids:
			if not world.players.has(pid):
				continue
			var p = world.players[pid]
			if p == null:
				continue
			if int(p.age) > YOUTH_AGE_MAX or int(p.injury_days) > 0:
				continue
			out.append(pid)
	else:
		var senior_ids: Array = club.player_ids
		for pid in senior_ids:
			if not world.players.has(pid):
				continue
			var p = world.players[pid]
			if p == null:
				continue
			if int(p.age) > YOUTH_AGE_MAX or int(p.injury_days) > 0:
				continue
			out.append(pid)
	return out


static func youth_squad_for_club(world, career, club, rng, allow_trialists: bool = true) -> Array:
	## Match-ready youth squad for one club. The user's club is topped up from
	## its under-21 senior players and, if still short of eleven, with academy
	## trialists that join the academy and persist in the save.
	var out: Array = youth_squad(world, club, career)
	if club == null or world == null:
		return out
	var is_user: bool = career != null and str(club.id) == str(career.club_id)
	if not is_user:
		return out.slice(0, YOUTH_SQUAD_MAX)
	for pid in club.player_ids:
		if out.size() >= YOUTH_SQUAD_MAX:
			break
		if out.has(pid) or not world.players.has(pid):
			continue
		var p = world.players[pid]
		if int(p.age) <= YOUTH_AGE_MAX and int(p.injury_days) == 0:
			out.append(pid)
	if allow_trialists and out.size() < YOUTH_SQUAD_MIN and career != null:
		var Youth = load("res://scripts/core/youth.gd")
		var need: int = YOUTH_SQUAD_MIN - out.size()
		var ids: Array = Youth.generate(world, club, rng, need)
		for pid in ids:
			career.youth_ids.append(pid)
			out.append(pid)
	return out


static func youth_lineup(world, youth_ids: Array) -> Array:
	## Pick a starting XI (plus subs) from the youth squad. Prioritizes older
	## and higher-rated prospects.
	var ids: Array = []
	for pid in youth_ids:
		if world != null and world.players.has(pid) and world.players[pid] != null:
			ids.append(pid)
	ids.sort_custom(func(a, b):
		var pa = world.players[a]
		var pb = world.players[b]
		if int(pa.age) != int(pb.age):
			return int(pa.age) > int(pb.age)
		return int(pa.overall) > int(pb.overall)
	)
	var xi: Array = []
	for i in range(mini(YOUTH_SQUAD_MAX, ids.size())):
		xi.append(ids[i])
	return xi


## ------------------------------------------------------------------ fixtures

static func build_youth_fixtures(club_ids: Array, rng) -> Array:
	## Double round-robin fixtures for a youth league.
	var ids: Array = club_ids.duplicate()
	rng.shuffle(ids)
	var n: int = ids.size()
	if n < 2:
		return []
	if n % 2 == 1:
		ids.append("")
		n += 1
	var half: int = n - 1
	var rotation: Array = ids.duplicate()
	var first_half: Array = []
	for r in range(half):
		var round_pairs: Array = []
		for i in range(n / 2):
			var a: String = rotation[i]
			var b: String = rotation[n - 1 - i]
			if a == "" or b == "":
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


## ------------------------------------------------------------------ match simulation

static func simulate_youth_match(world, home_ids: Array, away_ids: Array, rng) -> Dictionary:
	## Simulate a youth match between two clubs' youth squads using the
	## positional engine. Returns a match result dictionary compatible with
	## the career match result format.
	if world == null or rng == null:
		return {"home_goals": 0, "away_goals": 0, "events": [], "stats": {}, "player_stats": {}}
	var home_lineup: Array = youth_lineup(world, home_ids)
	var away_lineup: Array = youth_lineup(world, away_ids)
	if home_lineup.size() < YOUTH_SQUAD_MIN or away_lineup.size() < YOUTH_SQUAD_MIN:
		return {"home_goals": 0, "away_goals": 0, "events": [], "stats": {}, "player_stats": {}}
	var home_club_id := ""
	var away_club_id := ""
	for pid in home_ids:
		var hp = world.players.get(pid)
		if hp != null and str(hp.club_id) != "":
			home_club_id = str(hp.club_id)
			break
	for pid in away_ids:
		var ap = world.players.get(pid)
		if ap != null and str(ap.club_id) != "":
			away_club_id = str(ap.club_id)
			break
	# Build fake club objects for the positional engine (it needs club.id, tactics, etc.)
	var home_club = _dummy_club(home_club_id, home_lineup, world)
	var away_club = _dummy_club(away_club_id, away_lineup, world)
	var plans: Dictionary = {
		"home": {
			"lineup": home_lineup,
			"subs": [],
			"instructions": {},
			"ai_plan": false,
			"tactics": {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
		},
		"away": {
			"lineup": away_lineup,
			"subs": [],
			"instructions": {},
			"ai_plan": false,
			"tactics": {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
		},
		"weather": {}
	}
	var session: Dictionary = PositionalMatch.start_match(world, home_club, away_club, rng, plans)
	var res: Dictionary = PositionalMatch.finish_match(session, {})
	return res


static func _dummy_club(club_id: String, lineup: Array, world) -> Object:
	## Real ClubData object for the positional engine, carrying the club's
	## identity and the youth lineup. (A plain Object cannot hold properties,
	## so the AI pre-match and engine setup used to fail before kickoff.)
	var real_club = world.clubs.get(club_id) if world != null else null
	var club = ClubData.new()
	club.id = club_id
	club.name = str(real_club.name) if real_club != null else club_id
	club.short_name = str(real_club.short_name) if real_club != null else club_id
	club.city = str(real_club.city) if real_club != null else ""
	club.country = str(real_club.country) if real_club != null else ""
	club.league_id = str(real_club.league_id) if real_club != null else ""
	club.reputation = int(real_club.reputation) if real_club != null else 50
	club.stadium_name = str(real_club.stadium_name) if real_club != null else ""
	club.stadium_capacity = int(real_club.stadium_capacity) if real_club != null else 5000
	club.primary_color = str(real_club.primary_color) if real_club != null else "1B5E3B"
	club.secondary_color = str(real_club.secondary_color) if real_club != null else "D4AF37"
	club.player_ids = lineup.duplicate()
	club.formation = "4-3-3"
	club.tactics = {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
	return club


## ------------------------------------------------------------------ development from match

static func apply_match_development(world, career, match: Dictionary, youth_ids: Array, rng = null) -> Array:
	## Award development to youth players who featured in a match. Playing
	## minutes and good performances (goals, assists, clean sheets) improve
	## attributes faster than academy training alone.
	var lines: Array = []
	if world == null or match.is_empty():
		return lines
	var player_stats: Dictionary = match.get("player_stats", {})
	if rng == null:
		rng = Rng.new(int(world.seed_value) * 29 + int(world.season) * 101 + 7)
	for pid in youth_ids:
		if not world.players.has(pid):
			continue
		if not player_stats.has(pid):
			continue
		var st: Dictionary = player_stats[pid]
		var minutes: int = int(st.get("minutes", 0))
		if minutes <= 0:
			continue
		var p = world.players[pid]
		if p == null or int(p.injury_days) > 0:
			continue
		if int(p.overall) >= int(p.potential):
			continue
		# Playing time itself gives a small chance to improve.
		if minutes >= 45 and rng_chance(rng, 0.20):
			_try_youth_improve(p, _best_attr_for_position(str(p.position)), lines, "Youth: %s improved %s (%d' played)." % [p.short_name(), "%s", minutes], rng)
		# Goals/assists give a bigger boost.
		var acts: Dictionary = st.get("acts", {})
		var goals: int = int(acts.get("goals", 0))
		var assists: int = int(acts.get("assists", 0))
		if goals > 0 and rng_chance(rng, 0.40):
			_try_youth_improve(p, _best_attr_for_position(str(p.position)), lines, "Youth: %s scored %d goal(s) and improved %s." % [p.short_name(), goals, "%s"], rng)
		if assists > 0 and rng_chance(rng, 0.40):
			_try_youth_improve(p, "passing", lines, "Youth: %s made %d assist(s) and improved passing." % [p.short_name(), assists], rng)
		# Clean sheet for defenders/goalkeepers: check the goals conceded by
		# this player's own side (home or away).
		var team: String = str(st.get("team", "home"))
		var conceded: int = int(match.get("away_goals", 0)) if team == "home" else int(match.get("home_goals", 0))
		if (p.position == "GK" or p.position == "DC" or p.position == "DL" or p.position == "DR") and conceded == 0:
			if rng_chance(rng, 0.30):
				var key: String = "reflexes" if p.position == "GK" else "marking"
				_try_youth_improve(p, key, lines, "Youth: %s kept a clean sheet and improved %s." % [p.short_name(), "%s"], rng)
	return lines


static func _try_youth_improve(p, key: String, lines: Array, message: String, rng = null) -> bool:
	if p == null:
		return false
	if not PlayerData.ATTR_INDEX.has(str(key)):
		return false
	if int(p.overall) >= int(p.potential):
		return false
	var before: int = int(p.attr(key))
	if before >= 95 or before >= int(p.potential):
		return false
	p.set_attr(key, before + 1)
	var new_overall: int = p.compute_overall()
	if new_overall > int(p.potential) + 1:
		p.set_attr(key, before)
		p.overall = p.compute_overall()
		return false
	p.overall = new_overall
	p.recompute_value()
	if message.find("%s") != -1:
		lines.append(message % key.replace("_", " "))
	else:
		lines.append(message)
	return true


static func _best_attr_for_position(pos: String) -> String:
	if pos == "GK":
		return "reflexes"
	if pos == "DC":
		return "marking"
	if pos == "DL" or pos == "DR":
		return "crossing"
	if pos == "DM":
		return "tackling"
	if pos == "MC":
		return "passing"
	if pos == "ML" or pos == "MR":
		return "dribbling"
	if pos == "AMC":
		return "vision"
	if pos == "AML" or pos == "AMR":
		return "finishing"
	if pos == "ST":
		return "finishing"
	return "passing"


static func rng_chance(rng, p: float) -> bool:
	## Deterministic chance: uses the weekly rng passed by the caller.
	if rng == null:
		rng = Rng.new(1)
	return rng.chance(p)


## ------------------------------------------------------------------ league table

static func init_youth_table(club_ids: Array) -> Array:
	var table: Array = []
	for cid in club_ids:
		table.append({
			"club_id": cid, "played": 0, "won": 0, "drawn": 0, "lost": 0,
			"gf": 0, "ga": 0, "gd": 0, "pts": 0, "pos": 0
		})
	return table


static func apply_result(table: Array, home_id: String, away_id: String, hg: int, ag: int) -> void:
	var ht = null
	var at = null
	for row in table:
		if row["club_id"] == home_id:
			ht = row
		if row["club_id"] == away_id:
			at = row
	if ht == null or at == null:
		return
	ht["played"] = int(ht["played"]) + 1
	at["played"] = int(at["played"]) + 1
	ht["gf"] = int(ht["gf"]) + hg
	ht["ga"] = int(ht["ga"]) + ag
	at["gf"] = int(at["gf"]) + ag
	at["ga"] = int(at["ga"]) + hg
	if hg > ag:
		ht["won"] = int(ht["won"]) + 1
		ht["pts"] = int(ht["pts"]) + 3
		at["lost"] = int(at["lost"]) + 1
	elif ag > hg:
		at["won"] = int(at["won"]) + 1
		at["pts"] = int(at["pts"]) + 3
		ht["lost"] = int(ht["lost"]) + 1
	else:
		ht["drawn"] = int(ht["drawn"]) + 1
		at["drawn"] = int(at["drawn"]) + 1
		ht["pts"] = int(ht["pts"]) + 1
		at["pts"] = int(at["pts"]) + 1
	ht["gd"] = int(ht["gf"]) - int(ht["ga"])
	at["gd"] = int(at["gf"]) - int(at["ga"])


## ------------------------------------------------------------------ youth league state

static func _new_state(world, career) -> Dictionary:
	var league = career.current_league()
	var ids: Array = league.club_ids.duplicate()
	return {"season": int(world.season), "league_id": str(league.id), "table": init_youth_table(ids), "results": [], "week": 0}


static func league_state(world, career) -> Dictionary:
	## Current season's youth league state carried on the career (persisted in
	## saves). Old saves without the field start a fresh state.
	var st = career.youth_league
	if typeof(st) != TYPE_DICTIONARY:
		st = {}
	var league = career.current_league() if career != null else null
	if league == null or world == null:
		return st
	if int(st.get("season", -1)) != int(world.season) or str(st.get("league_id", "")) != str(league.id) or not st.get("table", []) is Array:
		st = _new_state(world, career)
		career.youth_league = st
	return st


## ------------------------------------------------------------------ weekly advance

static func advance_week(world, career, rng) -> Array:
	## Advance youth competitions by one week: the user's U21 youth side plays
	## a real simulated match against an opponent from the same league, the
	## result updates the youth league table and history, individual match
	## development applies, and news lines are returned.
	var lines: Array = []
	if world == null or career == null or rng == null:
		return lines
	var club = career.current_club()
	if club == null:
		return lines
	var st: Dictionary = league_state(world, career)
	var squad: Array = youth_squad_for_club(world, career, club, rng, true)
	if squad.size() < YOUTH_SQUAD_MIN:
		# Not enough youth players for a match; just train them.
		for pid in squad:
			if not world.players.has(pid):
				continue
			var p = world.players[pid]
			if p == null or int(p.injury_days) > 0:
				continue
			if int(p.overall) < int(p.potential) and rng.chance(0.15):
				var key: String = _best_attr_for_position(str(p.position))
				if PlayerData.ATTR_INDEX.has(key) and int(p.attr(key)) < 95 and int(p.attr(key)) < int(p.potential):
					var before: int = int(p.attr(key))
					p.set_attr(key, before + 1)
					var new_overall: int = p.compute_overall()
					if new_overall <= int(p.potential) + 1:
						p.overall = new_overall
						p.recompute_value()
					else:
						p.set_attr(key, before)
						p.overall = p.compute_overall()
		return lines
	var league = career.current_league()
	if league == null:
		return lines
	var opp_ids: Array = []
	for cid in league.club_ids:
		if str(cid) != str(club.id):
			opp_ids.append(str(cid))
	if opp_ids.is_empty():
		return lines
	var week: int = int(st.get("week", 0))
	var opp_id: String = str(opp_ids[week % opp_ids.size()])
	var opp_club = world.clubs.get(opp_id)
	var opp_squad: Array = youth_squad_for_club(world, career, opp_club, rng, false)
	var temp_ids: Array = []
	if opp_squad.size() < YOUTH_SQUAD_MIN:
		var exclude: Array = squad.duplicate()
		for yid in career.youth_ids:
			if not exclude.has(yid):
				exclude.append(yid)
		for pid in _generate_opponent_squad(world, rng, exclude):
			if not opp_squad.has(pid):
				opp_squad.append(pid)
			if opp_squad.size() >= YOUTH_SQUAD_MAX:
				break
	if opp_squad.size() < YOUTH_SQUAD_MIN:
		# Small squads get temporary youth fillers for this match only; they
		# are removed again after the simulation so they never pollute the world.
		var Youth = load("res://scripts/core/youth.gd")
		var filler_club = opp_club if opp_club != null else club
		var need_opp: int = YOUTH_SQUAD_MIN - opp_squad.size()
		var fill: Array = Youth.generate(world, filler_club, rng, need_opp)
		for pid in fill:
			opp_squad.append(pid)
			temp_ids.append(pid)
	var res: Dictionary = simulate_youth_match(world, squad, opp_squad, rng)
	for pid in temp_ids:
		world.players.erase(pid)
	# Apply development to the user's youth players who featured.
	var dev: Array = apply_match_development(world, career, res, squad, rng)
	for line in dev:
		lines.push_back(line)
	var hg: int = int(res.get("home_goals", 0))
	var ag: int = int(res.get("away_goals", 0))
	var outcome: String = "drew with"
	if hg > ag:
		outcome = "beat"
	elif ag > hg:
		outcome = "lost to"
	var opp_name: String = str(opp_club.name) if opp_club != null else opp_id
	var table: Array = st.get("table", [])
	if not table is Array:
		table = init_youth_table(league.club_ids.duplicate())
	apply_result(table, str(club.id), opp_id, hg, ag)
	st["week"] = week + 1
	st["table"] = table
	var results: Array = st.get("results", [])
	if not results is Array:
		results = []
	results.push_front({"week": week + 1, "opponent": opp_name, "opponent_id": opp_id, "hg": hg, "ag": ag,
		"home": str(club.name), "season": int(world.season)})
	if results.size() > 24:
		results.resize(24)
	st["results"] = results
	lines.append("Youth (%s): %s %s %s %d-%d." % [YOUTH_LEAGUE_NAME, club.name, outcome, opp_name, hg, ag])
	return lines


static func sorted_table(table: Array) -> Array:
	## Table sorted by points, goal difference, goals scored and club id.
	var rows: Array = table.duplicate()
	rows.sort_custom(func(a, b):
		if int(a["pts"]) != int(b["pts"]):
			return int(a["pts"]) > int(b["pts"])
		if int(a["gd"]) != int(b["gd"]):
			return int(a["gd"]) > int(b["gd"])
		if int(a["gf"]) != int(b["gf"]):
			return int(a["gf"]) > int(b["gf"])
		return str(a["club_id"]) < str(b["club_id"]))
	for i in range(rows.size()):
		rows[i]["pos"] = i + 1
	return rows


static func _generate_opponent_squad(world, rng, exclude: Array = []) -> Array:
	## Fallback opponent youth squad from unattached players of the right age.
	var out: Array = []
	var ex := {}
	for e in exclude:
		ex[str(e)] = true
	for pid in world.players.keys():
		if ex.has(str(pid)):
			continue
		var p = world.players[pid]
		if p == null:
			continue
		if str(p.club_id) != "":
			continue
		if int(p.age) > YOUTH_AGE_MAX:
			continue
		if int(p.injury_days) > 0:
			continue
		out.append(pid)
		if out.size() >= YOUTH_SQUAD_MAX * 2:
			break
	out.sort_custom(func(a, b):
		var pa = world.players[a]
		var pb = world.players[b]
		if int(pa.overall) != int(pb.overall):
			return int(pa.overall) > int(pb.overall)
		return str(a) < str(b)
	)
	return out.slice(0, YOUTH_SQUAD_MAX)
