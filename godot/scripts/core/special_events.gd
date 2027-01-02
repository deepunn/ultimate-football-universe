extends RefCounted
## Systemic special events: club crises, board statements, supporter events,
## player disputes, transfer surprises, press agendas, young breakthroughs,
## derby hype and season awards. Every event changes real career state (and
## is recorded in `career.special_events`) rather than only printing text.

const LivingWorld = preload("res://scripts/core/living_world.gd")
const Rng = preload("res://scripts/core/rng.gd")

const HISTORY_LIMIT := 40
const EVENT_CHANCE := 0.35
const FIRST_EVENT_ROUND := 2
const COOLDOWN_ROUNDS := 3


static func ensure(career) -> Dictionary:
	if career == null:
		return {}
	var raw = career.get("event_state")
	var state: Dictionary = raw if raw is Dictionary else {}
	if not state.has("next_round"):
		state["next_round"] = FIRST_EVENT_ROUND
	state["next_round"] = maxi(0, int(state.get("next_round", FIRST_EVENT_ROUND)))
	state["last_event"] = str(state.get("last_event", ""))
	state["derby_round"] = int(state.get("derby_round", -1))
	career.set("event_state", state)
	if not (career.get("special_events") is Array):
		career.set("special_events", [])
	return state


static func _history(career) -> Array:
	if career == null:
		return []
	var raw = career.get("special_events")
	return raw if raw is Array else []


static func _record(career, entry: Dictionary) -> void:
	if career == null:
		return
	var history: Array = _history(career)
	history.push_front(entry)
	if history.size() > HISTORY_LIMIT:
		history.resize(HISTORY_LIMIT)
	career.set("special_events", history)


static func _squad_players(world, club) -> Array:
	var out: Array = []
	if world == null or club == null:
		return out
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p != null:
			out.append(p)
	return out


static func _best_player(players: Array):
	var best = null
	for p in players:
		if best == null or int(p.overall) > int(best.overall):
			best = p
	return best


static func _young_prospect(players: Array):
	var best = null
	var best_gap: int = -1
	for p in players:
		if int(p.age) > 23:
			continue
		var gap: int = int(p.potential) - int(p.overall)
		if gap > best_gap:
			best_gap = gap
			best = p
	return best


static func _captain(world, club):
	var best = null
	var best_lead: int = -1
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p == null:
			continue
		var lead: int = int(p.leadership)
		if lead > best_lead:
			best_lead = lead
			best = p
	return best


