extends RefCounted
## Club management: chairman and board members, technical director market
## (shortlist, interview, appointment, dismissal), board transfer approval /
## veto, board sale instructions, season reviews and dismissal on failure.
## State lives on `career.club_management` with safe defaults for older saves.

const ManagerCareer = preload("res://scripts/core/manager_career.gd")
const Transfers = preload("res://scripts/core/transfers.gd")

const BOARD_ROLES := ["Chief Executive", "Finance Director", "Commercial Director", "Supporter Representative"]
const TD_STYLES := ["Youth developer", "Transfer market", "Data-led", "Man manager", "Tactical"]
const TD_FORMATIONS := ["4-3-3", "4-2-3-1", "3-5-2", "4-4-2"]
const FIRST_NAMES := ["Mehmet", "Ayşe", "John", "Elif", "Carlos", "Sofia", "Emre", "Lena", "Marco", "Hannah", "Omar", "Yuki"]
const LAST_NAMES := ["Yılmaz", "Demir", "Smith", "Kaya", "García", "Rossi", "Şahin", "Müller", "Bianchi", "Weiss", "Haddad", "Tanaka"]

const MIN_BOARD_CONFIDENCE := 30
const TD_INTERVIEW_COST := 5000
const APPROVAL_CONFIDENCE := 45
const VETO_FEE_RATIO := 0.35
const DISMISS_CONFIDENCE := 5
const MAX_TD_SEASONS := 3


static func _stable_hash(text: String) -> int:
	var h: int = 2166136261
	for i in range(text.length()):
		h = int((h ^ text.unicode_at(i)) & 0xffffffff)
		h = int((h * 16777619) & 0xffffffff)
	return h


static func _season(career) -> int:
	if career == null:
		return 0
	if career.get("world") != null:
		return int(career.world.season)
	return int(career.get("date_year"))


static func ensure(career) -> Dictionary:
	if career == null:
		return {}
	var raw = career.get("club_management")
	var state: Dictionary = (raw as Dictionary).duplicate(true) if raw is Dictionary else {}
	if not (state.get("board_members") is Array):
		state["board_members"] = []
	if not (state.get("chairman") is Dictionary):
		state["chairman"] = {}
	if not (state.get("td") is Dictionary):
		state["td"] = {}
	if not (state.get("td_candidates") is Array):
		state["td_candidates"] = []
	if not (state.get("td_interviews") is Dictionary):
		state["td_interviews"] = {}
	if not (state.get("sale_instructions") is Dictionary):
		state["sale_instructions"] = {}
	if not (state.get("approval_log") is Array):
		state["approval_log"] = []
	if not (state.get("history") is Array):
		state["history"] = []
	if not (state.get("season_reviews") is Array):
		state["season_reviews"] = []
	state["td_candidate_season"] = int(state.get("td_candidate_season", -1))
	state["chairman_changes"] = maxi(0, int(state.get("chairman_changes", 0)))
	state["last_review_season"] = int(state.get("last_review_season", -1))
	var club_id: String = _club_id(career)
	if state["chairman"].is_empty():
		state["chairman"] = _make_chairman(career, club_id, 0)
	if state["board_members"].is_empty():
		state["board_members"] = _make_board_members(career, club_id, 0)
	career.set("club_management", state)
	return state


static func _club_id(career) -> String:
	if career == null:
		return ""
	var cid = career.get("club_id")
	if cid != null and str(cid) != "":
		return str(cid)
	if career.has_method("current_club"):
		var club = career.current_club()
		if club != null:
			return str(club.id)
	return "club"


static func _make_chairman(career, club_id: String, generation: int) -> Dictionary:
	var h: int = _stable_hash("%s|chairman|%d|%d" % [club_id, _season(career), generation])
	var name: String = "%s %s" % [FIRST_NAMES[h % FIRST_NAMES.size()], LAST_NAMES[(h / 7) % LAST_NAMES.size()]]
	return {
		"name": name,
		"since_season": _season(career),
		"generation": generation,
		"patience": 40 + (h / 13) % 50,
	}


static func _make_board_members(career, club_id: String, generation: int) -> Array:
	var out: Array = []
	for i in range(BOARD_ROLES.size()):
		var h: int = _stable_hash("%s|board|%d|%d|%d" % [club_id, i, generation, _season(career)])
		out.append({
			"role": str(BOARD_ROLES[i]),
			"name": "%s %s" % [FIRST_NAMES[(h + i) % FIRST_NAMES.size()], LAST_NAMES[(h / 5 + i) % LAST_NAMES.size()]],
			"influence": 2 + (h % 4),
			"support": 30 + (h / 11) % 60,
		})
	return out


