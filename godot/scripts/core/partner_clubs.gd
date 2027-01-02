extends RefCounted
## Partner / sister club agreements: youth partnerships, loan priority,
## commercial alliances and shared scouting networks. All state is stored on
## the career (`career.partner_clubs` and `career.partner_history`) with safe
## defaults for older saves.

const KINDS := {
	"youth": {
		"label": "Youth Partnership",
		"desc": "Prospects develop 15% faster and partner academies share scouting knowledge.",
		"setup_fee": 250000,
		"weight": 1.0,
	},
	"loan": {
		"label": "Loan Partnership",
		"desc": "Partner clubs loan out key players to you without the usual resistance.",
		"setup_fee": 150000,
		"weight": 0.8,
	},
	"commercial": {
		"label": "Commercial Alliance",
		"desc": "A joint sponsorship programme pays a weekly commercial income.",
		"setup_fee": 300000,
		"weight": 1.2,
	},
	"scouting": {
		"label": "Scouting Network",
		"desc": "Shared scouting data adds +8 to your scouting quality.",
		"setup_fee": 200000,
		"weight": 1.0,
	},
	"infrastructure": {
		"label": "Shared Infrastructure",
		"desc": "Shared training and analysis facilities add a 4% training boost per partner.",
		"setup_fee": 350000,
		"weight": 1.3,
	},
}

const MAX_ACTIVE := 3
const MIN_BOARD_CONFIDENCE := 35
const MAX_SEASONS := 3


static func ensure(career) -> Array:
	if career == null:
		return []
	var raw = career.get("partner_clubs")
	if not (raw is Array):
		raw = []
	var clean: Array = []
	var seen := {}
	for item in raw:
		if not (item is Dictionary):
			continue
		var cid: String = str(item.get("club_id", ""))
		if cid == "" or seen.has(cid):
			continue
		seen[cid] = true
		var entry: Dictionary = (item as Dictionary).duplicate(true)
		entry["kind"] = str(entry.get("kind", "youth"))
		entry["seasons"] = clampi(int(entry.get("seasons", 2)), 1, MAX_SEASONS)
		entry["expires_season"] = int(entry.get("expires_season", int(career.world.season) + entry["seasons"]))
		entry["weekly_income"] = maxi(0, int(entry.get("weekly_income", 0)))
		clean.append(entry)
	career.set("partner_clubs", clean)
	if not (career.get("partner_history") is Array):
		career.set("partner_history", [])
	return clean


static func _history_push(career, entry: Dictionary) -> void:
	if career == null:
		return
	var raw = career.get("partner_history")
	var history: Array = raw if raw is Array else []
	history.push_front(entry)
	if history.size() > 30:
		history.resize(30)
	career.set("partner_history", history)


static func is_active(career, club_id: String) -> bool:
	if career == null or club_id == "":
		return false
	var season: int = int(career.world.season) if career.world != null else 0
	for item in ensure(career):
		if str(item.get("club_id", "")) == club_id and (season == 0 or int(item.get("expires_season", 0)) >= season):
			return true
	return false


static func active_partners(career) -> Array:
	if career == null:
		return []
	var season: int = int(career.world.season) if career.world != null else 0
	var out: Array = []
	for item in ensure(career):
		if season == 0 or int(item.get("expires_season", 0)) >= season:
			out.append(item)
	return out


static func partner_of_kind(career, kind: String) -> Array:
	var out: Array = []
	for item in active_partners(career):
		if str(item.get("kind", "")) == kind:
			out.append(item)
	return out


static func seasons_left(career, item: Dictionary) -> int:
	if career == null or career.world == null:
		return maxi(0, int(item.get("seasons", 0)))
	return maxi(0, int(item.get("expires_season", 0)) - int(career.world.season) + 1)


static func setup_fee(career, club_id: String, kind: String) -> int:
	if not KINDS.has(kind):
		return 0
	var def: Dictionary = KINDS[kind]
	var club = career.world.clubs.get(club_id) if career != null and career.world != null else null
	var base: int = int(def.get("setup_fee", 200000))
	var rep_scale: float = 1.0
	if club != null:
		rep_scale = clampf(float(int(club.reputation)) / 55.0, 0.6, 2.2)
	var raw: float = float(base) * float(def.get("weight", 1.0)) * rep_scale
	return maxi(50000, int(round(raw / 50000.0)) * 50000)


static func weekly_commercial_income(career) -> int:
	var total := 0
	for item in partner_of_kind(career, "commercial"):
		total += maxi(0, int(item.get("weekly_income", 0)))
	return total


static func youth_multiplier(career) -> float:
	return 1.0 + 0.15 * float(partner_of_kind(career, "youth").size())


static func scouting_bonus(career) -> int:
	return 8 * partner_of_kind(career, "scouting").size()


