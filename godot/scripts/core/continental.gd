extends RefCounted
## Continental club competitions, one set per confederation (UEFA, CONMEBOL,
## CONCACAF, AFC, CAF, OFC). Every top-division league feeds its
## confederation's pool: champions first, then the remaining places in order,
## and the national cup winner enters the second competition. Each competition
## runs a group stage (groups of four, double round-robin) followed by a
## two-legged knockout bracket, interleaved with the league calendar like the
## national cup. State lives on the Career (`career.continental`) so the
## compact world save format is untouched and older saves get seeded
## competitions, and the winners are archived in `career.continental_history`.

const Rng = preload("res://scripts/core/rng.gd")
const MatchEngine = preload("res://scripts/sim/match_engine.gd")
const LeagueSim = preload("res://scripts/sim/league_sim.gd")

const CONFEDERATIONS := ["UEFA", "CONMEBOL", "CONCACAF", "AFC", "CAF", "OFC"]
const CONF_LONG := {
	"UEFA": "Europe", "CONMEBOL": "South America", "CONCACAF": "North America",
	"AFC": "Asia", "CAF": "Africa", "OFC": "Oceania",
}
## Competition keys are unique across the world so history and UI lookups are simple.
const COMP_DEFS := {
	"UEFA": [["CL", "Champions League"], ["EL", "Europa League"], ["UECL", "Conference League"]],
	"CONMEBOL": [["LIB", "Copa Libertadores"], ["SUD", "Copa Sudamericana"]],
	"CONCACAF": [["CCC", "CONCACAF Champions Cup"], ["CCL", "CONCACAF Central Cup"]],
	"AFC": [["ACL", "AFC Champions League"], ["AFC", "AFC Cup"]],
	"CAF": [["CAFCL", "CAF Champions League"], ["CAFCC", "CAF Confederation Cup"]],
	"OFC": [["OFC", "OFC Champions League"]],
}
## Country code -> confederation (covers the shipped database and the
## fictional generator; unknown countries fall back to UEFA).
const COUNTRY_CONF := {
	# UEFA
	"TR": "UEFA", "EN": "UEFA", "SC": "UEFA", "WL": "UEFA", "NI": "UEFA", "IE": "UEFA",
	"ES": "UEFA", "DE": "UEFA", "IT": "UEFA", "FR": "UEFA", "NL": "UEFA", "PT": "UEFA",
	"BE": "UEFA", "AT": "UEFA", "CH": "UEFA", "GR": "UEFA", "RU": "UEFA", "UA": "UEFA",
	"PL": "UEFA", "CZ": "UEFA", "DK": "UEFA", "SE": "UEFA", "NO": "UEFA", "FI": "UEFA",
	"IS": "UEFA", "HR": "UEFA", "RS": "UEFA", "RO": "UEFA", "HU": "UEFA", "BG": "UEFA",
	"IL": "UEFA", "AL": "UEFA", "AD": "UEFA", "AM": "UEFA", "AZ": "UEFA", "BY": "UEFA",
	"BA": "UEFA", "CY": "UEFA", "EE": "UEFA", "FO": "UEFA", "GE": "UEFA", "GI": "UEFA",
	"KZ": "UEFA", "XK": "UEFA", "LV": "UEFA", "LT": "UEFA", "LU": "UEFA", "MT": "UEFA",
	"MD": "UEFA", "ME": "UEFA", "MK": "UEFA", "SK": "UEFA", "SI": "UEFA",
	# CONMEBOL
	"BR": "CONMEBOL", "AR": "CONMEBOL", "BO": "CONMEBOL", "CL": "CONMEBOL", "CO": "CONMEBOL",
	"EC": "CONMEBOL", "PY": "CONMEBOL", "PE": "CONMEBOL", "UY": "CONMEBOL", "VE": "CONMEBOL",
	# CONCACAF
	"US": "CONCACAF", "MX": "CONCACAF", "CA": "CONCACAF", "CR": "CONCACAF", "CU": "CONCACAF",
	"DO": "CONCACAF", "SV": "CONCACAF", "JM": "CONCACAF", "NCA": "CONCACAF", "PR": "CONCACAF",
	# AFC
	"SA": "AFC", "JP": "AFC", "KR": "AFC", "QA": "AFC", "AE": "AFC", "AU": "AFC", "BH": "AFC",
	"CN": "AFC", "HK": "AFC", "IN": "AFC", "ID": "AFC", "IR": "AFC", "IQ": "AFC", "JO": "AFC",
	"KG": "AFC", "LB": "AFC", "MY": "AFC", "OM": "AFC", "PH": "AFC", "SG": "AFC", "SY": "AFC",
	"TJ": "AFC", "TH": "AFC", "TM": "AFC", "UZ": "AFC", "VN": "AFC",
	# CAF
	"MA": "CAF", "EG": "CAF", "ZA": "CAF", "DZ": "CAF", "AO": "CAF", "BW": "CAF", "CM": "CAF",
	"CD": "CAF", "ET": "CAF", "GH": "CAF", "CI": "CAF", "KE": "CAF", "LY": "CAF", "MW": "CAF",
	"ML": "CAF", "NA": "CAF", "NG": "CAF", "RW": "CAF", "SN": "CAF", "TZ": "CAF", "TN": "CAF",
	"UG": "CAF", "ZM": "CAF", "ZW": "CAF",
	# OFC
	"NZ": "OFC",
}
const FIRST_ROUND_AT := 5
const GROUP_ROUNDS := 6
const PRIZE_ENTRY := 500_000
const PRIZE_GROUP_WIN := 200_000
const PRIZE_GROUP_DRAW := 75_000
const PRIZE_KO := [1_000_000, 2_000_000, 3_000_000, 5_000_000]
const PRIZE_CHAMPION := 6_000_000


