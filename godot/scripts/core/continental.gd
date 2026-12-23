extends RefCounted
## Continental club competitions: Champions League, Europa League and
## Conference League. Every top-division league feeds the pool: champions
## first, then the remaining places in order, and the national cup winner
## enters the Europa League. Each competition runs a group stage (groups of
## four, double round-robin) followed by a knockout bracket, interleaved with
## the league calendar like the national cup. State lives on the Career
## (`career.continental`) so the compact world save format is untouched and
## older saves get a seeded competition, and the winners are archived in
## `career.continental_history`.

const Rng = preload("res://scripts/core/rng.gd")
const MatchEngine = preload("res://scripts/sim/match_engine.gd")
const LeagueSim = preload("res://scripts/sim/league_sim.gd")

const KEYS := ["CL", "EL", "CL3"]
const NAMES := {"CL": "Champions League", "EL": "Europa League", "CL3": "Conference League"}
const SHORT := {"CL": "CL", "EL": "UEL", "CL3": "UECL"}
const FIRST_ROUND_AT := 5
const GROUP_ROUNDS := 6
const PRIZE_ENTRY := 500_000
const PRIZE_GROUP_WIN := 200_000
const PRIZE_GROUP_DRAW := 75_000
const PRIZE_KO := [1_000_000, 2_000_000, 3_000_000, 5_000_000]
const PRIZE_CHAMPION := 6_000_000


# ------------------------------------------------------------------ helpers

static func comp_size(world) -> int:
	## Clubs per competition, scaled to the world: small fictional worlds get
	## 8, mid-size 16, the full real database 32.
	var top := 0
	for lid in world.league_order:
		if int(world.leagues[lid].tier) == 1:
			top += 1
	if top <= 4:
		return 8
	if top <= 12:
		return 16
	return 32


static func ko_rounds(size: int) -> int:
	var n: int = size / 2
	var rounds := 0
	while n > 1:
		n /= 2
		rounds += 1
	return rounds


static func total_matchdays(cont: Dictionary) -> int:
	## Group matchdays plus every knockout round; all rounds are two-legged
	## except the single-match final.
	var size := int(cont.get("size", 16))
	var rounds := ko_rounds(size)
	return GROUP_ROUNDS + (rounds - 1) * 2 + 1


static func legs_for_round(size: int, round_index: int) -> int:
	return 1 if round_index >= ko_rounds(size) - 1 else 2


static func ko_round_name(size: int, round_index: int) -> String:
	var total := ko_rounds(size)
	var names := ["Final", "Semi-final", "Quarter-final", "Round of 16"]
	var from_end := total - 1 - round_index
	return str(names[clampi(from_end, 0, names.size() - 1)])


# ------------------------------------------------------------ qualification

static func _league_prestige(world, league) -> int:
	var total := 0
	var n := 0
	for cid in league.club_ids:
		if world.clubs.has(cid):
			total += int(world.clubs[cid].reputation)
			n += 1
	return total / maxi(1, n)


static func standings_snapshot(world) -> Dictionary:
	## Final ordered club ids per league, taken before the rollover resets
	## the tables.
	var snap := {}
	for lid in world.league_order:
		snap[str(lid)] = world.leagues[lid].standings()
	return snap


static func _ordered_clubs(world, league, standings: Dictionary) -> Array:
	if standings.has(str(league.id)):
		return standings[str(league.id)]
	var ids: Array = league.club_ids.duplicate()
	ids.sort_custom(func(a, b):
		var ra: int = int(world.clubs[a].reputation) if world.clubs.has(a) else 0
		var rb: int = int(world.clubs[b].reputation) if world.clubs.has(b) else 0
		if ra != rb:
			return ra > rb
		return str(a) < str(b))
	return ids