static func shared_infrastructure_bonus(career) -> float:
	## Training boost from shared-infrastructure agreements (0.0 when none).
	return clampf(0.04 * float(partner_of_kind(career, "infrastructure").size()), 0.0, 0.12)


static func shared_infrastructure_multiplier(career) -> float:
	return 1.0 + shared_infrastructure_bonus(career)


static func relation_score(career, club_id: String) -> int:
	## Simple relationship score derived from active agreements and history.
	var score := 50
	if is_active(career, str(club_id)):
		score += 30
	if career != null and career.get("partner_history") is Array:
		for entry in career.get("partner_history", []):
			if entry is Dictionary and str(entry.get("club_id", "")) == str(club_id):
				var action: String = str(entry.get("action", ""))
				if action == "terminated" or action == "expired":
					score -= 15
				elif action == "signed" or action == "renewed":
					score += 5
				break
	return clampi(score, 0, 100)


static func loan_priority(career, parent_club_id: String) -> bool:
	if not is_active(career, parent_club_id):
		return false
	for item in active_partners(career):
		if str(item.get("club_id", "")) == parent_club_id:
			return str(item.get("kind", "")) == "loan" or str(item.get("kind", "")) == "youth"
	return false


static func candidates(world, career, limit: int = 5) -> Array:
	## Deterministic shortlist of clubs open to a partnership, drawn from the
	## world around the manager's club level without scanning every player.
	if world == null or career == null or career.current_club() == null:
		return []
	var user_club = career.current_club()
	var user_id: String = str(user_club.id)
	var user_rep: int = int(user_club.reputation)
	var active := {}
	for item in active_partners(career):
		active[str(item.get("club_id", ""))] = true
	var pool: Array = []
	var order: Array = world.league_order if world.league_order is Array else []
	var start_idx := 0
	for i in range(order.size()):
		if str(order[i]) == str(user_club.league_id):
			start_idx = i
			break
	# Prefer clubs from neighbouring leagues/countries with a similar level.
	var scanned := 0
	for step in range(order.size()):
		var lid: String = str(order[(start_idx + step) % order.size()])
		var lg = world.leagues.get(lid)
		if lg == null:
			continue
		for cid in lg.club_ids:
			scanned += 1
			var cid_str: String = str(cid)
			if cid_str == user_id or active.has(cid_str) or not world.clubs.has(cid_str):
				continue
			var club = world.clubs[cid_str]
			if int(club.reputation) < 25:
				continue
			var diff: int = absi(int(club.reputation) - user_rep)
			if diff <= 22:
				pool.append({"club": club, "diff": diff})
			if pool.size() >= maxi(limit * 3, 12) or scanned >= 220:
				break
		if pool.size() >= maxi(limit * 3, 12) or scanned >= 220:
			break
	pool.sort_custom(func(a, b):
		if int(a["diff"]) != int(b["diff"]):
			return int(a["diff"]) < int(b["diff"])
		return str(a["club"].id) < str(b["club"].id))
	var out: Array = []
	for entry in pool:
		if out.size() >= limit:
			break
		var club = entry["club"]
		var fees := {}
		for kind in KINDS.keys():
			fees[str(kind)] = setup_fee(career, str(club.id), str(kind))
		out.append({
			"club_id": str(club.id),
			"club_name": str(club.name),
			"league_id": str(club.league_id),
			"reputation": int(club.reputation),
			"stadium_capacity": int(club.stadium_capacity),
			"fees": fees,
		})
	return out