static func chairman(career) -> Dictionary:
	var state := ensure(career)
	var ch: Dictionary = state.get("chairman", {})
	if ch.is_empty():
		return {}
	var copy: Dictionary = ch.duplicate(true)
	var club = career.current_club() if career != null and career.has_method("current_club") else null
	if club != null:
		copy["mood"] = clampi(int(round((float(int(club.board_confidence)) + float(int(club.fan_confidence))) / 2.0)), 0, 100)
	else:
		copy["mood"] = int(ch.get("patience", 50))
	return copy


static func board_members(career) -> Array:
	return ensure(career).get("board_members", [])


static func td(career) -> Dictionary:
	var raw = ensure(career).get("td", {})
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}


static func has_td(career) -> bool:
	return not td(career).is_empty()


static func td_weekly_wage(career) -> int:
	var cur: Dictionary = td(career)
	if cur.is_empty():
		return 0
	return maxi(0, int(cur.get("wage", 0)))


static func td_bonus(career, area: String) -> float:
	## Small deterministic bonus from the technical director's rating and style.
	## Returns 0.0 when no TD is appointed so baseline systems are unchanged.
	var cur: Dictionary = td(career)
	if cur.is_empty():
		return 0.0
	var rating: int = clampi(int(cur.get("rating", 50)), 1, 99)
	var base: float = maxf(0.0, float(rating - 50)) * 0.0015
	var style: String = str(cur.get("style", ""))
	var matches := false
	match area:
		"youth", "scouting":
			matches = style == "Youth developer" or style == "Data-led"
		"transfer":
			matches = style == "Transfer market" or style == "Data-led"
		"training":
			matches = style == "Tactical" or style == "Man manager"
	if matches:
		base *= 2.0
	return clampf(base, 0.0, 0.12)


static func td_candidates(world, career, limit: int = 5, force_refresh: bool = false) -> Array:
	## Deterministic technical-director shortlist for the current season.
	if world == null or career == null:
		return []
	var state := ensure(career)
	var season: int = int(world.season)
	if not force_refresh and int(state.get("td_candidate_season", -1)) == season and not state["td_candidates"].is_empty():
		return (state["td_candidates"] as Array).slice(0, maxi(1, int(limit)))
	var club = career.current_club() if career.has_method("current_club") else null
	var rep: int = int(club.reputation) if club != null else 50
	var club_id: String = str(club.id) if club != null else _club_id(career)
	var pool: Array = []
	var used_ids := {}
	var count: int = maxi(6, int(limit))
	for i in range(count):
		var h: int = _stable_hash("%d|%s|%d|td|%d" % [int(world.seed_value), club_id, season, i])
		var cid: int = 1000 + (h % 9000)
		while used_ids.has(cid):
			cid += 1
		used_ids[cid] = true
		var rating: int = clampi(46 + int(rep / 3) + (h / 17) % 26, 40, 92)
		var style: String = str(TD_STYLES[(h / 23) % TD_STYLES.size()])
		var form: String = str(TD_FORMATIONS[(h / 31) % TD_FORMATIONS.size()])
		pool.append({
			"id": "TD%d" % cid,
			"name": "%s %s" % [FIRST_NAMES[(h / 3) % FIRST_NAMES.size()], LAST_NAMES[(h / 11) % LAST_NAMES.size()]],
			"age": 38 + (h / 29) % 23,
			"rating": rating,
			"style": style,
			"preferred_formation": form,
			"wage": maxi(1500, int(round(float(rating * 120 + 1500) / 500.0)) * 500),
			"signing_fee": maxi(100000, int(round(float(rating * 4000 + 100000) / 50000.0)) * 50000),
			"seasons": 2 + (h / 37) % 2,
		})
	pool.sort_custom(func(a, b):
		if int(a["rating"]) != int(b["rating"]):
			return int(a["rating"]) > int(b["rating"])
		return str(a["id"]) < str(b["id"]))
	state["td_candidates"] = pool
	state["td_candidate_season"] = season
	career.set("club_management", state)
	return pool.slice(0, maxi(1, int(limit)))


static func _find_candidate(world, career, candidate_id: String) -> Dictionary:
	for c in td_candidates(world, career, 20):
		if c is Dictionary and str(c.get("id", "")) == str(candidate_id):
			return c
	return {}