# ------------------------------------------------------------------ helpers

static func confederation_of(country_code: String) -> String:
	return str(COUNTRY_CONF.get(country_code.to_upper(), "UEFA"))


static func comp_defs(conf: String) -> Array:
	return COMP_DEFS.get(conf, [])


static func comp_name(key: String) -> String:
	for conf in COMP_DEFS.keys():
		for def in COMP_DEFS[conf]:
			if str(def[0]) == key:
				return str(def[1])
	return key


static func comp_size(world, conf: String) -> int:
	## Clubs per competition in a confederation, scaled to its number of top
	## divisions: small confederations get 8, mid-size 16, UEFA-scale 32.
	var top := 0
	for lid in world.league_order:
		var lg = world.leagues[lid]
		if int(lg.tier) != 1:
			continue
		if confederation_of(str(lg.country_code)) == conf:
			top += 1
	if top <= 2:
		return 8
	if top <= 6:
		return 16
	return 32


static func conf_leagues(world, conf: String) -> Array:
	## [top, lower] leagues of one confederation.
	var top: Array = []
	var lower: Array = []
	for lid in world.league_order:
		var lg = world.leagues[lid]
		if confederation_of(str(lg.country_code)) != conf:
			continue
		if int(lg.tier) == 1:
			top.append(lg)
		else:
			lower.append(lg)
	return [top, lower]


static func ko_rounds(size: int) -> int:
	var n: int = size / 2
	var rounds := 0
	while n > 1:
		n /= 2
		rounds += 1
	return rounds


static func total_matchdays(cont: Dictionary) -> int:
	## Group matchdays plus every knockout round of the largest field; all
	## rounds are two-legged except the single-match final.
	var size := int(cont.get("size", 8))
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


static func country_coefficient(career, country_code: String) -> int:
	## Sum of the last stored seasons' continental points for a country.
	var total := 0
	for entry in career.country_coeffs.get(country_code, []):
		if typeof(entry) == TYPE_ARRAY and entry.size() >= 2:
			total += int(entry[1])
		else:
			total += int(entry)
	return total


