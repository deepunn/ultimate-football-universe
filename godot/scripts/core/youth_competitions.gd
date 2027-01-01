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
	var seen := {}
	if career != null and str(club.id) == str(career.club_id):
		for pid in career.youth_ids:
			var sid := str(pid)
			if sid == "" or seen.has(sid) or not world.players.has(sid):
				continue
			var p = world.players[sid]
			if p == null:
				continue
			if int(p.age) > YOUTH_AGE_MAX or int(p.injury_days) > 0:
				continue
			seen[sid] = true
			out.append(sid)
	else:
		var senior_ids: Array = club.player_ids
		for pid in senior_ids:
			var sid := str(pid)
			if sid == "" or seen.has(sid) or not world.players.has(sid):
				continue
			var p = world.players[sid]
			if p == null:
				continue
			if int(p.age) > YOUTH_AGE_MAX or int(p.injury_days) > 0:
				continue
			seen[sid] = true
			out.append(sid)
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
		return _dedupe_ids(out).slice(0, YOUTH_SQUAD_MAX)

	out = _dedupe_ids(out)
	var seen := {}
	for pid in out:
		seen[str(pid)] = true
	for pid in club.player_ids:
		if out.size() >= YOUTH_SQUAD_MAX:
			break
		var sid := str(pid)
		if sid == "" or seen.has(sid) or not world.players.has(sid):
			continue
		var p = world.players[sid]
		if p == null or int(p.injury_days) > 0 or int(p.age) > YOUTH_AGE_MAX:
			continue
		seen[sid] = true
		out.append(sid)
	if allow_trialists and out.size() < YOUTH_SQUAD_MIN and career != null and rng != null:
		var Youth = load("res://scripts/core/youth.gd")
		var max_new: int = maxi(0, int(Youth.MAX_ACADEMY) - career.youth_ids.size())
		var need: int = mini(YOUTH_SQUAD_MIN - out.size(), max_new)
		if need > 0:
			var ids: Array = Youth.generate(world, club, rng, need)
			for pid in ids:
				var sid := str(pid)
				if sid == "" or seen.has(sid):
					continue
				if not career.youth_ids.has(sid):
					career.youth_ids.append(sid)
				seen[sid] = true
				out.append(sid)
	return out.slice(0, YOUTH_SQUAD_MAX)


static func youth_lineup(world, youth_ids: Array) -> Array:
	## Pick a starting XI (plus subs) from the youth squad. Prioritizes a valid
	## GK, then older and higher-rated prospects for realistic youth selection.
	var ids: Array = []
	var seen := {}
	for pid in youth_ids:
		var sid := str(pid)
		if sid == "" or seen.has(sid) or world == null or not world.players.has(sid):
			continue
		var p = world.players[sid]
		if p == null or int(p.injury_days) > 0:
			continue
		seen[sid] = true
		ids.append(sid)
	if ids.is_empty():
		return []

	var gks: Array = []
	var defs: Array = []
	var mids: Array = []
	var atts: Array = []
	for sid in ids:
		var p = world.players[sid]
		var pos := str(p.position)
		if pos == "GK":
			gks.append(sid)
		elif pos == "DC" or pos == "DL" or pos == "DR":
			defs.append(sid)
		elif pos == "DM" or pos == "MC" or pos == "ML" or pos == "MR":
			mids.append(sid)
		else:
			atts.append(sid)

	var sorter = func(a, b):
		var pa = world.players[a]
		var pb = world.players[b]
		if pa == null or pb == null:
			return str(a) < str(b)
		# Prefer fit, slightly older, higher-rated prospects.
		if int(pa.fitness) != int(pb.fitness):
			return int(pa.fitness) > int(pb.fitness)
		if int(pa.age) != int(pb.age):
			return int(pa.age) > int(pb.age)
		if int(pa.overall) != int(pb.overall):
			return int(pa.overall) > int(pb.overall)
		return str(a) < str(b)
	gks.sort_custom(sorter)
	defs.sort_custom(sorter)
	mids.sort_custom(sorter)
	atts.sort_custom(sorter)

	var xi: Array = []
	if not gks.is_empty():
		xi.append(gks.pop_front())

	# Build a balanced outfield spine: 4 DEF, 3 MID, 3 ATT where possible.
	_pick_group(defs, xi, 4)
	_pick_group(mids, xi, 3)
	_pick_group(atts, xi, 3)

	# Fill remaining XI slots from best leftovers.
	var leftovers: Array = []
	for sid in gks:
		leftovers.append(sid)
	for sid in defs:
		leftovers.append(sid)
	for sid in mids:
		leftovers.append(sid)
	for sid in atts:
		leftovers.append(sid)
	leftovers.sort_custom(sorter)
	for sid in leftovers:
		if xi.size() >= YOUTH_SQUAD_MIN:
			break
		if not xi.has(sid):
			xi.append(sid)

	# Add bench/sub options up to max squad.
	for sid in leftovers:
		if xi.size() >= mini(YOUTH_SQUAD_MAX, ids.size()):
			break
		if not xi.has(sid):
			xi.append(sid)

	# If we somehow missed players (e.g. no GK), fill from all ids.
	if xi.size() < mini(YOUTH_SQUAD_MAX, ids.size()):
		ids.sort_custom(sorter)
		for sid in ids:
			if xi.size() >= mini(YOUTH_SQUAD_MAX, ids.size()):
				break
			if not xi.has(sid):
				xi.append(sid)
	return xi