static func qualify(world, career, standings: Dictionary = {}) -> Dictionary:
	## Splits clubs into the three competitions: top-division champions first
	## (by league prestige), then the remaining top-division places in order,
	## then lower divisions only if more clubs are needed. The national cup
	## winner is pushed into the Europa League.
	var size := comp_size(world)
	var top: Array = []
	var lower: Array = []
	for lid in world.league_order:
		if int(world.leagues[lid].tier) == 1:
			top.append(world.leagues[lid])
		else:
			lower.append(world.leagues[lid])
	var by_prestige := func(a, b):
		var ra := _league_prestige(world, a)
		var rb := _league_prestige(world, b)
		if ra != rb:
			return ra > rb
		return str(a.id) < str(b.id)
	top.sort_custom(by_prestige)
	lower.sort_custom(by_prestige)
	var ordered: Array = []
	var seen := {}
	for lg in top:
		var ids: Array = _ordered_clubs(world, lg, standings)
		if not ids.is_empty():
			var cid := str(ids[0])
			if not seen.has(cid):
				ordered.append(cid)
				seen[cid] = true
	var rank := 1
	var guard := 0
	while ordered.size() < 3 * size and guard < 400:
		guard += 1
		for lg in top:
			if ordered.size() >= 3 * size:
				break
			var ids: Array = _ordered_clubs(world, lg, standings)
			if rank < ids.size():
				var cid := str(ids[rank])
				if not seen.has(cid):
					ordered.append(cid)
					seen[cid] = true
		rank += 1
	for lg in lower:
		if ordered.size() >= 3 * size:
			break
		var ids: Array = _ordered_clubs(world, lg, standings)
		if not ids.is_empty():
			var cid := str(ids[0])
			if not seen.has(cid):
				ordered.append(cid)
				seen[cid] = true
	rank = 1
	guard = 0
	while ordered.size() < 3 * size and guard < 400:
		guard += 1
		for lg in lower:
			if ordered.size() >= 3 * size:
				break
			var ids: Array = _ordered_clubs(world, lg, standings)
			if rank < ids.size():
				var cid := str(ids[rank])
				if not seen.has(cid):
					ordered.append(cid)
					seen[cid] = true
		rank += 1
	var cl: Array = ordered.slice(0, size)
	var rest: Array = ordered.slice(size)
	var cup_winner := cup_winner_id(career)
	if cup_winner != "" and world.clubs.has(cup_winner) and not cl.has(cup_winner):
		rest.erase(cup_winner)
		rest.push_front(cup_winner)
	return {
		"CL": cl,
		"EL": rest.slice(0, size),
		"CL3": rest.slice(size, 2 * size),
	}


static func cup_winner_id(career) -> String:
	if career.cup_history.is_empty():
		return ""
	var last: Dictionary = career.cup_history[career.cup_history.size() - 1]
	return str(last.get("winner_id", ""))


# --------------------------------------------------------------- lifecycle

static func start_season(world, career, standings: Dictionary = {}) -> Array:
	## Builds the three competitions for the current season.
	var size := comp_size(world)
	var entrants: Dictionary = qualify(world, career, standings)
	var comps := {}
	for key in KEYS:
		comps[key] = _build_comp(world, career, key, entrants.get(key, []), size)
	var user_comp := ""
	for key in KEYS:
		if comps[key]["teams"].has(str(career.club_id)):
			user_comp = key
			break
	var league = career.current_league()
	var rounds_left: int = maxi(1, int(league.fixtures.size()) - FIRST_ROUND_AT - 2)
	var md_total := GROUP_ROUNDS + ko_rounds(size)
	var step := clampi(rounds_left / maxi(1, md_total), 1, 2)
	career.continental = {
		"season": int(world.season), "size": size, "matchday": 0, "version": 2,
		"next_round_at": FIRST_ROUND_AT, "step": step, "comps": comps,
		"user_comp": user_comp, "notice": "", "away_goals": false,
	}
	var lines: Array = []
	if user_comp != "":
		lines.append("Continental: %s qualified for the %s." % [career.current_club().name, NAMES[user_comp]])
	return lines


