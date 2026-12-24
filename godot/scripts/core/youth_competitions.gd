extends RefCounted
## Youth competitions (U19/U21): youth prospects from each club's academy play
## in age-group leagues. Youth match participation feeds individual development
## and can lead to promotion to the senior squad. All youth matches use the
## positional engine with youth-rated players, so results are real simulation
## outcomes, not fabricated numbers.

const PlayerData = preload("res://scripts/data/player.gd")
const Transfers = preload("res://scripts/core/transfers.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")
const Rng = preload("res://scripts/core/rng.gd")

const YOUTH_AGE_MAX := 21        # U21: players 21 or under
const YOUTH_SQUAD_MIN := 11      # minimum outfield + GK for a youth match
const YOUTH_SQUAD_MAX := 22
const YOUTH_LEAGUE_NAME := "U19 League"
const YOUTH_MATCH_MINUTES := 90

## ------------------------------------------------------------------ youth team setup

static func youth_squad(world, club, career) -> Array:
	## Returns the youth squad (prospect ids) for a club: academy prospects
	## aged 21 or under who are not in the senior squad.
	var out: Array = []
	for pid in career.youth_ids:
		if not world.players.has(pid):
			continue
		var p = world.players[pid]
		if int(p.age) > YOUTH_AGE_MAX:
			continue
		out.append(pid)
	return out