static func _pick_group(source: Array, target: Array, count: int) -> void:
	while target.size() < YOUTH_SQUAD_MAX and count > 0 and not source.is_empty():
		target.append(source.pop_front())
		count -= 1


static func _dedupe_ids(ids: Array) -> Array:
	var out: Array = []
	var seen := {}
	for pid in ids:
		var sid := str(pid)
		if sid == "" or seen.has(sid):
			continue
		seen[sid] = true
		out.append(sid)
	return out


## ------------------------------------------------------------------ fixtures

static func build_youth_fixtures(club_ids: Array, rng) -> Array:
	## Double round-robin fixtures for a youth league.
	var ids: Array = []
	for cid in club_ids:
		var sid := str(cid)
		if sid != "":
			ids.append(sid)
	if rng != null:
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
			var a: String = str(rotation[i])
			var b: String = str(rotation[n - 1 - i])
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

static func simulate_youth_match(world, home_ids: Array, away_ids: Array, rng, home_club_id_hint: String = "", away_club_id_hint: String = "") -> Dictionary:
	## Simulate a youth match between two clubs' youth squads using the
	## positional engine. Returns a match result dictionary compatible with
	## the career match result format.
	if world == null or rng == null:
		return {"home_goals": 0, "away_goals": 0, "events": [], "stats": {}, "player_stats": {}}
	var home_lineup: Array = youth_lineup(world, home_ids)
	var away_lineup: Array = youth_lineup(world, away_ids)
	if home_lineup.size() < YOUTH_SQUAD_MIN or away_lineup.size() < YOUTH_SQUAD_MIN:
		return {"home_goals": 0, "away_goals": 0, "events": [], "stats": {}, "player_stats": {}}
	var home_club_id := str(home_club_id_hint)
	var away_club_id := str(away_club_id_hint)
	if home_club_id == "":
		for pid in home_lineup:
			var hp = world.players.get(str(pid))
			if hp != null and str(hp.club_id) != "":
				home_club_id = str(hp.club_id)
				break
	if home_club_id == "":
		for pid in home_ids:
			var hp2 = world.players.get(str(pid))
			if hp2 != null and str(hp2.club_id) != "":
				home_club_id = str(hp2.club_id)
				break
	if away_club_id == "":
		for pid in away_lineup:
			var ap = world.players.get(str(pid))
			if ap != null and str(ap.club_id) != "":
				away_club_id = str(ap.club_id)
				break
	if away_club_id == "":
		for pid in away_ids:
			var ap2 = world.players.get(str(pid))
			if ap2 != null and str(ap2.club_id) != "":
				away_club_id = str(ap2.club_id)
				break
	# Build fake club objects for the positional engine (it needs club.id, tactics, etc.)
	var home_club = _dummy_club(home_club_id, home_lineup, world, rng)
	var away_club = _dummy_club(away_club_id, away_lineup, world, rng)
	var plans: Dictionary = {
		"home": {
			"lineup": home_lineup,
			"subs": [],
			"instructions": {},
			"ai_plan": false,
			"tactics": home_club.tactics
		},
		"away": {
			"lineup": away_lineup,
			"subs": [],
			"instructions": {},
			"ai_plan": false,
			"tactics": away_club.tactics
		},
		"weather": {}
	}
	var session: Dictionary = PositionalMatch.start_match(world, home_club, away_club, rng, plans)
	var res: Dictionary = PositionalMatch.finish_match(session, {})
	if typeof(res) != TYPE_DICTIONARY:
		return {"home_goals": 0, "away_goals": 0, "events": [], "stats": {}, "player_stats": {}}
	return res


