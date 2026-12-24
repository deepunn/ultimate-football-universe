extends RefCounted
## Media, press conferences and board expectations.
## Questions and options are generated deterministically from the next
## fixture, the club's league position and a seeded RNG, so the same save
## always produces the same press conference for a given round.

const Rng = preload("res://scripts/core/rng.gd")
const Transfers = preload("res://scripts/core/transfers.gd")


static func can_hold(career) -> Dictionary:
	if career.season_over():
		return {"ok": false, "reason": "The season is complete."}
	var fx: Dictionary = career.next_fixture()
	if fx.is_empty():
		return {"ok": false, "reason": "No upcoming fixture."}
	if int(career.press_round) == int(fx["round"]):
		return {"ok": false, "reason": "You already held this week's press conference."}
	return {"ok": true, "reason": ""}


static func _opt(text: String, tone: String, effects: Dictionary) -> Dictionary:
	var parts: Array = []
	if int(effects.get("morale", 0)) != 0:
		parts.append("Morale %+d" % int(effects["morale"]))
	if int(effects.get("fans", 0)) != 0:
		parts.append("Fans %+d" % int(effects["fans"]))
	if int(effects.get("board", 0)) != 0:
		parts.append("Board %+d" % int(effects["board"]))
	if int(effects.get("rep", 0)) != 0:
		parts.append("Reputation %+d" % int(effects["rep"]))
	return {"text": text, "tone": tone, "effects": effects, "effect_text": " · ".join(parts)}


static func _ordinal(n: int) -> String:
	if n <= 0:
		return "-"
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		match n % 10:
			1: suffix = "st"
			2: suffix = "nd"
			3: suffix = "rd"
	return "%d%s" % [n, suffix]


static func _star_player(world, club):
	var best = null
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p == null:
			continue
		if best == null or int(p.overall) > int(best.overall):
			best = p
	return best


static func _journalist(rng) -> Dictionary:
	var names := ["Mert Aksoy", "Sofia Bianchi", "James Carter", "Léa Martin", "Daniel Ortega", "Hanna Weiss", "Omar Haddad", "Yuki Tanaka", "Emma Clarke", "Lucas Pereira", "Aisha Diallo", "Tomáš Novák"]
	var outlets := ["UFU Sport", "Matchday Live", "The Football Desk", "Global Goal", "Press Box", "Club Weekly"]
	return {"name": str(names[rng.range_i(0, names.size() - 1)]), "outlet": str(outlets[rng.range_i(0, outlets.size() - 1)])}


static func conference(career) -> Dictionary:
	## Builds the pre-match press conference for the next fixture.
	var fx: Dictionary = career.next_fixture()
	if fx.is_empty():
		return {}
	var world = career.world
	var club = career.current_club()
	var is_home: bool = str(fx["home"].id) == str(club.id)
	var opp = fx["away"] if is_home else fx["home"]
	var round_idx: int = int(fx["round"])
	var rng = Rng.new(int(world.seed_value) * 131 + int(world.season) * 977 + round_idx * 31 + hash(club.id) % 100003)
	var table: Array = career.league_table()
	var n: int = maxi(2, table.size())
	var user_pos: int = career.user_position()
	var opp_pos := 0
	for row in table:
		if str(row["club_id"]) == str(opp.id):
			opp_pos = int(row["pos"])
			break
	var opp_rank := _ordinal(opp_pos) if opp_pos > 0 else "unknown"
	var star = _star_player(world, club)
	var star_name: String = star.short_name() if star != null else "our captain"
	var q1_templates: Array = [
		("%s visit us this week. How do you approach the match?" if is_home else "You travel to %s this week. What is the plan?") % opp.name,
		"Next up: %s, currently %s. What kind of performance do you expect?" % [opp.name, opp_rank],
		"How important is the match against %s for your season?" % opp.name,
	]
	var questions: Array = []
	questions.append({
		"q": str(q1_templates[rng.range_i(0, q1_templates.size() - 1)]),
		"options": [
			_opt("We are here to win. Our quality will show.", "confident", {"morale": 2, "fans": 1, "board": 0, "rep": 1}),
			_opt("%s are a strong side, but we have a plan." % opp.name, "measured", {"morale": 0, "fans": 0, "board": 1, "rep": 0}),
			_opt("Anything less than three points will be a failure.", "defiant", {"morale": 1, "fans": 2, "board": -1, "rep": 1}),
		],
	})
	var q2_templates: Array = [
		"%s has been your key man. What does he mean to this team?" % star_name,
		"Opponents are paying close attention to %s. How do you get the best out of him?" % star_name,
		"There is talk about %s's future. What is your message to the fans?" % star_name,
	]
	questions.append({
		"q": str(q2_templates[rng.range_i(0, q2_templates.size() - 1)]),
		"options": [
			_opt("He is central to everything we do.", "supportive", {"morale": 1, "fans": 1, "board": 0, "rep": 0}),
			_opt("Great players have to deliver every week.", "demanding", {"morale": -1, "fans": 0, "board": 1, "rep": 1}),
			_opt("I only talk about the team, not individuals.", "deflect", {"morale": 1, "fans": 0, "board": 0, "rep": 0}),
		],
	})
	if user_pos <= 3:
		questions.append({
			"q": "The fans are dreaming of the title. Is that realistic?",
			"options": [
				_opt("We take it one game at a time.", "measured", {"morale": 1, "fans": 0, "board": 1, "rep": 0}),
				_opt("We are aiming for the title.", "confident", {"morale": 1, "fans": 2, "board": 0, "rep": 2}),
				_opt("Our target is the top half.", "cautious", {"morale": 0, "fans": -1, "board": 2, "rep": 0}),
			],
		})
	elif user_pos >= n - 2:
		questions.append({
			"q": "Pressure is building. Are you worried about the table?",
			"options": [
				_opt("We will not be dragged into a relegation fight.", "defiant", {"morale": 2, "fans": 1, "board": -1, "rep": 0}),
				_opt("We have to work harder on the training ground.", "measured", {"morale": 1, "fans": 0, "board": 1, "rep": 0}),
				_opt("The table does not lie. We must improve.", "honest", {"morale": 0, "fans": -1, "board": 1, "rep": 0}),
			],
		})
	else:
		questions.append({
			"q": "What is the target for the rest of the season?",
			"options": [
				_opt("We want to push for a European place.", "confident", {"morale": 1, "fans": 2, "board": 0, "rep": 1}),
				_opt("Stability is the priority this year.", "cautious", {"morale": 0, "fans": -1, "board": 2, "rep": 0}),
				_opt("We fear nobody on our day.", "defiant", {"morale": 1, "fans": 1, "board": -1, "rep": 1}),
			],
		})
	for i in range(questions.size()):
		questions[i]["journalist"] = _journalist(rng)
	return {
		"round": round_idx, "opponent": opp.name, "opponent_id": opp.id, "opponent_pos": opp_pos,
		"is_home": is_home, "venue": ("home" if is_home else "away"), "star": star_name, "questions": questions,
	}


