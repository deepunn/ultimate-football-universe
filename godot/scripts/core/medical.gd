extends RefCounted
## Health & medical centre: injury diagnoses, treatment/rehab plans, workload
## tracking and recovery reports. State lives on `career.medical_state` with
## safe defaults; default treatment adds no extra recovery so existing injury
## flows stay unchanged unless the manager chooses a plan.

const INJURY_TYPES := {
	"hamstring": {"label": "Hamstring strain", "risk": "high", "min_days": 7, "max_days": 28},
	"ankle": {"label": "Ankle sprain", "risk": "medium", "min_days": 5, "max_days": 21},
	"knee": {"label": "Knee problem", "risk": "high", "min_days": 10, "max_days": 42},
	"groin": {"label": "Groin strain", "risk": "medium", "min_days": 5, "max_days": 18},
	"calf": {"label": "Calf strain", "risk": "medium", "min_days": 4, "max_days": 14},
	"shoulder": {"label": "Shoulder knock", "risk": "low", "min_days": 3, "max_days": 12},
	"concussion": {"label": "Concussion protocol", "risk": "medium", "min_days": 6, "max_days": 14},
	"illness": {"label": "Illness", "risk": "low", "min_days": 2, "max_days": 7},
}

const INJURY_ORDER := ["hamstring", "ankle", "knee", "groin", "calf", "shoulder", "concussion", "illness"]

const TREATMENTS := {
	"normal": {"label": "Normal rehab", "cost": 0, "bonus": 0, "desc": "Club medical staff follow the standard recovery programme."},
	"physio": {"label": "Intensive physio", "cost": 15000, "bonus": 1, "desc": "Extra daily physio sessions shorten recovery by one extra day per week."},
	"specialist": {"label": "Specialist clinic", "cost": 50000, "bonus": 2, "desc": "A specialist clinic shortens recovery by two extra days per week."},
}

const TREATMENT_ORDER := ["normal", "physio", "specialist"]
const MAX_LOG := 40


static func _stable_hash(text: String) -> int:
	var h: int = 2166136261
	for i in range(text.length()):
		h = int((h ^ text.unicode_at(i)) & 0xffffffff)
		h = int((h * 16777619) & 0xffffffff)
	return h


static func ensure(career) -> Dictionary:
	if career == null:
		return {}
	var raw = career.get("medical_state")
	var state: Dictionary = (raw as Dictionary).duplicate(true) if raw is Dictionary else {}
	if not (state.get("treatments") is Dictionary):
		state["treatments"] = {}
	if not (state.get("workload") is Dictionary):
		state["workload"] = {}
	if not (state.get("injury_log") is Array):
		state["injury_log"] = []
	if not (state.get("recovery_reports") is Array):
		state["recovery_reports"] = []
	vars_set_clean(state["treatments"])
	career.set("medical_state", state)
	return state


static func vars_set_clean(treatments: Dictionary) -> void:
	for pid in treatments.keys().duplicate():
		var E = treatments[pid]
		if not (E is Dictionary) or not TREATMENTS.has(str(E.get("plan", "normal"))):
			treatments[pid] = {"plan": "normal", "since": str(E.get("since", "")) if E is Dictionary else ""}
		else:
			E["plan"] = str(E.get("plan", "normal"))
			E["since"] = str(E.get("since", ""))


static func diagnose(player_id: String, injury_days: int = 7) -> Dictionary:
	## Deterministic diagnosis from the player id and current absence length.
	var days: int = maxi(1, int(injury_days))
	var h: int = _stable_hash("%s|%d" % [str(player_id), days])
	var type_id: String = str(INJURY_ORDER[h % INJURY_ORDER.size()])
	var def: Dictionary = INJURY_TYPES[type_id]
	var expected: int = int(round(float(def["min_days"]) + float(def["max_days"] - def["min_days"]) * float((h / 7) % 100) / 100.0))
	return {
		"player_id": str(player_id), "type": type_id, "label": str(def["label"]),
		"risk": str(def["risk"]), "expected_days": expected,
	}


static func injury_info(career, player) -> Dictionary:
	if player == null or int(player.injury_days) <= 0:
		return {}
	var state := ensure(career)
	var pid: String = str(player.id)
	var logs: Array = state.get("injury_log", [])
	for i in range(logs.size() - 1, -1, -1):
		var entry = logs[i]
		if entry is Dictionary and str(entry.get("player_id", "")) == pid and bool(entry.get("active", true)):
			var info: Dictionary = entry.duplicate()
			info["current_days"] = int(player.injury_days)
			return info
	var d: Dictionary = diagnose(pid, int(player.injury_days))
	d["current_days"] = int(player.injury_days)
	d["player_name"] = player.short_name()
	d["diagnosed"] = str(career.date_string())
	return d


static func treatment_plan(career, player_id: String) -> String:
	var state := ensure(career)
	var t = state.get("treatments", {}).get(str(player_id), {})
	if t is Dictionary:
		var plan: String = str(t.get("plan", "normal"))
		if TREATMENTS.has(plan):
			return plan
	return "normal"