static func _country_prestige(world, country_code: String) -> int:
	var total := 0
	var n := 0
	for lid in world.league_order:
		var lg = world.leagues[lid]
		if str(lg.country_code) != country_code or int(lg.tier) != 1:
			continue
		for cid in lg.club_ids:
			if world.clubs.has(cid):
				total += int(world.clubs[cid].reputation)
				n += 1
	return total / maxi(1, n)


static func ranked_countries(world, career, conf: String) -> Array:
	## Country codes with a top division in the confederation, by coefficient
	## (then club prestige, then code).
	var codes := {}
	for lg in conf_leagues(world, conf)[0]:
		codes[str(lg.country_code)] = true
	var out: Array = codes.keys()
	out.sort_custom(func(a, b):
		var ca := country_coefficient(career, str(a))
		var cb := country_coefficient(career, str(b))
		if ca != cb:
			return ca > cb
		var ra := _country_prestige(world, str(a))
		var rb := _country_prestige(world, str(b))
		if ra != rb:
			return ra > rb
		return str(a) < str(b))
	return out


static func country_slots(world, career, conf: String) -> Dictionary:
	## Every country is guaranteed one slot; the remaining places are handed
	## out round by round in coefficient order.
	var ranked := ranked_countries(world, career, conf)
	var slots := {}
	if ranked.is_empty():
		return slots
	for cc in ranked:
		slots[cc] = 1
	var total: int = comp_size(world, conf) * comp_defs(conf).size()
	var remaining: int = maxi(0, total - ranked.size())
	var idx := 0
	while remaining > 0:
		var cc := str(ranked[idx % ranked.size()])
		slots[cc] = int(slots[cc]) + 1
		remaining -= 1
		idx += 1
	return slots


static func country_rank(career, country_code: String) -> int:
	## 1-based rank of a country inside its confederation.
	var conf := "UEFA"
	var lg = career.world.leagues.get(str(career.league_id))
	if lg != null:
		conf = confederation_of(str(lg.country_code))
	var ranked: Array = ranked_countries(career.world, career, conf)
	var pos := ranked.find(country_code)
	return pos + 1 if pos >= 0 else 0


static func _licensed(world, club_id: String) -> bool:
	## Licensing: a club needs a playable squad and a stadium to enter.
	var c = world.clubs.get(club_id)
	if c == null:
		return false
	return c.player_ids.size() >= 11 and int(c.stadium_capacity) > 0


static func _award_coeff(career, club_id: String, pts: int) -> void:
	## Adds continental coefficient points to a club's country.
	if pts <= 0:
		return
	var cl = career.world.clubs.get(club_id)
	if cl == null:
		return
	var lg = career.world.leagues.get(str(cl.league_id))
	if lg == null:
		return
	var cc := str(lg.country_code)
	if not career.continental.has("coeff"):
		career.continental["coeff"] = {}
	career.continental["coeff"][cc] = int(career.continental["coeff"].get(cc, 0)) + pts


