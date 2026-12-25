extends RefCounted
## Deterministic match engine. Takes two clubs + the world + an RNG and produces
## a full result: goals, events (for presentation), stats, lineups and xG.

const Rng = preload("res://scripts/core/rng.gd")

const PITCH_HALF_LENGTH := 52.5
const PITCH_HALF_WIDTH := 34.0


static func simulate(world, home, away, rng) -> Dictionary:
	var hs := _team_scores(world, home)
	var as_ := _team_scores(world, away)

	var cond_h: float = 0.88 + 0.12 * hs["condition"]
	var cond_a: float = 0.88 + 0.12 * as_["condition"]
	var tac_h: Dictionary = home.tactics
	var tac_a: Dictionary = away.tactics

	var atk_h: float = hs["attack"] * _atk_mult(tac_h) * cond_h * 1.06
	var def_h: float = hs["defense"] * _def_mult(tac_h) * cond_h
	var atk_a: float = as_["attack"] * _atk_mult(tac_a) * cond_a
	var def_a: float = as_["defense"] * _def_mult(tac_a) * cond_a

	var ratio_h: float = clampf(atk_h / maxf(def_a, 1.0), 0.55, 1.8)
	var ratio_a: float = clampf(atk_a / maxf(def_h, 1.0), 0.55, 1.8)
	var xg_h: float = 1.32 * ratio_h
	var xg_a: float = 1.15 * ratio_a

	var chances_h: int = int(round(rng.range_i(7, 13) * chance_mult(tac_h)))
	var chances_a: int = int(round(rng.range_i(6, 12) * chance_mult(tac_a)))

	var stats := {
		"home": {"possession": 50, "shots": chances_h, "on_target": 0, "xg": 0.0, "fouls": rng.range_i(8, 15), "corners": rng.range_i(2, 8), "yellow": 0, "red": 0, "passes": 0, "pass_accuracy": 0},
		"away": {"possession": 50, "shots": chances_a, "on_target": 0, "xg": 0.0, "fouls": rng.range_i(8, 15), "corners": rng.range_i(2, 8), "yellow": 0, "red": 0, "passes": 0, "pass_accuracy": 0},
	}
	var events: Array = []
	var home_goals := 0
	var away_goals := 0

	# --- Chances for the home side ---
	for i in range(chances_h):
		var chance_xg: float = clampf(xg_h * rng.range_f(0.55, 1.45) / maxf(1.0, float(chances_h)), 0.02, 0.75)
		stats["home"]["xg"] += chance_xg
		var minute: int = rng.range_i(1, 90)
		var roll: float = rng.randf()
		var px: float = rng.range_f(-22.0, 22.0)
		var pz: float = rng.range_f(72.0, 100.0)
		if roll < chance_xg:
			home_goals += 1
			stats["home"]["on_target"] += 1
			var scorer := _pick_scorer(world, hs["xi"], rng)
			var assist := _pick_assister(world, hs["xi"], scorer, rng)
			events.append({"minute": minute, "type": "goal", "team": "home", "player": scorer,
				"assist": assist, "x": px, "z": pz, "text": "%s %d-%d" % [home.name, home_goals, away_goals]})
		elif roll < chance_xg + 0.30:
			stats["home"]["on_target"] += 1
			events.append({"minute": minute, "type": "save", "team": "home", "player": _pick_scorer(world, hs["xi"], rng), "assist": "", "x": px, "z": pz, "text": "Save"})
		else:
			events.append({"minute": minute, "type": "miss", "team": "home", "player": _pick_scorer(world, hs["xi"], rng), "assist": "", "x": px, "z": pz, "text": "Off target"})

	# --- Chances for the away side ---
	for i in range(chances_a):
		var chance_xg: float = clampf(xg_a * rng.range_f(0.55, 1.45) / maxf(1.0, float(chances_a)), 0.02, 0.75)
		stats["away"]["xg"] += chance_xg
		var minute: int = rng.range_i(1, 90)
		var roll: float = rng.randf()
		var px: float = rng.range_f(-22.0, 22.0)
		var pz: float = rng.range_f(72.0, 100.0)
		if roll < chance_xg:
			away_goals += 1
			stats["away"]["on_target"] += 1
			var scorer := _pick_scorer(world, as_["xi"], rng)
			var assist := _pick_assister(world, as_["xi"], scorer, rng)
			events.append({"minute": minute, "type": "goal", "team": "away", "player": scorer,
				"assist": assist, "x": px, "z": pz, "text": "%s %d-%d" % [home.name, home_goals, away_goals]})
		elif roll < chance_xg + 0.30:
			stats["away"]["on_target"] += 1
			events.append({"minute": minute, "type": "save", "team": "away", "player": _pick_scorer(world, as_["xi"], rng), "assist": "", "x": px, "z": pz, "text": "Save"})
		else:
			events.append({"minute": minute, "type": "miss", "team": "away", "player": _pick_scorer(world, as_["xi"], rng), "assist": "", "x": px, "z": pz, "text": "Off target"})

	# --- Cards ---
	for side in ["home", "away"]:
		var xi: Array = hs["xi"] if side == "home" else as_["xi"]
		var yellows := 0
		for i in range(rng.range_i(0, 3)):
			yellows += 1
			var p = world.players[rng.pick(xi)]
			events.append({"minute": rng.range_i(10, 88), "type": "yellow", "team": side, "player": p.id, "assist": "", "x": rng.range_f(-25.0, 25.0), "z": rng.range_f(-10.0, 60.0), "text": "Yellow card"})
		stats[side]["yellow"] = yellows
		if rng.chance(0.04):
			stats[side]["red"] = 1
			var rp = world.players[rng.pick(xi)]
			events.append({"minute": rng.range_i(35, 90), "type": "red", "team": side, "player": rp.id, "assist": "", "x": 0.0, "z": 0.0, "text": "Red card"})

	# --- Possession and passing ---
	var poss_h: float = clampf(50.0 + (hs["midfield"] - as_["midfield"]) * 1.8 + rng.range_f(-4.0, 4.0), 28.0, 72.0)
	stats["home"]["possession"] = int(round(poss_h))
	stats["away"]["possession"] = 100 - int(round(poss_h))
	var acc_h: int = clampi(int(round(74.0 + (hs["midfield"] - 60.0) * 0.35 + (float(tac_h.get("passing_risk", 3)) - 3.0) * -2.0)), 60, 92)
	var acc_a: int = clampi(int(round(74.0 + (as_["midfield"] - 60.0) * 0.35 + (float(tac_a.get("passing_risk", 3)) - 3.0) * -2.0)), 60, 92)
	stats["home"]["pass_accuracy"] = acc_h
	stats["away"]["pass_accuracy"] = acc_a
	stats["home"]["passes"] = int(round(poss_h * 5.2))
	stats["away"]["passes"] = int(round((100.0 - poss_h) * 5.2))
	stats["home"]["xg"] = snappedf(stats["home"]["xg"], 0.01)
	stats["away"]["xg"] = snappedf(stats["away"]["xg"], 0.01)

	events.sort_custom(func(a, b): return int(a["minute"]) < int(b["minute"]))

	# --- Apply stats to players and fitness ---
	_apply_player_stats(world, hs["xi"], as_["xi"], events, rng)

	return {
		"home_id": home.id, "away_id": away.id,
		"home_name": home.name, "away_name": away.name,
		"home_goals": home_goals, "away_goals": away_goals,
		"events": events, "stats": stats,
		"lineups": {"home": hs["xi"], "away": as_["xi"]},
		"ratings": {"home": hs["attack"], "away": as_["attack"]},
	}