static func _effect_sentence(total: Dictionary) -> String:
	var parts: Array = []
	if int(total.get("morale", 0)) != 0:
		parts.append("squad morale %+d" % int(total["morale"]))
	if int(total.get("fans", 0)) != 0:
		parts.append("fan confidence %+d" % int(total["fans"]))
	if int(total.get("board", 0)) != 0:
		parts.append("board confidence %+d" % int(total["board"]))
	if int(total.get("rep", 0)) != 0:
		parts.append("manager reputation %+d" % int(total["rep"]))
	if parts.is_empty():
		return "a calm exchange with the media."
	return ", ".join(parts) + "."


static func hold(career, picks: Array) -> Dictionary:
	## Applies the chosen answers (one option index per question).
	var can: Dictionary = can_hold(career)
	if not can["ok"]:
		return can
	var conf: Dictionary = conference(career)
	if conf.is_empty():
		return {"ok": false, "reason": "No upcoming fixture."}
	var qs: Array = conf["questions"]
	if picks.size() != qs.size():
		return {"ok": false, "reason": "Answer every question."}
	var total := {"morale": 0, "fans": 0, "board": 0, "rep": 0}
	var answers: Array = []
	for i in range(qs.size()):
		var idx: int = int(picks[i])
		var opts: Array = qs[i]["options"]
		if idx < 0 or idx >= opts.size():
			return {"ok": false, "reason": "Answer every question."}
		var opt: Dictionary = opts[idx]
		var eff: Dictionary = opt["effects"]
		for key in total.keys():
			total[key] = int(total[key]) + int(eff.get(key, 0))
		answers.append({"q": str(qs[i]["q"]), "answer": str(opt["text"]), "tone": str(opt["tone"])})
	var club = career.current_club()
	club.board_confidence = clampi(int(club.board_confidence) + int(total["board"]), 0, 100)
	club.fan_confidence = clampi(int(club.fan_confidence) + int(total["fans"]), 0, 100)
	career.manager_reputation = clampi(int(career.manager_reputation) + int(total["rep"]), 1, 100)
	for pid in club.player_ids:
		var p = career.world.players.get(pid)
		if p != null:
			p.morale = clampi(int(p.morale) + int(total["morale"]), 0, 100)
	career.press_round = int(conf["round"])
	var entry := {
		"date": career.date_string(), "season": int(career.world.season), "round": int(conf["round"]),
		"opponent": str(conf["opponent"]), "answers": answers, "effects": total,
	}
	career.press_history.push_front(entry)
	if career.press_history.size() > 20:
		career.press_history.resize(20)
	var summary := "Press conference before %s: %s" % [conf["opponent"], _effect_sentence(total)]
	career.add_news(summary)
	return {"ok": true, "entry": entry, "effects": total, "summary": summary, "reason": ""}