static func ensure_season(world, career) -> void:
	## Seeds the competitions for saves made before they existed (or a new
	## career). Uses the current tables as a proxy for the final standings.
	if not career.continental.is_empty():
		migrate(career)
		return
	if career.season_over():
		return
	var standings := {}
	for lid in world.league_order:
		standings[str(lid)] = world.leagues[lid].standings()
	start_season(world, career, standings)
	var r: int = int(career.current_league().round_index)
	var step := maxi(1, int(career.continental.get("step", 2)))
	career.continental["next_round_at"] = maxi(FIRST_ROUND_AT, int(ceil(float(r + 1) / float(step))) * step)


static func migrate(career) -> void:
	## v1 (single-leg knockout arrays) -> v2 (two-legged tie dictionaries).
	## A knockout in progress is restarted from the group tables; finished
	## competitions keep their winner.
	var cont: Dictionary = career.continental
	if cont.is_empty() or int(cont.get("version", 1)) >= 2:
		return
	for key in KEYS:
		var comp: Dictionary = cont.get("comps", {}).get(key, {})
		if comp.is_empty():
			continue
		if str(comp.get("winner", "")) == "" and not comp.get("ko", []).is_empty():
			comp["ko"] = []
			comp["ko_index"] = 0
		comp["ko_leg"] = 0
	cont["version"] = 2
	if not cont.has("away_goals"):
		cont["away_goals"] = false


static func round_due(career) -> bool:
	var cont: Dictionary = career.continental
	if cont.is_empty():
		return false
	if int(cont.get("matchday", 0)) >= total_matchdays(cont):
		return false
	if career.season_over():
		return false
	return int(career.current_league().round_index) >= int(cont.get("next_round_at", FIRST_ROUND_AT))


static func _build_comp(world, career, key: String, teams: Array, size: int) -> Dictionary:
	var pool: Array = teams.duplicate()
	while pool.size() < size:
		pool.append("")  # a tiny world can run out of clubs; byes fill groups
	var rng = Rng.new(world.seed_value * 73 + world.season * 1709 + hash(key))
	rng.shuffle(pool)
	var groups: Array = []
	var group_fixtures: Array = []
	for i in range(0, size, 4):
		var group: Array = pool.slice(i, i + 4)
		groups.append(group)
		group_fixtures.append(LeagueSim.build_fixtures(group, rng))
	var comp := {
		"key": key, "name": NAMES[key], "teams": teams.duplicate(),
		"groups": groups, "group_fixtures": group_fixtures,
		"group_results": [], "group_md": 0,
		"ko": [], "ko_index": 0, "winner": "", "user_out": false, "prize_earned": 0,
	}
	for i in range(GROUP_ROUNDS):
		comp["group_results"].append([])
	return comp


# ---------------------------------------------------------------- matchdays

static func _user_in_comp(career, comp: Dictionary) -> bool:
	for group in comp.get("groups", []):
		if group.has(str(career.club_id)):
			return true
	for round_pairs in comp.get("ko", []):
		for pair in round_pairs:
			if str(pair[0]) == str(career.club_id) or str(pair[1]) == str(career.club_id):
				return true
	return false