static func qualify(world, career, standings: Dictionary = {}, conf: String = "UEFA") -> Dictionary:
	## Splits one confederation's clubs into its competitions using country
	## slots: each country enters its table-ordered clubs up to its slot count,
	## round by round in coefficient order. The national cup winner is pushed
	## into the second competition. Licensing rules skip ineligible clubs.
	var defs: Array = comp_defs(conf)
	if defs.is_empty():
		return {}
	var size := comp_size(world, conf)
	var needed: int = size * defs.size()
	var split: Array = conf_leagues(world, conf)
	var top: Array = split[0]
	var lower: Array = split[1]
	var ranked := ranked_countries(world, career, conf)
	var slots := country_slots(world, career, conf)
	# Per-country pool: every league of the country, top divisions first,
	# each in table order.
	var by_country := {}
	for lg in top + lower:
		var cc := str(lg.country_code)
		if not by_country.has(cc):
			by_country[cc] = []
		by_country[cc].append_array(_ordered_clubs(world, lg, standings))
	var max_slots := 0
	for cc in ranked:
		max_slots = maxi(max_slots, int(slots.get(cc, 0)))
	var ordered: Array = []
	var seen := {}
	for rank in range(max_slots):
		for cc in ranked:
			if rank >= int(slots.get(cc, 0)):
				continue
			var pool: Array = by_country.get(cc, [])
			for i in range(rank, pool.size()):
				var cid := str(pool[i])
				if seen.has(cid) or not _licensed(world, cid):
					continue
				ordered.append(cid)
				seen[cid] = true
				break
	# Tiny worlds: fill any remaining places from all remaining clubs.
	var guard := 0
	while ordered.size() < needed and guard < 400:
		guard += 1
		var added := false
		for lg in top + lower:
			for cid in _ordered_clubs(world, lg, standings):
				var sid := str(cid)
				if seen.has(sid) or not _licensed(world, sid):
					continue
				ordered.append(sid)
				seen[sid] = true
				added = true
				break
			if added or ordered.size() >= needed:
				break
		if not added:
			break
	var first: Array = ordered.slice(0, size)
	var rest: Array = ordered.slice(size)
	var cup_winner := cup_winner_id(career)
	if cup_winner != "" and world.clubs.has(cup_winner) and not first.has(cup_winner):
		var cup_conf := ""
		var cup_league = world.leagues.get(str(world.clubs[cup_winner].league_id))
		if cup_league != null:
			cup_conf = confederation_of(str(cup_league.country_code))
		if cup_conf == conf:
			rest.erase(cup_winner)
			rest.push_front(cup_winner)
	var out := {}
	for i in range(defs.size()):
		var key := str(defs[i][0])
		if i == 0:
			out[key] = first
		else:
			out[key] = rest.slice((i - 1) * size, i * size)
	return out


static func cup_winner_id(career) -> String:
	if career.cup_history.is_empty():
		return ""
	var last: Dictionary = career.cup_history[career.cup_history.size() - 1]
	return str(last.get("winner_id", ""))


# --------------------------------------------------------------- lifecycle

static func start_season(world, career, standings: Dictionary = {}) -> Array:
	## Builds every confederation's competitions for the current season.
	var confs := {}
	var user_conf := ""
	var user_key := ""
	var max_size := 8
	for conf in CONFEDERATIONS:
		var count := 0
		for lg in conf_leagues(world, conf)[0]:
			count += int(lg.club_ids.size())
		for lg in conf_leagues(world, conf)[1]:
			count += int(lg.club_ids.size())
		if count < 4:
			continue  # no clubs of this confederation in this world
		var size := comp_size(world, conf)
		max_size = maxi(max_size, size)
		var entrants: Dictionary = qualify(world, career, standings, conf)
		var comps := {}
		for def in comp_defs(conf):
			var key := str(def[0])
			comps[key] = _build_comp(world, career, key, entrants.get(key, []), size)
		var ukey := ""
		for key in comps.keys():
			if comps[key]["teams"].has(str(career.club_id)):
				ukey = str(key)
				break
		if ukey != "":
			user_conf = conf
			user_key = ukey
		confs[conf] = {"comps": comps, "size": size}
	var league = career.current_league()
	var rounds_left: int = maxi(1, int(league.fixtures.size()) - FIRST_ROUND_AT - 2)
	var md_total := GROUP_ROUNDS + (ko_rounds(max_size) - 1) * 2 + 1
	var step := clampi(rounds_left / maxi(1, md_total), 1, 6)
	career.continental = {
		"season": int(world.season), "size": max_size, "matchday": 0, "version": 3,
		"next_round_at": FIRST_ROUND_AT, "step": step, "confs": confs,
		"user_conf": user_conf, "user_comp": user_key, "notice": "", "away_goals": false,
	}
	var lines: Array = []
	if user_key != "":
		lines.append("Continental: %s has qualified for the %s." % [career.current_club().name, comp_name(user_key)])
	return lines