static func _dummy_club(club_id: String, lineup: Array, world, rng = null) -> Object:
	## Real ClubData object for the positional engine, carrying the club's
	## identity and the youth lineup. (A plain Object cannot hold properties,
	## so the AI pre-match and engine setup used to fail before kickoff.)
	var real_club = world.clubs.get(str(club_id)) if world != null else null
	var club = ClubData.new()
	club.id = str(club_id)
	club.name = str(real_club.name) if real_club != null else str(club_id)
	club.short_name = str(real_club.short_name) if real_club != null else str(club_id)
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
	var mentality: int = 3
	var pressing: int = 3
	var tempo: int = 3
	if real_club != null and typeof(real_club.tactics) == TYPE_DICTIONARY:
		mentality = clampi(int(real_club.tactics.get("mentality", 3)), 1, 5)
		pressing = clampi(int(real_club.tactics.get("pressing", 3)), 1, 5)
		tempo = clampi(int(real_club.tactics.get("tempo", 3)), 1, 5)
	# Small youth-level variation so matches are not identical.
	if rng != null:
		mentality = clampi(mentality + rng.range_i(-1, 1), 1, 5)
		pressing = clampi(pressing + rng.range_i(-1, 1), 1, 5)
		tempo = clampi(tempo + rng.range_i(-1, 1), 1, 5)
	club.tactics = {"mentality": mentality, "pressing": pressing, "tempo": tempo, "width": 3, "passing_risk": 3}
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
	if typeof(player_stats) != TYPE_DICTIONARY:
		return lines
	if rng == null:
		rng = Rng.new(int(world.seed_value) * 29 + int(world.season) * 101 + 7)
	for pid in youth_ids:
		var sid := str(pid)
		if not world.players.has(sid):
			continue
		if not player_stats.has(sid):
			continue
		var st: Dictionary = player_stats[sid]
		if typeof(st) != TYPE_DICTIONARY:
			continue
		var minutes: int = int(st.get("minutes", 0))
		if minutes <= 0:
			continue
		var p = world.players[sid]
		if p == null or int(p.injury_days) > 0:
			continue
		if int(p.overall) >= int(p.potential):
			continue
		var acts: Dictionary = st.get("acts", {}) if typeof(st.get("acts", {})) == TYPE_DICTIONARY else {}
		var goals: int = int(acts.get("goals", 0))
		var assists: int = int(acts.get("assists", 0))
		var rating: float = float(st.get("rating", 6.0))

		# Playing time itself gives a small chance to improve.
		var minutes_chance: float = 0.18
		if minutes >= 70:
			minutes_chance = 0.28
		elif minutes >= 45:
			minutes_chance = 0.22
		if rating >= 7.2:
			minutes_chance += 0.08
		if rng_chance(rng, clampf(minutes_chance, 0.0, 0.60)):
			_try_youth_improve(p, _best_attr_for_position(str(p.position)), lines, "Youth: %s improved %s (%d' played)." % [p.short_name(), "%s", minutes], rng)
			# Strong performances can yield a second small gain.
			if rating >= 7.8 and rng_chance(rng, 0.18):
				_try_youth_improve(p, _secondary_attr_for_position(str(p.position)), lines, "Youth: %s built confidence and improved %s." % [p.short_name(), "%s"], rng)

		# Goals/assists give a bigger boost.
		if goals > 0 and rng_chance(rng, clampf(0.35 + float(goals - 1) * 0.10, 0.35, 0.70)):
			var goal_key := "finishing" if str(p.position) != "GK" else "reflexes"
			_try_youth_improve(p, goal_key, lines, "Youth: %s scored %d goal(s) and improved %s." % [p.short_name(), goals, "%s"], rng)
		if assists > 0 and rng_chance(rng, clampf(0.35 + float(assists - 1) * 0.10, 0.35, 0.65)):
			_try_youth_improve(p, "passing", lines, "Youth: %s made %d assist(s) and improved passing." % [p.short_name(), assists], rng)

		# Clean sheet for defenders/goalkeepers: check the goals conceded by
		# this player's own side (home or away).
		var team: String = str(st.get("team", "home"))
		var conceded: int = int(match.get("away_goals", 0)) if team == "home" else int(match.get("home_goals", 0))
		if minutes >= 60 and conceded == 0 and _is_defensive_position(str(p.position)):
			if rng_chance(rng, 0.30):
				var key: String = "reflexes" if str(p.position) == "GK" else "marking"
				_try_youth_improve(p, key, lines, "Youth: %s kept a clean sheet and improved %s." % [p.short_name(), "%s"], rng)
	return lines


