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


func _empty_table_row() -> Dictionary:
	return {"played": 0, "won": 0, "drawn": 0, "lost": 0, "gf": 0, "ga": 0, "pts": 0}


func ensure_table_row(cid: String) -> Dictionary:
	## Ensures a valid table row exists for cid; normalizes malformed rows in place.
	var key := str(cid).strip_edges()
	if key.is_empty():
		return _empty_table_row()
	if typeof(table) != TYPE_DICTIONARY:
		table = {}
	var raw = table.get(key, null)
	if typeof(raw) != TYPE_DICTIONARY:
		raw = _empty_table_row()
		table[key] = raw
	var row: Dictionary = raw
	for k in ["played", "won", "drawn", "lost", "gf", "ga", "pts"]:
		row[k] = maxi(0, int(row.get(k, 0)))
	return row


func init_table() -> void:
	table = {}
	if typeof(club_ids) != TYPE_ARRAY:
		return
	var seen := {}
	for cid in club_ids:
		var cid_str := str(cid).strip_edges()
		if cid_str.is_empty() or seen.has(cid_str):
			continue
		seen[cid_str] = true
		table[cid_str] = _empty_table_row()


func ensure_table_consistency() -> void:
	## Ensures table rows exist for known clubs and malformed rows are normalized.
	if typeof(table) != TYPE_DICTIONARY:
		table = {}
	if typeof(club_ids) != TYPE_ARRAY:
		return
	var seen := {}
	for cid in club_ids:
		var cid_str := str(cid).strip_edges()
		if cid_str.is_empty() or seen.has(cid_str):
			continue
		seen[cid_str] = true
		ensure_table_row(cid_str)


