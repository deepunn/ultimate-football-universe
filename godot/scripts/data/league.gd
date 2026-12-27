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
	if club_id.is_empty():
		return {}
	for r in range(maxi(0, round_index), fixtures.size()):
		var round_fixtures = fixtures[r]
		if typeof(round_fixtures) != TYPE_ARRAY:
			continue
		for pair in round_fixtures:
			if typeof(pair) != TYPE_ARRAY or pair.size() < 2:
				continue
			var home := str(pair[0])
			var away := str(pair[1])
			if home == club_id or away == club_id:
				return {"round": r, "home": home, "away": away}
	return {}


func apply_result(home_id: String, away_id: String, home_goals: int, away_goals: int) -> void:
	if home_id.is_empty() or away_id.is_empty() or home_id == away_id:
		return
	for cid in [home_id, away_id]:
		if not table.has(cid) or typeof(table[cid]) != TYPE_DICTIONARY:
			table[cid] = {"played": 0, "won": 0, "drawn": 0, "lost": 0, "gf": 0, "ga": 0, "pts": 0}
	var h: Dictionary = table[home_id]
	var a: Dictionary = table[away_id]
	h["played"] = int(h.get("played", 0)) + 1
	a["played"] = int(a.get("played", 0)) + 1
	h["gf"] = int(h.get("gf", 0)) + home_goals
	h["ga"] = int(h.get("ga", 0)) + away_goals
	a["gf"] = int(a.get("gf", 0)) + away_goals
	a["ga"] = int(a.get("ga", 0)) + home_goals
	if home_goals > away_goals:
		h["won"] = int(h.get("won", 0)) + 1
		a["lost"] = int(a.get("lost", 0)) + 1
		h["pts"] = int(h.get("pts", 0)) + 3
	elif home_goals < away_goals:
		a["won"] = int(a.get("won", 0)) + 1
		h["lost"] = int(h.get("lost", 0)) + 1
		a["pts"] = int(a.get("pts", 0)) + 3
	else:
		h["drawn"] = int(h.get("drawn", 0)) + 1
		a["drawn"] = int(a.get("drawn", 0)) + 1
		h["pts"] = int(h.get("pts", 0)) + 1
		a["pts"] = int(a.get("pts", 0)) + 1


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
	var raw_clubs = d.get("club_ids", [])
	l.club_ids = []
	if typeof(raw_clubs) == TYPE_ARRAY:
		for cid in raw_clubs:
			var s := str(cid)
			if not s.is_empty():
				l.club_ids.append(s)
	var raw_fixtures = d.get("fixtures", [])
	l.fixtures = raw_fixtures.duplicate(true) if typeof(raw_fixtures) == TYPE_ARRAY else []
	l.round_index = maxi(0, int(d.get("round_index", 0)))
	var raw_table = d.get("table", {})
	l.table = raw_table.duplicate(true) if typeof(raw_table) == TYPE_DICTIONARY else {}
	l.season = int(d.get("season", 2026))
	return l