static func _try_youth_improve(p, key: String, lines: Array, message: String, rng = null) -> bool:
	if p == null:
		return false
	var attr_key := str(key)
	if not PlayerData.ATTR_INDEX.has(attr_key):
		attr_key = _best_attr_for_position(str(p.position))
	if not PlayerData.ATTR_INDEX.has(attr_key):
		return false
	if int(p.overall) >= int(p.potential):
		return false
	var before: int = int(p.attr(attr_key))
	if before >= 95 or before >= int(p.potential):
		return false
	p.set_attr(attr_key, before + 1)
	var new_overall: int = p.compute_overall()
	if new_overall > int(p.potential) + 1:
		p.set_attr(attr_key, before)
		p.overall = p.compute_overall()
		return false
	p.overall = new_overall
	p.recompute_value()
	if rng != null and rng.chance(0.20):
		p.morale = clampi(int(p.morale) + 1, 1, 99)
	if message.find("%s") != -1:
		lines.append(message % attr_key.replace("_", " "))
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
		return "pace"
	if pos == "ST":
		return "finishing"
	return "passing"


static func _secondary_attr_for_position(pos: String) -> String:
	if pos == "GK":
		return "positioning"
	if pos == "DC":
		return "heading"
	if pos == "DL" or pos == "DR":
		return "stamina"
	if pos == "DM":
		return "positioning"
	if pos == "MC":
		return "vision"
	if pos == "ML" or pos == "MR":
		return "crossing"
	if pos == "AMC":
		return "passing"
	if pos == "AML" or pos == "AMR":
		return "dribbling"
	if pos == "ST":
		return "off_ball"
	return "first_touch"


static func _is_defensive_position(pos: String) -> bool:
	return pos == "GK" or pos == "DC" or pos == "DL" or pos == "DR"


static func rng_chance(rng, p: float) -> bool:
	## Deterministic chance: uses the weekly rng passed by the caller.
	if rng == null:
		rng = Rng.new(1)
	return rng.chance(clampf(float(p), 0.0, 1.0))


## ------------------------------------------------------------------ league table

static func init_youth_table(club_ids: Array) -> Array:
	var table: Array = []
	var seen := {}
	for cid in club_ids:
		var sid := str(cid)
		if sid == "" or seen.has(sid):
			continue
		seen[sid] = true
		table.append({
			"club_id": sid, "played": 0, "won": 0, "drawn": 0, "lost": 0,
			"gf": 0, "ga": 0, "gd": 0, "pts": 0, "pos": 0
		})
	return table


static func apply_result(table: Array, home_id: String, away_id: String, hg: int, ag: int) -> void:
	if not (table is Array):
		return
	var home_sid := str(home_id)
	var away_sid := str(away_id)
	var ht = null
	var at = null
	for row in table:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var cid := str(row.get("club_id", ""))
		if cid == home_sid:
			ht = row
		elif cid == away_sid:
			at = row
	if ht == null or at == null:
		return
	ht["played"] = int(ht.get("played", 0)) + 1
	at["played"] = int(at.get("played", 0)) + 1
	ht["gf"] = int(ht.get("gf", 0)) + hg
	ht["ga"] = int(ht.get("ga", 0)) + ag
	at["gf"] = int(at.get("gf", 0)) + ag
	at["ga"] = int(at.get("ga", 0)) + hg
	if hg > ag:
		ht["won"] = int(ht.get("won", 0)) + 1
		ht["pts"] = int(ht.get("pts", 0)) + 3
		at["lost"] = int(at.get("lost", 0)) + 1
	elif ag > hg:
		at["won"] = int(at.get("won", 0)) + 1
		at["pts"] = int(at.get("pts", 0)) + 3
		ht["lost"] = int(ht.get("lost", 0)) + 1
	else:
		ht["drawn"] = int(ht.get("drawn", 0)) + 1
		at["drawn"] = int(at.get("drawn", 0)) + 1
		ht["pts"] = int(ht.get("pts", 0)) + 1
		at["pts"] = int(at.get("pts", 0)) + 1
	ht["gd"] = int(ht.get("gf", 0)) - int(ht.get("ga", 0))
	at["gd"] = int(at.get("gf", 0)) - int(at.get("ga", 0))