static func board_expectation(career) -> Dictionary:
	## Season objective derived from the club's reputation rank in its league.
	var club = career.current_club()
	var league = career.current_league()
	var ids: Array = league.club_ids.duplicate()
	ids.sort_custom(func(a, b): return int(career.world.clubs[a].reputation) > int(career.world.clubs[b].reputation))
	var rep_rank: int = maxi(1, ids.find(club.id) + 1)
	var n: int = maxi(2, ids.size())
	var target_pos: int
	var label: String
	if rep_rank <= 4:
		target_pos = mini(4, n)
		label = "Qualify for the continental places (top %d)" % target_pos
	elif rep_rank <= maxi(6, int(n / 2)):
		target_pos = int((n + 1) / 2)
		label = "Finish in the top half (top %d)" % target_pos
	else:
		target_pos = maxi(1, n - 2)
		label = "Avoid relegation (finish %s or higher)" % _ordinal(target_pos)
	var cur: int = career.user_position()
	return {
		"target_pos": target_pos, "label": label, "rep_rank": rep_rank, "current_pos": cur,
		"club_count": n, "on_track": cur > 0 and cur <= target_pos,
	}


static func review_objective(career, final_table: Array, user_pos: int) -> Dictionary:
	## End-of-season board review. Applies the confidence/reputation change and
	## returns a news line. Call before advancing the season.
	var exp: Dictionary = board_expectation(career)
	var target: int = int(exp["target_pos"])
	var met: bool = user_pos > 0 and user_pos <= target
	var club = career.current_club()
	club.board_confidence = clampi(int(club.board_confidence) + (5 if met else -5), 0, 100)
	career.manager_reputation = clampi(int(career.manager_reputation) + (4 if met else -2), 1, 100)
	var text := "Board review: target %s — finished %s. Objective %s." % [
		str(exp["label"]), _ordinal(user_pos), ("met" if met else "missed")]
	return {"text": text, "met": met, "target_pos": target, "user_pos": user_pos}


## ------------------------------------------------------------------ Dynamic media & supporters

static func generate_rumour(world, career, rng) -> Dictionary:
	## Generate a transfer rumour: a player linked to a club.
	var club = career.current_club()
	var candidates: Array = []
	for cid in world.clubs.keys():
		if cid == club.id:
			continue
		var c = world.clubs[cid]
		if c.player_ids.size() <= Transfers.MIN_SQUAD:
			continue
		for pid in c.player_ids:
			var p = world.players[pid]
			if p == null or int(p.age) > 32:
				continue
			if int(p.overall) >= 60:
				candidates.append(pid)
	if candidates.is_empty():
		return {}
	var target_id: String = candidates[rng.range_i(0, candidates.size())]
	var target = world.players[target_id]
	var fee: int = Transfers.asking_price(world, target)
	return {
		"type": "rumour",
		"player": target_id,
		"player_name": target.short_name(),
		"from_club": target.club_id,
		"to_club": club.id,
		"fee": fee,
		"week": career.date_string(),
		"text": "Rumour: %s linked with %s (€%s)." % [target.short_name(), club.name, _short_money(fee)]
	}


static func manager_statement(career, tone: String, rng) -> Dictionary:
	## Manager statement/social media post affecting morale, fans, board.
	var statements: Dictionary = {
		"confident": [
			{"text": "We are ready to challenge for the top spots.", "effects": {"morale": 2, "fans": 1, "board": 1, "rep": 1}},
			{"text": "Our squad has the quality to succeed.", "effects": {"morale": 1, "fans": 2, "board": 0, "rep": 0}},
		],
		"defiant": [
			{"text": "We will not be intimidated by anyone.", "effects": {"morale": 1, "fans": 1, "board": -1, "rep": 0}},
			{"text": "Critics will be proven wrong on the pitch.", "effects": {"morale": 2, "fans": 0, "board": -1, "rep": 1}},
		],
		"measured": [
			{"text": "We take each match as it comes.", "effects": {"morale": 0, "fans": 0, "board": 1, "rep": 0}},
			{"text": "Focus is on the next fixture only.", "effects": {"morale": 0, "fans": 0, "board": 1, "rep": 0}},
		],
		"apologetic": [
			{"text": "We apologize to the fans for the recent results.", "effects": {"morale": -1, "fans": 1, "board": 1, "rep": -1}},
			{"text": "We will work harder to restore faith.", "effects": {"morale": 0, "fans": 1, "board": 1, "rep": 0}},
		],
	}
	var opts: Array = statements.get(tone, statements["measured"])
	var choice: Dictionary = opts[rng.range_i(0, opts.size())]
	var text: String = choice["text"]
	var effects: Dictionary = choice["effects"]
	var club = career.current_club()
	var world = career.world
	club.board_confidence = clampi(int(club.board_confidence) + int(effects.get("board", 0)), 0, 100)
	club.fan_confidence = clampi(int(club.fan_confidence) + int(effects.get("fans", 0)), 0, 100)
	career.manager_reputation = clampi(int(career.manager_reputation) + int(effects.get("rep", 0)), 1, 100)
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p != null:
			p.morale = clampi(int(p.morale) + int(effects.get("morale", 0)), 0, 100)
	return {"text": text, "tone": tone, "effects": effects, "week": career.date_string()}


