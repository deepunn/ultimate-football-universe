extends RefCounted
## Manager career: contract, salary, board security, career goals, job offers,
## resigning/unemployment and career history/connections. State is stored on
## `career.manager_career` so it persists in saves with safe old-save defaults.
## The module never changes club budgets or fires the manager automatically in
## order not to disturb existing season/finance simulations.

const Rng = preload("res://scripts/core/rng.gd")
const MIN_BOARD_CONFIDENCE_RENEW := 30
const MAX_OFFERS := 4
const HISTORY_LIMIT := 50


static func _stable_hash(text: String) -> int:
	var h: int = 2166136261
	for i in range(text.length()):
		h = int((h ^ text.unicode_at(i)) & 0xffffffff)
		h = int((h * 16777619) & 0xffffffff)
	return h


static func _club_of(career):
	if career == null or career.world == null:
		return null
	var clubs = career.world.clubs
	if not (clubs is Dictionary):
		return null
	return clubs.get(str(career.club_id))


static func _salary_from_club(club) -> int:
	if club == null:
		return 8000
	var raw: float = 4000.0 + float(int(club.reputation)) * 140.0
	return maxi(2000, int(round(raw / 500.0)) * 500)


static func _goal_target(club) -> int:
	if club == null:
		return 10
	var rep: int = int(club.reputation)
	if rep >= 80:
		return 2
	if rep >= 68:
		return 4
	if rep >= 55:
		return 6
	if rep >= 42:
		return 10
	return 14


static func _make_contacts(career, club) -> Dictionary:
	var firsts := ["Mehmet", "Ayşe", "John", "Elif", "Carlos", "Sofia", "Emre", "Lena"]
	var lasts := ["Yılmaz", "Demir", "Smith", "Kaya", "García", "Rossi", "Şahin", "Müller"]
	var seed_v: int = absi(_stable_hash(str(club.id) if club != null else "club"))
	var trust: int = clampi(int(club.board_confidence), 0, 100) if club != null else 55
	return {
		"chairman": {"role": "Club president", "name": "%s %s" % [firsts[seed_v % 8], lasts[(seed_v / 8) % 8]], "trust": trust},
		"sporting_director": {"role": "Sporting director", "name": "%s %s" % [firsts[(seed_v / 3) % 8], lasts[(seed_v / 11) % 8]], "trust": clampi(trust + 2, 0, 100)},
		"agent": {"role": "Player agent", "name": "%s %s" % [firsts[(seed_v / 5) % 8], lasts[(seed_v / 7) % 8]], "trust": clampi(int(career.manager_reputation), 0, 100)},
		"journalist": {"role": "Journalist", "name": "%s %s" % [firsts[(seed_v / 13) % 8], lasts[(seed_v / 17) % 8]], "trust": clampi(int(career.manager_reputation) - 2, 0, 100)},
		"supporters": {"role": "Supporter club leader", "name": "%s %s" % [firsts[(seed_v / 19) % 8], lasts[(seed_v / 23) % 8]], "trust": clampi(int(club.fan_confidence), 0, 100) if club != null else 55},
	}