## ------------------------------------------------------------------ youth league state

static func _new_state(world, career) -> Dictionary:
	var league = career.current_league() if career != null else null
	var ids: Array = league.club_ids.duplicate() if league != null and league.club_ids is Array else []
	var table: Array = init_youth_table(ids)
	return {
		"season": int(world.season) if world != null else 0,
		"league_id": str(league.id) if league != null else "",
		"table": table,
		"sorted_table": sorted_table(table),
		"results": [],
		"week": 0
	}


static func league_state(world, career) -> Dictionary:
	## Current season's youth league state carried on the career (persisted in
	## saves). Old saves without the field start a fresh state.
	if career == null:
		return {}
	var st = career.youth_league
	if typeof(st) != TYPE_DICTIONARY:
		st = {}
	var league = career.current_league() if career != null else null
	if league == null or world == null:
		# Keep API shape predictable when state exists but context is missing.
		if typeof(st) == TYPE_DICTIONARY and st.has("table") and not st.has("sorted_table"):
			var t0: Array = st.get("table", [])
			st["sorted_table"] = sorted_table(t0 if t0 is Array else [])
		return st
	var needs_new: bool = int(st.get("season", -1)) != int(world.season) or str(st.get("league_id", "")) != str(league.id) or not (st.get("table", []) is Array)
	if needs_new:
		st = _new_state(world, career)
		career.youth_league = st
		return st
	_ensure_table_clubs(st, league.club_ids if league.club_ids is Array else [])
	_refresh_sorted_table(st)
	career.youth_league = st
	return st


static func _ensure_table_clubs(st: Dictionary, club_ids: Array) -> void:
	var table: Array = st.get("table", [])
	if not (table is Array):
		table = []
	var seen := {}
	for row in table:
		if typeof(row) == TYPE_DICTIONARY:
			_normalize_table_row(row)
			seen[str(row.get("club_id", ""))] = true
	for cid in club_ids:
		var sid := str(cid)
		if sid == "" or seen.has(sid):
			continue
		table.append({
			"club_id": sid, "played": 0, "won": 0, "drawn": 0, "lost": 0,
			"gf": 0, "ga": 0, "gd": 0, "pts": 0, "pos": 0
		})
		seen[sid] = true
	st["table"] = table
	if not (st.get("results", []) is Array):
		st["results"] = []
	if typeof(st.get("week", 0)) != TYPE_INT and typeof(st.get("week", 0)) != TYPE_FLOAT:
		st["week"] = 0
	_refresh_sorted_table(st)


static func _refresh_sorted_table(st: Dictionary) -> void:
	var table: Array = st.get("table", [])
	if not (table is Array):
		table = []
	var sorted_rows: Array = sorted_table(table)
	st["sorted_table"] = sorted_rows
	# Keep stable pos values on the canonical table rows too.
	var pos_by_id := {}
	for row in sorted_rows:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		pos_by_id[str(row.get("club_id", ""))] = int(row.get("pos", 0))
	for row in table:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var cid := str(row.get("club_id", ""))
		if pos_by_id.has(cid):
			row["pos"] = int(pos_by_id[cid])