static func ensure_season(world, career) -> void:
	## Seeds the competitions for saves made before they existed (or a new
	## career). Uses the current tables as a proxy for the final standings.
	if not career.continental.is_empty():
		migrate(career)
		# Stale season mismatch (e.g. after fast-forward save/load): clear and
		# reseed so the calendar cannot deadlock on an old season's state.
		if career.continental.is_empty():
			pass
		elif int(career.continental.get("season", -1)) != int(world.season):
			career.continental = {}
		else:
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
	## Older state formats (v1 single-leg knockouts, v2 one global competition
	## set) cannot be converted losslessly into the per-confederation v3
	## format, so the current season is re-seeded from the current tables.
	## Archived history (`career.continental_history`) is never touched.
	if career.continental.is_empty():
		return
	if int(career.continental.get("version", 1)) >= 3:
		return
	career.continental = {}
	ensure_season(career.world, career)


static func round_due(career) -> bool:
	var cont: Dictionary = career.continental
	if cont.is_empty():
		return false
	# Stale save/load state: continental belongs to a different world season.
	if career.world == null or int(cont.get("season", -1)) != int(career.world.season):
		return false
	if int(cont.get("matchday", 0)) >= total_matchdays(cont):
		return false
	if career.season_over():
		# The league calendar is finished but continental matchdays remain. Only
		# report due when the user still has a match to play; if the user is out
		# (or not entered), rollover() will finish the remaining matchdays and
		# the career loop must not resolve one matchday and then dead-end.
		return not user_fixture(career).is_empty()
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
		"key": key, "name": comp_name(key), "teams": teams.duplicate(),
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
	for round_ties in comp.get("ko", []):
		for tie in round_ties:
			if str(tie["home"]) == str(career.club_id) or str(tie["away"]) == str(career.club_id):
				return true
	return false


static func user_competition(career) -> Dictionary:
	## {conf, key, comp} for the user's competition, or {}.
	var cont: Dictionary = career.continental
	if cont.is_empty():
		return {}
	var conf := str(cont.get("user_conf", ""))
	var key := str(cont.get("user_comp", ""))
	if conf == "" or key == "":
		return {}
	var comp: Dictionary = cont.get("confs", {}).get(conf, {}).get("comps", {}).get(key, {})
	if comp.is_empty():
		return {}
	return {"conf": conf, "key": key, "comp": comp}


static func user_comp_name(career) -> String:
	var uc := user_competition(career)
	return str(uc["comp"]["name"]) if not uc.is_empty() else "Continental"


static func all_comps(career) -> Array:
	## Every competition in the career: [{conf, key, comp}].
	var out: Array = []
	for conf in CONFEDERATIONS:
		var cd: Dictionary = career.continental.get("confs", {}).get(conf, {})
		for key in cd.get("comps", {}).keys():
			out.append({"conf": conf, "key": str(key), "comp": cd["comps"][key]})
	return out


