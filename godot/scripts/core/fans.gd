extends RefCounted
## Fans & stands: supporter groups, satisfaction/trust, protests, tifos and
## matchday atmosphere. State is stored on `career.fan_state`; the club's
## existing `fan_confidence` remains the public trust value that other
## systems already read and write.

const GROUP_TEMPLATES := [
	{"id": "ultras", "name": "Ultras", "influence": 40, "volatility": 6},
	{"id": "season", "name": "Season Ticket Holders", "influence": 30, "volatility": 4},
	{"id": "family", "name": "Family Stand", "influence": 20, "volatility": 2},
	{"id": "away", "name": "Away Travel Club", "influence": 10, "volatility": 5},
]

const TIFO_STYLES := {
	"mosaic": {"label": "Card Mosaic", "cost": 25000, "desc": "A full-stand card display before the next home match."},
	"banner": {"label": "Giant Banner", "cost": 18000, "desc": "A supporter-funded banner across the home end."},
	"flags": {"label": "Flag Wall", "cost": 15000, "desc": "Hundreds of flags and scarves fill the stands."},
}

const HISTORY_LIMIT := 30
const PROTEST_WEEKS := 2


static func ensure(career) -> Dictionary:
	if career == null:
		return {}
	var raw = career.get("fan_state")
	var state: Dictionary = raw if raw is Dictionary else {}
	if not (state.get("groups") is Array) or (state.get("groups") as Array).is_empty():
		state["groups"] = _seed_groups(career)
	if not (state.get("protests") is Array):
		state["protests"] = []
	if not (state.get("tifo") is Dictionary):
		state["tifo"] = {}
	if not (state.get("history") is Array):
		state["history"] = []
	var cap: int = _capacity(career)
	if not state.has("members"):
		state["members"] = int(cap / 10)
	if not state.has("season_tickets"):
		state["season_tickets"] = int(cap * 0.6)
	state["membership_price"] = maxi(1, int(state.get("membership_price", 25)))
	state["members"] = maxi(0, int(state.get("members", 0)))
	state["season_tickets"] = maxi(0, int(state.get("season_tickets", 0)))
	state["next_protest_id"] = maxi(1, int(state.get("next_protest_id", 1)))
	state["last_round"] = int(state.get("last_round", -1))
	career.set("fan_state", state)
	return state


static func _capacity(career) -> int:
	var club = career.current_club() if career != null and career.has_method("current_club") else null
	if club == null:
		return 0
	return maxi(0, int(club.stadium_capacity))


static func _seed_groups(career) -> Array:
	var club = career.current_club() if career != null and career.has_method("current_club") else null
	var base_mood: int = clampi(int(club.fan_confidence), 0, 100) if club != null else 50
	var out: Array = []
	for tpl in GROUP_TEMPLATES:
		out.append({
			"id": str(tpl["id"]),
			"name": str(tpl["name"]),
			"influence": int(tpl["influence"]),
			"volatility": int(tpl["volatility"]),
			"mood": base_mood,
		})
	return out


static func groups(career) -> Array:
	return ensure(career).get("groups", [])


static func _push_history(state: Dictionary, entry: Dictionary) -> void:
	var history: Array = state.get("history", [])
	history.push_front(entry)
	if history.size() > HISTORY_LIMIT:
		history.resize(HISTORY_LIMIT)
	state["history"] = history


static func satisfaction(career) -> int:
	## Blended supporter satisfaction: club trust (70%) plus weighted group
	## mood (30%), reduced while a protest is active.
	if career == null:
		return 50
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return 50
	var state := ensure(career)
	var trust: int = clampi(int(club.fan_confidence), 0, 100)
	var mood_sum: float = 0.0
	var influence_sum: float = 0.0
	for g in state.get("groups", []):
		if not (g is Dictionary):
			continue
		var inf: float = float(maxi(0, int(g.get("influence", 0))))
		mood_sum += float(int(g.get("mood", trust))) * inf
		influence_sum += inf
	var mood_avg: float = (mood_sum / influence_sum) if influence_sum > 0.0 else float(trust)
	var score: float = float(trust) * 0.7 + mood_avg * 0.3
	if not active_protests(career).is_empty():
		score -= 8.0
	return clampi(int(round(score)), 0, 100)


static func active_protests(career) -> Array:
	if career == null:
		return []
	var out: Array = []
	for p in ensure(career).get("protests", []):
		if p is Dictionary and int(p.get("weeks_left", 0)) > 0:
			out.append(p)
	return out


static func active_tifo(career) -> Dictionary:
	if career == null:
		return {}
	var t = ensure(career).get("tifo", {})
	return t if t is Dictionary else {}


