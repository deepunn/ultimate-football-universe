extends RefCounted
## League model: clubs, fixtures, standings and season state.

var id := ""
var name := ""
var country := ""
var country_code := ""
var tier := 1
var strength := 70
var club_ids := []
var fixtures := []          # Array of rounds; each round is an Array of [home_id, away_id]
var round_index := 0
var table := {}             # club_id -> {played, won, drawn, lost, gf, ga, pts}
var season := 2026


func init_table() -> void:
	table = {}
	for cid in club_ids:
		table[cid] = {"played": 0, "won": 0, "drawn": 0, "lost": 0, "gf": 0, "ga": 0, "pts": 0}


func standings() -> Array:
	## Returns club ids sorted by points, goal difference, goals for.
	var ids: Array = club_ids.duplicate()
	ids.sort_custom(func(a, b):
		var ta: Dictionary = table.get(a, {})
		var tb: Dictionary = table.get(b, {})
		if int(ta.get("pts", 0)) != int(tb.get("pts", 0)):
			return int(ta.get("pts", 0)) > int(tb.get("pts", 0))
		var gda: int = int(ta.get("gf", 0)) - int(ta.get("ga", 0))
		var gdb: int = int(tb.get("gf", 0)) - int(tb.get("ga", 0))
		if gda != gdb:
			return gda > gdb
		if int(ta.get("gf", 0)) != int(tb.get("gf", 0)):
			return int(ta.get("gf", 0)) > int(tb.get("gf", 0))
		return str(a) < str(b)
	)
	return ids


func position_of(club_id: String) -> int:
	return standings().find(club_id) + 1


func next_fixture_for(club_id: String) -> Dictionary:
	## Returns {"round": int, "home": String, "away": String} or {} when the season is over.
	for r in range(round_index, fixtures.size()):
		for pair in fixtures[r]:
			if pair[0] == club_id or pair[1] == club_id:
				return {"round": r, "home": pair[0], "away": pair[1]}
	return {}


func apply_result(home_id: String, away_id: String, home_goals: int, away_goals: int) -> void:
	for cid in [home_id, away_id]:
		if not table.has(cid):
			table[cid] = {"played": 0, "won": 0, "drawn": 0, "lost": 0, "gf": 0, "ga": 0, "pts": 0}
	var h: Dictionary = table[home_id]
	var a: Dictionary = table[away_id]
	h["played"] += 1
	a["played"] += 1
	h["gf"] += home_goals
	h["ga"] += away_goals
	a["gf"] += away_goals
	a["ga"] += home_goals
	if home_goals > away_goals:
		h["won"] += 1
		a["lost"] += 1
		h["pts"] += 3
	elif home_goals < away_goals:
		a["won"] += 1
		h["lost"] += 1
		a["pts"] += 3
	else:
		h["drawn"] += 1
		a["drawn"] += 1
		h["pts"] += 1
		a["pts"] += 1


func is_season_over() -> bool:
	return round_index >= fixtures.size()


func to_dict() -> Dictionary:
	return {
		"id": id, "name": name, "country": country, "country_code": country_code, "tier": tier, "strength": strength,
		"club_ids": club_ids.duplicate(), "fixtures": fixtures.duplicate(true), "round_index": round_index,
		"table": table.duplicate(true), "season": season,
	}


static func from_dict(d: Dictionary):
	var l = load("res://scripts/data/league.gd").new()
	l.id = str(d.get("id", ""))
	l.name = str(d.get("name", ""))
	l.country = str(d.get("country", ""))
	l.country_code = str(d.get("country_code", ""))
	l.tier = int(d.get("tier", 1))
	l.strength = int(d.get("strength", 70))
	l.club_ids = d.get("club_ids", []).duplicate()
	l.fixtures = d.get("fixtures", []).duplicate(true)
	l.round_index = int(d.get("round_index", 0))
	l.table = d.get("table", {}).duplicate(true)
	l.season = int(d.get("season", 2026))
	return l