static func user_fixture(career) -> Dictionary:
	## The user's continental match for the next matchday, or {}.
	var uc := user_competition(career)
	if uc.is_empty():
		return {}
	var key: String = uc["key"]
	var comp: Dictionary = uc["comp"]
	if bool(comp.get("user_out", false)) or str(comp.get("winner", "")) != "":
		return {}
	var user := str(career.club_id)
	var md := int(comp.get("group_md", 0))
	var groups: Array = comp.get("groups", [])
	if md < GROUP_ROUNDS:
		for gi in range(groups.size()):
			var group: Array = groups[gi]
			if not group.has(user):
				continue
			var group_fixtures: Array = comp.get("group_fixtures", [])
			if gi >= group_fixtures.size():
				return {}
			var md_rounds: Array = group_fixtures[gi]
			if md < 0 or md >= md_rounds.size():
				return {}
			for pair in md_rounds[md]:
				var home_id := str(pair[0])
				var away_id := str(pair[1])
				if home_id == "" or away_id == "":
					continue
				if career.world == null or not career.world.clubs.has(home_id) or not career.world.clubs.has(away_id):
					continue
				if home_id == user or away_id == user:
					return {"comp": key, "name": comp["name"], "home": home_id, "away": away_id,
						"stage": "Group stage, matchday %d" % (md + 1)}
		return {}
	var ko: Array = comp.get("ko", [])
	if ko.is_empty():
		_seed_knockout(career, comp)
		ko = comp.get("ko", [])
	var ki := int(comp.get("ko_index", 0))
	if ki < 0 or ki >= ko.size():
		return {}
	var leg := int(comp.get("ko_leg", 0))
	var legs := legs_for_round(groups.size() * 4, ki)
	var round_ties: Array = ko[ki]
	for tie in round_ties:
		var home_id := str(tie.get("home", ""))
		var away_id := str(tie.get("away", ""))
		if home_id == "" or away_id == "":
			continue
		if career.world == null or not career.world.clubs.has(home_id) or not career.world.clubs.has(away_id):
			continue
		if home_id == user or away_id == user:
			var leg_home := home_id if leg == 0 else away_id
			var leg_away := away_id if leg == 0 else home_id
			var stage := ko_round_name(groups.size() * 4, ki)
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
			if not world.clubs.has(home_id) or not world.clubs.has(away_id):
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
			_award_coeff(career, home_id, 2 if hg > ag else (1 if hg == ag else 0))
			_award_coeff(career, away_id, 2 if ag > hg else (1 if hg == ag else 0))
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
		lines.append("Continental: The %s group stage has concluded." % comp["name"])
		var user_in_groups := false
		for group in comp.get("groups", []):
			if group.has(user):
				user_in_groups = true
				break
		if user_in_groups and bool(comp.get("user_out", false)):
			lines.append("Continental: %s did not qualify for the %s knockout stage." % [career.current_club().name, comp["name"]])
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


static func find_comp(career, comp_key: String) -> Dictionary:
	for entry in all_comps(career):
		if str(entry["key"]) == comp_key:
			return entry["comp"]
	return {}


static func group_table(career, comp_key: String, group_index: int) -> Array:
	var comp: Dictionary = find_comp(career, comp_key)
	if comp.is_empty() or group_index < 0 or group_index >= comp.get("groups", []).size():
		return []
	return _group_table_for(comp, group_index)