static func ensure(career) -> Dictionary:
	if career == null:
		return {}
	var raw = career.get("manager_career")
	var state: Dictionary = (raw as Dictionary).duplicate(true) if raw is Dictionary else {}
	var club = _club_of(career)
	var season: int = int(career.world.season) if career.world != null else int(career.date_year)
	var contract_raw = state.get("contract")
	var contract: Dictionary = (contract_raw as Dictionary).duplicate(true) if contract_raw is Dictionary else {}
	if contract.is_empty() and club != null:
		var salary: int = 0
		if career.personal is Dictionary:
			salary = int(career.personal.get("salary", 0))
		if salary <= 0:
			salary = _salary_from_club(club)
		contract = {
			"club_id": str(club.id),
			"club_name": str(club.name),
			"start_season": season,
			"expires_season": season + 2,
			"weekly_salary": salary,
			"signing_bonus": 0,
			"status": "active",
		}
	if not contract.is_empty():
		contract["club_id"] = str(contract.get("club_id", str(club.id) if club != null else ""))
		contract["club_name"] = str(contract.get("club_name", str(club.name) if club != null else ""))
		contract["start_season"] = int(contract.get("start_season", season))
		contract["expires_season"] = maxi(int(contract.get("expires_season", season + 2)), season)
		contract["weekly_salary"] = maxi(500, int(contract.get("weekly_salary", _salary_from_club(club))))
		contract["signing_bonus"] = maxi(0, int(contract.get("signing_bonus", 0)))
		contract["status"] = str(contract.get("status", "active"))
	state["contract"] = contract
	var status: String = str(state.get("status", "employed"))
	if status != "unemployed":
		status = "employed"
	state["status"] = status
	var offers_raw = state.get("offers")
	var offers: Array = []
	if offers_raw is Array:
		for offer in offers_raw:
			if offer is Dictionary and str(offer.get("club_id", "")) != "":
				offers.append((offer as Dictionary).duplicate(true))
	state["offers"] = offers
	var history_raw = state.get("history")
	var history: Array = []
	if history_raw is Array:
		for entry in history_raw:
			if entry is Dictionary:
				history.append((entry as Dictionary).duplicate(true))
	state["history"] = history
	var goals_raw = state.get("goals")
	var goals: Array = []
	if goals_raw is Array:
		for goal in goals_raw:
			if goal is Dictionary:
				goals.append((goal as Dictionary).duplicate(true))
	if goals.is_empty() and club != null:
		var target: int = _goal_target(club)
		goals = [{
			"id": "league_position",
			"label": "Finish in the top %d" % target,
			"target": target,
			"status": "active",
			"season": season,
		}]
	state["goals"] = goals
	var connections_raw = state.get("connections")
	if club != null and not (connections_raw is Dictionary and not (connections_raw as Dictionary).is_empty()):
		state["connections"] = _make_contacts(career, club)
	elif not (connections_raw is Dictionary):
		state["connections"] = {}
	state["next_offer_id"] = maxi(1, int(state.get("next_offer_id", 1)))
	state["seasons_managed"] = maxi(0, int(state.get("seasons_managed", 0)))
	state["titles"] = maxi(0, int(state.get("titles", 0)))
	state["last_offer_season"] = int(state.get("last_offer_season", -1))
	career.set("manager_career", state)
	return state


static func contract(career) -> Dictionary:
	var raw = ensure(career).get("contract", {})
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}


static func status(career) -> String:
	return str(ensure(career).get("status", "employed"))


static func employed(career) -> bool:
	return status(career) != "unemployed"


static func weekly_salary(career) -> int:
	return int(contract(career).get("weekly_salary", 0))


static func goals(career) -> Array:
	var raw = ensure(career).get("goals", [])
	return (raw as Array).duplicate(true) if raw is Array else []


static func offers(career) -> Array:
	var raw = ensure(career).get("offers", [])
	return (raw as Array).duplicate(true) if raw is Array else []


static func history(career) -> Array:
	var raw = ensure(career).get("history", [])
	return (raw as Array).duplicate(true) if raw is Array else []


static func connections(career) -> Array:
	var raw = ensure(career).get("connections", {})
	if not (raw is Dictionary):
		return []
	var out: Array = []
	for key in ["chairman", "sporting_director", "agent", "journalist", "supporters"]:
		if raw.has(key) and raw[key] is Dictionary:
			var entry: Dictionary = (raw[key] as Dictionary).duplicate(true)
			entry["id"] = key
			out.append(entry)
	return out


