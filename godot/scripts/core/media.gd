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
	## Generate an in-game transfer rumour: a player linked to the user's club.
	## Uses generated world data only (no real-world news).
	var club = career.current_club()
	if world == null or club == null or rng == null:
		return {}
	var candidates: Array = []
	for cid in world.clubs.keys():
		if str(cid) == str(club.id):
			continue
		var c = world.clubs.get(cid)
		if c == null:
			continue
		if c.player_ids.size() <= Transfers.MIN_SQUAD:
			continue
		for pid in c.player_ids:
			var p = world.players.get(pid)
			if p == null:
				continue
			if int(p.age) > 32 or int(p.overall) < 60:
				continue
			candidates.append(str(pid))
	if candidates.is_empty():
		return {}
	var target_id: String = str(candidates[rng.range_i(0, candidates.size() - 1)])
	var target = world.players.get(target_id)
	if target == null:
		return {}
	var from_club = world.clubs.get(target.club_id)
	var from_name: String = str(from_club.name) if from_club != null else "an unnamed club"
	var fee: int = maxi(0, Transfers.asking_price(world, target))
	var line := "Transfer rumour: %s (%s) is being linked with %s, with reports suggesting a valuation around %s." % [target.short_name(), from_name, club.name, _short_money(fee)]
	return {
		"type": "rumour",
		"player": target_id,
		"player_name": target.short_name(),
		"from_club": str(target.club_id),
		"to_club": str(club.id),
		"fee": fee,
		"week": career.date_string(),
		"text": line,
	}


static func manager_statement(career, tone: String, rng) -> Dictionary:
	## Manager statement/social media post affecting morale, fans, board.
	var statements: Dictionary = {
		"confident": [
			{"text": "We trust the work being done and believe this squad can compete at the top end of the table.", "effects": {"morale": 2, "fans": 1, "board": 1, "rep": 1}},
			{"text": "The standards in training are high and the group has the quality to deliver.", "effects": {"morale": 1, "fans": 2, "board": 0, "rep": 0}},
		],
		"defiant": [
			{"text": "Outside noise will not distract us. We will answer on the pitch.", "effects": {"morale": 1, "fans": 1, "board": -1, "rep": 0}},
			{"text": "This group has character and we intend to prove people wrong with performances.", "effects": {"morale": 2, "fans": 0, "board": -1, "rep": 1}},
		],
		"measured": [
			{"text": "Our focus is on preparation and taking the next match on its own terms.", "effects": {"morale": 0, "fans": 0, "board": 1, "rep": 0}},
			{"text": "There is still work to do. The priority is consistency and clear decisions.", "effects": {"morale": 0, "fans": 0, "board": 1, "rep": 0}},
		],
		"apologetic": [
			{"text": "Recent results have not been good enough and the supporters deserve a better response.", "effects": {"morale": -1, "fans": 1, "board": 1, "rep": -1}},
			{"text": "We have to take responsibility and work harder to restore confidence.", "effects": {"morale": 0, "fans": 1, "board": 1, "rep": 0}},
		],
	}
	var safe_tone: String = str(tone) if statements.has(str(tone)) else "measured"
	var opts: Array = statements[safe_tone]
	var idx: int = 0
	if rng != null and not opts.is_empty():
		idx = rng.range_i(0, opts.size() - 1)
	var choice: Dictionary = opts[idx]
	var text: String = str(choice.get("text", ""))
	var effects: Dictionary = choice.get("effects", {})
	var club = career.current_club()
	var world = career.world
	if club == null or world == null:
		return {"text": text, "tone": safe_tone, "effects": effects, "week": career.date_string()}
	club.board_confidence = clampi(int(club.board_confidence) + int(effects.get("board", 0)), 0, 100)
	club.fan_confidence = clampi(int(club.fan_confidence) + int(effects.get("fans", 0)), 0, 100)
	career.manager_reputation = clampi(int(career.manager_reputation) + int(effects.get("rep", 0)), 1, 100)
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p != null:
			p.morale = clampi(int(p.morale) + int(effects.get("morale", 0)), 0, 100)
	return {"text": text, "tone": safe_tone, "effects": effects, "week": career.date_string()}


static func supporter_reaction(career, hg: int, ag: int, user_home: Variant = null) -> Dictionary:
	## Supporter reaction to a match result. hg/ag are match home/away goals.
	## If user_home is null, the function infers the user's side from last_match.
	var club = career.current_club()
	var world = career.world
	if club == null or world == null:
		return {"reaction": "Mixed", "morale_delta": 0, "fans_delta": 0, "text": ""}
	var is_home := false
	if user_home == null:
		if career.last_match is Dictionary and not career.last_match.is_empty():
			var lm: Dictionary = career.last_match
			if str(lm.get("home_id", "")) == str(club.id):
				is_home = true
			elif str(lm.get("away_id", "")) == str(club.id):
				is_home = false
			else:
				is_home = true
		else:
			is_home = true
	else:
		is_home = bool(user_home)
	var ours: int = int(hg) if is_home else int(ag)
	var theirs: int = int(ag) if is_home else int(hg)
	var reaction: String = ""
	var morale_delta: int = 0
	var fans_delta: int = 0
	var text := ""
	if ours > theirs:
		reaction = "Celebration"
		morale_delta = 2
		fans_delta = 2
		text = "Supporters responded positively to the %d-%d win, with confidence lifting around the club." % [ours, theirs]
	elif ours == theirs:
		reaction = "Mixed"
		morale_delta = 0
		fans_delta = 0
		text = "Supporters gave a mixed response to the %d-%d draw, expecting a clearer performance." % [ours, theirs]
	else:
		reaction = "Concern"
		morale_delta = -1
		fans_delta = -2
		text = "Supporters voiced concern after the %d-%d defeat and called for a reaction." % [ours, theirs]
	club.fan_confidence = clampi(int(club.fan_confidence) + fans_delta, 0, 100)
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p != null:
			p.morale = clampi(int(p.morale) + morale_delta, 0, 100)
	return {"reaction": reaction, "morale_delta": morale_delta, "fans_delta": fans_delta, "text": text, "ours": ours, "theirs": theirs}


