extends RefCounted
## National knockout cup for the user's country. Every club of the country
## enters; rounds are played every ROUND_STEP league rounds and ties are
## resolved with the statistical engine (the user's own tie comes from the
## played match). State lives on the Career (`career.cup`) so older saves get
## a safe default, and the winner is archived in `career.cup_history`.

const Rng = preload("res://scripts/core/rng.gd")
const MatchEngine = preload("res://scripts/sim/match_engine.gd")
const Transfers = preload("res://scripts/core/transfers.gd")

const ROUND_STEP := 4
const FIRST_ROUND_AT := 4
const PRIZES := [200_000, 400_000, 800_000, 1_500_000, 3_000_000, 6_000_000]


static func cup_name(country: String) -> String:
	return "%s National Cup" % country


static func start_season(world, career) -> Dictionary:
	## Builds this season's cup with every club of the user's country (all
	## divisions), shuffled deterministically from the world seed.
	var league = world.leagues.get(career.league_id)
	var cc: String = str(league.country_code) if league != null else ""
	var country: String = str(league.country) if league != null else ""
	var clubs: Array = []
	for lid in world.league_order:
		var lg = world.leagues[lid]
		if str(lg.country_code) == cc:
			for cid in lg.club_ids:
				clubs.append(str(cid))
	var rng = Rng.new(world.seed_value * 67 + world.season * 1301 + hash(cc))
	rng.shuffle(clubs)
	var rounds := 0
	var n := 1
	while n < clubs.size():
		n *= 2
		rounds += 1
	career.cup = {
		"season": int(world.season), "country_code": cc, "name": cup_name(country),
		"teams": clubs, "ties": [], "round_index": 0, "rounds_total": rounds,
		"next_round_at": FIRST_ROUND_AT, "user_out": false, "winner": "",
		"prize_earned": 0, "log": [], "notice": "",
	}
	_prepare_round(career)
	_set_draw_notice(world, career)
	return career.cup


static func ensure_season(world, career) -> void:
	## Seeds a cup for saves made before cups existed (or for a new career).
	if not career.cup.is_empty():
		return
	if career.season_over():
		return
	start_season(world, career)
	var r: int = int(career.current_league().round_index)
	var next: int = int(ceil(float(r + 1) / float(ROUND_STEP))) * ROUND_STEP
	career.cup["next_round_at"] = maxi(FIRST_ROUND_AT, next)


static func round_due(career) -> bool:
	if career.cup.is_empty() or str(career.cup.get("winner", "")) != "":
		return false
	return int(career.current_league().round_index) >= int(career.cup.get("next_round_at", 9999))


static func user_tie(career) -> Dictionary:
	## The user's tie in the current round, or {} when not involved/out.
	if career.cup.is_empty() or bool(career.cup.get("user_out", false)):
		return {}
	for tie in career.cup.get("ties", []):
		if str(tie[0]) == str(career.club_id) or str(tie[1]) == str(career.club_id):
			return {"home": str(tie[0]), "away": str(tie[1])}
	return {}


static func prize_for_round(round_index: int) -> int:
	return int(PRIZES[mini(round_index, PRIZES.size() - 1)])


static func round_name(round_index: int, rounds_total: int) -> String:
	if rounds_total <= 0:
		return "Round %d" % (round_index + 1)
	var remaining := rounds_total - round_index
	if remaining <= 1:
		return "Final"
	if remaining == 2:
		return "Semi-final"
	if remaining == 3:
		return "Quarter-final"
	return "Round %d" % (round_index + 1)


static func _set_draw_notice(world, career) -> void:
	var cup: Dictionary = career.cup
	if cup.is_empty() or str(cup.get("winner", "")) != "" or bool(cup.get("user_out", false)):
		return
	var tie := user_tie(career)
	if tie.is_empty():
		return
	var rname := round_name(int(cup.get("round_index", 0)), int(cup.get("rounds_total", 0)))
	var home = world.clubs.get(str(tie["home"]))
	var away = world.clubs.get(str(tie["away"]))
	var hn: String = str(home.short_name) if home != null else str(tie["home"])
	var an: String = str(away.short_name) if away != null else str(tie["away"])
	var venue := "home" if str(tie["home"]) == str(career.club_id) else "away"
	cup["notice"] = "%s %s draw: %s v %s (you play %s)." % [str(cup.get("name", "Cup")), rname, hn, an, venue]