static func security(career) -> Dictionary:
	if career == null or career.world == null:
		return {"score": 0, "label": "Unknown", "board_confidence": 0, "years_left": 0, "expires_season": 0}
	var club = _club_of(career)
	var conf: int = int(club.board_confidence) if club != null else 0
	var con: Dictionary = contract(career)
	var season: int = int(career.world.season)
	var years_left: int = maxi(0, int(con.get("expires_season", season)) - season + 1)
	var score: int = clampi(conf + years_left * 4, 0, 100)
	var label := "Precarious"
	if score >= 75:
		label = "Secure"
	elif score >= 55:
		label = "Stable"
	elif score >= 38:
		label = "Under pressure"
	return {
		"score": score,
		"label": label,
		"board_confidence": conf,
		"years_left": years_left,
		"expires_season": int(con.get("expires_season", season)),
		"status": status(career),
	}


static func _push_history(career, state: Dictionary, entry: Dictionary) -> void:
	var hist: Array = state.get("history", [])
	hist.push_front(entry)
	if hist.size() > HISTORY_LIMIT:
		hist.resize(HISTORY_LIMIT)
	state["history"] = hist


static func _add_offer(world, career, club, seasons: int = 2) -> Dictionary:
	if world == null or career == null or club == null:
		return {}
	var state := ensure(career)
	var existing: Array = []
	var found := false
	for item in state.get("offers", []):
		if str(item.get("club_id", "")) == str(club.id):
			found = true
			existing.append(item)
		else:
			existing.append(item)
	if found:
		for item in existing:
			if str(item.get("club_id", "")) == str(club.id):
				return item
	var oid: int = int(state.get("next_offer_id", 1))
	state["next_offer_id"] = oid + 1
	var season: int = int(world.season)
	var offer := {
		"id": oid,
		"club_id": str(club.id),
		"club_name": str(club.name),
		"league_id": str(club.league_id),
		"reputation": int(club.reputation),
		"weekly_salary": _salary_from_club(club),
		"seasons": clampi(seasons, 1, 4),
		"expires_season": season + clampi(seasons, 1, 4) - 1,
		"objective_target": _goal_target(club),
		"offered_season": season,
		"status": "open",
	}
	existing.append(offer)
	if existing.size() > MAX_OFFERS:
		existing = existing.slice(existing.size() - MAX_OFFERS)
	state["offers"] = existing
	return offer


static func offer_from_club(world, career, club_id: String, seasons: int = 2) -> Dictionary:
	if career == null or career.world == null:
		return {"ok": false, "reason": "No active career."}
	var raw_world = world if world != null else career.world
	var club = raw_world.clubs.get(str(club_id))
	if club == null:
		return {"ok": false, "reason": "Club not found."}
	if str(club_id) == str(career.club_id):
		return {"ok": false, "reason": "That is already your club."}
	var offer: Dictionary = _add_offer(raw_world, career, club, seasons)
	if offer.is_empty():
		return {"ok": false, "reason": "The club is not offering a contract."}
	var text := "Job offer: %s have offered you a %d-season contract worth €%d per week." % [str(club.name), int(offer["seasons"]), int(offer["weekly_salary"])]
	career.add_news(text)
	return {"ok": true, "offer": offer.duplicate(true), "text": text, "reason": ""}