static func supporter_reaction(career, hg: int, ag: int) -> Dictionary:
	## Supporter reaction to a match result.
	var club = career.current_club()
	var world = career.world
	var reaction: String = ""
	var morale_delta: int = 0
	var fans_delta: int = 0
	if hg > ag:
		reaction = "Celebration"
		morale_delta = 2
		fans_delta = 1
	elif hg == ag:
		reaction = "Mixed"
		morale_delta = 0
		fans_delta = 0
	else:
		reaction = "Protest"
		morale_delta = -1
		fans_delta = -1
	club.fan_confidence = clampi(int(club.fan_confidence) + fans_delta, 0, 100)
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p != null:
			p.morale = clampi(int(p.morale) + morale_delta, 0, 100)
	return {"reaction": reaction, "morale_delta": morale_delta, "fans_delta": fans_delta,
		"text": "Supporters %s after the %d-%d result." % [reaction.to_lower(), hg, ag]}


static func derby_event(home_name: String, away_name: String, hg: int, ag: int) -> Dictionary:
	## Derby match special event text.
	var is_derby: bool = _is_derby_match(home_name, away_name)
	if not is_derby:
		return {"derby": false, "text": ""}
	var winner: String = str(hg > ag and home_name or (ag > hg and away_name or "neither"))
	var text: String = "Derby: %s %d-%d %s — bragging rights to %s." % [home_name, hg, ag, away_name, winner]
	return {"derby": true, "text": text, "winner": winner}


static func _is_derby_match(home_name: String, away_name: String) -> bool:
	## Simple derby detection: famous rivalries.
	var derbies: Array = [
		["Galatasaray", "Fenerbahçe"],
		["Galatasaray", "Beşiktaş"],
		["Fenerbahçe", "Beşiktaş"],
		["Arsenal", "Tottenham Hotspur"],
		["Manchester United", "Manchester City"],
		["Liverpool", "Manchester United"],
		["FC Barcelona", "Real Madrid"],
		["FC Barcelona", "Espanyol"],
		["Bayern München", "Borussia Dortmund"],
		["Juventus", "Inter Milan"],
		["AC Milan", "Inter Milan"],
		["Paris Saint-Germain", "Olympique de Marseille"],
		["Celtic", "Rangers"],
		["Boca Juniors", "River Plate"],
		["Al Hilal", "Al Nassr"],
	]
	for pair in derbies:
		if (home_name == pair[0] and away_name == pair[1]) or (home_name == pair[1] and away_name == pair[0]):
			return true
	return false


## ------------------------------------------------------------------ media week summary

static func current_league_round(career) -> int:
	var league = career.current_league()
	if league == null:
		return 0
	return int(league.round_index)

static func media_week_summary(career, last_match: Dictionary) -> Array:
	## Generate a weekly media summary: rumours, manager statement option,
	## supporter reaction, derby event.
	var lines: Array = []
	var rng = Rng.new(int(career.world.seed_value) * 97 + int(career.world.season) * 131 + int(current_league_round(career)) * 17 + 41)
	# Rumour
	var rumour: Dictionary = generate_rumour(career.world, career, rng)
	if not rumour.is_empty():
		lines.push_back(rumour["text"])
	# Manager statement
	var tones: Array = ["confident", "measured", "defiant", "apologetic"]
	var tone: String = tones[rng.range_i(0, tones.size())]
	var statement: Dictionary = manager_statement(career, tone, rng)
	lines.push_back("Manager statement: %s" % statement["text"])
	# Supporter reaction
	if last_match != null and not last_match.is_empty():
		var hg: int = int(last_match.get("home_goals", 0))
		var ag: int = int(last_match.get("away_goals", 0))
		var reaction: Dictionary = supporter_reaction(career, hg, ag)
		lines.push_back(reaction["text"])
		# Derby
		var home_name: String = str(last_match.get("home_name", ""))
		var away_name: String = str(last_match.get("away_name", ""))
		var derby: Dictionary = derby_event(home_name, away_name, hg, ag)
		if bool(derby.get("derby", false)):
			lines.push_back(derby["text"])
	return lines

static func _short_money(v: int) -> String:
	if v >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if v >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v