static func propose(career, club_id: String, kind: String, seasons: int = 2) -> Dictionary:
	if career == null or career.world == null:
		return {"ok": false, "reason": "No active career."}
	if not KINDS.has(kind):
		return {"ok": false, "reason": "Unknown partnership type."}
	var world = career.world
	var user_club = career.current_club()
	if user_club == null:
		return {"ok": false, "reason": "No active club."}
	club_id = str(club_id)
	if club_id == str(user_club.id):
		return {"ok": false, "reason": "You cannot partner with your own club."}
	var partner = world.clubs.get(club_id)
	if partner == null:
		return {"ok": false, "reason": "Club not found."}
	var agreements: Array = ensure(career)
	if is_active(career, club_id):
		return {"ok": false, "reason": "There is already an active agreement with %s." % str(partner.name)}
	if agreements.size() >= MAX_ACTIVE:
		return {"ok": false, "reason": "Partner club limit reached (%d active agreements)." % MAX_ACTIVE}
	seasons = clampi(int(seasons), 1, MAX_SEASONS)
	if int(user_club.board_confidence) < MIN_BOARD_CONFIDENCE:
		return {"ok": false, "reason": "The board needs at least %d%% confidence to approve a partnership." % MIN_BOARD_CONFIDENCE}
	var fee: int = setup_fee(career, club_id, kind)
	if int(user_club.budget) < fee:
		return {"ok": false, "reason": "Not enough transfer budget (need %s more)." % _short_money(fee - int(user_club.budget))}
	var def: Dictionary = KINDS[kind]
	var weekly_income := 0
	if kind == "commercial":
		weekly_income = maxi(1000, int(round(float(int(partner.reputation) * int(partner.reputation)) * 6.0 / 1000.0)) * 1000)
	user_club.budget = int(user_club.budget) - fee
	var entry := {
		"club_id": club_id,
		"club_name": str(partner.name),
		"kind": kind,
		"kind_label": str(def["label"]),
		"since_season": int(world.season),
		"seasons": seasons,
		"expires_season": int(world.season) + seasons - 1,
		"setup_fee": fee,
		"weekly_income": weekly_income,
		"status": "active",
	}
	agreements.append(entry)
	career.set("partner_clubs", agreements)
	_history_push(career, {"date": str(career.date_string()), "action": "signed", "club_id": club_id, "club_name": str(partner.name), "kind": kind, "fee": fee, "seasons": seasons})
	var text := "Partner club: %s signed a %s with %s for %d season(s)." % [str(user_club.name), str(def["label"]).to_lower(), str(partner.name), seasons]
	career.add_news(text)
	return {"ok": true, "partner": entry, "fee": fee, "text": text, "reason": ""}


static func renew(career, club_id: String, seasons: int = 2) -> Dictionary:
	if career == null or career.world == null:
		return {"ok": false, "reason": "No active career."}
	var agreements: Array = ensure(career)
	for item in agreements:
		if str(item.get("club_id", "")) != str(club_id):
			continue
		var kind: String = str(item.get("kind", "youth"))
		var user_club = career.current_club()
		if user_club == null:
			return {"ok": false, "reason": "No active club."}
		var extra: int = clampi(int(seasons), 1, MAX_SEASONS)
		var fee: int = setup_fee(career, str(club_id), kind)
		if int(user_club.budget) < fee:
			return {"ok": false, "reason": "Not enough transfer budget (need %s more)." % _short_money(fee - int(user_club.budget))}
		user_club.budget = int(user_club.budget) - fee
		var base_season: int = maxi(int(career.world.season), int(item.get("expires_season", int(career.world.season))) + 1)
		item["expires_season"] = base_season + extra - 1
		item["seasons"] = int(item.get("seasons", 1)) + extra
		_history_push(career, {"date": str(career.date_string()), "action": "renewed", "club_id": str(club_id), "club_name": str(item.get("club_name", "")), "kind": kind, "fee": fee, "seasons": extra})
		career.add_news("Partner club: renewed the agreement with %s for %d more season(s)." % [str(item.get("club_name", "")), extra])
		return {"ok": true, "partner": item, "fee": fee, "reason": ""}
	return {"ok": false, "reason": "No partnership found with that club."}


static func terminate(career, club_id: String) -> Dictionary:
	if career == null:
		return {"ok": false, "reason": "No active career."}
	var agreements: Array = ensure(career)
	var found := -1
	for i in range(agreements.size()):
		if str(agreements[i].get("club_id", "")) == str(club_id):
			found = i
			break
	if found < 0:
		return {"ok": false, "reason": "No partnership found with that club."}
	var removed: Dictionary = agreements[found]
	agreements.remove_at(found)
	career.set("partner_clubs", agreements)
	var user_club = career.current_club()
	if user_club != null:
		user_club.board_confidence = maxi(0, int(user_club.board_confidence) - 1)
	_history_push(career, {"date": str(career.date_string()), "action": "terminated", "club_id": str(club_id), "club_name": str(removed.get("club_name", "")), "kind": str(removed.get("kind", ""))})
	var text := "Partner club: agreement with %s was terminated." % str(removed.get("club_name", ""))
	career.add_news(text)
	return {"ok": true, "text": text, "reason": ""}


static func on_season_rollover(world, career) -> Array:
	var lines: Array = []
	if career == null or world == null:
		return lines
	var agreements: Array = ensure(career)
	var current_season: int = int(world.season)
	var kept: Array = []
	for item in agreements:
		if int(item.get("expires_season", current_season)) < current_season:
			var text := "Partner club: agreement with %s has expired." % str(item.get("club_name", ""))
			lines.append(text)
			_history_push(career, {"date": str(career.date_string()), "action": "expired", "club_id": str(item.get("club_id", "")), "club_name": str(item.get("club_name", "")), "kind": str(item.get("kind", ""))})
		else:
			kept.append(item)
	career.set("partner_clubs", kept)
	return lines


static func _short_money(v: int) -> String:
	var a: int = absi(v)
	if a >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if a >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v