static func generate_offers(world, career, rng = null, limit: int = 3) -> Array:
	## Builds realistic job offers around the manager's reputation level.
	## Uses the supplied RNG (or a deterministic seed) only to break ties.
	if career == null or career.world == null:
		return []
	var raw_world = world if world != null else career.world
	if raw_world == null or not (raw_world.clubs is Dictionary):
		return []
	var state := ensure(career)
	var current_id: String = str(career.club_id)
	var rep: int = int(career.manager_reputation)
	var pool: Array = []
	for cid in raw_world.clubs.keys():
		var cid_str: String = str(cid)
		if cid_str == current_id:
			continue
		var club = raw_world.clubs[cid]
		if club == null:
			continue
		var team_rep: int = int(club.reputation)
		var gap: int = absi(team_rep - rep)
		if gap > 22:
			continue
		if team_rep < maxi(18, rep - 14):
			continue
		pool.append({"club": club, "gap": gap})
	pool.sort_custom(func(a, b):
		if int(a["gap"]) != int(b["gap"]):
			return int(a["gap"]) < int(b["gap"])
		return str(a["club"].id) < str(b["club"].id))
	var picker = rng if rng != null else Rng.new(int(raw_world.seed_value) * 67 + int(raw_world.season) * 911 + rep * 17 + 5)
	var chosen: Array = []
	var remaining: Array = pool.duplicate()
	var target_count: int = mini(maxi(0, limit), remaining.size())
	while chosen.size() < target_count and not remaining.is_empty():
		var window: int = mini(remaining.size(), maxi(target_count * 2, 4))
		var idx: int = int(picker.range_i(0, window - 1))
		var entry: Dictionary = remaining[idx]
		remaining.remove_at(idx)
		chosen.append(entry["club"])
	var added: Array = []
	for club in chosen:
		var existing: bool = false
		for item in state.get("offers", []):
			if str(item.get("club_id", "")) == str(club.id):
				existing = true
				break
		if existing:
			continue
		var offer: Dictionary = _add_offer(raw_world, career, club, 2)
		if not offer.is_empty():
			added.append(offer.duplicate(true))
	state["last_offer_season"] = int(raw_world.season)
	if not added.is_empty():
		career.add_news("Manager market: %d club(s) have approached you about their manager vacancy." % added.size())
	return added


static func accept_offer(career, offer_id) -> Dictionary:
	if career == null or career.world == null:
		return {"ok": false, "reason": "No active career."}
	var state := ensure(career)
	var chosen: Dictionary = {}
	var remaining: Array = []
	for item in state.get("offers", []):
		if chosen.is_empty() and str(item.get("id", "")) == str(offer_id):
			chosen = item
		else:
			remaining.append(item)
	if chosen.is_empty():
		return {"ok": false, "reason": "That job offer is no longer available."}
	var cid: String = str(chosen.get("club_id", ""))
	var club = career.world.clubs.get(cid)
	if club == null:
		return {"ok": false, "reason": "The club is no longer available."}
	var old_club_name := ""
	var old_club = _club_of(career)
	if old_club != null:
		old_club_name = str(old_club.name)
	var season: int = int(career.world.season)
	career.club_id = cid
	career.league_id = str(club.league_id)
	career.last_match = {}
	career.press_round = -1
	career.board_request_round = -10
	# Club-specific dashboard state belongs to the old club and must not leak.
	career.fan_state = {}
	career.partner_clubs = []
	career.stadium_commercial = {}
	career.facilities = {"training": 0, "youth": 0, "medical": 0, "stadium": 0}
	if career.personal is Dictionary:
		career.personal["salary"] = int(chosen.get("weekly_salary", 8000))
	var new_contract := {
		"club_id": cid,
		"club_name": str(club.name),
		"start_season": season,
		"expires_season": season + int(chosen.get("seasons", 2)) - 1,
		"weekly_salary": int(chosen.get("weekly_salary", 8000)),
		"signing_bonus": 0,
		"status": "active",
	}
	state["contract"] = new_contract
	state["status"] = "employed"
	state["offers"] = remaining
	state["connections"] = _make_contacts(career, club)
	var target: int = int(chosen.get("objective_target", _goal_target(club)))
	state["goals"] = [{
		"id": "league_position",
		"label": "Finish in the top %d" % target,
		"target": target,
		"status": "active",
		"season": season,
	}]
	_push_history(career, state, {
		"season": season,
		"date": str(career.date_string()),
		"event": "accepted_offer",
		"club_id": cid,
		"club_name": str(club.name),
		"from_club": old_club_name,
		"weekly_salary": int(chosen.get("weekly_salary", 8000)),
	})
	career.add_news("Manager career: you have been appointed manager of %s on a %d-season contract." % [str(club.name), int(chosen.get("seasons", 2))])
	return {"ok": true, "offer": chosen.duplicate(true), "contract": new_contract.duplicate(true), "club_id": cid, "reason": ""}