static func member_target(career) -> int:
	var cap: int = _capacity(career)
	if cap <= 0:
		return 0
	var sat: float = float(satisfaction(career))
	return int(round(float(cap) * clampf((sat - 20.0) / 180.0, 0.04, 0.45)))


static func season_ticket_target(career) -> int:
	var cap: int = _capacity(career)
	if cap <= 0:
		return 0
	var sat: float = float(satisfaction(career))
	return int(round(float(cap) * clampf(0.35 + (sat - 35.0) / 220.0, 0.25, 0.92)))


static func away_allocation(away_club) -> int:
	if away_club == null:
		return 0
	return clampi(int(float(int(away_club.stadium_capacity)) * 0.05), 500, 5000)


static func record_result(career, res: Dictionary) -> Array:
	## Updates supporter groups after a match. A prepared tifo is consumed at the
	## next home match and boosts fan confidence; active protests react to losses.
	var lines: Array = []
	if career == null or res.is_empty():
		return lines
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return lines
	var state := ensure(career)
	var is_home: bool = str(res.get("home_id", "")) == str(club.id)
	var ours: int = int(res.get("home_goals", 0)) if is_home else int(res.get("away_goals", 0))
	var theirs: int = int(res.get("away_goals", 0)) if is_home else int(res.get("home_goals", 0))
	var delta := 0
	if ours > theirs:
		delta = 1
	elif ours < theirs:
		delta = -1
	for g in state.get("groups", []):
		if not (g is Dictionary):
			continue
		var vol: int = maxi(1, int(g.get("volatility", 3)))
		var move: int = vol if delta > 0 else (-vol if delta < 0 else 0)
		if bool(res.get("match_kind", "league") == "cup"):
			move += 1 if delta > 0 else (-1 if delta < 0 else 0)
		g["mood"] = clampi(int(g.get("mood", 50)) + move, 0, 100)
	var tifo: Dictionary = state.get("tifo", {})
	if is_home and not tifo.is_empty():
		club.fan_confidence = mini(100, int(club.fan_confidence) + 2)
		for g in state.get("groups", []):
			if g is Dictionary:
				g["mood"] = clampi(int(g.get("mood", 50)) + 3, 0, 100)
		var style_label: String = str(tifo.get("label", "Tifo"))
		_push_history(state, {"date": str(career.date_string()), "event": "tifo", "detail": "%s displayed against %s" % [style_label, str(res.get("away_name", res.get("home_name", "")))]})
		state["tifo"] = {}
		lines.append("Fans: the home end unveiled a %s before kick-off." % style_label.to_lower())
	if not active_protests(career).is_empty() and is_home and ours < theirs:
		club.board_confidence = maxi(0, int(club.board_confidence) - 1)
		lines.append("Fans: supporter groups protested after the home defeat.")
	return lines


static func organize_tifo(career, style: String) -> Dictionary:
	if career == null:
		return {"ok": false, "reason": "No active career."}
	if not TIFO_STYLES.has(style):
		return {"ok": false, "reason": "Unknown tifo style."}
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return {"ok": false, "reason": "No active club."}
	var state := ensure(career)
	if not active_tifo(career).is_empty():
		return {"ok": false, "reason": "A tifo is already prepared for the next home match."}
	if satisfaction(career) < 50:
		return {"ok": false, "reason": "Supporter satisfaction is too low to organise a display."}
	var def: Dictionary = TIFO_STYLES[style]
	var cost: int = int(def["cost"])
	if int(club.budget) < cost:
		return {"ok": false, "reason": "Not enough transfer budget (need %s more)." % _short_money(cost - int(club.budget))}
	club.budget = int(club.budget) - cost
	club.fan_confidence = mini(100, int(club.fan_confidence) + 1)
	for g in state.get("groups", []):
		if g is Dictionary:
			g["mood"] = clampi(int(g.get("mood", 50)) + 3, 0, 100)
	var round_now: int = 0
	if career.current_league() != null:
		round_now = int(career.current_league().round_index)
	var entry := {
		"style": style,
		"label": str(def["label"]),
		"cost": cost,
		"created": str(career.date_string()),
		"expires_round": round_now + 4,
	}
	state["tifo"] = entry
	_push_history(state, {"date": str(career.date_string()), "event": "tifo_ordered", "detail": "%s prepared (€%d)" % [str(def["label"]), cost]})
	var text := "Fans: %s has been prepared for the next home match (€%d)." % [str(def["label"]), cost]
	career.add_news(text)
	return {"ok": true, "tifo": entry, "cost": cost, "text": text, "reason": ""}