static func _prepare_round(career) -> void:
	var cup: Dictionary = career.cup
	var teams: Array = cup.get("teams", [])
	if teams.size() <= 1:
		cup["ties"] = []
		if teams.size() == 1:
			cup["winner"] = str(teams[0])
		return
	var n := 1
	while n < teams.size():
		n *= 2
	var slots: Array = []
	for tid in teams:
		slots.append(str(tid))
	while slots.size() < n:
		slots.append("")
	var ties: Array = []
	for i in range(0, n, 2):
		ties.append([str(slots[i]), str(slots[i + 1])])
	cup["ties"] = ties


static func _shootout(rng) -> Array:
	## Returns [home_pens, away_pens] with a guaranteed winner.
	var hp := 0
	var ap := 0
	for i in range(5):
		if rng.chance(0.74):
			hp += 1
		if rng.chance(0.74):
			ap += 1
	var guard := 0
	while hp == ap and guard < 20:
		guard += 1
		if rng.chance(0.72):
			hp += 1
		if rng.chance(0.72):
			ap += 1
	if hp == ap:
		hp += 1
	return [hp, ap]


static func _sim_tie(world, home_id: String, away_id: String, rng) -> Dictionary:
	var home = world.clubs.get(home_id)
	var away = world.clubs.get(away_id)
	if home == null or away == null:
		var fallback_winner := home_id if home != null else away_id
		if fallback_winner == "":
			fallback_winner = home_id
		return {"home_goals": 0, "away_goals": 0, "pens": [0, 0], "winner": fallback_winner}
	var res: Dictionary = MatchEngine.simulate(world, home, away, rng)
	var hg: int = int(res.get("home_goals", 0))
	var ag: int = int(res.get("away_goals", 0))
	var pens := [0, 0]
	var winner := ""
	if hg > ag:
		winner = home_id
	elif ag > hg:
		winner = away_id
	else:
		pens = _shootout(rng)
		winner = home_id if int(pens[0]) > int(pens[1]) else away_id
	if winner == "":
		# Safety: knockout ties must never remain undecided.
		pens = _shootout(rng)
		winner = home_id if int(pens[0]) > int(pens[1]) else away_id
	return {"home_goals": hg, "away_goals": ag, "pens": pens, "winner": winner}


static func _from_user_result(world, home_id: String, away_id: String, user_res: Dictionary, rng) -> Dictionary:
	var hg: int = int(user_res.get("home_goals", 0))
	var ag: int = int(user_res.get("away_goals", 0))
	if str(user_res.get("home_id", "")) != home_id:
		var tmp := hg
		hg = ag
		ag = tmp
	var pens := [0, 0]
	var winner := ""
	if hg > ag:
		winner = home_id
	elif ag > hg:
		winner = away_id
	else:
		# Knockout cup: level scores after 90 minutes are decided by penalties.
		pens = _shootout(rng)
		winner = home_id if int(pens[0]) > int(pens[1]) else away_id
	if winner == "":
		# Safety: knockout ties must never remain undecided.
		pens = _shootout(rng)
		winner = home_id if int(pens[0]) > int(pens[1]) else away_id
	return {"home_goals": hg, "away_goals": ag, "pens": pens, "winner": winner}


static func _tie_line(world, home_id: String, away_id: String, outcome: Dictionary) -> String:
	var hn: String = str(world.clubs[home_id].short_name) if world.clubs.has(home_id) else home_id
	var an: String = str(world.clubs[away_id].short_name) if world.clubs.has(away_id) else away_id
	var txt := "%s %d-%d %s" % [hn, int(outcome["home_goals"]), int(outcome["away_goals"]), an]
	var pens: Array = outcome.get("pens", [0, 0])
	if int(pens[0]) > 0 or int(pens[1]) > 0:
		txt += " (level after 90 minutes; decided on penalties %d-%d)" % [int(pens[0]), int(pens[1])]
	else:
		txt += " (decided in regulation time)"
	return txt