static func user_fixture(career) -> Dictionary:
	## The user's continental match for the next matchday, or {}.
	var cont: Dictionary = career.continental
	if cont.is_empty() or career.season_over():
		return {}
	var key := str(cont.get("user_comp", ""))
	if key == "":
		return {}
	var comp: Dictionary = cont["comps"].get(key, {})
	if comp.is_empty() or bool(comp.get("user_out", false)) or str(comp.get("winner", "")) != "":
		return {}
	var user := str(career.club_id)
	var md := int(comp.get("group_md", 0))
	if md < GROUP_ROUNDS:
		for gi in range(comp["groups"].size()):
			if not comp["groups"][gi].has(user):
				continue
			for pair in comp["group_fixtures"][gi][md]:
				if str(pair[0]) == user or str(pair[1]) == user:
					return {"comp": key, "name": comp["name"], "home": str(pair[0]), "away": str(pair[1]),
						"stage": "Group stage, matchday %d" % (md + 1)}
		return {}
	if comp["ko"].is_empty():
		_seed_knockout(career, comp)
	if int(comp["ko_index"]) >= comp["ko"].size():
		return {}
	var ki := int(comp["ko_index"])
	var leg := int(comp.get("ko_leg", 0))
	var legs := legs_for_round(int(comp["groups"].size() * 4), ki)
	for tie in comp["ko"][ki]:
		var home_id := str(tie["home"])
		var away_id := str(tie["away"])
		if home_id == user or away_id == user:
			var leg_home := home_id if leg == 0 else away_id
			var leg_away := away_id if leg == 0 else home_id
			var stage := ko_round_name(int(cont.get("size", 16)), ki)
			if legs > 1:
				stage += " (1st leg)" if leg == 0 else " (2nd leg)"
			return {"comp": key, "name": comp["name"], "home": leg_home, "away": leg_away, "stage": stage}
	return {}


static func _award(world, career, comp: Dictionary, club_id: String, amount: int) -> void:
	if amount <= 0 or club_id == "" or not world.clubs.has(club_id):
		return
	world.clubs[club_id].budget += amount
	if club_id == str(career.club_id):
		comp["prize_earned"] = int(comp.get("prize_earned", 0)) + amount


static func _orient(res: Dictionary, home_id: String, away_id: String) -> Dictionary:
	## Re-orients a played match result to the tie's home/away order.
	var hg: int = int(res.get("home_goals", 0))
	var ag: int = int(res.get("away_goals", 0))
	if str(res.get("home_id", "")) != home_id:
		var tmp := hg
		hg = ag
		ag = tmp
	return {"home_goals": hg, "away_goals": ag}


static func _shootout(rng) -> Array:
	var hp := 0
	var ap := 0
	for i in range(5):
		if rng.chance(0.74):
			hp += 1
		if rng.chance(0.74):
			ap += 1
	var guard := 0
	while hp == ap and guard < 20:
		guard += 1
		if rng.chance(0.72):
			hp += 1
		if rng.chance(0.72):
			ap += 1
	if hp == ap:
		hp += 1
	return [hp, ap]


static func _play_group_matchday(world, career, comp: Dictionary, rng, user_result: Dictionary) -> Array:
	var lines: Array = []
	var md := int(comp.get("group_md", 0))
	var user := str(career.club_id)
	var used_user := false
	var results: Array = []
	for gi in range(comp["groups"].size()):
		for pair in comp["group_fixtures"][gi][md]:
			var home_id := str(pair[0])
			var away_id := str(pair[1])
			if home_id == "" or away_id == "":
				continue
			var hg := 0
			var ag := 0
			if not user_result.is_empty() and not used_user and (home_id == user or away_id == user):
				var o := _orient(user_result, home_id, away_id)
				hg = int(o["home_goals"])
				ag = int(o["away_goals"])
				used_user = true
			else:
				var sim: Dictionary = MatchEngine.simulate(world, world.clubs[home_id], world.clubs[away_id], rng)
				hg = int(sim.get("home_goals", 0))
				ag = int(sim.get("away_goals", 0))
			results.append({"home": home_id, "away": away_id, "hg": hg, "ag": ag})
			if hg > ag:
				_award(world, career, comp, home_id, PRIZE_GROUP_WIN)
			elif ag > hg:
				_award(world, career, comp, away_id, PRIZE_GROUP_WIN)
			else:
				_award(world, career, comp, home_id, PRIZE_GROUP_DRAW)
				_award(world, career, comp, away_id, PRIZE_GROUP_DRAW)
	comp["group_results"][md] = results
	comp["group_md"] = md + 1
	if md + 1 == GROUP_ROUNDS:
		_seed_knockout(career, comp)
		lines.append("Continental: %s group stage complete." % comp["name"])
	return lines