static func _team_scores(world, club) -> Dictionary:
	var xi: Array = club.best_xi(world.players)
	var slots: Array = club.slot_list()
	var att_sum := 0.0
	var att_n := 0
	var mid_sum := 0.0
	var mid_n := 0
	var def_sum := 0.0
	var def_n := 0
	var gk := 60.0
	var overall_sum := 0.0
	var cond_sum := 0.0
	for i in range(xi.size()):
		var p = world.players[xi[i]]
		var slot: String = slots[i] if i < slots.size() else p.position
		var score: float = p.role_score()
		overall_sum += float(p.overall)
		cond_sum += (float(p.fitness) / 100.0) * 0.5 + (float(p.morale) / 100.0) * 0.3 + (float(p.form) / 100.0) * 0.2
		if slot == "GK":
			gk = score
		elif slot in ["DL", "DC", "DR"]:
			def_sum += score
			def_n += 1
		elif slot in ["AML", "AMR", "ST"]:
			att_sum += score
			att_n += 1
		else:
			mid_sum += score
			mid_n += 1
	var att_avg: float = att_sum / maxf(1.0, float(att_n))
	var mid_avg: float = mid_sum / maxf(1.0, float(mid_n))
	var def_avg: float = def_sum / maxf(1.0, float(def_n))
	var overall_avg: float = overall_sum / maxf(1.0, float(xi.size()))
	var attack: float = att_avg * 0.55 + mid_avg * 0.30 + def_avg * 0.05 + overall_avg * 0.10
	var defense: float = def_avg * 0.55 + gk * 0.25 + mid_avg * 0.20
	return {
		"xi": xi, "attack": attack, "defense": defense, "midfield": mid_avg, "gk": gk,
		"overall": overall_avg, "condition": cond_sum / maxf(1.0, float(xi.size())),
	}