func standings() -> Array:
	## Returns club ids sorted by points, goal difference, goals for.
	var ids: Array = []
	var seen := {}
	if typeof(club_ids) == TYPE_ARRAY:
		for cid in club_ids:
			var cid_str := str(cid).strip_edges()
			if cid_str.is_empty() or seen.has(cid_str):
				continue
			seen[cid_str] = true
			ids.append(cid_str)
	ids.sort_custom(func(a, b):
		var ta_raw = table.get(a, {})
		var tb_raw = table.get(b, {})
		var ta: Dictionary = ta_raw if typeof(ta_raw) == TYPE_DICTIONARY else {}
		var tb: Dictionary = tb_raw if typeof(tb_raw) == TYPE_DICTIONARY else {}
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
	return standings().find(str(club_id).strip_edges()) + 1


func next_fixture_for(club_id: String) -> Dictionary:
	## Returns {"round": int, "home": String, "away": String} or {} when the season is over.
	var cid := str(club_id).strip_edges()
	if cid.is_empty() or typeof(fixtures) != TYPE_ARRAY:
		return {}
	var start: int = clampi(round_index, 0, fixtures.size())
	for r in range(start, fixtures.size()):
		var round_fixtures = fixtures[r]
		if typeof(round_fixtures) != TYPE_ARRAY:
			continue
		for pair in round_fixtures:
			if typeof(pair) != TYPE_ARRAY or pair.size() < 2:
				continue
			var home := str(pair[0]).strip_edges()
			var away := str(pair[1]).strip_edges()
			if home.is_empty() or away.is_empty() or home == away:
				continue
			if home == cid or away == cid:
				return {"round": r, "home": home, "away": away}
	return {}


func apply_result(home_id: String, away_id: String, home_goals: int, away_goals: int) -> void:
	var home := str(home_id).strip_edges()
	var away := str(away_id).strip_edges()
	if home.is_empty() or away.is_empty() or home == away:
		return
	var hg: int = maxi(0, int(home_goals))
	var ag: int = maxi(0, int(away_goals))
	var h: Dictionary = ensure_table_row(home)
	var a: Dictionary = ensure_table_row(away)
	h["played"] = int(h.get("played", 0)) + 1
	a["played"] = int(a.get("played", 0)) + 1
	h["gf"] = int(h.get("gf", 0)) + hg
	h["ga"] = int(h.get("ga", 0)) + ag
	a["gf"] = int(a.get("gf", 0)) + ag
	a["ga"] = int(a.get("ga", 0)) + hg
	if hg > ag:
		h["won"] = int(h.get("won", 0)) + 1
		a["lost"] = int(a.get("lost", 0)) + 1
		h["pts"] = int(h.get("pts", 0)) + 3
	elif hg < ag:
		a["won"] = int(a.get("won", 0)) + 1
		h["lost"] = int(h.get("lost", 0)) + 1
		a["pts"] = int(a.get("pts", 0)) + 3
	else:
		h["drawn"] = int(h.get("drawn", 0)) + 1
		a["drawn"] = int(a.get("drawn", 0)) + 1
		h["pts"] = int(h.get("pts", 0)) + 1
		a["pts"] = int(a.get("pts", 0)) + 1


func round_count() -> int:
	return fixtures.size() if typeof(fixtures) == TYPE_ARRAY else 0


func is_season_over() -> bool:
	if typeof(fixtures) != TYPE_ARRAY:
		return true
	return maxi(0, round_index) >= fixtures.size()


func get_round_fixtures(round_idx: int) -> Array:
	## Returns a sanitized copy of the fixture pairs for the given round.
	if typeof(fixtures) != TYPE_ARRAY:
		return []
	if round_idx < 0 or round_idx >= fixtures.size():
		return []
	var round_fixtures = fixtures[round_idx]
	if typeof(round_fixtures) != TYPE_ARRAY:
		return []
	var out: Array = []
	for pair in round_fixtures:
		if typeof(pair) != TYPE_ARRAY or pair.size() < 2:
			continue
		var home := str(pair[0]).strip_edges()
		var away := str(pair[1]).strip_edges()
		if home.is_empty() or away.is_empty() or home == away:
			continue
		out.append([home, away])
	return out


func ensure_fixtures_consistency() -> void:
	## Normalizes fixtures in place and clamps round_index to valid bounds.
	fixtures = sanitize_fixtures(fixtures)
	if typeof(table) != TYPE_DICTIONARY:
		table = {}
	round_index = clampi(int(round_index), 0, fixtures.size())


func round_label(round_idx: int = -1) -> String:
	## Bounds-safe round label for UI/logs. Uses current round_index when round_idx < 0.
	var total: int = round_count()
	var idx: int = round_idx if round_idx >= 0 else int(round_index)
	if total <= 0:
		return "No fixtures"
	if idx < 0:
		return "Round 0/%d" % total
	if idx >= total:
		return "Season over (%d/%d)" % [total, total]
	return "Round %d/%d" % [idx + 1, total]


func to_dict() -> Dictionary:
	return {
		"id": id, "name": name, "country": country, "country_code": country_code, "tier": tier, "strength": strength,
		"club_ids": club_ids.duplicate(), "fixtures": fixtures.duplicate(true), "round_index": round_index,
		"table": table.duplicate(true), "season": season,
	}


static func sanitize_fixtures(raw) -> Array:
	## Normalizes fixture data into Array[round][pair(home, away)].
	## Preserves round slots to keep round_index alignment stable.
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for round_entry in raw:
		var clean_round: Array = []
		if typeof(round_entry) != TYPE_ARRAY:
			out.append(clean_round)
			continue
		for pair in round_entry:
			if typeof(pair) != TYPE_ARRAY or pair.size() < 2:
				continue
			var home := str(pair[0]).strip_edges()
			var away := str(pair[1]).strip_edges()
			if home.is_empty() or away.is_empty() or home == away:
				continue
			clean_round.append([home, away])
		out.append(clean_round)
	return out


static func from_dict(d: Dictionary):
	if typeof(d) != TYPE_DICTIONARY:
		d = {}
	var l = load("res://scripts/data/league.gd").new()
	l.id = str(d.get("id", ""))
	l.name = str(d.get("name", ""))
	l.country = str(d.get("country", ""))
	l.country_code = str(d.get("country_code", ""))
	l.tier = maxi(1, int(d.get("tier", 1)))
	l.strength = clampi(int(d.get("strength", 70)), 1, 99)
	var raw_clubs = d.get("club_ids", [])
	l.club_ids = []
	if typeof(raw_clubs) == TYPE_ARRAY:
		for cid in raw_clubs:
			var s := str(cid)
			if not s.is_empty() and not l.club_ids.has(s):
				l.club_ids.append(s)
	var raw_fixtures = d.get("fixtures", [])
	l.fixtures = sanitize_fixtures(raw_fixtures)
	l.round_index = clampi(int(d.get("round_index", 0)), 0, l.fixtures.size())
	var raw_table = d.get("table", {})
	l.table = {}
	if typeof(raw_table) == TYPE_DICTIONARY:
		for cid in raw_table.keys():
			var cid_str := str(cid)
			if cid_str.is_empty():
				continue
			var row_raw = raw_table[cid]
			var row: Dictionary = row_raw if typeof(row_raw) == TYPE_DICTIONARY else {}
			l.table[cid_str] = {
				"played": maxi(0, int(row.get("played", 0))),
				"won": maxi(0, int(row.get("won", 0))),
				"drawn": maxi(0, int(row.get("drawn", 0))),
				"lost": maxi(0, int(row.get("lost", 0))),
				"gf": maxi(0, int(row.get("gf", 0))),
				"ga": maxi(0, int(row.get("ga", 0))),
				"pts": maxi(0, int(row.get("pts", 0))),
			}
	l.season = int(d.get("season", 2026))
	return l