static func _group_table_for(comp: Dictionary, gi: int) -> Array:
	var rows := {}
	for cid in comp["groups"][gi]:
		if str(cid) == "":
			continue
		rows[str(cid)] = {"club_id": str(cid), "played": 0, "won": 0, "drawn": 0, "lost": 0, "gf": 0, "ga": 0, "pts": 0}
	for round_results in comp.get("group_results", []):
		for m in round_results:
			var home := str(m["home"])
			var away := str(m["away"])
			if not rows.has(home) or not rows.has(away):
				continue
			var hg := int(m["hg"])
			var ag := int(m["ag"])
			var h: Dictionary = rows[home]
			var a: Dictionary = rows[away]
			h["played"] += 1
			a["played"] += 1
			h["gf"] += hg
			h["ga"] += ag
			a["gf"] += ag
			a["ga"] += hg
			if hg > ag:
				h["won"] += 1
				a["lost"] += 1
				h["pts"] += 3
			elif ag > hg:
				a["won"] += 1
				h["lost"] += 1
				a["pts"] += 3
			else:
				h["drawn"] += 1
				a["drawn"] += 1
				h["pts"] += 1
				a["pts"] += 1
	var out: Array = []
	for cid in rows.keys():
		out.append(rows[cid])
	var gi_ref := gi
	var comp_ref := comp
	out.sort_custom(func(x, y):
		if int(x["pts"]) != int(y["pts"]):
			return int(x["pts"]) > int(y["pts"])
		# Head-to-head first (points, goal difference, goals scored in the
		# matches between the two clubs), then overall goal difference.
		var h2h: Array = _head_to_head(comp_ref, gi_ref, str(x["club_id"]), str(y["club_id"]))
		if h2h[0] != h2h[1]:
			return h2h[0] > h2h[1]
		if h2h[2] != h2h[3]:
			return h2h[2] > h2h[3]
		if h2h[4] != h2h[5]:
			return h2h[4] > h2h[5]
		var gdx: int = int(x["gf"]) - int(x["ga"])
		var gdy: int = int(y["gf"]) - int(y["ga"])
		if gdx != gdy:
			return gdx > gdy
		if int(x["gf"]) != int(y["gf"]):
			return int(x["gf"]) > int(y["gf"])
		return str(x["club_id"]) < str(y["club_id"]))
	var pos := 1
	for row in out:
		row["pos"] = pos
		pos += 1
	return out


static func _head_to_head(comp: Dictionary, gi: int, a: String, b: String) -> Array:
	## [points_a, points_b, gd_a, gd_b, gf_a, gf_b] from the matches between a
	## and b in this group.
	var pts := {a: 0, b: 0}
	var gd := {a: 0, b: 0}
	var gf := {a: 0, b: 0}
	for round_results in comp.get("group_results", []):
		for m in round_results:
			var home := str(m["home"])
			var away := str(m["away"])
			var hg := int(m["hg"])
			var ag := int(m["ag"])
			if home == a and away == b:
				gf[a] += hg
				gf[b] += ag
				gd[a] += hg - ag
				gd[b] += ag - hg
				if hg > ag:
					pts[a] += 3
				elif ag > hg:
					pts[b] += 3
				else:
					pts[a] += 1
					pts[b] += 1
			elif home == b and away == a:
				gf[b] += hg
				gf[a] += ag
				gd[b] += hg - ag
				gd[a] += ag - hg
				if hg > ag:
					pts[b] += 3
				elif ag > hg:
					pts[a] += 3
				else:
					pts[a] += 1
					pts[b] += 1
	return [pts[a], pts[b], gd[a], gd[b], gf[a], gf[b]]