static func resolve_round(world, career, rng, user_result: Dictionary = {}) -> Array:
	## Resolves every tie of the current round (the user's tie from the played
	## match when given), pays prize money and prepares the next round.
	## Returns news lines.
	var lines: Array = []
	var cup: Dictionary = career.cup
	if cup.is_empty() or str(cup.get("winner", "")) != "":
		return lines
	if cup.get("ties", []).is_empty():
		_prepare_round(career)
		if cup.get("ties", []).is_empty():
			return lines
	var round_idx := int(cup.get("round_index", 0))
	var rounds_total := int(cup.get("rounds_total", 0))
	var rname := round_name(round_idx, rounds_total)
	var user_club: String = str(career.club_id)
	var winners: Array = []
	var user_outcome: Dictionary = {}
	var user_tie_pair: Array = []
	for tie in cup["ties"]:
		var home_id := str(tie[0])
		var away_id := str(tie[1])
		if away_id == "":
			winners.append(home_id)
			continue
		if home_id == "":
			winners.append(away_id)
			continue
		var outcome: Dictionary
		if not user_result.is_empty() and (home_id == user_club or away_id == user_club):
			outcome = _from_user_result(world, home_id, away_id, user_result, rng)
			user_outcome = outcome
			user_tie_pair = [home_id, away_id]
		else:
			outcome = _sim_tie(world, home_id, away_id, rng)
		var decided_winner := str(outcome.get("winner", ""))
		if decided_winner == "":
			# Safety: a knockout tie must always produce a winner.
			var fallback := _shootout(rng)
			outcome["pens"] = fallback
			decided_winner = home_id if int(fallback[0]) > int(fallback[1]) else away_id
			outcome["winner"] = decided_winner
		winners.append(decided_winner)
	# Prize money for every club that advances (byes included).
	var prize := prize_for_round(round_idx)
	for wid in winners:
		var wc = world.clubs.get(str(wid))
		if wc != null:
			wc.budget += prize
			if str(wid) == user_club:
				cup["prize_earned"] = int(cup.get("prize_earned", 0)) + prize
	# User outcome news + board effects.
	if not user_outcome.is_empty():
		var winner := str(user_outcome["winner"])
		var line := _tie_line(world, str(user_tie_pair[0]), str(user_tie_pair[1]), user_outcome)
		var pens: Array = user_outcome.get("pens", [0, 0])
		var decided_on_pens := int(pens[0]) > 0 or int(pens[1]) > 0
		if winner == user_club:
			career.current_club().board_confidence = mini(100, int(career.current_club().board_confidence) + 2)
			if decided_on_pens:
				cup["notice"] = "%s, %s: %s advanced on penalties. %s" % [str(cup.get("name", "Cup")), rname, career.current_club().name, line]
				lines.append("Cup (%s): %s advanced on penalties. %s Prize: %s." % [rname, career.current_club().name, line, Transfers._short_money(prize)])
			else:
				cup["notice"] = "%s, %s: %s advanced in regulation time. %s" % [str(cup.get("name", "Cup")), rname, career.current_club().name, line]
				lines.append("Cup (%s): %s advanced in regulation time. %s Prize: %s." % [rname, career.current_club().name, line, Transfers._short_money(prize)])
		else:
			cup["user_out"] = true
			career.current_club().board_confidence = maxi(0, int(career.current_club().board_confidence) - 2)
			if decided_on_pens:
				cup["notice"] = "%s, %s: %s eliminated on penalties. %s" % [str(cup.get("name", "Cup")), rname, career.current_club().name, line]
				lines.append("Cup (%s): %s eliminated on penalties. %s" % [rname, career.current_club().name, line])
			else:
				cup["notice"] = "%s, %s: %s eliminated in regulation time. %s" % [str(cup.get("name", "Cup")), rname, career.current_club().name, line]
				lines.append("Cup (%s): %s eliminated in regulation time. %s" % [rname, career.current_club().name, line])
	cup.set("log", cup.get("log", []) + [{"round": round_idx, "winners": winners.size(), "user": bool(cup.get("user_out", false))}])
	cup["teams"] = winners
	cup["round_index"] = round_idx + 1
	cup["next_round_at"] = int(cup.get("next_round_at", FIRST_ROUND_AT)) + ROUND_STEP
	_prepare_round(career)
	if str(cup.get("winner", "")) != "":
		var champ = world.clubs.get(str(cup["winner"]))
		var champ_name: String = str(champ.name) if champ != null else str(cup["winner"])
		cup["notice"] = "%s: %s are the cup winners." % [str(cup.get("name", "Cup")), champ_name]
		lines.append("Cup: %s won the %s." % [champ_name, str(cup.get("name", "Cup"))])
		if str(cup["winner"]) == user_club:
			career.current_club().board_confidence = mini(100, int(career.current_club().board_confidence) + 5)
	return lines