static func resign(career, rng = null) -> Dictionary:
	if career == null or career.world == null:
		return {"ok": false, "reason": "No active career."}
	var state := ensure(career)
	if str(state.get("status", "employed")) == "unemployed":
		return {"ok": false, "reason": "You are already unemployed."}
	var club = _club_of(career)
	var season: int = int(career.world.season)
	var old_name: String = str(club.name) if club != null else ""
	var con: Dictionary = state.get("contract", {})
	con["status"] = "terminated"
	con["ended_season"] = season
	state["contract"] = con
	state["status"] = "unemployed"
	_push_history(career, state, {
		"season": season,
		"date": str(career.date_string()),
		"event": "resigned",
		"club_id": str(career.club_id),
		"club_name": old_name,
	})
	career.add_news("Manager career: you have resigned from %s." % old_name)
	var new_offers: Array = generate_offers(career.world, career, rng, 3)
	return {"ok": true, "offers": new_offers, "text": "You have resigned from %s." % old_name, "reason": ""}


static func dismiss(career, reason: String = "The board has dismissed you.") -> Dictionary:
	## Board dismissal: ends the manager contract and marks the manager unemployed.
	if career == null or career.world == null:
		return {"ok": false, "reason": "No active career."}
	var state := ensure(career)
	if str(state.get("status", "employed")) == "unemployed":
		return {"ok": false, "reason": "You are already unemployed."}
	var club = _club_of(career)
	var season: int = int(career.world.season)
	var old_name: String = str(club.name) if club != null else ""
	var con: Dictionary = state.get("contract", {})
	con["status"] = "terminated"
	con["ended_season"] = season
	con["dismissal_reason"] = str(reason)
	state["contract"] = con
	state["status"] = "unemployed"
	_push_history(career, state, {
		"season": season,
		"date": str(career.date_string()),
		"event": "dismissed",
		"club_id": str(career.club_id),
		"club_name": old_name,
		"reason": str(reason),
	})
	var text := "Manager career: %s" % str(reason)
	if old_name != "" and not text.contains(old_name):
		text = "Manager career: dismissed by %s. %s" % [old_name, str(reason)]
	career.add_news(text)
	return {"ok": true, "text": text, "reason": ""}


static func renew_contract(career, seasons: int = 2, requested_salary: int = 0) -> Dictionary:
	if career == null or career.world == null:
		return {"ok": false, "reason": "No active career."}
	var state := ensure(career)
	if str(state.get("status", "employed")) == "unemployed":
		return {"ok": false, "reason": "You are not employed by a club."}
	var club = _club_of(career)
	if club == null:
		return {"ok": false, "reason": "No active club."}
	var conf: int = int(club.board_confidence)
	if conf < MIN_BOARD_CONFIDENCE_RENEW:
		return {"ok": false, "reason": "The board will not discuss a new contract while confidence is %d%%." % conf}
	var con: Dictionary = state.get("contract", {})
	var current_salary: int = maxi(500, int(con.get("weekly_salary", 0)))
	var new_salary: int = requested_salary
	if new_salary <= 0:
		new_salary = maxi(current_salary, int(round(float(current_salary) * 1.10 / 500.0)) * 500)
	if new_salary > current_salary * 2 and conf < 75:
		return {"ok": false, "reason": "The board rejected such a large salary increase at %d%% confidence." % conf}
	new_salary = maxi(500, new_salary)
	var length: int = clampi(int(seasons), 1, 4)
	var season: int = int(career.world.season)
	var base_season: int = maxi(season, int(con.get("expires_season", season)) + 1)
	con["expires_season"] = base_season + length - 1
	con["weekly_salary"] = new_salary
	con["status"] = "active"
	state["contract"] = con
	state["status"] = "employed"
	if career.personal is Dictionary:
		career.personal["salary"] = new_salary
	_push_history(career, state, {
		"season": season,
		"date": str(career.date_string()),
		"event": "renewed",
		"club_id": str(career.club_id),
		"club_name": str(club.name),
		"weekly_salary": new_salary,
		"seasons": length,
	})
	career.add_news("Manager career: you signed a new %d-season contract at %s worth €%d per week." % [length, str(club.name), new_salary])
	return {"ok": true, "contract": con.duplicate(true), "raise": new_salary - current_salary, "reason": ""}