static func _atk_mult(tac: Dictionary) -> float:
	return 1.0 + 0.05 * (float(tac.get("mentality", 3)) - 3.0) + 0.015 * (float(tac.get("pressing", 3)) - 3.0)


static func _def_mult(tac: Dictionary) -> float:
	return 1.0 - 0.05 * (float(tac.get("mentality", 3)) - 3.0) + 0.015 * (float(tac.get("pressing", 3)) - 3.0)


static func atk_mult(tac: Dictionary) -> float:
	return _atk_mult(tac)


static func def_mult(tac: Dictionary) -> float:
	return _def_mult(tac)


static func chance_mult(tac: Dictionary) -> float:
	## Higher tempo creates more chances (for both sides); width stretches play.
	return 1.0 + (float(tac.get("tempo", 3)) - 3.0) * 0.05 + (float(tac.get("width", 3)) - 3.0) * 0.02


static func tactics_preview(tac: Dictionary) -> Dictionary:
	return {"attack": _atk_mult(tac), "defense": _def_mult(tac), "chances": chance_mult(tac)}


static func _pick_scorer(world, xi: Array, rng) -> String:
	var weights: Array = []
	for pid in xi:
		var p = world.players[pid]
		var w := 0.1
		if p.position in ["ST"]:
			w = 6.0
		elif p.position in ["AML", "AMR", "AMC"]:
			w = 3.5
		elif p.position in ["MC", "ML", "MR"]:
			w = 1.8
		elif p.position in ["DM", "DL", "DR"]:
			w = 0.7
		elif p.position == "DC":
			w = 0.5
		w *= 0.6 + p.attr("finishing") / 120.0 + p.attr("shooting") / 240.0
		weights.append(w)
	return xi[rng.weighted_index(weights)]


static func _pick_assister(world, xi: Array, scorer_id: String, rng) -> String:
	if rng.chance(0.22):
		return ""
	var weights: Array = []
	for pid in xi:
		var p = world.players[pid]
		var w := 0.05
		if pid == scorer_id:
			w = 0.01
		elif p.position in ["AML", "AMR", "AMC", "MC", "ML", "MR"]:
			w = 2.0
		elif p.position in ["DL", "DR"]:
			w = 1.4
		elif p.position in ["ST"]:
			w = 1.0
		w *= 0.5 + p.attr("passing") / 120.0 + p.attr("vision") / 240.0 + p.attr("crossing") / 300.0
		weights.append(w)
	return xi[rng.weighted_index(weights)]


static func _apply_player_stats(world, home_xi: Array, away_xi: Array, events: Array, rng) -> void:
	var played := {}
	for pid in home_xi:
		played[pid] = true
	for pid in away_xi:
		played[pid] = true
	for pid in played.keys():
		if world.players.has(pid):
			var p = world.players[pid]
			p.season_stats["apps"] = int(p.season_stats.get("apps", 0)) + 1
			p.career_stats["apps"] = int(p.career_stats.get("apps", 0)) + 1
			p.fitness = maxi(30, p.fitness - rng.range_i(8, 16))
	for ev in events:
		if ev["type"] == "goal":
			if world.players.has(ev["player"]):
				var sc = world.players[ev["player"]]
				sc.season_stats["goals"] = int(sc.season_stats.get("goals", 0)) + 1
				sc.career_stats["goals"] = int(sc.career_stats.get("goals", 0)) + 1
				sc.morale = mini(100, sc.morale + 2)
				sc.confidence = clampi(int(sc.confidence) + 3, 20, 90)
			if str(ev.get("assist", "")) != "" and world.players.has(ev["assist"]):
				var a = world.players[ev["assist"]]
				a.season_stats["assists"] = int(a.season_stats.get("assists", 0)) + 1
				a.career_stats["assists"] = int(a.career_stats.get("assists", 0)) + 1
				a.confidence = clampi(int(a.confidence) + 1, 20, 90)