static func trigger(world, career, kind: String, rng = null) -> Array:
	## Applies one named event immediately and returns news lines. Records the
	## event in career.special_events. Returns [] when the event cannot apply.
	if career == null or career.world == null:
		return []
	var raw_world = world if world != null else career.world
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return []
	var lines: Array = []
	var day: String = str(career.date_string())
	var effects := {}
	match kind:
		"board_crisis":
			club.board_confidence = maxi(0, int(club.board_confidence) - 4)
			club.fan_confidence = maxi(0, int(club.fan_confidence) - 1)
			career.manager_reputation = clampi(int(career.manager_reputation) - 1, 1, 100)
			effects = {"board": -4, "fans": -1, "rep": -1}
			var text := "Club crisis: the board issued a public warning after a run of poor results at %s." % str(club.name)
			lines.append(text)
		"board_backing":
			club.board_confidence = mini(100, int(club.board_confidence) + 3)
			career.manager_reputation = clampi(int(career.manager_reputation) + 1, 1, 100)
			effects = {"board": 3, "rep": 1}
			var text := "Board statement: the chairman publicly backed the manager and the project at %s." % str(club.name)
			lines.append(text)
		"fan_event":
			club.fan_confidence = mini(100, int(club.fan_confidence) + 3)
			effects = {"fans": 3}
			var fan_state_raw = career.get("fan_state")
			if fan_state_raw is Dictionary:
				for g in fan_state_raw.get("groups", []):
					if g is Dictionary:
						g["mood"] = clampi(int(g.get("mood", 50)) + 5, 0, 100)
			var text := "Fan event: supporters organised a community matchday and membership drive at %s." % str(club.name)
			lines.append(text)
		"player_dispute":
			var players: Array = _squad_players(raw_world, club)
			if players.size() < 2:
				return []
			var picker = rng if rng != null else Rng.new(absi(hash(str(club.id))) + players.size())
			var i1: int = int(picker.range_i(0, players.size() - 1))
			var i2: int = int(picker.range_i(0, players.size() - 1))
			if i2 == i1:
				i2 = (i1 + 1) % players.size()
			var p1 = players[i1]
			var p2 = players[i2]
			var reduction := 4
			var captain = _captain(raw_world, club)
			var mediated := false
			if captain != null and str(captain.id) != str(p1.id) and str(captain.id) != str(p2.id) and int(captain.leadership) >= 70:
				reduction = 2
				mediated = true
			p1.morale = clampi(int(p1.morale) - reduction, 1, 99)
			p2.morale = clampi(int(p2.morale) - reduction, 1, 99)
			LivingWorld.adjust_relationship(raw_world, str(p1.id), str(p2.id), -10 if not mediated else -5)
			effects = {"morale": -reduction, "relationship": -10 if not mediated else -5, "mediated": mediated}
			var text := "Dressing room: %s and %s had a heated disagreement at training" % [p1.short_name(), p2.short_name()]
			text += "; the captain stepped in to calm things down." if mediated else "."
			lines.append(text)
		"transfer_surprise":
			var players2: Array = _squad_players(raw_world, club)
			var star = _best_player(players2)
			if star == null:
				return []
			star.morale = clampi(int(star.morale) + 3, 1, 99)
			club.board_confidence = mini(100, int(club.board_confidence) + 1)
			career.manager_reputation = clampi(int(career.manager_reputation) + 1, 1, 100)
			effects = {"morale": 3, "board": 1, "rep": 1}
			var text := "Transfer news: a mystery European club enquired about %s; the club reaffirmed he is not for sale and the squad responded positively." % star.full_name()
			lines.append(text)
		"press_agenda":
			var positive: bool = int(club.board_confidence) >= 55 or int(career.manager_reputation) >= 55
			if positive:
				career.manager_reputation = clampi(int(career.manager_reputation) + 1, 1, 100)
				effects = {"rep": 1}
				lines.append("Press agenda: pundits praised the manager's tactical work ahead of the next round.")
			else:
				career.manager_reputation = maxi(1, int(career.manager_reputation) - 1)
				effects = {"rep": -1}
				lines.append("Press agenda: journalists questioned the manager's long-term plan after a mixed run.")
		"young_breakthrough":
			var players3: Array = _squad_players(raw_world, club)
			var prospect = _young_prospect(players3)
			if prospect == null:
				return []
			prospect.potential = mini(99, maxi(int(prospect.potential), int(prospect.overall)) + 2)
			prospect.morale = clampi(int(prospect.morale) + 3, 1, 99)
			effects = {"potential": 2, "morale": 3}
			lines.append("Academy news: %s impressed in training and raised his potential ceiling." % prospect.full_name())
		"derby_hype":
			var nm: Dictionary = career.next_match()
			var home = nm.get("home") if nm is Dictionary else null
			var away = nm.get("away") if nm is Dictionary else null
			if home == null or away == null:
				return []
			var bonus: float = LivingWorld.rivalry_bonus(str(home.name), str(away.name))
			if bonus <= 0.0:
				return []
			club.fan_confidence = mini(100, int(club.fan_confidence) + 2)
			var players4: Array = _squad_players(raw_world, club)
			for p in players4:
				p.morale = clampi(int(p.morale) + 1, 1, 99)
			effects = {"fans": 2, "morale": 1, "rivalry_bonus": bonus}
			lines.append("Special match: %s vs %s is a derby and the whole city is talking about it." % [str(home.name), str(away.name)])
		_:
			return []
	if lines.is_empty():
		return []
	_record(career, {"season": int(raw_world.season), "date": day, "kind": kind, "text": str(lines[0]), "effects": effects})
	return lines