static func group_table(career, comp_key: String, group_index: int) -> Array:
	var comp: Dictionary = career.continental.get("comps", {}).get(comp_key, {})
	if comp.is_empty() or group_index < 0 or group_index >= comp.get("groups", []).size():
		return []
	return _group_table_for(comp, group_index)


static func user_group_index(career) -> int:
	var cont: Dictionary = career.continental
	var key := str(cont.get("user_comp", ""))
	if key == "":
		return -1
	var comp: Dictionary = cont["comps"].get(key, {})
	for gi in range(comp.get("groups", []).size()):
		if comp["groups"][gi].has(str(career.club_id)):
			return gi
	return -1


static func _ko_tie(home_id: String, away_id: String) -> Dictionary:
	## home_id is the better seed: it hosts the first leg.
	return {"home": home_id, "away": away_id, "legs": [[-1, -1], [-1, -1]], "pens": [0, 0], "winner": ""}


static func _seed_knockout(career, comp: Dictionary) -> void:
	var winners: Array = []
	var runners: Array = []
	for gi in range(comp["groups"].size()):
		var table := _group_table_for(comp, gi)
		if table.size() >= 2:
			winners.append(str(table[0]["club_id"]))
			runners.append(str(table[1]["club_id"]))
	var ties: Array = []
	for i in range(winners.size()):
		ties.append(_ko_tie(winners[i], runners[(i + 1) % runners.size()]))
	comp["ko"] = [ties]
	comp["ko_index"] = 0
	comp["ko_leg"] = 0
	if _user_would_be_out(career, comp, ties):
		comp["user_out"] = true


static func _user_would_be_out(career, comp: Dictionary, ties: Array) -> bool:
	var user := str(career.club_id)
	var in_groups := false
	for group in comp["groups"]:
		if group.has(user):
			in_groups = true
	for tie in ties:
		if str(tie["home"]) == user or str(tie["away"]) == user:
			return false
	return in_groups


static func tie_aggregate(tie: Dictionary) -> Array:
	## [home_total, away_total, home_away_goals, away_away_goals] or [] when
	## the tie has not been played. The final is a single leg.
	var legs: Array = tie.get("legs", [])
	if legs.size() < 2 or int(legs[0][0]) < 0:
		return []
	if int(legs[1][0]) < 0:
		return [int(legs[0][0]), int(legs[0][1]), 0, 0]
	var home_total: int = int(legs[0][0]) + int(legs[1][1])
	var away_total: int = int(legs[0][1]) + int(legs[1][0])
	return [home_total, away_total, int(legs[1][1]), int(legs[0][1])]


static func _settle_tie(tie: Dictionary, away_goals_enabled: bool, rng) -> String:
	var agg := tie_aggregate(tie)
	var winner := ""
	if agg.is_empty():
		return ""
	var home_id := str(tie["home"])
	var away_id := str(tie["away"])
	if int(agg[0]) > int(agg[1]):
		winner = home_id
	elif int(agg[1]) > int(agg[0]):
		winner = away_id
	elif away_goals_enabled and int(agg[2]) != int(agg[3]):
		winner = home_id if int(agg[2]) > int(agg[3]) else away_id
	else:
		var pens := _shootout(rng)
		tie["pens"] = pens
		winner = home_id if int(pens[0]) >= int(pens[1]) else away_id
	tie["winner"] = winner
	return winner