static func finish(world, career, rng) -> void:
	## Resolves the remaining rounds without user input (season rollover).
	var guard := 0
	while str(career.cup.get("winner", "")) == "" and guard < 16:
		guard += 1
		resolve_round(world, career, rng)


static func rollover(world, career) -> Array:
	## Archives the finished (or unfinished) cup, then starts the next season.
	var lines: Array = []
	if career.cup.is_empty():
		ensure_season(world, career)
	if career.cup.is_empty():
		return lines
	finish(world, career, Rng.new(world.seed_value * 89 + world.season * 313 + 7))
	var cup: Dictionary = career.cup
	var winner_id := str(cup.get("winner", ""))
	var winner_name: String = ""
	if winner_id != "" and world.clubs.has(winner_id):
		winner_name = str(world.clubs[winner_id].name)
	career.cup_history.append({"season": int(cup.get("season", world.season)), "winner": winner_name, "winner_id": winner_id,
		"user_prize": int(cup.get("prize_earned", 0))})
	if career.cup_history.size() > 30:
		career.cup_history = career.cup_history.slice(career.cup_history.size() - 30)
	if winner_name != "":
		lines.append("Cup: %s won the %s." % [winner_name, str(cup.get("name", "cup"))])
	start_season(world, career)
	return lines


static func user_status(career) -> String:
	## One-line state for the UI.
	var cup: Dictionary = career.cup
	if cup.is_empty():
		return "No cup this season."
	var cup_name_str := str(cup.get("name", "Cup"))
	if str(cup.get("winner", "")) != "":
		var champ = career.world.clubs.get(str(cup["winner"]))
		var champ_name: String = str(champ.name) if champ != null else str(cup["winner"])
		return "%s: winner decided - %s." % [cup_name_str, champ_name]
	var rname := round_name(int(cup.get("round_index", 0)), int(cup.get("rounds_total", 0)))
	if bool(cup.get("user_out", false)):
		var exit_round := maxi(0, int(cup.get("round_index", 0)) - 1)
		var exit_name := round_name(exit_round, int(cup.get("rounds_total", 0)))
		return "%s: eliminated in %s (knockout tie decided)." % [cup_name_str, exit_name]
	var tie: Dictionary = user_tie(career)
	if tie.is_empty():
		return "%s: %s (no active tie)." % [cup_name_str, rname]
	var home = career.world.clubs.get(str(tie["home"]))
	var away = career.world.clubs.get(str(tie["away"]))
	var hn: String = str(home.short_name) if home != null else str(tie["home"])
	var an: String = str(away.short_name) if away != null else str(tie["away"])
	var venue := "home" if str(tie["home"]) == str(career.club_id) else "away"
	var opp: String = an if str(tie["home"]) == str(career.club_id) else hn
	return "%s: %s draw - %s v %s (you play %s vs %s; tie decided by penalties if level after 90 minutes)." % [cup_name_str, rname, hn, an, venue, opp]