static func treatment_bonus(career, player_id: String) -> int:
	return int(TREATMENTS.get(treatment_plan(career, player_id), TREATMENTS["normal"])["bonus"])


static func set_treatment(career, player_id: String, plan: String) -> Dictionary:
	## Assigns a rehab plan to an injured squad player. Non-default plans are
	## charged once to the club budget. Returns {ok, plan, cost, reason}.
	if career == null or career.world == null:
		return {"ok": false, "reason": "No active career."}
	if not TREATMENTS.has(str(plan)):
		return {"ok": false, "reason": "Unknown treatment plan."}
	var club = career.current_club()
	if club == null:
		return {"ok": false, "reason": "No active club."}
	var p = career.world.players.get(str(player_id))
	if p == null or str(p.club_id) != str(club.id):
		return {"ok": false, "reason": "Player is not in your squad."}
	if int(p.injury_days) <= 0:
		return {"ok": false, "reason": "Player is not injured."}
	var state := ensure(career)
	var old_plan: String = treatment_plan(career, str(player_id))
	if old_plan == str(plan):
		return {"ok": true, "plan": old_plan, "cost": 0, "reason": "Treatment plan already active."}
	var cost: int = int(TREATMENTS[str(plan)]["cost"])
	if cost > 0 and int(club.budget) < cost:
		return {"ok": false, "reason": "Not enough budget for this treatment (need €%d)." % (cost - int(club.budget))}
	if cost > 0:
		club.budget = int(club.budget) - cost
	state["treatments"][str(player_id)] = {"plan": str(plan), "since": str(career.date_string())}
	career.set("medical_state", state)
	var text := "Medical: %s switched to %s%s." % [p.short_name(), str(TREATMENTS[str(plan)]["label"]), " (€%d)" % cost if cost > 0 else ""]
	return {"ok": true, "plan": str(plan), "cost": cost, "text": text, "reason": ""}


static func clear_treatment(career, player_id: String) -> void:
	if career == null:
		return
	var state := ensure(career)
	if state["treatments"].has(str(player_id)):
		state["treatments"].erase(str(player_id))
		career.set("medical_state", state)


static func record_workload(career, player_id: String, minutes: int, intensity: float = 1.0) -> void:
	## Accumulates match/training load for a player (used by workload reports).
	if career == null:
		return
	var state := ensure(career)
	var pid: String = str(player_id)
	var raw = state["workload"].get(pid, {})
	var entry: Dictionary = (raw as Dictionary).duplicate() if raw is Dictionary else {}
	var mins: int = maxi(0, int(minutes))
	var load: int = int(entry.get("load", 0)) + int(round(float(mins) * clampf(float(intensity), 0.5, 2.0)))
	entry["minutes"] = maxi(0, int(entry.get("minutes", 0))) + mins
	entry["load"] = clampi(load, 0, 3000)
	entry["sessions"] = maxi(0, int(entry.get("sessions", 0))) + 1
	entry["last"] = str(career.date_string())
	state["workload"][pid] = entry
	career.set("medical_state", state)


static func injury_risk(player, workload_entry = null) -> float:
	## Simple 0..1 injury risk from fitness, age, current injury and load.
	if player == null:
		return 0.0
	var fit: float = clampf(float(int(player.fitness)) / 100.0, 0.0, 1.0)
	var age_f: float = clampf((float(int(player.age)) - 24.0) / 20.0, -0.3, 0.6)
	var risk: float = 0.08 + (1.0 - fit) * 0.35 + maxf(0.0, age_f) * 0.25
	if int(player.injury_days) > 0:
		risk += 0.15
	if workload_entry is Dictionary:
		risk += clampf(float(int(workload_entry.get("load", 0))) / 1500.0, 0.0, 0.4)
	# Natural fitness helps protect against soft-tissue problems.
	risk -= (float(player.attr("natural_fitness")) - 50.0) / 300.0
	return clampf(risk, 0.01, 0.95)


static func weekly_workload(world, career) -> Array:
	## Refreshes workload estimates from current squad fitness and returns
	## high-risk players. Silent; no RNG and no news.
	var lines: Array = []
	if world == null or career == null:
		return lines
	var club = career.current_club()
	if club == null:
		return lines
	var state := ensure(career)
	for pid in club.player_ids:
		var p = world.players.get(str(pid))
		if p == null:
			continue
		var pid_s: String = str(p.id)
		var raw = state["workload"].get(pid_s, {})
		var entry: Dictionary = (raw as Dictionary).duplicate() if raw is Dictionary else {}
		var load: int = int(entry.get("load", 0))
		# Low fitness means accumulated fatigue; rest weeks slowly recover it.
		if int(p.fitness) < 60:
			load = clampi(load + (60 - int(p.fitness)), 0, 3000)
		elif load > 0:
			load = maxi(0, load - 40)
		entry["load"] = load
		entry["last"] = str(career.date_string())
		state["workload"][pid_s] = entry
		if injury_risk(p, entry) >= 0.6 and int(p.injury_days) == 0:
			lines.append("%s is carrying a high workload (risk %d%%)." % [p.short_name(), int(round(injury_risk(p, entry) * 100.0))])
	career.set("medical_state", state)
	return lines