static func _play_ko_leg(world, career, comp: Dictionary, rng, user_result: Dictionary) -> Array:
	var lines: Array = []
	if comp["ko"].is_empty():
		_seed_knockout(career, comp)
	var ki := int(comp["ko_index"])
	if ki >= comp["ko"].size():
		return lines
	var leg := int(comp.get("ko_leg", 0))
	var ties: Array = comp["ko"][ki]
	var user := str(career.club_id)
	var used_user := false
	for tie in ties:
		var home_id := str(tie["home"])
		var away_id := str(tie["away"])
		if home_id == "" or away_id == "":
			tie["legs"][leg] = [0, 0]
			continue
		var leg_home := home_id if leg == 0 else away_id
		var leg_away := away_id if leg == 0 else home_id
		var hg := 0
		var ag := 0
		if not user_result.is_empty() and not used_user and (leg_home == user or leg_away == user):
			var o := _orient(user_result, leg_home, leg_away)
			hg = int(o["home_goals"])
			ag = int(o["away_goals"])
			used_user = true
		else:
			var sim: Dictionary = MatchEngine.simulate(world, world.clubs[leg_home], world.clubs[leg_away], rng)
			hg = int(sim.get("home_goals", 0))
			ag = int(sim.get("away_goals", 0))
		tie["legs"][leg] = [hg, ag]
	comp["ko_leg"] = leg + 1
	if int(comp["ko_leg"]) < legs_for_round(int(comp["groups"].size() * 4), ki):
		return lines
	# Both legs are done: settle every tie and build the next round.
	var away_goals: bool = bool(career.continental.get("away_goals", false))
	var winners: Array = []
	var ko_prize: int = int(PRIZE_KO[mini(ki, PRIZE_KO.size() - 1)])
	for tie in ties:
		var home_id := str(tie["home"])
		var away_id := str(tie["away"])
		if home_id == "" or away_id == "":
			winners.append(home_id if home_id != "" else away_id)
			continue
		var winner := _settle_tie(tie, away_goals, rng)
		winners.append(winner)
		_award(world, career, comp, winner, ko_prize)
		if winner == user:
			career.current_club().board_confidence = mini(100, int(career.current_club().board_confidence) + 2)
		elif home_id == user or away_id == user:
			comp["user_out"] = true
			career.current_club().board_confidence = maxi(0, int(career.current_club().board_confidence) - 2)
	comp["ko_index"] = ki + 1
	comp["ko_leg"] = 0
	if winners.size() == 1:
		comp["winner"] = str(winners[0])
		_award(world, career, comp, str(winners[0]), PRIZE_CHAMPION)
		var champ = world.clubs.get(str(winners[0]))
		lines.append("Continental: %s won the %s." % [champ.name if champ != null else str(winners[0]), comp["name"]])
		if str(winners[0]) == user:
			career.current_club().board_confidence = mini(100, int(career.current_club().board_confidence) + 5)
	else:
		var next_ties: Array = []
		for i in range(0, winners.size(), 2):
			if i + 1 < winners.size():
				next_ties.append(_ko_tie(str(winners[i]), str(winners[i + 1])))
		comp["ko"].append(next_ties)
	return lines


static func resolve_matchday(world, career, rng, user_result: Dictionary = {}) -> Array:
	## Plays the next matchday of every competition (the user's own match
	## comes from the played match when given). Returns news lines.
	var lines: Array = []
	var cont: Dictionary = career.continental
	if cont.is_empty():
		return lines
	if int(cont.get("matchday", 0)) >= total_matchdays(cont):
		return lines
	var used_user := false
	for key in KEYS:
		var comp: Dictionary = cont["comps"].get(key, {})
		if comp.is_empty() or str(comp.get("winner", "")) != "":
			continue
		var ur: Dictionary = {}
		if not user_result.is_empty() and not used_user and key == str(cont.get("user_comp", "")) and not bool(comp.get("user_out", false)):
			ur = user_result
		var md := int(comp.get("group_md", 0))
		if md < GROUP_ROUNDS:
			lines.append_array(_play_group_matchday(world, career, comp, rng, ur))
		else:
			lines.append_array(_play_ko_leg(world, career, comp, rng, ur))
		if not ur.is_empty():
			used_user = true
	cont["matchday"] = int(cont.get("matchday", 0)) + 1
	cont["next_round_at"] = int(cont.get("next_round_at", FIRST_ROUND_AT)) + int(cont.get("step", 2))
	return lines