static func user_group_index(career) -> int:
	var uc := user_competition(career)
	if uc.is_empty():
		return -1
	var comp: Dictionary = uc["comp"]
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
		var home_missing: bool = home_id == "" or not world.clubs.has(home_id)
		var away_missing: bool = away_id == "" or not world.clubs.has(away_id)
		if home_missing or away_missing:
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
	var round_name := ko_round_name(int(comp["groups"].size() * 4), ki)
	var is_final := ki >= ko_rounds(int(comp["groups"].size() * 4)) - 1
	for tie in ties:
		var home_id := str(tie["home"])
		var away_id := str(tie["away"])
		var home_missing: bool = home_id == "" or not world.clubs.has(home_id)
		var away_missing: bool = away_id == "" or not world.clubs.has(away_id)
		if home_missing or away_missing:
			var bye_winner := "" if home_missing else home_id
			if bye_winner == "":
				bye_winner = "" if away_missing else away_id
			tie["winner"] = bye_winner
			tie["pens"] = [0, 0]
			winners.append(bye_winner)
			continue
		var winner := _settle_tie(tie, away_goals, rng)
		if winner == "":
			# Defensive: a malformed tie must never remain undecided in a knockout.
			var pens := _shootout(rng)
			tie["pens"] = pens
			winner = home_id if int(pens[0]) >= int(pens[1]) else away_id
			tie["winner"] = winner
		winners.append(winner)
		_award(world, career, comp, winner, ko_prize)
		_award_coeff(career, str(winner), 1)
		var pens: Array = tie.get("pens", [0, 0])
		var decided_on_pens := int(pens[0]) > 0 or int(pens[1]) > 0
		var agg: Array = tie_aggregate(tie)
		if home_id == user or away_id == user:
			var hname: String = str(world.clubs[home_id].name) if world.clubs.has(home_id) else home_id
			var aname: String = str(world.clubs[away_id].name) if world.clubs.has(away_id) else away_id
			var score_txt := "%s %d-%d %s" % [hname, int(agg[0]), int(agg[1]), aname] if agg.size() >= 2 else "%s vs %s" % [hname, aname]
			if decided_on_pens:
				var pens_note := "no extra time, penalties %d-%d" % [int(pens[0]), int(pens[1])]
				if is_final:
					score_txt += " (level after 90 minutes, %s)" % pens_note
				else:
					score_txt += " (level on aggregate, %s)" % pens_note
			if winner == user:
				if is_final:
					# Trophy/champion line is appended below; keep this as the decisive result.
					lines.append("Continental: %s won the %s final: %s." % [career.current_club().name, comp["name"], score_txt])
				else:
					career.current_club().board_confidence = mini(100, int(career.current_club().board_confidence) + 2)
					lines.append("Continental: %s advanced from the %s (%s, %s)." % [career.current_club().name, round_name, comp["name"], score_txt])
			else:
				comp["user_out"] = true
				career.current_club().board_confidence = maxi(0, int(career.current_club().board_confidence) - 2)
				if is_final:
					lines.append("Continental: %s lost the %s final: %s." % [career.current_club().name, comp["name"], score_txt])
				else:
					lines.append("Continental: %s were eliminated from the %s (%s, %s)." % [career.current_club().name, round_name, comp["name"], score_txt])
	comp["ko_index"] = ki + 1
	comp["ko_leg"] = 0
	if winners.size() == 1:
		comp["winner"] = str(winners[0])
		_award(world, career, comp, str(winners[0]), PRIZE_CHAMPION)
		_award_coeff(career, str(winners[0]), 2)
		var champ = world.clubs.get(str(winners[0]))
		var champ_name: String = champ.name if champ != null else str(winners[0])
		if str(winners[0]) == user:
			career.current_club().board_confidence = mini(100, int(career.current_club().board_confidence) + 5)
			# A specific user-final line was already added above when applicable.
			if not is_final:
				lines.append("Continental: %s won the %s." % [champ_name, comp["name"]])
		else:
			lines.append("Continental: %s won the %s." % [champ_name, comp["name"]])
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
	for conf in CONFEDERATIONS:
		var cd: Dictionary = cont.get("confs", {}).get(conf, {})
		for key in cd.get("comps", {}).keys():
			var comp: Dictionary = cd["comps"][key]
			if str(comp.get("winner", "")) != "":
				continue
			var ur: Dictionary = {}
			if not user_result.is_empty() and not used_user and conf == str(cont.get("user_conf", "")) and str(key) == str(cont.get("user_comp", "")) and not bool(comp.get("user_out", false)):
				ur = user_result
			if int(comp.get("group_md", 0)) < GROUP_ROUNDS:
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
		for uc in all_comps(career):
			var comp: Dictionary = uc["comp"]
			var winner_id := str(comp.get("winner", ""))
			var winner_name: String = ""
			if winner_id != "" and world.clubs.has(winner_id):
				winner_name = str(world.clubs[winner_id].name)
			entry[str(comp["key"])] = {"winner": winner_name, "winner_id": winner_id, "name": str(comp["name"])}
			if winner_name != "":
				lines.append("%s: %s lifted the trophy." % [str(comp["name"]), winner_name])
		career.continental_history.append(entry)
		if career.continental_history.size() > 30:
			career.continental_history = career.continental_history.slice(career.continental_history.size() - 30)
	var coeff: Dictionary = career.continental.get("coeff", {})
	for cc in coeff.keys():
		if not career.country_coeffs.has(cc):
			career.country_coeffs[cc] = []
		career.country_coeffs[cc].append([int(career.continental.get("season", world.season)), int(coeff[cc])])
		if career.country_coeffs[cc].size() > 5:
			career.country_coeffs[cc] = career.country_coeffs[cc].slice(career.country_coeffs[cc].size() - 5)
	if not coeff.is_empty():
		var best_cc := ""
		for cc in coeff.keys():
			if best_cc == "" or int(coeff[cc]) > int(coeff[best_cc]):
				best_cc = str(cc)
		lines.append("Continental coefficient: %s earned the most points (%d)." % [best_cc, int(coeff[best_cc])])
	for line in start_season(world, career, standings):
		lines.append(str(line))
	return lines