static func _normalize_table_row(row: Dictionary) -> void:
	for k in ["played", "won", "drawn", "lost", "gf", "ga", "gd", "pts", "pos"]:
		if typeof(row.get(k, 0)) != TYPE_INT and typeof(row.get(k, 0)) != TYPE_FLOAT:
			row[k] = 0
		else:
			row[k] = int(row.get(k, 0))
	row["club_id"] = str(row.get("club_id", ""))
	# Recompute gd for consistency.
	row["gd"] = int(row.get("gf", 0)) - int(row.get("ga", 0))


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
	var club_id: String = str(club.id) if club.id != null else ""
	if club_id == "":
		return lines
	var st: Dictionary = league_state(world, career)
	var week: int = maxi(0, int(st.get("week", 0)))
	var squad: Array = youth_squad_for_club(world, career, club, rng, true)
	if squad.size() < YOUTH_SQUAD_MIN:
		# Not enough youth players for a match; just train them.
		lines.append_array(_training_fallback(world, squad, rng))
		st["week"] = week + 1
		_refresh_sorted_table(st)
		return lines
	var league = career.current_league()
	if league == null:
		return lines
	var opp_ids: Array = []
	for cid in league.club_ids:
		var sid := str(cid)
		if sid != "" and sid != club_id:
			opp_ids.append(sid)
	if opp_ids.is_empty():
		return lines
	var opp_id: String = str(opp_ids[week % opp_ids.size()])
	var opp_club = world.clubs.get(opp_id)
	var opp_squad: Array = youth_squad_for_club(world, career, opp_club, rng, false)
	var temp_ids: Array = []
	if opp_squad.size() < YOUTH_SQUAD_MIN:
		var exclude: Array = squad.duplicate()
		for yid in career.youth_ids:
			var ysid := str(yid)
			if ysid != "" and not exclude.has(ysid):
				exclude.append(ysid)
		for pid in _generate_opponent_squad(world, rng, exclude):
			var sid := str(pid)
			if sid == "" or opp_squad.has(sid):
				continue
			opp_squad.append(sid)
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
			var sid := str(pid)
			if sid == "" or opp_squad.has(sid):
				continue
			opp_squad.append(sid)
			temp_ids.append(sid)

	var user_home: bool = (week % 2) == 0
	var home_ids: Array = squad if user_home else opp_squad
	var away_ids: Array = opp_squad if user_home else squad
	var home_club_id: String = club_id if user_home else opp_id
	var away_club_id: String = opp_id if user_home else club_id
	var res: Dictionary = simulate_youth_match(world, home_ids, away_ids, rng, home_club_id, away_club_id)
	for pid in temp_ids:
		var sid := str(pid)
		if world.players.has(sid):
			world.players.erase(sid)
	if typeof(res) != TYPE_DICTIONARY or res.is_empty():
		st["week"] = week + 1
		_refresh_sorted_table(st)
		return lines
	# If simulation could not produce a valid played match, skip recording.
	var ps = res.get("player_stats", {})
	var ev = res.get("events", [])
	var has_stats: bool = typeof(ps) == TYPE_DICTIONARY and not (ps as Dictionary).is_empty()
	var has_events: bool = typeof(ev) == TYPE_ARRAY and not (ev as Array).is_empty()
	var hg0: int = int(res.get("home_goals", 0))
	var ag0: int = int(res.get("away_goals", 0))
	# Only treat as "not simulated" when there's no trace of a played match.
	if not has_stats and not has_events and hg0 == 0 and ag0 == 0:
		lines.append_array(_training_fallback(world, squad, rng))
		st["week"] = week + 1
		_refresh_sorted_table(st)
		return lines
	# Apply development to the user's youth players who featured.
	var dev: Array = apply_match_development(world, career, res, squad, rng)
	for line in dev:
		lines.push_back(line)
	var hg: int = int(res.get("home_goals", 0))
	var ag: int = int(res.get("away_goals", 0))
	var user_goals: int = hg if user_home else ag
	var opp_goals: int = ag if user_home else hg
	var outcome: String = "drew with"
	if user_goals > opp_goals:
		outcome = "beat"
	elif opp_goals > user_goals:
		outcome = "lost to"
	var opp_name: String = str(opp_club.name) if opp_club != null else opp_id
	var table: Array = st.get("table", [])
	if not (table is Array):
		table = init_youth_table(league.club_ids.duplicate() if league.club_ids is Array else [])
		st["table"] = table
	# Ensure table rows exist for the actual participants.
	_ensure_table_rows(table, [club_id, opp_id])
	apply_result(table, home_club_id, away_club_id, hg, ag)
	st["week"] = week + 1
	st["table"] = table
	_refresh_sorted_table(st)
	var results: Array = st.get("results", [])
	if not (results is Array):
		results = []
	var home_name: String = str(club.name) if user_home else opp_name
	var away_name: String = opp_name if user_home else str(club.name)
	results.push_front({
		"week": week + 1,
		# "opponent" kept as away-side display label for existing UI (home hg-ag opponent).
		"opponent": away_name,
		"opponent_name": opp_name,
		"opponent_id": opp_id,
		"home_club_id": home_club_id,
		"away_club_id": away_club_id,
		"hg": hg,
		"ag": ag,
		"home": home_name,
		"away": away_name,
		"user_home": user_home,
		"user_goals": user_goals,
		"opp_goals": opp_goals,
		"season": int(world.season)
	})
	if results.size() > 24:
		results.resize(24)
	st["results"] = results
	lines.append("Youth (%s): %s %s %s %d-%d." % [YOUTH_LEAGUE_NAME, str(club.name), outcome, opp_name, user_goals, opp_goals])
	return lines