static func candidates(world, career) -> Array:
	if career == null or career.world == null:
		return []
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return []
	var out: Array = []
	if int(club.board_confidence) < 45 or int(club.fan_confidence) < 40:
		out = ["board_crisis", "player_dispute", "press_agenda"]
	else:
		out = ["board_backing", "fan_event", "transfer_surprise", "press_agenda", "young_breakthrough"]
	# A derby in the next fixture adds a special-match event candidate.
	var nm: Dictionary = career.next_match()
	if nm is Dictionary and not nm.is_empty() and nm.get("home") != null and nm.get("away") != null:
		if LivingWorld.rivalry_bonus(str(nm["home"].name), str(nm["away"].name)) > 0.0:
			out.append("derby_hype")
	return out


static func weekly(world, career, rng) -> Array:
	if career == null or career.world == null or rng == null:
		return []
	if career.season_over():
		return []
	var raw_world = world if world != null else career.world
	var state := ensure(career)
	var league = career.current_league()
	if league == null:
		return []
	var round_idx: int = int(league.round_index)
	if round_idx < int(state.get("next_round", FIRST_EVENT_ROUND)):
		return []
	var roll: float = rng.range_f(0.0, 1.0)
	if roll >= EVENT_CHANCE:
		return []
	var pool: Array = candidates(raw_world, career)
	if pool.is_empty():
		return []
	var last: String = str(state.get("last_event", ""))
	var filtered: Array = []
	for k in pool:
		if str(k) != last:
			filtered.append(k)
	var choices: Array = filtered if not filtered.is_empty() else pool
	var kind: String = str(choices[rng.range_i(0, choices.size() - 1)])
	var lines: Array = trigger(raw_world, career, kind, rng)
	if lines.is_empty():
		return []
	state["last_event"] = kind
	state["next_round"] = round_idx + COOLDOWN_ROUNDS
	return lines


static func season_awards(world, career, final_table: Array, user_pos: int, review: Dictionary) -> Array:
	## End-of-season awards, recorded once per season. Adds a small champion
	## bonus when the user's club wins the league.
	var lines: Array = []
	if career == null or career.world == null:
		return lines
	var raw_world = world if world != null else career.world
	var season: int = int(raw_world.season)
	for entry in _history(career):
		if entry is Dictionary and str(entry.get("kind", "")) == "season_awards" and int(entry.get("season", -1)) == season:
			return lines
	var champion := ""
	if final_table is Array and not final_table.is_empty():
		champion = str(final_table[0].get("club_name", ""))
	var top_scorer := ""
	var top_goals := 0
	var league = career.current_league() if career.has_method("current_league") else null
	if league != null and raw_world != null:
		var scorers: Array = raw_world.top_scorers(str(league.id), 1)
		if not scorers.is_empty():
			var p = scorers[0]
			top_scorer = p.short_name()
			top_goals = int(p.season_stats.get("goals", 0))
	var club = career.current_club() if career.has_method("current_club") else null
	var champion_user: bool = user_pos == 1 and champion != ""
	if champion_user and club != null:
		club.fan_confidence = mini(100, int(club.fan_confidence) + 2)
		career.manager_reputation = clampi(int(career.manager_reputation) + 1, 1, 100)
	var entry := {
		"season": season, "date": str(career.date_string()), "kind": "season_awards",
		"text": "Awards: %s are champions. %s wins the Golden Boot with %d goals." % [champion, top_scorer, top_goals],
		"champion": champion, "user_position": int(user_pos), "top_scorer": top_scorer,
		"top_goals": top_goals, "objective_met": bool(review.get("met", false)),
		"champion_user": champion_user,
		"effects": {"fans": 2 if champion_user else 0, "rep": 1 if champion_user else 0},
	}
	_record(career, entry)
	lines.append(str(entry["text"]))
	if top_scorer != "":
		lines.append("Awards: %s finished as the league's top scorer." % top_scorer)
	return lines


static func on_season_rollover(career) -> void:
	## Resets per-season cooldowns while keeping the event archive.
	if career == null:
		return
	var state := ensure(career)
	state["next_round"] = FIRST_EVENT_ROUND
	state["last_event"] = ""
	state["derby_round"] = -1
