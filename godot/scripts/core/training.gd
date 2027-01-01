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


static func normalize_focus(focus) -> String:
	## Returns a known focus id, falling back to balanced for unknown/dirty values.
	var key := str(focus).strip_edges().to_lower()
	if FOCUSES.has(key):
		return key
	return "balanced"


static func label_of(focus: String) -> String:
	return str(FOCUSES.get(normalize_focus(focus), FOCUSES["balanced"])["label"])


static func weekly(world, club, focus: String, rng, facility_mult: float = 1.0) -> Dictionary:
	## Applies one training week to a club. Returns a report dictionary.
	var focus_key: String = normalize_focus(focus)
	var def: Dictionary = FOCUSES.get(focus_key, FOCUSES["balanced"])
	# Only attributes that exist in the player data model can be trained.
	var attrs: Array = []
	for a in def["attrs"]:
		if PlayerData.ATTR_INDEX.has(str(a)):
			attrs.append(str(a))
	var intensity: float = float(def["intensity"])
	var report := {"focus": focus_key, "improved": [], "declined": [], "injuries": [], "morale": 0, "fitness": 0}
	if club == null or world == null or rng == null:
		return report
	if not (world.players is Dictionary):
		return report
	var fac: float = facility_mult
	if not is_finite(fac):
		fac = 1.0
	var rep: float = float(club.reputation)
	if not is_finite(rep):
		rep = 50.0
	var coach: float = clampf(rep / 70.0, 0.55, 1.35) * clampf(fac, 0.5, 2.5)
	var xi_raw = club.best_xi(world.players)
	var xi: Array = xi_raw if xi_raw is Array else []
	var xi_set := {}
	for pid in xi:
		xi_set[str(pid)] = true
	var player_ids: Array = club.player_ids if club.player_ids is Array else []
	var seen := {}
	for pid in player_ids:
		var pid_s := str(pid)
		if pid_s == "" or seen.has(pid_s):
			continue
		seen[pid_s] = true
		if not world.players.has(pid_s):
			continue
		var p = world.players[pid_s]
		if p == null:
			continue
		var playing: float = 1.2 if xi_set.has(pid_s) else 0.8
		# Fitness: hard sessions tire, recovery restores.
		if focus_key == "rest":
			var before_rest: int = clampi(int(p.fitness), 0, 100)
			p.fitness = clampi(before_rest + rng.range_i(6, 12), 0, 100)
			report["fitness"] += int(p.fitness) - before_rest
			# Recovery week: no training injury risk and no progression roll.
			continue
		# Injured players sit out: no training load, no progression.
		if int(p.injury_days) > 0:
			continue
		var before_fit: int = clampi(int(p.fitness), 0, 100)
		var drop: int = rng.range_i(2, int(3 + intensity * 4))
		# Never push a player below the training floor, but also never raise an
		# already-exhausted player's fitness just because it is below that floor.
		var fitness_floor: int = 35
		if before_fit <= fitness_floor:
			# Exhausted: still allow a small drop, but not below 20.
			p.fitness = clampi(mini(before_fit, maxi(20, before_fit - 1)), 0, 100)
		else:
			p.fitness = clampi(maxi(fitness_floor, before_fit - drop), 0, 100)
		report["fitness"] += int(p.fitness) - before_fit
		# Injury risk grows with intensity and low fitness.
		var inj_risk: float = 0.004 * intensity * (1.6 - float(p.fitness) / 100.0) * (1.4 - float(p.attr("natural_fitness")) / 130.0)
		if rng.chance(clampf(inj_risk, 0.0, 0.05)):
			p.injury_days = rng.range_i(4, 21)
			report["injuries"].append(pid_s)
			continue
		if attrs.is_empty():
			continue
		# Development chance.
		var age_f: float = float(p.age)
		var age: int = int(age_f) if is_finite(age_f) else 25
		age = clampi(age, 14, 60)
		var age_factor := 1.0
		if age <= 20:
			age_factor = 1.6
		elif age <= 23:
			age_factor = 1.3
		elif age <= 27:
			age_factor = 0.9
		elif age <= 30:
			age_factor = 0.45
		elif age <= 33:
			age_factor = 0.15
		else:
			age_factor = -0.35
		var headroom: float = clampf(float(int(p.potential) - int(p.overall)) / 20.0, -0.2, 1.2)
		var personality: Dictionary = p.personality if p.personality is Dictionary else {}
		var prof_raw = personality.get("professionalism", 50)
		var prof_value: float = float(prof_raw) if (typeof(prof_raw) == TYPE_INT or typeof(prof_raw) == TYPE_FLOAT) else 50.0
		var prof: float = clampf(prof_value / 70.0, 0.3, 1.5)
		# Focus intensity is the risk/reward dial: harder sessions develop faster
		# but drain more fitness and carry a higher injury risk.
		var chance: float = 0.30 * age_factor * (0.5 + headroom) * prof * coach * playing * intensity
		if age_factor > 0.0 and int(p.overall) < int(p.potential) and rng.chance(clampf(chance, 0.0, 0.9)):
			var eligible: Array = []
			for ak in attrs:
				var av: int = int(p.attr(ak))
				if av < 99 and av < int(p.potential):
					eligible.append(ak)
			if not eligible.is_empty():
				var key: String = eligible[rng.range_i(0, eligible.size() - 1)]
				var before: int = int(p.attr(key))
				p.set_attr(key, before + 1)
				var new_overall: int = p.compute_overall()
				if new_overall <= int(p.potential):
					p.overall = clampi(new_overall, 1, maxi(1, int(p.potential)))
					p.recompute_value()
					report["improved"].append([pid_s, key, before, before + 1])
				else:
					# Safety: never let training push a player beyond potential.
					p.set_attr(key, before)
					p.overall = clampi(p.compute_overall(), 1, maxi(1, int(p.potential)))
		elif age_factor < 0.0 and rng.chance(clampf(0.08 + (-age_factor) * 0.12, 0.05, 0.2)):
			var phys: Array = ["pace", "acceleration", "stamina", "agility", "jumping", "balance"]
			var valid_phys: Array = []
			for pk in phys:
				var pk_s := str(pk)
				if PlayerData.ATTR_INDEX.has(pk_s) and int(p.attr(pk_s)) > 20:
					valid_phys.append(pk_s)
			if not valid_phys.is_empty():
				var key2: String = valid_phys[rng.range_i(0, valid_phys.size() - 1)]
				var b2: int = int(p.attr(key2))
				p.set_attr(key2, b2 - 1)
				p.overall = clampi(p.compute_overall(), 1, maxi(1, int(p.potential)))
				p.recompute_value()
				report["declined"].append([pid_s, key2, b2, b2 - 1])
	# Morale: recovery helps a little, normal weeks are neutral.
	var morale_delta := 1 if focus_key == "rest" else 0
	var seen_morale := {}
	for pid in player_ids:
		var pid_s := str(pid)
		if pid_s == "" or seen_morale.has(pid_s):
			continue
		seen_morale[pid_s] = true
		if world.players.has(pid_s):
			var pl = world.players[pid_s]
			if pl != null:
				pl.morale = clampi(int(pl.morale) + morale_delta, 10, 100)
	report["morale"] = morale_delta
	return report