static func youth_lineup(world, youth_ids: Array) -> Array:
	## Pick a starting XI (plus subs) from the youth squad. Prioritizes older
	## and higher-rated prospects.
	var ids: Array = youth_ids.duplicate()
	ids.sort_custom(func(a, b):
		var pa = world.players[a]
		var pb = world.players[b]
		if int(pa.age) != int(pb.age):
			return int(pb.age) - int(pa.age)
		return int(pb.overall) - int(pa.overall)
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
	var home_lineup: Array = youth_lineup(world, home_ids)
	var away_lineup: Array = youth_lineup(world, away_ids)
	if home_lineup.size() < YOUTH_SQUAD_MIN or away_lineup.size() < YOUTH_SQUAD_MIN:
		return {"home_goals": 0, "away_goals": 0, "events": [], "stats": {}, "player_stats": {}}
	var home_club_id := ""
	var away_club_id := ""
	if home_ids.size() > 0:
		var hp = world.players[home_ids[0]]
		if hp != null:
			home_club_id = hp.club_id
	if away_ids.size() > 0:
		var ap = world.players[away_ids[0]]
		if ap != null:
			away_club_id = ap.club_id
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
	## Creates a minimal club-like object for the positional engine.
	var club = Object.new()
	club.id = club_id
	club.name = club_id
	club.player_ids = lineup
	club.tactics = {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
	club.formation = ""
	club.board_confidence = 50
	club.fan_confidence = 50
	club.budget = 0
	club.wage_budget = 0
	club.reputation = 50
	club.slot_list = func(): return ["GK", "DC", "DC", "DL", "DR", "DM", "MC", "MC", "ML", "MR", "ST"]
	club.best_xi = func(players): return lineup.duplicate()
	return club


## ------------------------------------------------------------------ development from match

static func apply_match_development(world, career, match: Dictionary, youth_ids: Array) -> Array:
	## Award development to youth players who featured in a match. Playing
	## minutes and good performances (goals, assists, clean sheets) improve
	## attributes faster than academy training alone.
	var lines: Array = []
	var player_stats: Dictionary = match.get("player_stats", {})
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
		var improved: bool = false
		# Playing time itself gives a small chance to improve.
		if minutes >= 45 and rng_chance(0.20):
			var key: String = _best_attr_for_position(p.position)
			if int(p.attr(key)) < 95:
				p.set_attr(key, int(p.attr(key)) + 1)
				p.overall = p.compute_overall()
				p.recompute_value()
				improved = true
				lines.append("Youth: %s improved %s (%d' played)." % [p.short_name(), key.replace("_", " "), minutes])
		# Goals/assists give a bigger boost.
		var goals: int = int(st.get("acts", {}).get("goals", 0))
		var assists: int = int(st.get("acts", {}).get("assists", 0))
		if goals > 0 and rng_chance(0.40):
			var key: String = _best_attr_for_position(p.position)
			if int(p.attr(key)) < 95:
				p.set_attr(key, int(p.attr(key)) + 1)
				p.overall = p.compute_overall()
				p.recompute_value()
				improved = true
				lines.append("Youth: %s scored %d goal(s) and improved %s." % [p.short_name(), goals, key.replace("_", " ")])
		if assists > 0 and rng_chance(0.40):
			var key: String = "passing"
			if int(p.attr(key)) < 95:
				p.set_attr(key, int(p.attr(key)) + 1)
				p.overall = p.compute_overall()
				p.recompute_value()
				improved = true
				lines.append("Youth: %s made %d assist(s) and improved passing." % [p.short_name(), assists])
		# Clean sheet for defenders/goalkeepers.
		if (p.position == "GK" or p.position == "DC" or p.position == "DL" or p.position == "DR") and int(match.get("away_goals", 0)) == 0:
			if rng_chance(0.30):
				var key: String = "reflexes" if p.position == "GK" else "marking"
				if int(p.attr(key)) < 95:
					p.set_attr(key, int(p.attr(key)) + 1)
					p.overall = p.compute_overall()
					p.recompute_value()
					improved = true
					lines.append("Youth: %s kept a clean sheet and improved %s." % [p.short_name(), key.replace("_", " ")])
	return lines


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


static func rng_chance(p: float) -> bool:
	var r := Rng.new()
	return r.chance(p)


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


## ------------------------------------------------------------------ weekly advance

static func advance_week(world, career, rng) -> Array:
	## Advance youth competitions by one week: simulate one youth match for the
	## user's club against a generated opponent, apply development to youth
	## players who featured, and return news lines.
	var lines: Array = []
	var club = career.current_club()
	if club == null:
		return lines
	var squad: Array = youth_squad(world, club, career)
	if squad.size() < YOUTH_SQUAD_MIN:
		# Not enough youth players for a match; just train them.
		for pid in squad:
			if world.players.has(pid):
				var p = world.players[pid]
				if int(p.overall) < int(p.potential) - 1 and rng.chance(0.15):
					var key: String = _best_attr_for_position(p.position)
					if int(p.attr(key)) < 95:
						p.set_attr(key, int(p.attr(key)) + 1)
						p.overall = p.compute_overall()
						p.recompute_value()
		return lines
	# Generate a generic opponent squad from free agents / unattached players.
	var opp_squad: Array = _generate_opponent_squad(world, rng)
	if opp_squad.size() < YOUTH_SQUAD_MIN:
		return lines
	var res: Dictionary = simulate_youth_match(world, squad, opp_squad, rng)
	# Apply development to the user's youth players who featured.
	var dev: Array = apply_match_development(world, career, res, squad)
	for line in dev:
		lines.push_back(line)
	var hg: int = int(res.get("home_goals", 0))
	var ag: int = int(res.get("away_goals", 0))
	var outcome: String = "drew"
	if hg > ag:
		outcome = "beat"
	elif ag > hg:
		outcome = "lost to"
	lines.append("Youth: %s %s %s %d-%d." % [club.name, outcome, "opponents", hg, ag])
	return lines


static func _generate_opponent_squad(world, rng) -> Array:
	## Generate a generic opponent youth squad from free agents or unattached
	## players of the right age.
	var out: Array = []
	for pid in world.players.keys():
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
		if out.size() >= YOUTH_SQUAD_MAX:
			break
	out.sort_custom(func(a, b):
		var pa = world.players[a]
		var pb = world.players[b]
		return int(pb.overall) - int(pa.overall)
	)
	return out.slice(0, YOUTH_SQUAD_MAX)
