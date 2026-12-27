extends RefCounted
## Individual player conversations: praise, encouragement, warnings, playing
## time promises and clearing the air over transfer requests. Effects are
## deterministic from the player's current state and personality, and the
## player remembers the talks (stored on the career so they persist in saves).

const PROMISE_ROUNDS := 4
const PROMISE_MIN_APPS := 3
const TALK_HISTORY_MAX := 6


static func relation(career, player_id: String) -> int:
	if career == null or not (career.player_relations is Dictionary):
		return 50
	return clampi(int(career.player_relations.get(player_id, 50)), 0, 100)


static func in_squad(career, player_id: String) -> bool:
	if career == null or career.world == null:
		return false
	var club = career.current_club()
	if club == null:
		return false
	return club.player_ids.has(player_id) and career.world.players.has(player_id)


static func active_promise(career, player_id: String) -> Dictionary:
	if career == null or not (career.player_promises is Dictionary):
		return {}
	var pr = career.player_promises.get(player_id)
	if pr == null or not (pr is Dictionary):
		return {}
	return pr


static func can_talk(career, player_id: String) -> Dictionary:
	if not in_squad(career, player_id):
		return {"ok": false, "reason": "That player is not in your squad."}
	var hist_raw = career.player_talks.get(player_id, []) if (career != null and career.player_talks is Dictionary) else []
	var hist: Array = hist_raw if hist_raw is Array else []
	var league = career.current_league() if career != null and career.has_method("current_league") else null
	var round_idx: int = int(league.round_index) if league != null else -1
	var season: int = int(career.world.season) if (career != null and career.world != null) else -1
	if not hist.is_empty() and hist[0] is Dictionary:
		var last: Dictionary = hist[0]
		# Compare season+round when available; otherwise fall back to date.
		var same_week := int(last.get("season", -2)) == season and int(last.get("round", -2)) == round_idx
		if same_week and season != -1:
			return {"ok": false, "reason": "You already spoke with this player this week. Give it some time."}
		if season == -1 and str(last.get("date", "")) == str(career.date_string()) and str(last.get("date", "")) != "":
			return {"ok": false, "reason": "You already spoke with this player today. Give it some time."}
	return {"ok": true, "reason": ""}


static func options(career, player_id: String) -> Array:
	var out: Array = []
	if not in_squad(career, player_id):
		return out
	var p = career.world.players.get(player_id)
	var morale: int = int(p.morale) if p != null else 50
	var form: int = int(p.form) if p != null else 50
	out.append({
		"kind": "praise",
		"label": "Praise his recent performances",
		"hint": "Lifts morale and form when performances justify it; rings hollow if he has struggled." if (morale < 55 or form < 55) else "Reinforces confidence and keeps a performing player motivated.",
	})
	out.append({
		"kind": "encourage",
		"label": "Encourage him",
		"hint": "Best for a player low on morale or confidence." if morale < 65 else "A small morale boost; most useful when a player is doubtful.",
	})
	out.append({
		"kind": "warn",
		"label": "Demand more from him",
		"hint": "Can sharpen focus and form; unprofessional players may react badly.",
	})
	if active_promise(career, player_id).is_empty():
		out.append({
			"kind": "playing_time",
			"label": "Promise more playing time",
			"hint": "Raises morale now, but he will expect at least %d appearances in the next %d rounds." % [PROMISE_MIN_APPS, PROMISE_ROUNDS],
		})
	var transfer_requests: Dictionary = career.transfer_requests if (career != null and career.transfer_requests is Dictionary) else {}
	if transfer_requests.has(player_id):
		out.append({
			"kind": "resolve_request",
			"label": "Clear the air over his transfer request",
			"hint": "Trust, loyalty or improved morale may convince him to stay. A poor relationship makes this harder.",
		})
	return out