static func _norm_name(s: String) -> String:
	return str(s).strip_edges().to_lower()


static func derby_event(home_name: String, away_name: String, hg: int, ag: int) -> Dictionary:
	## Derby match special event text.
	var is_derby: bool = _is_derby_match(home_name, away_name)
	if not is_derby:
		return {"derby": false, "text": ""}
	var winner := "a draw"
	if int(hg) > int(ag):
		winner = str(home_name)
	elif int(ag) > int(hg):
		winner = str(away_name)
	var text := "Derby day: %s %d-%d %s. The result adds extra edge to the rivalry%s." % [
		str(home_name), int(hg), int(ag), str(away_name),
		"" if winner == "a draw" else ", with bragging rights for %s" % winner
	]
	return {"derby": true, "text": text, "winner": winner}


static func _is_derby_match(home_name: String, away_name: String) -> bool:
	## Simple derby detection: famous rivalries (name-normalized).
	var h := _norm_name(home_name)
	var a := _norm_name(away_name)
	if h == "" or a == "":
		return false
	var derbies: Array = [
		["Galatasaray", "Fenerbahçe"],
		["Galatasaray", "Beşiktaş"],
		["Fenerbahçe", "Beşiktaş"],
		["Besiktas", "Trabzonspor"],
		["Fenerbahce", "Trabzonspor"],
		["Galatasaray", "Trabzonspor"],
		["Arsenal", "Tottenham Hotspur"],
		["Manchester United", "Manchester City"],
		["Liverpool", "Manchester United"],
		["FC Barcelona", "Real Madrid"],
		["FC Barcelona", "Espanyol"],
		["Bayern München", "Borussia Dortmund"],
		["Bayern Munchen", "Borussia Dortmund"],
		["Juventus", "Inter Milan"],
		["AC Milan", "Inter Milan"],
		["Paris Saint-Germain", "Olympique de Marseille"],
		["Celtic", "Rangers"],
		["Boca Juniors", "River Plate"],
		["Al Hilal", "Al Nassr"],
	]
	for pair in derbies:
		var p0 := _norm_name(str(pair[0]))
		var p1 := _norm_name(str(pair[1]))
		if (h == p0 and a == p1) or (h == p1 and a == p0):
			return true
	return false


## ------------------------------------------------------------------ media week summary

static func current_league_round(career) -> int:
	var league = career.current_league()
	if league == null:
		return 0
	return int(league.round_index)

static func media_week_summary(career, last_match: Dictionary) -> Array:
	## Generate a weekly media summary: rumours, a manager press line,
	## supporter reaction, and derby context. Uses in-game data only.
	var lines: Array = []
	if career == null or career.world == null:
		return lines
	var rng = Rng.new(int(career.world.seed_value) * 97 + int(career.world.season) * 131 + int(current_league_round(career)) * 17 + 41)
	# Rumour
	var rumour: Dictionary = generate_rumour(career.world, career, rng)
	if not rumour.is_empty():
		lines.push_back(str(rumour.get("text", "")))

	# Manager statement (mild, context-aware tone)
	var tone := "measured"
	if last_match != null and not last_match.is_empty():
		var is_home := str(last_match.get("home_id", "")) == str(career.club_id)
		var ours := int(last_match.get("home_goals", 0)) if is_home else int(last_match.get("away_goals", 0))
		var theirs := int(last_match.get("away_goals", 0)) if is_home else int(last_match.get("home_goals", 0))
		if ours > theirs:
			tone = "confident" if rng.chance(0.7) else "measured"
		elif ours < theirs:
			tone = "apologetic" if rng.chance(0.55) else "defiant"
		else:
			tone = "measured"
	else:
		var tones: Array = ["confident", "measured"]
		tone = str(tones[rng.range_i(0, tones.size() - 1)])
	var statement: Dictionary = manager_statement(career, tone, rng)
	lines.push_back("Press line: %s" % str(statement.get("text", "")))

	# Supporter reaction
	if last_match != null and not last_match.is_empty():
		var hg: int = int(last_match.get("home_goals", 0))
		var ag: int = int(last_match.get("away_goals", 0))
		var is_home_match := str(last_match.get("home_id", "")) == str(career.club_id)
		var reaction: Dictionary = supporter_reaction(career, hg, ag, is_home_match)
		var reaction_text := str(reaction.get("text", ""))
		if reaction_text != "":
			lines.push_back(reaction_text)
		# Derby
		var home_name: String = str(last_match.get("home_name", ""))
		var away_name: String = str(last_match.get("away_name", ""))
		var derby: Dictionary = derby_event(home_name, away_name, hg, ag)
		if bool(derby.get("derby", false)):
			lines.push_back(str(derby.get("text", "")))
	return lines

static func _short_money(v: int) -> String:
	if v >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if v >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v