static func _ensure_table_rows(table: Array, club_ids: Array) -> void:
	if not (table is Array):
		return
	var seen := {}
	for row in table:
		if typeof(row) == TYPE_DICTIONARY:
			seen[str(row.get("club_id", ""))] = true
	for cid in club_ids:
		var sid := str(cid)
		if sid == "" or seen.has(sid):
			continue
		table.append({
			"club_id": sid, "played": 0, "won": 0, "drawn": 0, "lost": 0,
			"gf": 0, "ga": 0, "gd": 0, "pts": 0, "pos": 0
		})
		seen[sid] = true


static func sorted_table(table: Array) -> Array:
	## Table sorted by points, goal difference, goals scored and club id.
	var rows: Array = []
	if not (table is Array):
		return rows
	for row in table:
		if typeof(row) == TYPE_DICTIONARY:
			rows.append(row.duplicate())
	rows.sort_custom(func(a, b):
		if int(a.get("pts", 0)) != int(b.get("pts", 0)):
			return int(a.get("pts", 0)) > int(b.get("pts", 0))
		if int(a.get("gd", 0)) != int(b.get("gd", 0)):
			return int(a.get("gd", 0)) > int(b.get("gd", 0))
		if int(a.get("gf", 0)) != int(b.get("gf", 0)):
			return int(a.get("gf", 0)) > int(b.get("gf", 0))
		return str(a.get("club_id", "")) < str(b.get("club_id", "")))
	for i in range(rows.size()):
		rows[i]["pos"] = i + 1
	return rows


static func _training_fallback(world, squad: Array, rng) -> Array:
	var lines: Array = []
	if world == null or rng == null:
		return lines
	for pid in squad:
		var sid := str(pid)
		if not world.players.has(sid):
			continue
		var p = world.players[sid]
		if p == null or int(p.injury_days) > 0:
			continue
		if int(p.overall) >= int(p.potential):
			continue
		if not rng.chance(0.15):
			continue
		var key: String = _best_attr_for_position(str(p.position))
		if not PlayerData.ATTR_INDEX.has(key):
			continue
		if int(p.attr(key)) >= 95 or int(p.attr(key)) >= int(p.potential):
			continue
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


static func _generate_opponent_squad(world, rng, exclude: Array = []) -> Array:
	## Fallback opponent youth squad from unattached players of the right age.
	var out: Array = []
	if world == null:
		return out
	var ex := {}
	for e in exclude:
		ex[str(e)] = true
	for pid in world.players.keys():
		var sid := str(pid)
		if ex.has(sid):
			continue
		var p = world.players.get(sid)
		if p == null:
			continue
		if str(p.club_id) != "":
			continue
		if int(p.age) > YOUTH_AGE_MAX:
			continue
		if int(p.injury_days) > 0:
			continue
		out.append(sid)
		if out.size() >= YOUTH_SQUAD_MAX * 2:
			break
	out.sort_custom(func(a, b):
		var pa = world.players.get(str(a))
		var pb = world.players.get(str(b))
		if pa == null or pb == null:
			return str(a) < str(b)
		if int(pa.overall) != int(pb.overall):
			return int(pa.overall) > int(pb.overall)
		if int(pa.age) != int(pb.age):
			return int(pa.age) > int(pb.age)
		return str(a) < str(b)
	)
	return out.slice(0, YOUTH_SQUAD_MAX)
