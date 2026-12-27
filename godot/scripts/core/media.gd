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
	var outlets := ["Matchday Live", "The Football Desk", "Global Goal", "Press Box", "Club Weekly", "Touchline Report"]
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
	var opp_rank := _ordinal(opp_pos) if opp_pos > 0 else "mid-table"
	var star = _star_player(world, club)
	var star_name: String = star.short_name() if star != null else "the captain"
	var venue_line := "at home" if is_home else "on the road"
	var q1_templates: Array = [
		("%s come to your ground this week. How are you setting up for it?" if is_home else "A trip to %s is next. How are you preparing for it?") % opp.name,
		"Next up is %s, currently %s in the table. What do you expect from this match?" % [opp.name, opp_rank],
		"%s are the next test %s. How much does this fixture matter right now?" % [opp.name, venue_line],
	]
	var questions: Array = []
	questions.append({
		"q": str(q1_templates[rng.range_i(0, q1_templates.size() - 1)]),
		"options": [
			_opt("We respect them, but we are preparing to win this match.", "confident", {"morale": 2, "fans": 1, "board": 0, "rep": 1}),
			_opt("%s have quality, so we need to be disciplined and clear in our plan." % opp.name, "measured", {"morale": 0, "fans": 0, "board": 1, "rep": 0}),
			_opt("Only three points will do. The players know the standard.", "defiant", {"morale": 1, "fans": 2, "board": -1, "rep": 1}),
		],
	})
	var q2_templates: Array = [
		"%s has been one of your standout players. How important is he to your plans?" % star_name,
		"Opponents are focusing on %s. How do you keep getting the best from him?" % star_name,
		"Supporters keep asking about %s. What is your view on his role?" % star_name,
	]
	questions.append({
		"q": str(q2_templates[rng.range_i(0, q2_templates.size() - 1)]),
		"options": [
			_opt("He is important for us, and the team is built to bring out his strengths.", "supportive", {"morale": 1, "fans": 1, "board": 0, "rep": 0}),
			_opt("He has real quality, but he needs to keep delivering every week.", "demanding", {"morale": -1, "fans": 0, "board": 1, "rep": 1}),
			_opt("My focus is the whole squad. Performances come from the group, not one name.", "deflect", {"morale": 1, "fans": 0, "board": 0, "rep": 0}),
		],
	})
	if user_pos <= 3:
		questions.append({
			"q": "You are near the top of the table. Are supporters right to talk about a title push?",
			"options": [
				_opt("We stay focused on the next match. That is what keeps us consistent.", "measured", {"morale": 1, "fans": 0, "board": 1, "rep": 0}),
				_opt("We believe in this squad and we are aiming as high as possible.", "confident", {"morale": 1, "fans": 2, "board": 0, "rep": 2}),
				_opt("It is too early for big promises. We need to keep our feet on the ground.", "cautious", {"morale": 0, "fans": -1, "board": 2, "rep": 0}),
			],
		})
	elif user_pos >= n - 2:
		questions.append({
			"q": "Results have left you under pressure near the bottom. How do you respond?",
			"options": [
				_opt("We know the situation, but I trust this group to fight its way out.", "defiant", {"morale": 2, "fans": 1, "board": -1, "rep": 0}),
				_opt("We need to be sharper in training and calmer in matches. That is the only route up.", "measured", {"morale": 1, "fans": 0, "board": 1, "rep": 0}),
				_opt("The position is uncomfortable and we have to improve quickly. There is no hiding from it.", "honest", {"morale": 0, "fans": -1, "board": 1, "rep": 0}),
			],
		})
	else:
		questions.append({
			"q": "From this position, what is a realistic target for the rest of the season?",
			"options": [
				_opt("If we keep building momentum, we can push toward the upper places.", "confident", {"morale": 1, "fans": 2, "board": 0, "rep": 1}),
				_opt("The priority is stability: steady performances and a strong finish.", "cautious", {"morale": 0, "fans": -1, "board": 2, "rep": 0}),
				_opt("We can compete with anyone in this league when we play at our level.", "defiant", {"morale": 1, "fans": 1, "board": -1, "rep": 1}),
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
		return "a calm press conference with no major fallout."
	return "reaction around the club shifted: " + ", ".join(parts) + "."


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
	var venue := "home" if bool(conf.get("is_home", false)) else "away"
	var summary := "Press conference before the %s match against %s: %s" % [venue, conf["opponent"], _effect_sentence(total)]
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
		label = "Challenge for continental qualification (finish top %d)" % target_pos
	elif rep_rank <= maxi(6, int(n / 2)):
		target_pos = int((n + 1) / 2)
		label = "Secure a top-half finish (top %d)" % target_pos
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
	var verdict := "met" if met else "missed"
	var text := "Board review: the objective was \"%s\". The team finished %s, so the target was %s." % [
		str(exp["label"]), _ordinal(user_pos), verdict]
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
	var from_name: String = str(from_club.name) if from_club != null else "another club"
	var fee: int = maxi(0, Transfers.asking_price(world, target))
	var templates: Array = [
		"Transfer rumour: %s of %s has been linked with a move to %s, with a likely fee around %s.",
		"Transfer rumour: %s are said to be monitoring %s (%s), who is valued at roughly %s.",
		"Transfer rumour: Speculation around %s continues, with %s linked and %s reportedly valuing him near %s.",
	]
	var t_idx: int = rng.range_i(0, templates.size() - 1)
	var line := ""
	match t_idx:
		1:
			line = templates[1] % [club.name, target.short_name(), from_name, _short_money(fee)]
		2:
			line = templates[2] % [club.name, target.short_name(), from_name, _short_money(fee)]
		_:
			line = templates[0] % [target.short_name(), from_name, club.name, _short_money(fee)]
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
	## Manager statement affecting morale, fans and board confidence.
	var statements: Dictionary = {
		"confident": [
			{"text": "We trust the work we are doing, and I believe this squad has the quality to keep pushing up the table.", "effects": {"morale": 2, "fans": 1, "board": 1, "rep": 1}},
			{"text": "Training standards have been strong this week, and the group looks ready to turn that into performances.", "effects": {"morale": 1, "fans": 2, "board": 0, "rep": 0}},
		],
		"defiant": [
			{"text": "There is noise around us, but the focus inside the club is clear: we answer it with our football.", "effects": {"morale": 1, "fans": 1, "board": -1, "rep": 0}},
			{"text": "This squad has character. We will stick together and show our level when it matters.", "effects": {"morale": 2, "fans": 0, "board": -1, "rep": 1}},
		],
		"measured": [
			{"text": "Our focus is on preparation. The next match deserves our full attention, nothing else.", "effects": {"morale": 0, "fans": 0, "board": 1, "rep": 0}},
			{"text": "There is still work to do. The priority is consistency, clear decisions and steady improvement.", "effects": {"morale": 0, "fans": 0, "board": 1, "rep": 0}},
		],
		"apologetic": [
			{"text": "Recent results have not been good enough, and the supporters deserve a better response from us.", "effects": {"morale": -1, "fans": 1, "board": 1, "rep": -1}},
			{"text": "We have to take responsibility for this spell and work harder to restore confidence.", "effects": {"morale": 0, "fans": 1, "board": 1, "rep": 0}},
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
		var margin: int = ours - theirs
		if margin >= 3:
			text = "Supporters were delighted by the %d-%d win, with the margin giving the club a real lift." % [ours, theirs]
		elif margin == 1:
			text = "Supporters celebrated the %d-%d win, relieved to see the team get over the line." % [ours, theirs]
		else:
			text = "Supporters responded warmly to the %d-%d win, and confidence around the club grew." % [ours, theirs]
	elif ours == theirs:
		reaction = "Mixed"
		morale_delta = 0
		fans_delta = 0
		if ours == 0:
			text = "Supporters gave a mixed response to the 0-0 draw, wanting more attacking threat."
		else:
			text = "Supporters were split after the %d-%d draw, feeling the team left room for a better result." % [ours, theirs]
	else:
		reaction = "Concern"
		morale_delta = -1
		fans_delta = -2
		var margin: int = theirs - ours
		if margin >= 3:
			text = "Supporters were frustrated by the heavy %d-%d defeat and expect a strong response." % [ours, theirs]
		elif margin == 1:
			text = "Supporters voiced concern after the narrow %d-%d defeat, but still want to see a quick reaction." % [ours, theirs]
		else:
			text = "Supporters were unhappy with the %d-%d defeat and called for a clear improvement." % [ours, theirs]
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
	var text := ""
	if winner == "a draw":
		text = "Derby day ended level: %s %d-%d %s. Neither side claimed the bragging rights." % [
			str(home_name), int(hg), int(ag), str(away_name)]
	else:
		text = "Derby day: %s %d-%d %s. %s took the bragging rights in a fixture that always carries extra edge." % [
			str(home_name), int(hg), int(ag), str(away_name), winner]
	return {"derby": true, "text": text, "winner": winner}


static func _is_derby_match(home_name: String, away_name: String) -> bool:
	## Simple derby detection: famous rivalries (name-normalized).
	var h := _norm_name(home_name)
	var a := _norm_name(away_name)
	if h == "" or a == "":
		return false
	var derbies: Array = [
		["Galatasaray", "Fenerbahçe"],
		["Galatasaray", "Fenerbahce"],
		["Galatasaray", "Beşiktaş"],
		["Galatasaray", "Besiktas"],
		["Fenerbahçe", "Beşiktaş"],
		["Fenerbahce", "Besiktas"],
		["Beşiktaş", "Trabzonspor"],
		["Besiktas", "Trabzonspor"],
		["Fenerbahçe", "Trabzonspor"],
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