static func weekly_rehab(world, career) -> Array:
	## Applies extra recovery days for chosen treatment plans and keeps the
	## medical state clean once players are fit. Returns news lines only when
	## something notable happened; with no treatments it stays quiet.
	var lines: Array = []
	if world == null or career == null:
		return lines
	var club = career.current_club()
	if club == null:
		return lines
	var state := ensure(career)
	var treatments: Dictionary = state["treatments"]
	var changed := false
	for pid in club.player_ids:
		var pid_s: String = str(pid)
		var p = world.players.get(pid_s)
		if p == null:
			continue
		var plan: String = treatment_plan(career, pid_s)
		var bonus: int = int(TREATMENTS.get(plan, TREATMENTS["normal"])["bonus"])
		if int(p.injury_days) > 0:
			# Ensure an active diagnosis exists in the injury log.
			var has_log := false
			for entry in state["injury_log"]:
				if entry is Dictionary and str(entry.get("player_id", "")) == pid_s and bool(entry.get("active", true)):
					has_log = true
					entry["current_days"] = int(p.injury_days)
					break
			if not has_log:
				var diag: Dictionary = diagnose(pid_s, int(p.injury_days))
				diag["player_id"] = pid_s
				diag["player_name"] = p.short_name()
				diag["diagnosed"] = str(career.date_string())
				diag["active"] = true
				diag["current_days"] = int(p.injury_days)
				state["injury_log"].push_front(diag)
				if state["injury_log"].size() > MAX_LOG:
					state["injury_log"].resize(MAX_LOG)
				changed = true
			if bonus > 0:
				p.injury_days = maxi(0, int(p.injury_days) - bonus)
				changed = true
			if int(p.injury_days) == 0:
				if treatments.has(pid_s) and plan != "normal":
					lines.append("Medical: %s completed %s and is available for selection." % [p.short_name(), str(TREATMENTS[plan]["label"]).to_lower()])
				treatments.erase(pid_s)
				for entry in state["injury_log"]:
					if entry is Dictionary and str(entry.get("player_id", "")) == pid_s and bool(entry.get("active", true)):
						entry["active"] = false
						entry["recovered"] = str(career.date_string())
				state["recovery_reports"].push_front({
					"date": str(career.date_string()), "player_id": pid_s, "player_name": p.short_name(),
					"plan": plan, "text": "%s is back in full training." % p.short_name(),
				})
				if state["recovery_reports"].size() > 25:
					state["recovery_reports"].resize(25)
				changed = true
		else:
			if treatments.has(pid_s):
				treatments.erase(pid_s)
				changed = true
	state["treatments"] = treatments
	if changed:
		career.set("medical_state", state)
	return lines


static func workload_report(world, career) -> Array:
	## Per-player workload and injury risk for the current squad, highest first.
	var out: Array = []
	if world == null or career == null:
		return out
	var club = career.current_club()
	if club == null:
		return out
	var state := ensure(career)
	for pid in club.player_ids:
		var p = world.players.get(str(pid))
		if p == null:
			continue
		var pid_s: String = str(p.id)
		var raw = state["workload"].get(pid_s, {})
		var entry: Dictionary = raw if raw is Dictionary else {}
		out.append({
			"player_id": pid_s, "name": p.short_name(), "position": str(p.position),
			"fitness": int(p.fitness), "injury_days": int(p.injury_days),
			"load": int(entry.get("load", 0)),
			"risk": injury_risk(p, entry),
			"plan": treatment_plan(career, pid_s),
		})
	out.sort_custom(func(a, b):
		if not is_equal_approx(float(a["risk"]), float(b["risk"])):
			return float(a["risk"]) > float(b["risk"])
		return str(a["player_id"]) < str(b["player_id"]))
	return out


static func summary(world, career) -> Dictionary:
	var state := ensure(career)
	var injured := 0
	var high_risk := 0
	if world != null and career != null:
		var club = career.current_club()
		if club != null:
			for pid in club.player_ids:
				var p = world.players.get(str(pid))
				if p == null:
					continue
				if int(p.injury_days) > 0:
					injured += 1
				if injury_risk(p) >= 0.6:
					high_risk += 1
	return {
		"injured": injured,
		"high_risk": high_risk,
		"treatments": state["treatments"].size(),
		"recovery_reports": state["recovery_reports"].size(),
	}


static func injury_log(career) -> Array:
	return ensure(career).get("injury_log", [])


static func recovery_reports(career) -> Array:
	return ensure(career).get("recovery_reports", [])