static func on_season_rollover(world, career, final_table: Array, user_pos: int, review: Dictionary, completed_season: int) -> Array:
	## Records the completed season, handles contract expiry conservatively and
	## refreshes the next season's objective. Returns news lines.
	var lines: Array = []
	if career == null or career.world == null:
		return lines
	var raw_world = world if world != null else career.world
	var season: int = int(raw_world.season)
	var state := ensure(career)
	if str(state.get("status", "employed")) == "unemployed":
		# An unemployed manager has no contract to roll over or renew.
		return lines
	var club = _club_of(career)
	if club == null:
		return lines
	var champion := ""
	if final_table is Array and not final_table.is_empty():
		champion = str(final_table[0].get("club_name", ""))
	var objective_met: bool = bool(review.get("met", false))
	state["seasons_managed"] = int(state.get("seasons_managed", 0)) + 1
	if int(user_pos) == 1:
		state["titles"] = int(state.get("titles", 0)) + 1
	_push_history(career, state, {
		"season": completed_season,
		"date": str(career.date_string()),
		"event": "season_complete",
		"club_id": str(club.id),
		"club_name": str(club.name),
		"position": int(user_pos),
		"objective_met": objective_met,
		"champion": champion,
	})
	var con: Dictionary = state.get("contract", {})
	var expires: int = int(con.get("expires_season", season))
	if expires < season:
		var good_enough: bool = objective_met or int(club.board_confidence) >= 40
		var length: int = 2 if good_enough else 1
		var current_salary: int = maxi(500, int(con.get("weekly_salary", 0)))
		var new_salary: int = current_salary
		if good_enough:
			new_salary = maxi(current_salary, int(round(float(current_salary) * 1.08 / 500.0)) * 500)
		con["expires_season"] = season + length - 1
		con["weekly_salary"] = new_salary
		con["status"] = "active"
		state["contract"] = con
		if career.personal is Dictionary:
			career.personal["salary"] = new_salary
		_push_history(career, state, {
			"season": season,
			"date": str(career.date_string()),
			"event": "auto_renewed" if good_enough else "short_term_extension",
			"club_id": str(club.id),
			"club_name": str(club.name),
			"weekly_salary": new_salary,
			"seasons": length,
		})
		if good_enough:
			lines.append("Manager career: the board rewarded you with a new %d-season contract at €%d per week." % [length, new_salary])
		else:
			lines.append("Manager career: the board offered a short-term %d-season extension while confidence recovers." % length)
	# Update the season objective and connections.
	var target: int = _goal_target(club)
	state["goals"] = [{
		"id": "league_position",
		"label": "Finish in the top %d" % target,
		"target": target,
		"status": "active",
		"season": season,
	}]
	var conns = state.get("connections")
	if conns is Dictionary:
		if conns.has("chairman") and conns["chairman"] is Dictionary:
			conns["chairman"]["trust"] = clampi(int(club.board_confidence), 0, 100)
		if conns.has("supporters") and conns["supporters"] is Dictionary:
			conns["supporters"]["trust"] = clampi(int(club.fan_confidence), 0, 100)
		if conns.has("agent") and conns["agent"] is Dictionary:
			conns["agent"]["trust"] = clampi(int(career.manager_reputation), 0, 100)
		if conns.has("journalist") and conns["journalist"] is Dictionary:
			conns["journalist"]["trust"] = clampi(int(career.manager_reputation) - 2, 0, 100)
	state["connections"] = conns
	if objective_met:
		career.manager_reputation = clampi(int(career.manager_reputation) + 1, 1, 100)
		lines.append("Manager career: your season objective was met and the board backed your work.")
	return lines
