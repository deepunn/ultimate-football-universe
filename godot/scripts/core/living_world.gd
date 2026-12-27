extends RefCounted
## Living world: player personalities, relationships, AI manager careers,
## rivalries, referee profiles, and ownership events.

const Rng = preload("res://scripts/core/rng.gd")
const Transfers = preload("res://scripts/core/transfers.gd")

## ------------------------------------------------------------------ Player relationships

static func player_relationship(world, pid1: String, pid2: String) -> int:
	var p1 = world.players.get(pid1)
	if p1 == null:
		return 0
	var rel: int = int(p1.season_stats.get("rel_" + pid2, 50))
	return clampi(rel, -100, 100)


static func set_player_relationship(world, pid1: String, pid2: String, value: int) -> void:
	var p1 = world.players.get(pid1)
	if p1 == null:
		return
	p1.season_stats["rel_" + pid2] = clampi(value, -100, 100)
	var p2 = world.players.get(pid2)
	if p2 != null:
		p2.season_stats["rel_" + pid1] = clampi(value, -100, 100)


static func adjust_relationship(world, pid1: String, pid2: String, delta: int) -> void:
	var p1 = world.players.get(pid1)
	if p1 == null:
		return
	var current: int = int(p1.season_stats.get("rel_" + pid2, 50))
	set_player_relationship(world, pid1, pid2, current + delta)


static func relationship_effect_on_morale(p1: Dictionary, p2: Dictionary) -> float:
	var rel: int = int(p1.season_stats.get("rel_" + str(p2.id), 50))
	if rel > 70:
		return 0.1
	if rel > 40:
		return 0.05
	if rel < -70:
		return -0.15
	if rel < -40:
		return -0.05
	return 0.0


## ------------------------------------------------------------------ AI manager careers

static func ai_manager_quality(club) -> float:
	return clampf(0.60 + float(club.reputation) / 300.0, 0.50, 1.0)


static func ai_manager_satisfaction(club, world) -> float:
	## Satisfaction proxy: league points-per-game blended with board confidence.
	var conf: float = clampf(float(club.board_confidence) / 100.0, 0.0, 1.0)
	var ppg: float = 0.5
	if world != null and world.leagues.has(club.league_id):
		var league = world.leagues[club.league_id]
		var row: Dictionary = league.table.get(club.id, {})
		var played: int = int(row.get("played", 0))
		if played > 0:
			ppg = clampf(float(int(row.get("pts", 0))) / (float(played) * 3.0), 0.0, 1.0)
	var rep_factor: float = clampf(float(club.reputation) / 100.0, 0.5, 1.5)
	return clampf((ppg * 0.6 + conf * 0.4) * rep_factor, 0.0, 1.0)


static func should_dismiss_ai_manager(club, world) -> bool:
	if club == null:
		return false
	var satisfaction: float = ai_manager_satisfaction(club, world)
	var board_conf: float = float(int(club.board_confidence)) / 100.0
	return satisfaction < 0.25 and board_conf < 0.30


static func ai_manager_dismissal(world, career, rng = null) -> Array:
	var lines: Array = []
	if world == null or career == null:
		return lines
	for cid in world.clubs.keys():
		if str(cid) == str(career.club_id):
			continue
		var club = world.clubs.get(cid)
		if club == null:
			continue
		if not should_dismiss_ai_manager(club, world):
			continue
		var chance: float = 0.35
		if rng != null:
			if not rng.chance(chance):
				continue
		elif randf() >= chance:
			continue
		var roll: float = rng.randf() if rng != null else randf()
		var new_quality: float = clampf(roll * 0.4 + 0.6, 0.6, 1.0)
		var old_quality: float = ai_manager_quality(club)
		club.board_confidence = clampi(int(club.board_confidence) + (5 if new_quality >= old_quality else 2), 0, 100)
		lines.push_back("League news: %s parted ways with their manager after a poor run and appointed a %s replacement." % [str(club.name), _manager_quality_label(new_quality)])
	return lines


static func _manager_quality_label(q: float) -> String:
	if q >= 0.85:
		return "top-tier"
	elif q >= 0.70:
		return "experienced"
	elif q >= 0.55:
		return "competent"
	else:
		return "average"


## ------------------------------------------------------------------ Referee profiles

const REFEREE_STRICTNESS := {
	"lenient": 0.7,
	"standard": 1.0,
	"strict": 1.4
}


static func referee_profile(rng = null) -> Dictionary:
	var refs: Array = [
		{"name": "Alex Mercer", "style": "lenient", "personality": "player-manager"},
		{"name": "Victor Hale", "style": "strict", "personality": "authoritative"},
		{"name": "Daniel Shaw", "style": "standard", "personality": "communicator"},
		{"name": "Luca Benetti", "style": "lenient", "personality": "player-manager"},
		{"name": "Marco Santoro", "style": "strict", "personality": "authoritative"},
		{"name": "Sophie Laurent", "style": "standard", "personality": "calm"},
		{"name": "Tomas Reinhardt", "style": "strict", "personality": "authoritative"},
		{"name": "Emre Demir", "style": "standard", "personality": "communicator"},
	]
	var picker = rng if rng != null else Rng.new()
	var idx: int = picker.range_i(0, refs.size() - 1)
	return (refs[idx] as Dictionary).duplicate()


static func referee_card_factor(ref_style: String) -> float:
	return REFEREE_STRICTNESS.get(ref_style, 1.0)


## ------------------------------------------------------------------ Ownership events

