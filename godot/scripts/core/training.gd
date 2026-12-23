extends RefCounted
## Weekly training: a focus area shapes which attributes improve, how tired the
## squad gets and how morale moves. Development depends on age, potential,
## professionalism, playing time, club facilities (reputation) and intensity.

const Rng = preload("res://scripts/core/rng.gd")
const PlayerData = preload("res://scripts/data/player.gd")

const FOCUSES := {
	"balanced": {"label": "Balanced", "attrs": ["passing", "decisions", "stamina", "ball_control", "tackling", "composure"], "intensity": 1.0},
	"attacking": {"label": "Attacking", "attrs": ["finishing", "shooting", "dribbling", "crossing", "first_touch", "anticipation"], "intensity": 1.15},
	"defending": {"label": "Defending", "attrs": ["tackling", "marking", "concentration", "heading", "strength", "anticipation"], "intensity": 1.15},
	"physical": {"label": "Physical", "attrs": ["pace", "acceleration", "strength", "stamina", "agility", "balance", "jumping"], "intensity": 1.35},
	"technical": {"label": "Technical", "attrs": ["passing", "technique", "ball_control", "first_touch", "dribbling", "vision"], "intensity": 1.1},
	"tactical": {"label": "Tactical", "attrs": ["decisions", "anticipation", "teamwork", "composure", "concentration", "vision"], "intensity": 0.9},
	"set_pieces": {"label": "Set pieces", "attrs": ["crossing", "heading", "jumping", "finishing", "kicking"], "intensity": 0.95},
	"rest": {"label": "Recovery", "attrs": [], "intensity": 0.25},
}

const FOCUS_ORDER := ["balanced", "attacking", "defending", "physical", "technical", "tactical", "set_pieces", "rest"]


static func label_of(focus: String) -> String:
	return str(FOCUSES.get(focus, FOCUSES["balanced"])["label"])


static func weekly(world, club, focus: String, rng, facility_mult: float = 1.0) -> Dictionary:
	## Applies one training week to a club. Returns a report dictionary.
	var def: Dictionary = FOCUSES.get(focus, FOCUSES["balanced"])
	# Only attributes that exist in the player data model can be trained.
	var attrs: Array = []
	for a in def["attrs"]:
		if PlayerData.ATTR_INDEX.has(str(a)):
			attrs.append(str(a))
	var intensity: float = float(def["intensity"])
	var report := {"focus": focus, "improved": [], "declined": [], "injuries": [], "morale": 0, "fitness": 0}
	if club == null:
		return report
	var coach: float = clampf(float(club.reputation) / 70.0, 0.55, 1.35) * clampf(facility_mult, 0.5, 2.5)
	var xi: Array = club.best_xi(world.players)
	var xi_set := {}
	for pid in xi:
		xi_set[pid] = true
	for pid in club.player_ids:
		if not world.players.has(pid):
			continue
		var p = world.players[pid]
		var playing: float = 1.2 if xi_set.has(pid) else 0.8
		# Fitness: hard sessions tire, recovery restores.
		if focus == "rest":
			p.fitness = mini(100, int(p.fitness) + rng.range_i(6, 12))
			p.morale = mini(100, int(p.morale) + 1)
			report["fitness"] += 8
		else:
			p.fitness = maxi(35, int(p.fitness) - rng.range_i(2, int(3 + intensity * 4)))
			report["fitness"] -= 3
		# Injury risk grows with intensity and low fitness.
		var inj_risk: float = 0.004 * intensity * (1.6 - float(p.fitness) / 100.0) * (1.4 - float(p.attr("natural_fitness")) / 130.0)
		if rng.chance(clampf(inj_risk, 0.0, 0.05)):
			p.injury_days = rng.range_i(4, 21)
			report["injuries"].append(p.id)
			continue
		if attrs.is_empty() or p.injury_days > 0:
			continue
		# Development chance.
		var age_factor := 1.0
		if p.age <= 20:
			age_factor = 1.6
		elif p.age <= 23:
			age_factor = 1.3
		elif p.age <= 27:
			age_factor = 0.9
		elif p.age <= 30:
			age_factor = 0.45
		elif p.age <= 33:
			age_factor = 0.15
		else:
			age_factor = -0.35
		var headroom: float = clampf(float(p.potential - p.overall) / 20.0, -0.2, 1.2)
		var prof: float = float(p.personality.get("professionalism", 50)) / 70.0
		var chance: float = 0.30 * age_factor * (0.5 + headroom) * prof * coach * playing
		if rng.chance(clampf(chance, 0.0, 0.9)):
			var key: String = attrs[rng.range_i(0, attrs.size() - 1)]
			var before: int = int(p.attr(key))
			if before < 99:
				p.set_attr(key, before + 1)
				p.overall = p.compute_overall()
				p.recompute_value()
				report["improved"].append([p.id, key, before, before + 1])
		elif age_factor < 0.0 and rng.chance(0.12):
			var phys: Array = ["pace", "acceleration", "stamina", "agility", "jumping", "balance"]
			var key2: String = phys[rng.range_i(0, phys.size() - 1)]
			var b2: int = int(p.attr(key2))
			if b2 > 20:
				p.set_attr(key2, b2 - 1)
				p.overall = p.compute_overall()
				report["declined"].append([p.id, key2, b2, b2 - 1])
	# Morale: recovery and wins help, brutal weeks hurt.
	var morale_delta := 1 if focus == "rest" else 0
	for pid in club.player_ids:
		if world.players.has(pid):
			var pl = world.players[pid]
			pl.morale = clampi(int(pl.morale) + morale_delta, 10, 100)
	report["morale"] = morale_delta
	return report