static func interview_td(world, career, candidate_id: String) -> Dictionary:
	## Interviews a shortlisted candidate; stores a deterministic report.
	if world == null or career == null:
		return {"ok": false, "reason": "No active career."}
	var candidate: Dictionary = _find_candidate(world, career, candidate_id)
	if candidate.is_empty():
		return {"ok": false, "reason": "Candidate is not on the shortlist."}
	var state := ensure(career)
	if state["td_interviews"].has(str(candidate_id)):
		var existing: Dictionary = state["td_interviews"][candidate_id]
		return {"ok": true, "score": int(existing.get("score", 0)), "report": str(existing.get("report", "")), "candidate": candidate, "cost": 0, "reason": "Already interviewed."}
	var club = career.current_club()
	if club != null and int(club.budget) < TD_INTERVIEW_COST:
		return {"ok": false, "reason": "Not enough budget for the interview (€%d)." % (TD_INTERVIEW_COST - int(club.budget))}
	if club != null:
		club.budget = int(club.budget) - TD_INTERVIEW_COST
	var h: int = _stable_hash("%s|%s|%d" % [str(candidate_id), str(career.club_id), int(career.manager_reputation)])
	var score: int = clampi(int(candidate["rating"]) + int(career.manager_reputation) / 4 + (h % 17) - 8, 20, 99)
	var style: String = str(candidate.get("style", ""))
	var report := "%s (%s, %d) presented a clear %s plan with a preferred %s shape. Interview score: %d/100." % [
		str(candidate.get("name", "")), style, int(candidate.get("age", 0)),
		"youth-to-first-team" if style == "Youth developer" else "recruitment",
		str(candidate.get("preferred_formation", "4-3-3")), score]
	state["td_interviews"][str(candidate_id)] = {
		"score": score, "report": report, "date": str(career.date_string()),
	}
	career.set("club_management", state)
	return {"ok": true, "score": score, "report": report, "candidate": candidate, "cost": TD_INTERVIEW_COST, "reason": ""}


static func appoint_td(world, career, candidate_id: String) -> Dictionary:
	## Appoints an interviewed technical director on a contract.
	if world == null or career == null or career.world == null:
		return {"ok": false, "reason": "No active career."}
	var state := ensure(career)
	if not state["td"].is_empty():
		return {"ok": false, "reason": "You already have a technical director. Dismiss them first."}
	var candidate: Dictionary = _find_candidate(world, career, candidate_id)
	if candidate.is_empty():
		return {"ok": false, "reason": "Candidate is not on the shortlist."}
	if not state["td_interviews"].has(str(candidate_id)):
		return {"ok": false, "reason": "You must interview the candidate before appointing them."}
	var club = career.current_club()
	if club == null:
		return {"ok": false, "reason": "No active club."}
	if int(club.board_confidence) < MIN_BOARD_CONFIDENCE:
		return {"ok": false, "reason": "The board needs at least %d%% confidence to approve a technical director." % MIN_BOARD_CONFIDENCE}
	var fee: int = maxi(0, int(candidate.get("signing_fee", 0)))
	if int(club.budget) < fee:
		return {"ok": false, "reason": "Not enough transfer budget (need €%d more)." % (fee - int(club.budget))}
	if fee > 0:
		club.budget = int(club.budget) - fee
	var season: int = int(world.season)
	var seasons: int = clampi(int(candidate.get("seasons", 2)), 1, MAX_TD_SEASONS)
	var t: Dictionary = candidate.duplicate(true)
	t["start_season"] = season
	t["expires_season"] = season + seasons - 1
	t["status"] = "active"
	t["interview_score"] = int(state["td_interviews"][str(candidate_id)].get("score", 0))
	state["td"] = t
	_push_history(career, state, {
		"date": str(career.date_string()), "event": "td_appointed",
		"name": str(t.get("name", "")), "fee": fee, "seasons": seasons,
	})
	career.set("club_management", state)
	var text := "Club management: %s appointed as technical director on a %d-season deal (€%d)." % [
		str(t.get("name", "")), seasons, fee]
	career.add_news(text)
	return {"ok": true, "td": t, "cost": fee, "text": text, "reason": ""}


static func dismiss_td(career, reason: String = "") -> Dictionary:
	if career == null:
		return {"ok": false, "reason": "No active career."}
	var state := ensure(career)
	var t = state.get("td", {})
	if not (t is Dictionary) or t.is_empty():
		return {"ok": false, "reason": "No technical director is employed."}
	var club = career.current_club() if career.has_method("current_club") else null
	var season: int = _season(career)
	var remaining: int = maxi(1, int(t.get("expires_season", season)) - season + 1)
	var compensation: int = maxi(0, int(t.get("wage", 0)) * remaining * 4)
	if club != null:
		compensation = mini(compensation, maxi(0, int(club.budget)))
		club.budget = int(club.budget) - compensation
		club.board_confidence = maxi(0, int(club.board_confidence) - 1)
	var name: String = str(t.get("name", "Technical director"))
	state["td"] = {}
	_push_history(career, state, {
		"date": str(career.date_string()), "event": "td_dismissed",
		"name": name, "compensation": compensation, "reason": str(reason),
	})
	career.set("club_management", state)
	var text := "Club management: %s left the technical director role (compensation €%d)." % [name, compensation]
	career.add_news(text)
	return {"ok": true, "compensation": compensation, "text": text, "reason": ""}