static func finish(world, career, rng) -> void:
	## Resolves the remaining matchdays without user input (season rollover).
	var guard := 0
	while not career.continental.is_empty() and int(career.continental.get("matchday", 0)) < total_matchdays(career.continental) and guard < 40:
		guard += 1
		resolve_matchday(world, career, rng)


static func rollover(world, career, standings: Dictionary) -> Array:
	## Archives this season's winners, then builds next season's competitions
	## from the final standings plus the national cup winner.
	var lines: Array = []
	if not career.continental.is_empty():
		finish(world, career, Rng.new(world.seed_value * 89 + world.season * 317 + 11))
		var entry := {"season": int(career.continental.get("season", world.season))}
		for key in KEYS:
			var comp: Dictionary = career.continental.get("comps", {}).get(key, {})
			var winner_id := str(comp.get("winner", ""))
			var winner_name: String = ""
			if winner_id != "" and world.clubs.has(winner_id):
				winner_name = str(world.clubs[winner_id].name)
			entry[key] = {"winner": winner_name, "winner_id": winner_id}
			if winner_name != "":
				lines.append("%s: %s lifted the trophy." % [NAMES[key], winner_name])
		career.continental_history.append(entry)
		if career.continental_history.size() > 30:
			career.continental_history = career.continental_history.slice(career.continental_history.size() - 30)
	for line in start_season(world, career, standings):
		lines.append(str(line))
	return lines


# ----------------------------------------------------------------------- UI

static func user_status(career) -> String:
	## One-line state for the UI.
	var cont: Dictionary = career.continental
	if cont.is_empty():
		return "No continental competition this season."
	var key := str(cont.get("user_comp", ""))
	if key == "":
		return "Not qualified for continental football."
	var comp: Dictionary = cont["comps"].get(key, {})
	if str(comp.get("winner", "")) != "":
		var champ = career.world.clubs.get(str(comp["winner"]))
		return "%s: %s won it." % [NAMES[key], champ.name if champ != null else str(comp["winner"])]
	if bool(comp.get("user_out", false)):
		return "%s: eliminated." % NAMES[key]
	var fx: Dictionary = user_fixture(career)
	if fx.is_empty():
		return "%s: %s." % [NAMES[key], "group stage" if int(comp.get("group_md", 0)) < GROUP_ROUNDS else "knockout"]
	var home = career.world.clubs.get(str(fx["home"]))
	var away = career.world.clubs.get(str(fx["away"]))
	var hn: String = home.short_name if home != null else str(fx["home"])
	var an: String = away.short_name if away != null else str(fx["away"])
	var txt := "%s: %s vs %s (%s)." % [NAMES[key], hn, an, str(fx.get("stage", ""))]
	var info := user_tie(career)
	if not info.is_empty() and int(info["leg"]) == 1:
		var agg := tie_aggregate(info["tie"])
		if not agg.is_empty():
			var user_home: bool = str(info["tie"]["home"]) == str(career.club_id)
			var ours: int = int(agg[0]) if user_home else int(agg[1])
			var theirs: int = int(agg[1]) if user_home else int(agg[0])
			txt += " Aggregate %d-%d." % [ours, theirs]
	return txt


static func user_tie(career) -> Dictionary:
	## The user's current knockout tie: {round, leg, tie} or {}.
	var cont: Dictionary = career.continental
	var key := str(cont.get("user_comp", ""))
	if key == "":
		return {}
	var comp: Dictionary = cont["comps"].get(key, {})
	if comp.is_empty() or str(comp.get("winner", "")) != "":
		return {}
	var ki := int(comp.get("ko_index", 0))
	if ki >= comp.get("ko", []).size():
		return {}
	for tie in comp["ko"][ki]:
		if str(tie["home"]) == str(career.club_id) or str(tie["away"]) == str(career.club_id):
			return {"round": ki, "leg": int(comp.get("ko_leg", 0)), "tie": tie}
	return {}