static func ownership_event(club, world, rng) -> Dictionary:
	if club == null or rng == null:
		return {}
	var events: Array = [
		{"type": "investment", "prob": 0.05, "effect": {"budget": 0.2, "conf": 5}},
		{"type": "takeover", "prob": 0.02, "effect": {"budget": 0.5, "conf": 10}},
		{"type": "financial_trouble", "prob": 0.03, "effect": {"budget": -0.3, "conf": -10}},
		{"type": "stadium_investment", "prob": 0.04, "effect": {"capacity": 0.1, "conf": 5}},
	]
	var roll: float = rng.range_f(0.0, 1.0)
	var cumulative: float = 0.0
	for ev in events:
		cumulative += float(ev.get("prob", 0.0))
		if roll <= cumulative:
			return apply_ownership_event(club, ev)
	return {}


static func apply_ownership_event(club, ev: Dictionary) -> Dictionary:
	if club == null or ev.is_empty():
		return {}
	var eff: Dictionary = ev.get("effect", {})
	var text: String = ""
	var kind: String = str(ev.get("type", ""))
	match kind:
		"investment":
			var amount: int = maxi(0, int(round(float(club.budget) * float(eff.get("budget", 0.0)))))
			club.budget = int(club.budget) + amount
			club.board_confidence = clampi(int(club.board_confidence) + int(eff.get("conf", 0)), 0, 100)
			text = "Club news: a minority investment brings an extra %s into the budget at %s." % [_short_money(amount), str(club.name)]
		"takeover":
			var amount: int = maxi(0, int(round(float(club.budget) * float(eff.get("budget", 0.0)))))
			club.budget = int(club.budget) + amount
			club.board_confidence = clampi(int(club.board_confidence) + int(eff.get("conf", 0)), 0, 100)
			text = "Club news: a new ownership group completes a takeover at %s and commits %s to the project." % [str(club.name), _short_money(amount)]
		"financial_trouble":
			var amount: int = maxi(0, int(round(float(club.budget) * abs(float(eff.get("budget", 0.0))))))
			club.budget = maxi(0, int(club.budget) - amount)
			club.board_confidence = clampi(int(club.board_confidence) + int(eff.get("conf", 0)), 0, 100)
			text = "Club news: financial restructuring at %s reduces available funds by %s." % [str(club.name), _short_money(amount)]
		"stadium_investment":
			var seats: int = maxi(0, int(round(float(club.stadium_capacity) * float(eff.get("capacity", 0.0)))))
			club.stadium_capacity = maxi(0, int(club.stadium_capacity) + seats)
			club.board_confidence = clampi(int(club.board_confidence) + int(eff.get("conf", 0)), 0, 100)
			text = "Club news: %s approves a stadium expansion project, adding %d seats." % [str(club.name), seats]
		_:
			return {}
	return {"text": text, "type": kind}


static func _short_money(v: int) -> String:
	if v >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if v >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v


## ------------------------------------------------------------------ Weekly living world update

static func weekly_living_world(world, career, rng) -> Array:
	var lines: Array = []
	if world == null or career == null:
		return lines
	var dismissal_lines: Array = ai_manager_dismissal(world, career, rng)
	for line in dismissal_lines:
		lines.push_back(str(line))
	if rng != null and rng.chance(0.02):
		var event: Dictionary = ownership_event(career.current_club(), world, rng)
		if not event.is_empty() and str(event.get("text", "")) != "":
			lines.push_back(str(event["text"]))
	var club = career.current_club()
	if club == null:
		return lines
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p == null:
			continue
		for key in p.season_stats.keys():
			var k := str(key)
			if not k.begins_with("rel_"):
				continue
			var rel: int = clampi(int(p.season_stats[key]), -100, 100)
			if rel > 50:
				p.season_stats[key] = rel - 1
			elif rel < 50:
				p.season_stats[key] = rel + 1
	return lines


## ------------------------------------------------------------------ Rivalry/derby match bonus

static func rivalry_bonus(home_name: String, away_name: String) -> float:
	var h := str(home_name).strip_edges().to_lower()
	var a := str(away_name).strip_edges().to_lower()
	if h == "" or a == "":
		return 0.0
	var derbies: Array = [
		["Galatasaray", "Fenerbahçe"],
		["Galatasaray", "Fenerbahce"],
		["Galatasaray", "Beşiktaş"],
		["Galatasaray", "Besiktas"],
		["Fenerbahçe", "Beşiktaş"],
		["Fenerbahce", "Besiktas"],
		["Beşiktaş", "Trabzonspor"],
		["Besiktas", "Trabzonspor"],
		["Fenerbahçe", "Trabzonspor"],
		["Fenerbahce", "Trabzonspor"],
		["Galatasaray", "Trabzonspor"],
		["Arsenal", "Tottenham Hotspur"],
		["Manchester United", "Manchester City"],
		["Liverpool", "Manchester United"],
		["FC Barcelona", "Real Madrid"],
		["FC Barcelona", "Espanyol"],
		["Bayern München", "Borussia Dortmund"],
		["Bayern Munchen", "Borussia Dortmund"],
		["Juventus", "Inter Milan"],
		["AC Milan", "Inter Milan"],
		["Paris Saint-Germain", "Olympique de Marseille"],
		["Celtic", "Rangers"],
		["Boca Juniors", "River Plate"],
		["Al Hilal", "Al Nassr"]
	]
	for pair in derbies:
		var p0 := str(pair[0]).strip_edges().to_lower()
		var p1 := str(pair[1]).strip_edges().to_lower()
		if (h == p0 and a == p1) or (h == p1 and a == p0):
			return 0.15
	return 0.0