static func talk(career, player_id: String, kind: String) -> Dictionary:
	var can: Dictionary = can_talk(career, player_id)
	if not can["ok"]:
		return {"ok": false, "reason": str(can.get("reason", "You cannot talk to this player right now."))}
	if career == null or career.world == null or not career.world.players.has(player_id):
		return {"ok": false, "reason": "Player not found."}
	var p = career.world.players[player_id]
	var valid := false
	for opt in options(career, player_id):
		if str(opt.get("kind", "")) == kind:
			valid = true
			break
	if not valid:
		return {"ok": false, "reason": "That conversation is not available right now."}
	var league = career.current_league() if career.has_method("current_league") else null
	var cur_round: int = int(league.round_index) if league != null else 0
	var season: int = int(career.world.season) if career.world != null else 0
	var rel: int = relation(career, player_id)
	var morale: int = clampi(int(p.morale), 0, 100)
	var form: int = clampi(int(p.form), 0, 100)
	var personality: Dictionary = p.personality if p.personality is Dictionary else {}
	var prof: int = clampi(int(personality.get("professionalism", 50)), 0, 100)
	var loyalty: int = clampi(int(personality.get("loyalty", 50)), 0, 100)
	var dm := 0
	var df := 0
	var dr := 0
	var outcome := ""
	var withdrew := false
	match kind:
		"praise":
			if morale >= 60 or form >= 62:
				dm = 4
				df = 2
				dr = 3
				outcome = "He appreciates the recognition and looks sharper in training."
			else:
				dm = -2
				dr = -2
				outcome = "The praise feels undeserved after recent performances, and he is not convinced."
		"encourage":
			if morale < 65:
				dm = 6
				dr = 4
				outcome = "The support lifts his spirits and restores some confidence."
			else:
				dm = 2
				dr = 2
				outcome = "He appreciates the backing and feels trusted."
		"warn":
			if prof >= 60:
				df = 5
				dm = -1
				dr = -1 if rel < 35 else -2
				outcome = "He takes the criticism professionally and responds with focus on the training pitch."
			else:
				dm = -5
				df = -1
				dr = -4
				outcome = "He reacts badly to the criticism and the atmosphere turns tense."
		"playing_time":
			if not (career.player_promises is Dictionary):
				career.player_promises = {}
			var season_stats: Dictionary = p.season_stats if p.season_stats is Dictionary else {}
			career.player_promises[player_id] = {
				"round": cur_round,
				"due_round": cur_round + PROMISE_ROUNDS,
				"needed": PROMISE_MIN_APPS,
				"kept": 0,
				"last_apps": maxi(0, int(season_stats.get("apps", 0))),
			}
			dm = 5 + (2 if loyalty >= 65 else 0)
			dr = 3
			outcome = "You promise him a bigger role: at least %d appearances in the next %d rounds. He will expect you to follow through." % [PROMISE_MIN_APPS, PROMISE_ROUNDS]
		"resolve_request":
			# Convincing him to stay is easier with trust, loyalty, or decent morale.
			if (rel >= 55 and morale >= 35) or loyalty >= 72 or (morale >= 55 and rel >= 40):
				if not (career.transfer_requests is Dictionary):
					career.transfer_requests = {}
				career.transfer_requests.erase(player_id)
				dm = 6
				dr = 4
				outcome = "After an honest conversation, he withdraws his transfer request and commits to the club."
				withdrew = true
			else:
				dm = 1
				dr = 1
				outcome = "He listens respectfully, but he is still not convinced and wants to leave."
		_:
			return {"ok": false, "reason": "That conversation is not available right now."}
	var new_rel: int = clampi(rel + dr, 0, 100)
	if not (career.player_relations is Dictionary):
		career.player_relations = {}
	career.player_relations[player_id] = new_rel
	p.morale = clampi(morale + dm, 0, 100)
	p.form = clampi(form + df, 0, 100)
	if not (career.player_talks is Dictionary):
		career.player_talks = {}
	var hist_raw = career.player_talks.get(player_id, [])
	var hist: Array = hist_raw if hist_raw is Array else []
	hist.push_front({
		"season": season, "round": cur_round, "date": career.date_string(), "kind": kind,
		"outcome": outcome, "effects": {"morale": dm, "form": df, "relation": dr},
	})
	if hist.size() > TALK_HISTORY_MAX:
		hist.resize(TALK_HISTORY_MAX)
	career.player_talks[player_id] = hist
	if withdrew:
		career.add_news("Squad: %s withdraws his transfer request after talks with %s." % [p.short_name(), career.manager_name])
	elif kind == "playing_time":
		career.add_news("Squad: %s was promised more playing time over the next %d rounds." % [p.short_name(), PROMISE_ROUNDS])
	return {
		"ok": true, "kind": kind, "outcome": outcome,
		"effects": {"morale": dm, "form": df, "relation": dr}, "relation": new_rel,
		"player_name": p.short_name(), "text": "%s: %s" % [p.short_name(), outcome], "reason": "",
	}