static func can_approve_transfer(career, fee: int, wage: int = 0) -> Dictionary:
	## Board approval check for an incoming transfer. Modest deals pass;
	## expensive deals are vetoed when board confidence is weak.
	if career == null:
		return {"ok": false, "reason": "No active career."}
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return {"ok": false, "reason": "No active club."}
	if ManagerCareer.status(career) == "unemployed":
		return {"ok": false, "reason": "The board does not approve transfers while you are unemployed."}
	var f: int = maxi(0, int(fee))
	if int(club.budget) < f:
		return {"ok": false, "reason": "Not enough transfer budget (need €%d more)." % (f - int(club.budget))}
	var conf: int = clampi(int(club.board_confidence), 0, 100)
	if conf < APPROVAL_CONFIDENCE and f > int(float(int(club.budget)) * VETO_FEE_RATIO):
		return {
			"ok": false, "vetoed": true,
			"reason": "The board vetoed the deal: confidence is %d%% and the fee is %s." % [conf, _money(f)],
		}
	if wage > 0 and int(club.wage_budget) <= 0:
		return {"ok": false, "vetoed": true, "reason": "The board vetoed the deal: no wage budget is available."}
	return {"ok": true, "vetoed": false, "reason": "", "fee": f, "confidence": conf}


static func approve_transfer(career, player_id: String, fee: int, wage: int = 0) -> Dictionary:
	var check: Dictionary = can_approve_transfer(career, fee, wage)
	var state := ensure(career)
	var entry := {
		"date": str(career.date_string()) if career != null else "",
		"player_id": str(player_id), "fee": int(fee), "wage": int(wage),
		"approved": bool(check.get("ok", false)), "reason": str(check.get("reason", "")),
	}
	state["approval_log"].push_front(entry)
	if state["approval_log"].size() > 25:
		state["approval_log"].resize(25)
	career.set("club_management", state)
	if bool(check.get("vetoed", false)):
		_push_history(career, state, {
			"date": str(career.date_string()), "event": "transfer_veto",
			"player_id": str(player_id), "fee": int(fee), "reason": str(check.get("reason", "")),
		})
		career.set("club_management", state)
		career.add_news("Boardroom: vetoed the transfer of %s (%s)." % [str(player_id), str(check.get("reason", ""))])
	return check


static func set_sale_instruction(career, player_id: String, min_price: int) -> Dictionary:
	## Board instructs the manager to sell a player for at least `min_price`.
	if career == null or career.world == null:
		return {"ok": false, "reason": "No active career."}
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return {"ok": false, "reason": "No active club."}
	var p = career.world.players.get(str(player_id))
	if p == null or str(p.club_id) != str(club.id):
		return {"ok": false, "reason": "Player is not in your squad."}
	var price: int = int(min_price)
	if price <= 0:
		return {"ok": false, "reason": "Sale instruction price must be positive."}
	var state := ensure(career)
	state["sale_instructions"][str(player_id)] = {
		"player_id": str(player_id), "player_name": p.full_name(),
		"min_price": price, "set": str(career.date_string()),
	}
	var fee: int = Transfers.sell_fee(p)
	if not int(p.transfer_listed):
		p.transfer_listed = true
		p.transfer_listed_price = maxi(price, fee)
	else:
		p.transfer_listed_price = maxi(price, int(p.transfer_listed_price))
	_push_history(career, state, {
		"date": str(career.date_string()), "event": "sale_instruction",
		"player_id": str(player_id), "min_price": price,
	})
	career.set("club_management", state)
	return {"ok": true, "instruction": state["sale_instructions"][str(player_id)], "reason": ""}


static func clear_sale_instruction(career, player_id: String) -> Dictionary:
	if career == null:
		return {"ok": false, "reason": "No active career."}
	var state := ensure(career)
	if not state["sale_instructions"].has(str(player_id)):
		return {"ok": false, "reason": "No sale instruction for that player."}
	state["sale_instructions"].erase(str(player_id))
	if career.world != null:
		var p = career.world.players.get(str(player_id))
		if p != null and int(p.transfer_listed):
			p.transfer_listed = false
			p.transfer_listed_price = 0
	_push_history(career, state, {
		"date": str(career.date_string()), "event": "sale_instruction_cleared",
		"player_id": str(player_id),
	})
	career.set("club_management", state)
	return {"ok": true, "reason": ""}