# ----------------------------------------------------------------------- UI

static func user_status(career) -> String:
	## One-line state for the UI.
	var cont: Dictionary = career.continental
	if cont.is_empty():
		return "No continental competition this season."
	var uc := user_competition(career)
	if uc.is_empty():
		return "Not qualified for continental competition this season."
	var comp: Dictionary = uc["comp"]
	var comp_label := str(comp.get("name", "Continental"))
	if str(comp.get("winner", "")) != "":
		var champ = career.world.clubs.get(str(comp["winner"]))
		var champ_name: String = champ.name if champ != null else str(comp["winner"])
		if str(comp.get("winner", "")) == str(career.club_id):
			return "%s: Champions." % comp_label
		return "%s: Champion — %s." % [comp_label, champ_name]
	if bool(comp.get("user_out", false)):
		return "%s: Eliminated." % comp_label
	var fx: Dictionary = user_fixture(career)
	if fx.is_empty():
		if int(comp.get("group_md", 0)) < GROUP_ROUNDS:
			return "%s: Group stage in progress." % comp_label
		var ki := int(comp.get("ko_index", 0))
		if ki < comp.get("ko", []).size():
			var rn := ko_round_name(int(comp.get("groups", []).size() * 4), ki)
			return "%s: %s in progress." % [comp_label, rn]
		return "%s: Knockout stage in progress." % comp_label
	var home = career.world.clubs.get(str(fx["home"]))
	var away = career.world.clubs.get(str(fx["away"]))
	var hn: String = home.short_name if home != null else str(fx["home"])
	var an: String = away.short_name if away != null else str(fx["away"])
	var txt := "%s: %s vs %s (%s)." % [comp_label, hn, an, str(fx.get("stage", ""))]
	var info := user_tie(career)
	if not info.is_empty() and int(info.get("leg", 0)) == 1:
		var agg := tie_aggregate(info["tie"])
		if not agg.is_empty():
			var user_home: bool = str(info["tie"].get("home", "")) == str(career.club_id)
			var ours: int = int(agg[0]) if user_home else int(agg[1])
			var theirs: int = int(agg[1]) if user_home else int(agg[0])
			txt += " Aggregate after first leg: %d-%d." % [ours, theirs]
	return txt


static func user_tie(career) -> Dictionary:
	## The user's current knockout tie: {round, leg, tie} or {}.
	var uc := user_competition(career)
	if uc.is_empty():
		return {}
	var comp: Dictionary = uc["comp"]
	if str(comp.get("winner", "")) != "":
		return {}
	var ki := int(comp.get("ko_index", 0))
	if ki >= comp.get("ko", []).size():
		return {}
	for tie in comp["ko"][ki]:
		if str(tie["home"]) == str(career.club_id) or str(tie["away"]) == str(career.club_id):
			return {"round": ki, "leg": int(comp.get("ko_leg", 0)), "tie": tie}
	return {}