static func weekly(career) -> Array:
	## Runs after each match week: tracks playing-time promises, breaks them
	## when the player did not get his minutes, and lets very unhappy players
	## hand in a transfer request.
	var lines: Array = []
	if career == null:
		return lines
	var world = career.world
	var club = career.current_club()
	if club == null or world == null:
		return lines
	if not (career.player_promises is Dictionary):
		career.player_promises = {}
	if not (career.transfer_requests is Dictionary):
		career.transfer_requests = {}
	if not (career.player_relations is Dictionary):
		career.player_relations = {}
	var league = career.current_league() if career.has_method("current_league") else null
	var cur_round: int = int(league.round_index) if league != null else 0
	var season: int = int(world.season)
	# Clean stale entries (deterministic order).
	var promise_ids: Array = career.player_promises.keys()
	promise_ids.sort()
	for pid in promise_ids:
		var key := str(pid)
		if not club.player_ids.has(key) or not world.players.has(key):
			career.player_promises.erase(pid)
	var request_ids: Array = career.transfer_requests.keys()
	request_ids.sort()
	for pid in request_ids:
		var key := str(pid)
		if not club.player_ids.has(key) or not world.players.has(key):
			career.transfer_requests.erase(pid)
	promise_ids = career.player_promises.keys()
	promise_ids.sort()
	for pid in promise_ids:
		var key := str(pid)
		var pr_raw = career.player_promises.get(pid, {})
		var pr: Dictionary = pr_raw if pr_raw is Dictionary else {}
		var p = world.players.get(key)
		if p == null:
			career.player_promises.erase(pid)
			continue
		var season_stats: Dictionary = p.season_stats if p.season_stats is Dictionary else {}
		var apps: int = maxi(0, int(season_stats.get("apps", 0)))
		var last_apps: int = maxi(0, int(pr.get("last_apps", apps)))
		if apps > last_apps:
			pr["kept"] = int(pr.get("kept", 0)) + 1
			pr["last_apps"] = apps
		else:
			pr["last_apps"] = maxi(last_apps, apps)
		var due_round: int = int(pr.get("due_round", cur_round + 1))
		if cur_round >= due_round:
			var rel: int = relation(career, key)
			var needed: int = maxi(1, int(pr.get("needed", PROMISE_MIN_APPS)))
			var kept: int = maxi(0, int(pr.get("kept", 0)))
			if kept >= needed:
				p.morale = mini(100, int(p.morale) + 6)
				career.player_relations[key] = mini(100, rel + 5)
				lines.append("Promise kept: %s received enough minutes and appreciates the trust shown." % p.short_name())
			else:
				p.morale = maxi(0, int(p.morale) - 20)
				career.player_relations[key] = maxi(0, rel - 15)
				career.transfer_requests[key] = {
					"round": cur_round,
					"season": season,
					"date": career.date_string(),
					"reason": "Broken playing-time promise",
				}
				lines.append("Broken promise: %s expected more minutes (%d/%d appearances) and has handed in a transfer request." % [p.short_name(), kept, needed])
			career.player_promises.erase(pid)
		else:
			career.player_promises[pid] = pr
	var squad_ids: Array = club.player_ids.duplicate()
	squad_ids.sort()
	for pid in squad_ids:
		var key := str(pid)
		var p2 = world.players.get(key)
		if p2 == null or career.transfer_requests.has(key) or career.transfer_requests.has(pid):
			continue
		var personality: Dictionary = p2.personality if p2.personality is Dictionary else {}
		var loyalty: int = clampi(int(personality.get("loyalty", 50)), 0, 100)
		var rel2: int = relation(career, key)
		var morale2: int = clampi(int(p2.morale), 0, 100)
		# Very unhappy players with a weak relationship may ask to leave.
		# Loyal players tolerate poor situations longer, but not a total breakdown.
		var loyalty_blocks := loyalty >= 75
		if morale2 <= 12 and rel2 <= 20:
			loyalty_blocks = false  # total breakdown: even loyal players want out
		if morale2 <= 22 and rel2 <= 40 and not loyalty_blocks:
			career.transfer_requests[key] = {
				"round": cur_round,
				"season": season,
				"date": career.date_string(),
				"reason": "Unhappy with his situation",
			}
			lines.append("Squad: %s is unhappy with his situation and has asked to leave the club." % p2.short_name())
	return lines