static func sale_instructions(career) -> Array:
	var state := ensure(career)
	var out: Array = []
	for pid in state["sale_instructions"].keys():
		var entry = state["sale_instructions"][pid]
		if entry is Dictionary:
			out.append(entry.duplicate(true))
	return out


static func season_review(world, career, review: Dictionary, user_pos: int = 0) -> Dictionary:
	## End-of-season board review. Can dismiss the manager on failure at very
	## low confidence; otherwise records the review and refreshes candidates.
	if world == null or career == null:
		return {"reviewed": false, "dismissed": false, "lines": []}
	var state := ensure(career)
	var season: int = int(world.season)
	if int(state.get("last_review_season", -1)) == season:
		return {"reviewed": false, "dismissed": false, "lines": []}
	var club = career.current_club()
	var lines: Array = []
	var dismissed := false
	var confidence: int = int(club.board_confidence) if club != null else 0
	var met: bool = bool(review.get("met", false))
	if club != null and ManagerCareer.status(career) == "employed":
		if confidence <= DISMISS_CONFIDENCE and (not met or confidence <= 2):
			var result: Dictionary = ManagerCareer.dismiss(career, "The board dismissed you after a failed season review (confidence %d%%)." % confidence)
			dismissed = bool(result.get("ok", false))
			if dismissed:
				var text: String = str(result.get("text", "The board dismissed you."))
				lines.append(text)
				career.add_news(text)
		elif not met:
			club.board_confidence = maxi(0, int(club.board_confidence) - 2)
			lines.append("Boardroom: season review filed — objective missed. Board confidence is now %d%%." % int(club.board_confidence))
	var rec := {
		"season": season, "position": int(user_pos), "objective_met": met,
		"confidence": confidence, "dismissed": dismissed, "date": str(career.date_string()),
	}
	state["season_reviews"].push_front(rec)
	if state["season_reviews"].size() > 20:
		state["season_reviews"].resize(20)
	state["last_review_season"] = season
	state["td_candidate_season"] = -1
	state["td_candidates"] = []
	state["td_interviews"] = {}
	career.set("club_management", state)
	return {"reviewed": true, "dismissed": dismissed, "lines": lines, "record": rec}


static func maybe_chairman_change(world, career, season: int = -1) -> Array:
	## Deterministic chairman/board refresh: triggered by a confidence crisis
	## or a stable per-season election roll. Returns news lines when changed.
	var lines: Array = []
	if world == null or career == null:
		return lines
	var state := ensure(career)
	var club = career.current_club()
	if club == null:
		return lines
	var s: int = int(world.season) if int(season) < 0 else int(season)
	var club_id: String = str(club.id)
	var crisis: bool = int(club.board_confidence) < 20
	var election: bool = (_stable_hash("%s|%d|chairman" % [club_id, s]) % 17) == 0
	if not crisis and not election:
		return lines
	var gen: int = int(state.get("chairman_changes", 0)) + 1
	var old_name: String = str(state.get("chairman", {}).get("name", ""))
	state["chairman_changes"] = gen
	state["chairman"] = _make_chairman(career, club_id, gen)
	state["chairman"]["since_season"] = s
	state["board_members"] = _make_board_members(career, club_id, gen)
	_push_history(career, state, {
		"date": str(career.date_string()), "event": "chairman_change",
		"old": old_name, "new": str(state["chairman"].get("name", "")),
		"season": s, "reason": "crisis" if crisis else "election",
	})
	career.set("club_management", state)
	var text := "Club management: %s has taken over as chairman%s." % [str(state["chairman"].get("name", "")), " after a board crisis" if crisis else " following the board elections"]
	lines.append(text)
	career.add_news(text)
	return lines


static func on_season_rollover(world, career, review: Dictionary, user_pos: int = 0) -> Array:
	## Rollover hook: board review/dismissal and possible chairman change.
	var lines: Array = []
	if world == null or career == null:
		return lines
	if review is Dictionary and not review.is_empty():
		var rev: Dictionary = season_review(world, career, review, user_pos)
		for line in rev.get("lines", []):
			lines.append(str(line))
	lines.append_array(maybe_chairman_change(world, career))
	return lines


static func _push_history(career, state: Dictionary, entry: Dictionary) -> void:
	state["history"].push_front(entry)
	if state["history"].size() > 40:
		state["history"].resize(40)
	career.set("club_management", state)


static func _money(v: int) -> String:
	var a: int = absi(v)
	if a >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if a >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v
