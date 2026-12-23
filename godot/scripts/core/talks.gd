extends RefCounted
## Individual player conversations: praise, encouragement, warnings, playing
## time promises and clearing the air over transfer requests. Effects are
## deterministic from the player's current state and personality, and the
## player remembers the talks (stored on the career so they persist in saves).

const PROMISE_ROUNDS := 4
const PROMISE_MIN_APPS := 3
const TALK_HISTORY_MAX := 6


static func relation(career, player_id: String) -> int:
	return clampi(int(career.player_relations.get(player_id, 50)), 0, 100)


static func in_squad(career, player_id: String) -> bool:
	return career.current_club().player_ids.has(player_id) and career.world.players.has(player_id)


static func active_promise(career, player_id: String) -> Dictionary:
	var pr = career.player_promises.get(player_id)
	if pr == null or not (pr is Dictionary):
		return {}
	return pr


static func can_talk(career, player_id: String) -> Dictionary:
	if not in_squad(career, player_id):
		return {"ok": false, "reason": "Player is not in your squad."}
	var hist: Array = career.player_talks.get(player_id, [])
	var round_idx: int = int(career.current_league().round_index)
	var season: int = int(career.world.season)
	if not hist.is_empty() and int(hist[0].get("round", -1)) == round_idx and int(hist[0].get("season", -1)) == season:
		return {"ok": false, "reason": "You already spoke with him this week."}
	return {"ok": true, "reason": ""}


static func options(career, player_id: String) -> Array:
	var out: Array = []
	if not in_squad(career, player_id):
		return out
	out.append({"kind": "praise", "label": "Praise his recent performances", "hint": "Lifts morale and form when he is playing well; can backfire otherwise."})
	out.append({"kind": "encourage", "label": "Encourage him", "hint": "Best for a player low on morale or confidence."})
	out.append({"kind": "warn", "label": "Demand more from him", "hint": "Can sharpen his form; unprofessional players may react badly."})
	if active_promise(career, player_id).is_empty():
		out.append({"kind": "playing_time", "label": "Promise more playing time", "hint": "Lifts him now; he expects %d appearances in the next %d rounds." % [PROMISE_MIN_APPS, PROMISE_ROUNDS]})
	if career.transfer_requests.has(player_id):
		out.append({"kind": "resolve_request", "label": "Clear the air over his transfer request", "hint": "A good relationship, morale or loyalty may convince him to stay."})
	return out


static func talk(career, player_id: String, kind: String) -> Dictionary:
	var can: Dictionary = can_talk(career, player_id)
	if not can["ok"]:
		return {"ok": false, "reason": str(can["reason"])}
	var p = career.world.players[player_id]
	var valid := false
	for opt in options(career, player_id):
		if str(opt["kind"]) == kind:
			valid = true
			break
	if not valid:
		return {"ok": false, "reason": "That conversation is not available."}
	var cur_round: int = int(career.current_league().round_index)
	var season: int = int(career.world.season)
	var rel: int = relation(career, player_id)
	var morale: int = int(p.morale)
	var form: int = int(p.form)
	var prof: int = int(p.personality.get("professionalism", 50))
	var loyalty: int = int(p.personality.get("loyalty", 50))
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
				outcome = "He appreciates the recognition and looks sharper."
			else:
				dm = -2
				dr = -2
				outcome = "He is not convinced by the praise after recent performances."
		"encourage":
			if morale < 65:
				dm = 6
				dr = 4
				outcome = "The talk lifts his spirits."
			else:
				dm = 2
				dr = 2
				outcome = "He appreciates the support."
		"warn":
			if prof >= 60:
				df = 5
				dm = -1
				dr = -2
				outcome = "He takes the criticism professionally and responds on the training pitch."
			else:
				dm = -5
				df = -1
				dr = -4
				outcome = "He reacts badly to the criticism; the atmosphere sours."
		"playing_time":
			career.player_promises[player_id] = {
				"round": cur_round, "due_round": cur_round + PROMISE_ROUNDS, "needed": PROMISE_MIN_APPS,
				"kept": 0, "last_apps": int(p.season_stats.get("apps", 0)),
			}
			dm = 5 + (2 if loyalty >= 65 else 0)
			dr = 3
			outcome = "You promise him a bigger role: at least %d appearances in the next %d rounds." % [PROMISE_MIN_APPS, PROMISE_ROUNDS]
		"resolve_request":
			if rel >= 45 or loyalty >= 65 or morale >= 45:
				career.transfer_requests.erase(player_id)
				dm = 6
				dr = 4
				outcome = "He withdraws his transfer request and commits to the club."
				withdrew = true
			else:
				dm = 1
				dr = 1
				outcome = "He listens, but still wants to leave."
		_:
			return {"ok": false, "reason": "That conversation is not available."}
	var new_rel: int = clampi(rel + dr, 0, 100)
	career.player_relations[player_id] = new_rel
	p.morale = clampi(morale + dm, 0, 100)
	p.form = clampi(form + df, 0, 100)
	var hist: Array = career.player_talks.get(player_id, [])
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
		career.add_news("Squad: %s promised more playing time." % p.short_name())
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
	var world = career.world
	var club = career.current_club()
	var cur_round: int = int(career.current_league().round_index)
	var season: int = int(career.world.season)
	for pid in career.player_promises.keys():
		if not club.player_ids.has(pid) or not world.players.has(pid):
			career.player_promises.erase(pid)
	for pid in career.transfer_requests.keys():
		if not club.player_ids.has(pid) or not world.players.has(pid):
			career.transfer_requests.erase(pid)
	for pid in career.player_promises.keys():
		var pr: Dictionary = career.player_promises[pid]
		var p = world.players.get(pid)
		if p == null:
			continue
		var apps: int = int(p.season_stats.get("apps", 0))
		if apps > int(pr.get("last_apps", apps)):
			pr["kept"] = int(pr.get("kept", 0)) + 1
			pr["last_apps"] = apps
		if cur_round >= int(pr.get("due_round", cur_round + 1)):
			var rel: int = relation(career, pid)
			if int(pr.get("kept", 0)) >= int(pr.get("needed", PROMISE_MIN_APPS)):
				p.morale = mini(100, int(p.morale) + 6)
				career.player_relations[pid] = mini(100, rel + 5)
				lines.append("Promise kept: %s got his minutes and is happy with the trust shown." % p.short_name())
			else:
				p.morale = maxi(0, int(p.morale) - 12)
				career.player_relations[pid] = maxi(0, rel - 10)
				career.transfer_requests[pid] = {"round": cur_round, "season": season, "date": career.date_string(), "reason": "Broken playing-time promise"}
				lines.append("Broken promise: %s feels let down and has handed in a transfer request." % p.short_name())
			career.player_promises.erase(pid)
	for pid in club.player_ids:
		var p2 = world.players.get(pid)
		if p2 == null or career.transfer_requests.has(pid):
			continue
		if int(p2.morale) <= 22 and relation(career, pid) <= 40:
			career.transfer_requests[pid] = {"round": cur_round, "season": season, "date": career.date_string(), "reason": "Unhappy with his situation"}
			lines.append("Squad: %s is unhappy and has asked to leave the club." % p2.short_name())
	return lines