static func weekly_update(world, career, rng) -> Array:
	## Runs once per match week: protest lifecycle, membership demand, mood
	## drift and spontaneous fan events. Returns news lines; no club budget is
	## silently changed here.
	var lines: Array = []
	if career == null or world == null or rng == null:
		return lines
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return lines
	var state := ensure(career)
	var round_now: int = 0
	if career.current_league() != null:
		round_now = int(career.current_league().round_index)
	# Protest countdown.
	var kept_protests: Array = []
	for raw in state.get("protests", []):
		if not (raw is Dictionary):
			continue
		var protest: Dictionary = raw
		var weeks: int = int(protest.get("weeks_left", 0)) - 1
		if weeks <= 0:
			_push_history(state, {"date": str(career.date_string()), "event": "protest_ended", "detail": str(protest.get("reason", "Supporter protest"))})
			lines.append("Fans: supporter protest has ended.")
		else:
			protest["weeks_left"] = weeks
			kept_protests.append(protest)
	state["protests"] = kept_protests
	# Expire an unused tifo after a few weeks.
	var tifo: Dictionary = state.get("tifo", {})
	if not tifo.is_empty() and round_now > int(tifo.get("expires_round", round_now)):
		state["tifo"] = {}
	# Membership and season ticket demand move gradually toward the target.
	var target_mem: int = member_target(career)
	var mem: int = int(state.get("members", 0))
	if mem < target_mem:
		mem = mini(target_mem, mem + maxi(1, int(ceil(float(target_mem - mem) / 8.0))))
	elif mem > target_mem:
		mem = maxi(target_mem, mem - maxi(1, int(ceil(float(mem - target_mem) / 8.0))))
	state["members"] = mem
	var target_st: int = season_ticket_target(career)
	var st: int = int(state.get("season_tickets", 0))
	if st < target_st:
		st = mini(target_st, st + maxi(1, int(ceil(float(target_st - st) / 10.0))))
	elif st > target_st:
		st = maxi(target_st, st - maxi(1, int(ceil(float(st - target_st) / 10.0))))
	state["season_tickets"] = st
	# Group moods drift gently toward club fan confidence.
	for g in state.get("groups", []):
		if not (g is Dictionary):
			continue
		var mood: int = int(g.get("mood", int(club.fan_confidence)))
		if mood < int(club.fan_confidence):
			g["mood"] = mood + 1
		elif mood > int(club.fan_confidence):
			g["mood"] = mood - 1
	# Spontaneous protest when satisfaction collapses.
	var sat: int = satisfaction(career)
	if sat < 35 and active_protests(career).is_empty():
		var roll: float = rng.range_f(0.0, 1.0)
		if roll < 0.35:
			var pid: int = int(state.get("next_protest_id", 1))
			state["next_protest_id"] = pid + 1
			var reason := "Poor results and rising ticket prices" if sat < 25 else "Discontent with the team's form"
			var protest := {"id": pid, "started": str(career.date_string()), "weeks_left": PROTEST_WEEKS, "reason": reason}
			var protests: Array = state.get("protests", [])
			protests.append(protest)
			state["protests"] = protests
			club.fan_confidence = maxi(0, int(club.fan_confidence) - 2)
			club.board_confidence = maxi(0, int(club.board_confidence) - 2)
			career.manager_reputation = clampi(int(career.manager_reputation) - 1, 1, 100)
			_push_history(state, {"date": str(career.date_string()), "event": "protest_started", "detail": reason})
			lines.append("Fans: organised protest at the stadium — %s." % reason.to_lower())
	# Spontaneous fan display when the mood is high.
	if sat >= 70 and active_tifo(career).is_empty():
		var roll2: float = rng.range_f(0.0, 1.0)
		if roll2 < 0.12:
			var styles: Array = TIFO_STYLES.keys()
			var pick: String = str(styles[rng.range_i(0, styles.size() - 1)])
			var entry := {
				"style": pick,
				"label": str(TIFO_STYLES[pick]["label"]),
				"cost": 0,
				"created": str(career.date_string()),
				"expires_round": round_now + 4,
				"fan_funded": true,
			}
			state["tifo"] = entry
			club.fan_confidence = mini(100, int(club.fan_confidence) + 1)
			_push_history(state, {"date": str(career.date_string()), "event": "fan_event", "detail": "%s organised by supporters" % str(entry["label"])})
			lines.append("Fans: supporters are preparing a %s for the next home match." % str(entry["label"]).to_lower())
	state["last_round"] = round_now
	return lines


static func _short_money(v: int) -> String:
	var a: int = absi(v)
	if a >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if a >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v


static func on_season_rollover(career) -> void:
	## Clears single-season props/protests while keeping supporter groups,
	## membership demand and history across seasons.
	if career == null:
		return
	var state := ensure(career)
	state["tifo"] = {}
	state["protests"] = []
	state["last_round"] = -1
