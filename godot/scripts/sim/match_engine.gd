extends RefCounted
## Deterministic match engine. Takes two clubs + the world + an RNG and produces
## a full result: goals, events (for presentation), stats, lineups and xG.

const Rng = preload("res://scripts/core/rng.gd")
const AiManager = preload("res://scripts/sim/ai_manager.gd")

const PITCH_HALF_LENGTH := 52.5
const PITCH_HALF_WIDTH := 34.0


static func simulate(world, home, away, rng, weather: Dictionary = {}) -> Dictionary:
	var hs := _team_scores(world, home)
	var as_ := _team_scores(world, away)

	var cond_h: float = 0.88 + 0.12 * hs["condition"]
	var cond_a: float = 0.88 + 0.12 * as_["condition"]
	var tac_h: Dictionary = home.tactics.duplicate(true)
	var tac_a: Dictionary = away.tactics.duplicate(true)

	# Weather modifiers affect stamina, passing accuracy and shot accuracy.
	var weather_mult_h: float = 1.0
	var weather_mult_a: float = 1.0
	var weather_shot_mult: float = 1.0
	var weather_pass_mult: float = 1.0
	if weather.is_empty() == false:
		var rain: float = float(weather.get("rain", 0.0))
		var snow: float = float(weather.get("snow", 0.0))
		var wind: float = float(weather.get("wind_kmh", 0.0))
		var fog: float = float(weather.get("fog", 0.0))
		var temp_c: float = float(weather.get("temp_c", 15.0))
		# Weather stamina penalty affects both sides equally.
		var weather_penalty: float = clampf((rain * 0.15 + snow * 0.20 + wind * 0.005 + fog * 0.10), 0.0, 0.30)
		# Temperature extremes affect stamina.
		var temp_penalty: float = clampf((absf(temp_c - 18.0) - 10.0) * 0.01, 0.0, 0.20)
		weather_mult_h = 1.0 - weather_penalty - temp_penalty
		weather_mult_a = weather_mult_h
		# Weather shot multiplier: rain/snow/fog reduce xG.
		weather_shot_mult = clampf(1.0 - (rain * 0.10 + snow * 0.15 + fog * 0.08), 0.70, 1.0)
		# Weather pass multiplier: rain/snow/fog reduce pass accuracy.
		weather_pass_mult = clampf(1.0 - (rain * 0.08 + snow * 0.12 + fog * 0.05), 0.80, 1.0)
		cond_h = clampf(cond_h * weather_mult_h, 0.60, 1.0)
		cond_a = clampf(cond_a * weather_mult_a, 0.60, 1.0)

	var atk_h: float = hs["attack"] * _atk_mult(tac_h) * cond_h * 1.06
	var def_h: float = hs["defense"] * _def_mult(tac_h) * cond_h
	var atk_a: float = as_["attack"] * _atk_mult(tac_a) * cond_a
	var def_a: float = as_["defense"] * _def_mult(tac_a) * cond_a

	var ratio_h: float = clampf(atk_h / maxf(def_a, 1.0), 0.55, 1.8)
	var ratio_a: float = clampf(atk_a / maxf(def_h, 1.0), 0.55, 1.8)
	var xg_h: float = 1.32 * ratio_h
	var xg_a: float = 1.15 * ratio_a

	# --- Cards (rolled early so red cards can affect the match flow) ---
	var events: Array = []
	var red_h := 0
	var red_a := 0
	var yellow_h := 0
	var yellow_a := 0
	var dismissed: Array = []
	for side in ["home", "away"]:
		var xi: Array = hs["xi"] if side == "home" else as_["xi"]
		var yellows: int = rng.range_i(0, 3)
		# Pressing/tempo slightly increases foul/card exposure.
		var tac: Dictionary = tac_h if side == "home" else tac_a
		var card_bias: float = (float(tac.get("pressing", 3)) - 3.0) * 0.08 + (float(tac.get("tempo", 3)) - 3.0) * 0.04
		if card_bias > 0.0 and rng.chance(clampf(card_bias, 0.0, 0.35)):
			yellows += 1
		yellows = clampi(yellows, 0, 5)
		var yellow_pool: Array = xi.duplicate()
		var yellowed: Array = []
		for i in range(yellows):
			if yellow_pool.is_empty():
				yellow_pool = []
				for pid in xi:
					if not dismissed.has(str(pid)):
						yellow_pool.append(pid)
				if yellow_pool.is_empty():
					break
			var y_idx: int = rng.range_i(0, yellow_pool.size() - 1)
			var ypid: String = str(yellow_pool[y_idx])
			yellow_pool.remove_at(y_idx)
			var p = world.players[ypid]
			events.append({"minute": rng.range_i(10, 88), "type": "yellow", "team": side, "player": p.id, "assist": "", "x": rng.range_f(-25.0, 25.0), "z": rng.range_f(-10.0, 60.0), "text": "Yellow card"})
			yellowed.append(ypid)
			# Second yellow = red card
			if yellowed.count(ypid) >= 2 and not dismissed.has(ypid):
				var red_min: int = rng.range_i(25, 90)
				events.append({"minute": red_min, "type": "red", "team": side, "player": ypid, "assist": "", "x": 0.0, "z": 0.0, "text": "Red card (2nd yellow)"})
				dismissed.append(ypid)
				if side == "home":
					red_h += 1
				else:
					red_a += 1
				# Remove from yellow pool so they don't get another card
				if yellow_pool.has(ypid):
					yellow_pool.remove_at(yellow_pool.find(ypid))
		if side == "home":
			yellow_h = yellows
		else:
			yellow_a = yellows
		var red_chance: float = 0.035 + maxf(0.0, card_bias) * 0.01
		if rng.chance(red_chance):
			var red_pool: Array = []
			for pid in xi:
				if not dismissed.has(str(pid)):
					red_pool.append(pid)
			if not red_pool.is_empty():
				var rp = world.players[rng.pick(red_pool)]
				var red_min: int = rng.range_i(25, 90)
				events.append({"minute": red_min, "type": "red", "team": side, "player": rp.id, "assist": "", "x": 0.0, "z": 0.0, "text": "Red card"})
				dismissed.append(str(rp.id))
				if side == "home":
					red_h += 1
				else:
					red_a += 1

	# Dismissed players cannot participate further in the match.
	var active_home_xi: Array = []
	var active_away_xi: Array = []
	for pid in hs["xi"]:
		if not dismissed.has(str(pid)):
			active_home_xi.append(pid)
	for pid in as_["xi"]:
		if not dismissed.has(str(pid)):
			active_away_xi.append(pid)

	# A red card reduces chance creation and increases vulnerability.
	var chance_mod_h: float = 1.0 - (0.18 * float(red_h)) + (0.08 * float(red_a))
	var chance_mod_a: float = 1.0 - (0.18 * float(red_a)) + (0.08 * float(red_h))
	var chances_h: int = maxi(2, int(round(rng.range_i(6, 11) * chance_mult(tac_h) * chance_mod_h)))
	var chances_a: int = maxi(2, int(round(rng.range_i(5, 10) * chance_mult(tac_a) * chance_mod_a)))

	var foul_h: int = clampi(rng.range_i(8, 15) + int(round(maxf(0.0, float(tac_h.get("pressing", 3)) - 3.0) * 1.2)), 5, 22)
	var foul_a: int = clampi(rng.range_i(8, 15) + int(round(maxf(0.0, float(tac_a.get("pressing", 3)) - 3.0) * 1.2)), 5, 22)
	var corners_h: int = clampi(rng.range_i(2, 8) + (1 if float(tac_h.get("width", 3)) >= 4.0 else 0), 0, 14)
	var corners_a: int = clampi(rng.range_i(2, 8) + (1 if float(tac_a.get("width", 3)) >= 4.0 else 0), 0, 14)

	var stats := {
		"home": {
			"possession": 50, "shots": chances_h, "on_target": 0, "xg": 0.0, "fouls": foul_h,
			"corners": corners_h, "yellow": yellow_h, "red": red_h, "passes": 0, "completed": 0,
			"pass_accuracy": 0, "saves": 0, "tackles": 0, "interceptions": 0, "crosses": 0,
			"xa": 0.0, "ppda": 0.0, "def_actions_opp_half": 0, "opp_passes_own_half": 0,
		},
		"away": {
			"possession": 50, "shots": chances_a, "on_target": 0, "xg": 0.0, "fouls": foul_a,
			"corners": corners_a, "yellow": yellow_a, "red": red_a, "passes": 0, "completed": 0,
			"pass_accuracy": 0, "saves": 0, "tackles": 0, "interceptions": 0, "crosses": 0,
			"xa": 0.0, "ppda": 0.0, "def_actions_opp_half": 0, "opp_passes_own_half": 0,
		},
	}
	var home_goals := 0
	var away_goals := 0
	var px: float
	var pz: float

	# --- Chances for the home side ---
	var save_base_h: float = clampf(0.15 + (as_["gk"] - hs["attack"]) * 0.004, 0.12, 0.45)
	for i in range(chances_h):
		# Shot location matters: closer to goal and more central means higher xG.
		px = rng.range_f(-22.0, 22.0)
		pz = rng.range_f(72.0, 100.0)
		var dist_to_goal: float = sqrt(px * px + (105.0 - pz) * (105.0 - pz))
		var pos_factor: float = clampf(1.0 - dist_to_goal / 42.0, 0.30, 1.0)
		var central: float = 1.0 - absf(px) / 22.0 * 0.30
		var location_mult: float = clampf(pos_factor * central, 0.75, 1.0)
		# Base quality of this chance: positional/xG realism.
		var base_xg: float = clampf(xg_h / maxf(float(chances_h), 1.0), 0.08, 0.45)
		# Select shooter first so finishing skill can shape xG.
		var shooter: String = _pick_scorer(world, active_home_xi, rng)
		var shooter_finish: float = clampf(0.85 + float(world.players[shooter].attr("finishing")) / 100.0, 0.75, 1.25)
		# Shot type matters: headers have lower xG than ground shots from same location.
		var is_header: bool = rng.chance(0.25)
		var header_mult: float = 0.82 if is_header else 1.0
		var chance_xg: float = clampf(base_xg * location_mult * shooter_finish * header_mult * weather_shot_mult * rng.range_f(0.75, 1.25), 0.02, 0.75)
		var shot_xg: float = snappedf(chance_xg, 0.01)
		stats["home"]["xg"] += shot_xg
		var minute: int = rng.range_i(1, 90)
		var roll: float = rng.randf()
		if roll < chance_xg:
			home_goals += 1
			stats["home"]["on_target"] += 1
			var assist := _pick_assister(world, active_home_xi, shooter, rng)
			if assist != "":
				stats["home"]["xa"] = snappedf(float(stats["home"]["xa"]) + shot_xg, 0.01)
			events.append({"minute": minute, "type": "goal", "team": "home", "player": shooter,
				"assist": assist, "x": px, "z": pz, "xg": shot_xg, "text": "%s %d-%d %s" % [home.name, home_goals, away_goals, away.name]})
		elif roll < chance_xg + save_base_h:
			stats["home"]["on_target"] += 1
			stats["away"]["saves"] = int(stats["away"]["saves"]) + 1
			var gk_id: String = _pick_goalkeeper(world, active_away_xi)
			events.append({"minute": minute, "type": "save", "team": "away", "player": gk_id, "shooter": shooter, "assist": "", "x": px, "z": pz, "xg": shot_xg, "text": "Save"})
		else:
			events.append({"minute": minute, "type": "miss", "team": "home", "player": shooter, "assist": "", "x": px, "z": pz, "xg": shot_xg, "text": "Off target"})

	# --- Chances for the away side ---
	var save_base_a: float = clampf(0.15 + (hs["gk"] - as_["attack"]) * 0.004, 0.12, 0.45)
	for i in range(chances_a):
		px = rng.range_f(-22.0, 22.0)
		pz = rng.range_f(72.0, 100.0)
		var dist_to_goal: float = sqrt(px * px + (105.0 - pz) * (105.0 - pz))
		var pos_factor: float = clampf(1.0 - dist_to_goal / 42.0, 0.30, 1.0)
		var central: float = 1.0 - absf(px) / 22.0 * 0.30
		var location_mult: float = clampf(pos_factor * central, 0.75, 1.0)
		var base_xg: float = clampf(xg_a / maxf(float(chances_a), 1.0), 0.08, 0.45)
		# Select shooter first so finishing skill can shape xG.
		var shooter: String = _pick_scorer(world, active_away_xi, rng)
		var shooter_finish: float = clampf(0.85 + float(world.players[shooter].attr("finishing")) / 100.0, 0.75, 1.25)
		var is_header: bool = rng.chance(0.25)
		var header_mult: float = 0.82 if is_header else 1.0
		var chance_xg: float = clampf(base_xg * location_mult * shooter_finish * header_mult * weather_shot_mult * rng.range_f(0.75, 1.25), 0.02, 0.75)
		var shot_xg: float = snappedf(chance_xg, 0.01)
		stats["away"]["xg"] += shot_xg
		var minute: int = rng.range_i(1, 90)
		var roll: float = rng.randf()
		if roll < chance_xg:
			away_goals += 1
			stats["away"]["on_target"] += 1
			var assist := _pick_assister(world, active_away_xi, shooter, rng)
			if assist != "":
				stats["away"]["xa"] = snappedf(float(stats["away"]["xa"]) + shot_xg, 0.01)
			events.append({"minute": minute, "type": "goal", "team": "away", "player": shooter,
				"assist": assist, "x": px, "z": pz, "xg": shot_xg, "text": "%s %d-%d %s" % [home.name, home_goals, away_goals, away.name]})
		elif roll < chance_xg + save_base_a:
			stats["away"]["on_target"] += 1
			stats["home"]["saves"] = int(stats["home"]["saves"]) + 1
			var gk_id: String = _pick_goalkeeper(world, active_home_xi)
			events.append({"minute": minute, "type": "save", "team": "home", "player": gk_id, "shooter": shooter, "assist": "", "x": px, "z": pz, "xg": shot_xg, "text": "Save"})
		else:
			events.append({"minute": minute, "type": "miss", "team": "away", "player": shooter, "assist": "", "x": px, "z": pz, "xg": shot_xg, "text": "Off target"})

	# --- AI managers adapt tactics at halftime based on score ---
	var home_diff: int = home_goals - away_goals
	var away_diff: int = away_goals - home_goals
	var home_mg: float = AiManager.manager_quality(home)
	var away_mg: float = AiManager.manager_quality(away)
	var home_quality: float = clampf(hs["overall"] / 100.0, 0.5, 1.5)
	var away_quality: float = clampf(as_["overall"] / 100.0, 0.5, 1.5)

	if home_diff <= -2:
		# Trailing: push forward
		tac_h["mentality"] = clampi(int(tac_h.get("mentality", 3)) + 1, 1, 5)
		tac_h["tempo"] = clampi(int(tac_h.get("tempo", 3)) + 1, 1, 5)
		tac_h["pressing"] = clampi(int(tac_h.get("pressing", 3)) + 1, 1, 5)
		tac_h["passing_risk"] = clampi(int(tac_h.get("passing_risk", 3)) + 1, 1, 5)
	elif home_diff >= 2:
		# Leading: protect
		tac_h["mentality"] = clampi(int(tac_h.get("mentality", 3)) - 1, 1, 5)
		tac_h["tempo"] = clampi(int(tac_h.get("tempo", 3)) - 1, 1, 5)
		tac_h["pressing"] = clampi(int(tac_h.get("pressing", 3)) - 1, 1, 5)

	if away_diff <= -2:
		tac_a["mentality"] = clampi(int(tac_a.get("mentality", 3)) + 1, 1, 5)
		tac_a["tempo"] = clampi(int(tac_a.get("tempo", 3)) + 1, 1, 5)
		tac_a["pressing"] = clampi(int(tac_a.get("pressing", 3)) + 1, 1, 5)
		tac_a["passing_risk"] = clampi(int(tac_a.get("passing_risk", 3)) + 1, 1, 5)
	elif away_diff >= 2:
		tac_a["mentality"] = clampi(int(tac_a.get("mentality", 3)) - 1, 1, 5)
		tac_a["tempo"] = clampi(int(tac_a.get("tempo", 3)) - 1, 1, 5)
		tac_a["pressing"] = clampi(int(tac_a.get("pressing", 3)) - 1, 1, 5)

	# --- Possession and passing ---
	var poss_h: float = clampf(50.0 + (hs["midfield"] - as_["midfield"]) * 1.8 + (float(red_a) - float(red_h)) * 4.5 + rng.range_f(-4.0, 4.0), 28.0, 72.0)
	stats["home"]["possession"] = int(round(poss_h))
	stats["away"]["possession"] = 100 - int(round(poss_h))
	var pass_risk_h: float = float(tac_h.get("passing_risk", 3))
	var pass_risk_a: float = float(tac_a.get("passing_risk", 3))
	var acc_h_raw: float = 74.0 + (hs["midfield"] - 60.0) * 0.35 + (pass_risk_h - 3.0) * -2.0 + (hs["overall"] - 60.0) * 0.08
	var acc_a_raw: float = 74.0 + (as_["midfield"] - 60.0) * 0.35 + (pass_risk_a - 3.0) * -2.0 + (as_["overall"] - 60.0) * 0.08
	var acc_h: int = clampi(int(round(acc_h_raw * weather_pass_mult)), 58, 93)
	var acc_a: int = clampi(int(round(acc_a_raw * weather_pass_mult)), 58, 93)
	var tempo_h: float = clampf(0.85 + (float(tac_h.get("tempo", 3)) - 3.0) * 0.06, 0.70, 1.10)
	var tempo_a: float = clampf(0.85 + (float(tac_a.get("tempo", 3)) - 3.0) * 0.06, 0.70, 1.10)
	var passes_h: int = maxi(120, int(round(poss_h * 5.2 * tempo_h)))
	var passes_a: int = maxi(120, int(round((100.0 - poss_h) * 5.2 * tempo_a)))
	var completed_h: int = clampi(int(round(float(passes_h) * float(acc_h) / 100.0)), 0, passes_h)
	var completed_a: int = clampi(int(round(float(passes_a) * float(acc_a) / 100.0)), 0, passes_a)
	stats["home"]["passes"] = passes_h
	stats["away"]["passes"] = passes_a
	stats["home"]["completed"] = completed_h
	stats["away"]["completed"] = completed_a
	stats["home"]["pass_accuracy"] = clampi(int(round(float(completed_h) * 100.0 / float(passes_h))), 0, 100)
	stats["away"]["pass_accuracy"] = clampi(int(round(float(completed_a) * 100.0 / float(passes_a))), 0, 100)

	# --- Derived defensive/transition stats (simple, deterministic) ---
	stats["home"]["tackles"] = clampi(int(round(10.0 + (1.0 - poss_h / 100.0) * 14.0 + (float(tac_h.get("pressing", 3)) - 3.0) * 1.5 + rng.range_f(-2.0, 2.0))), 4, 35)
	stats["away"]["tackles"] = clampi(int(round(10.0 + (poss_h / 100.0) * 14.0 + (float(tac_a.get("pressing", 3)) - 3.0) * 1.5 + rng.range_f(-2.0, 2.0))), 4, 35)
	stats["home"]["interceptions"] = clampi(int(round(6.0 + (1.0 - poss_h / 100.0) * 8.0 + rng.range_f(-1.0, 2.0))), 2, 24)
	stats["away"]["interceptions"] = clampi(int(round(6.0 + (poss_h / 100.0) * 8.0 + rng.range_f(-1.0, 2.0))), 2, 24)
	stats["home"]["crosses"] = clampi(int(round(2.0 + float(tac_h.get("width", 3)) * 1.2 + float(corners_h) * 0.6 + rng.range_f(0.0, 3.0))), 0, 30)
	stats["away"]["crosses"] = clampi(int(round(2.0 + float(tac_a.get("width", 3)) * 1.2 + float(corners_a) * 0.6 + rng.range_f(0.0, 3.0))), 0, 30)

	# --- Penalty kicks ---
	var pen_home: int = 0
	var pen_away: int = 0
	# Dismissed players cannot take or keep penalties.
	var active_xi: Dictionary = {"home": active_home_xi, "away": active_away_xi}
	for side in ["home", "away"]:
		var pen_chance: float = clampf(0.05 + float((tac_h if side == "home" else tac_a).get("pressing", 3)) * 0.02, 0.03, 0.15)
		if rng.chance(pen_chance):
			var other_side: String = "away" if side == "home" else "home"
			var taker: String = _pick_scorer(world, active_xi[side], rng)
			var gk_id: String = _pick_goalkeeper(world, active_xi[other_side])
			var taker_fin: float = float(world.players[taker].attr("finishing")) if world.players.has(taker) else 50.0
			var gk_ref: float = float(world.players[gk_id].attr("reflexes")) if world.players.has(gk_id) else 50.0
			var save_chance: float = clampf(0.30 + float(gk_ref) / 200.0 - float(taker_fin) / 200.0, 0.15, 0.80)
			var is_goal: bool = rng.chance(1.0 - save_chance)
			var pen_xg: float = 0.76
			var pen_x: float = 0.0
			var pen_z: float = 94.0
			stats[side]["shots"] += 1
			stats[side]["xg"] += pen_xg
			if is_goal:
				if side == "home":
					home_goals += 1
					pen_home += 1
				else:
					away_goals += 1
					pen_away += 1
				stats[side]["on_target"] += 1
				events.append({"minute": rng.range_i(1, 90), "type": "goal", "team": side, "player": taker, "assist": "", "x": pen_x, "z": pen_z, "xg": pen_xg, "text": "Penalty goal"})
			else:
				stats[side]["on_target"] += 1
				var save_side: String = "away" if side == "home" else "home"
				stats[save_side]["saves"] = int(stats[save_side]["saves"]) + 1
				events.append({"minute": rng.range_i(1, 90), "type": "save", "team": save_side, "player": gk_id, "shooter": taker, "assist": "", "x": pen_x, "z": pen_z, "xg": pen_xg, "text": "Penalty saved"})
	stats["home"]["penalties"] = pen_home
	stats["away"]["penalties"] = pen_away

	# --- Possession and passing ---
	stats["home"]["def_actions_opp_half"] = clampi(int(round(float(stats["home"]["tackles"]) * 0.7 + float(stats["home"]["interceptions"]) * 0.6 + (float(tac_h.get("pressing", 3)) - 1.0) * 1.8)), 1, 60)
	stats["away"]["def_actions_opp_half"] = clampi(int(round(float(stats["away"]["tackles"]) * 0.7 + float(stats["away"]["interceptions"]) * 0.6 + (float(tac_a.get("pressing", 3)) - 1.0) * 1.8)), 1, 60)
	stats["home"]["opp_passes_own_half"] = maxi(20, int(round(float(passes_a) * 0.42 + rng.range_f(-10.0, 10.0))))
	stats["away"]["opp_passes_own_half"] = maxi(20, int(round(float(passes_h) * 0.42 + rng.range_f(-10.0, 10.0))))
	stats["home"]["ppda"] = snappedf(float(stats["home"]["opp_passes_own_half"]) / maxf(1.0, float(stats["home"]["def_actions_opp_half"])), 0.01)
	stats["away"]["ppda"] = snappedf(float(stats["away"]["opp_passes_own_half"]) / maxf(1.0, float(stats["away"]["def_actions_opp_half"])), 0.01)
	stats["home"]["xg"] = snappedf(stats["home"]["xg"], 0.01)
	stats["away"]["xg"] = snappedf(stats["away"]["xg"], 0.01)

	var type_prio := {"yellow": 0, "red": 1, "save": 2, "miss": 3, "goal": 4}
	for i in range(events.size()):
		events[i]["_seq"] = i
	events.sort_custom(func(a, b):
		var ma: int = int(a.get("minute", 0))
		var mb: int = int(b.get("minute", 0))
		if ma != mb:
			return ma < mb
		var pa: int = int(type_prio.get(str(a.get("type", "")), 9))
		var pb: int = int(type_prio.get(str(b.get("type", "")), 9))
		if pa != pb:
			return pa < pb
		return int(a.get("_seq", 0)) < int(b.get("_seq", 0)))
	for ev in events:
		ev.erase("_seq")

	# --- Apply stats to players and fitness ---
	_apply_player_stats(world, hs["xi"], as_["xi"], events, rng)

	var is_draw: bool = home_goals == away_goals
	var winner_id: String = "" if is_draw else str(home.id if home_goals > away_goals else away.id)
	var winner_name: String = "" if is_draw else str(home.name if home_goals > away_goals else away.name)
	return {
		"home_id": home.id, "away_id": away.id,
		"home_name": home.name, "away_name": away.name,
		"home_goals": home_goals, "away_goals": away_goals,
		"draw": is_draw,
		"is_draw": is_draw,
		"winner_id": winner_id,
		"winner_name": winner_name,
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


static func _pick_goalkeeper(world, xi: Array) -> String:
	for pid in xi:
		if world.players.has(pid) and str(world.players[pid].position) == "GK":
			return pid
	return xi[0] if not xi.is_empty() else ""


static func _pick_assister(world, xi: Array, scorer_id: String, rng) -> String:
	if rng.chance(0.22):
		return ""
	var candidates: Array = []
	var weights: Array = []
	for pid in xi:
		if pid == scorer_id:
			continue
		if not world.players.has(pid):
			continue
		var p = world.players[pid]
		var w := 0.05
		if p.position in ["AML", "AMR", "AMC", "MC", "ML", "MR"]:
			w = 2.0
		elif p.position in ["DL", "DR"]:
			w = 1.4
		elif p.position in ["ST"]:
			w = 1.0
		w *= 0.5 + p.attr("passing") / 120.0 + p.attr("vision") / 240.0 + p.attr("crossing") / 300.0
		candidates.append(pid)
		weights.append(w)
	if candidates.is_empty():
		return ""
	return candidates[rng.weighted_index(weights)]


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
		var ev_type: String = str(ev.get("type", ""))
		var ev_player: String = str(ev.get("player", ""))
		if ev_type == "goal":
			if world.players.has(ev_player):
				var sc = world.players[ev_player]
				sc.season_stats["goals"] = int(sc.season_stats.get("goals", 0)) + 1
				sc.career_stats["goals"] = int(sc.career_stats.get("goals", 0)) + 1
				sc.morale = mini(100, sc.morale + 2)
				sc.confidence = clampi(int(sc.confidence) + 3, 20, 90)
			if str(ev.get("assist", "")) != "" and world.players.has(ev["assist"]):
				var a = world.players[ev["assist"]]
				a.season_stats["assists"] = int(a.season_stats.get("assists", 0)) + 1
				a.career_stats["assists"] = int(a.career_stats.get("assists", 0)) + 1
				a.confidence = clampi(int(a.confidence) + 1, 20, 90)
		elif ev_type == "save":
			if world.players.has(ev_player):
				var gk = world.players[ev_player]
				gk.season_stats["saves"] = int(gk.season_stats.get("saves", 0)) + 1
				gk.career_stats["saves"] = int(gk.career_stats.get("saves", 0)) + 1
		elif ev_type == "yellow":
			if world.players.has(ev_player):
				var ply = world.players[ev_player]
				ply.season_stats["yellows"] = int(ply.season_stats.get("yellows", 0)) + 1
				ply.career_stats["yellows"] = int(ply.career_stats.get("yellows", 0)) + 1
		elif ev_type == "red":
			if world.players.has(ev_player):
				var ply = world.players[ev_player]
				ply.season_stats["reds"] = int(ply.season_stats.get("reds", 0)) + 1
				ply.career_stats["reds"] = int(ply.career_stats.get("reds", 0)) + 1
