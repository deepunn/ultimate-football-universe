extends RefCounted
## Club model: identity, squad, tactics, finances and board/fan confidence.

const FORMATIONS := ["4-3-3", "4-4-2", "4-2-3-1", "3-5-2"]
const FORMATION_SLOTS := {
	"4-3-3": ["GK", "DL", "DC", "DC", "DR", "DM", "MC", "MC", "AML", "AMR", "ST"],
	"4-4-2": ["GK", "DL", "DC", "DC", "DR", "ML", "MC", "MC", "MR", "ST", "ST"],
	"4-2-3-1": ["GK", "DL", "DC", "DC", "DR", "DM", "DM", "AML", "AMC", "AMR", "ST"],
	"3-5-2": ["GK", "DC", "DC", "DC", "DL", "DM", "MC", "MC", "DR", "ST", "ST"],
}

var id := ""
var name := ""
var short_name := ""
var city := ""
var country := ""
var league_id := ""
var reputation := 50
var budget := 1000000
var wage_budget := 200000
var stadium_name := ""
var stadium_capacity := 15000
var board_confidence := 65
var fan_confidence := 65
var primary_color := "1B5E3B"
var secondary_color := "D4AF37"
var formation := "4-3-3"
var tactics := {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
var player_ids := []


func slot_list() -> Array:
	var key := str(formation)
	if FORMATION_SLOTS.has(key):
		return FORMATION_SLOTS[key]
	return FORMATION_SLOTS["4-3-3"]


func best_xi(players: Dictionary) -> Array:
	## Pick the strongest available XI for the current formation.
	var slots := slot_list()
	var available: Array = []
	if typeof(players) != TYPE_DICTIONARY:
		players = {}
	var pids = player_ids if typeof(player_ids) == TYPE_ARRAY else []
	for pid in pids:
		var pid_str := str(pid)
		if pid_str.is_empty() or not players.has(pid_str):
			continue
		var p = players[pid_str]
		if p == null or typeof(p) != TYPE_OBJECT:
			continue
		var injury_days := int(p.get("injury_days")) if p.get("injury_days") != null else 0
		if injury_days <= 0:
			available.append(p)
	var used := {}
	var xi: Array = []
	for slot in slots:
		var best = null
		var best_score := -1.0
		for p in available:
			var pid_str := str(p.get("id")) if p.get("id") != null else ""
			if pid_str.is_empty() or used.has(pid_str):
				continue
			var overall := float(p.get("overall")) if p.get("overall") != null else 0.0
			var fit := 1.0
			if p.has_method("fit_for"):
				fit = float(p.fit_for(slot))
			var score: float = overall * fit
			if score > best_score:
				best_score = score
				best = p
		if best != null:
			var best_id := str(best.get("id")) if best.get("id") != null else ""
			if not best_id.is_empty():
				used[best_id] = true
				xi.append(best_id)
	# Fallback if squad is short: fill remaining slots with unused players.
	if xi.size() < slots.size():
		for p in available:
			if xi.size() >= slots.size():
				break
			var pid_str := str(p.get("id")) if p.get("id") != null else ""
			if pid_str.is_empty() or used.has(pid_str):
				continue
			used[pid_str] = true
			xi.append(pid_str)
	return xi


func to_dict() -> Dictionary:
	return {
		"id": id, "name": name, "short_name": short_name, "city": city, "country": country,
		"league_id": league_id, "reputation": reputation, "budget": budget, "wage_budget": wage_budget,
		"stadium_name": stadium_name, "stadium_capacity": stadium_capacity, "board_confidence": board_confidence,
		"fan_confidence": fan_confidence, "primary_color": primary_color, "secondary_color": secondary_color,
		"formation": formation, "tactics": tactics.duplicate(), "player_ids": player_ids.duplicate(),
	}


static func from_dict(d: Dictionary):
	if typeof(d) != TYPE_DICTIONARY:
		d = {}
	var c = load("res://scripts/data/club.gd").new()
	c.id = str(d.get("id", ""))
	c.name = str(d.get("name", ""))
	c.short_name = str(d.get("short_name", ""))
	c.city = str(d.get("city", ""))
	c.country = str(d.get("country", ""))
	c.league_id = str(d.get("league_id", ""))
	c.reputation = int(d.get("reputation", 50))
	c.budget = int(d.get("budget", 1000000))
	c.wage_budget = int(d.get("wage_budget", 200000))
	c.stadium_name = str(d.get("stadium_name", ""))
	c.stadium_capacity = maxi(1000, int(d.get("stadium_capacity", 15000)))
	c.board_confidence = clampi(int(d.get("board_confidence", 65)), 0, 100)
	c.fan_confidence = clampi(int(d.get("fan_confidence", 65)), 0, 100)
	var pc := str(d.get("primary_color", "1B5E3B")).strip_edges()
	c.primary_color = pc if not pc.is_empty() else "1B5E3B"
	var sc := str(d.get("secondary_color", "D4AF37")).strip_edges()
	c.secondary_color = sc if not sc.is_empty() else "D4AF37"
	var f := str(d.get("formation", "4-3-3"))
	c.formation = f if FORMATION_SLOTS.has(f) else "4-3-3"
	var raw_tactics = d.get("tactics", {})
	if typeof(raw_tactics) != TYPE_DICTIONARY:
		raw_tactics = {}
	var tdef := {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
	for k in tdef.keys():
		tdef[k] = clampi(int(raw_tactics.get(k, tdef[k])), 1, 5)
	c.tactics = tdef
	var raw_pids = d.get("player_ids", [])
	c.player_ids = []
	if typeof(raw_pids) == TYPE_ARRAY:
		for pid in raw_pids:
			var s := str(pid)
			if not s.is_empty():
				c.player_ids.append(s)
	return c
