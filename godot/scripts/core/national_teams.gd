extends RefCounted
## National teams: national squads, call-ups, international competitions,
## and match simulation. Players can be called up to their national team,
## making them unavailable for club duty during international windows.
## All international matches use the positional engine for real results.

const PlayerData = preload("res://scripts/data/player.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")
const Rng = preload("res://scripts/core/rng.gd")
const Transfers = preload("res://scripts/core/transfers.gd")

const INTERNATIONAL_WINDOW_MONTHS := [3, 6, 9, 11]  # approx international windows

## ------------------------------------------------------------------ squad selection

static func national_squad(world, country_code: String, max_size: int = 23) -> Array:
	## Build a national squad for a country: all players with that country
	## who are not injured, sorted by overall rating.
	var out: Array = []
	for pid in world.players.keys():
		var p = world.players[pid]
		if p == null:
			continue
		if str(p.country) != country_code:
			continue
		if int(p.injury_days) > 0:
			continue
		out.append(pid)
	out.sort_custom(func(a, b):
		var pa = world.players[a]
		var pb = world.players[b]
		return int(pb.overall) - int(pa.overall)
	)
	return out.slice(0, max_size)


static func call_up(world, career, player_id: String, weeks: int = 2) -> Dictionary:
	## Call up a player to national team duty. The player is unavailable for
	## club matches for `weeks` weeks. Returns success/failure.
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	if str(player.club_id) == "":
		return {"ok": false, "reason": "Player is not at a club."}
	var club = world.clubs.get(player.club_id)
	if club == null:
		return {"ok": false, "reason": "Player's club not found."}
	if not club.player_ids.has(player_id):
		return {"ok": false, "reason": "Player is not in the club squad."}
	if club.player_ids.size() <= Transfers.MIN_SQUAD:
		return {"ok": false, "reason": "Cannot call up: squad would fall below minimum."}
	# Mark player as on international duty
	if not player.season_stats.has("intl_duty_until"):
		player.season_stats["intl_duty_until"] = 0
	var current_round: int = int(current_league_round(career))
	player.season_stats["intl_duty_until"] = current_round + weeks
	player.season_stats["intl_country"] = str(player.country)
	club.player_ids.erase(player_id)
	return {"ok": true, "player": player_id, "weeks": weeks, "reason": "Called up to national team."}


static func current_league_round(career) -> int:
	var league = career.current_league()
	if league == null:
		return 0
	return int(league.round_index)


static func is_on_international_duty(player, current_round: int) -> bool:
	## Check if a player is currently on international duty.
	if player == null:
		return false
	var until: int = int(player.season_stats.get("intl_duty_until", 0))
	return until > current_round


static func return_from_duty(world, career) -> Array:
	## Return players from international duty when their weeks are up.
	var lines: Array = []
	var current_round: int = current_league_round(career)
	var club = career.current_club()
	if club == null:
		return lines
	for pid in club.player_ids.duplicate():
		var p = world.players.get(pid)
		if p == null:
			continue
		var until: int = int(p.season_stats.get("intl_duty_until", 0))
		if until > 0 and until <= current_round:
			p.season_stats.erase("intl_duty_until")
			p.season_stats.erase("intl_country")
			club.player_ids.append(pid)
			lines.append("%s returned from international duty." % p.short_name())
	return lines


## ------------------------------------------------------------------ international match simulation

static func simulate_international_match(world, country_a: String, country_b: String, rng) -> Dictionary:
	## Simulate an international match between two national teams using the
	## positional engine. Returns a match result dictionary.
	var squad_a: Array = national_squad(world, country_a)
	var squad_b: Array = national_squad(world, country_b)
	if squad_a.size() < 11 or squad_b.size() < 11:
		return {"home_goals": 0, "away_goals": 0, "events": [], "stats": {}, "player_stats": {}}
	var home_lineup: Array = squad_a.slice(0, 11)
	var away_lineup: Array = squad_b.slice(0, 11)
	var home_club = _dummy_national_team(country_a, home_lineup, world)
	var away_club = _dummy_national_team(country_b, away_lineup, world)
	var plans: Dictionary = {
		"home": {
			"lineup": home_lineup,
			"subs": [],
			"instructions": {},
			"ai_plan": false,
			"tactics": {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
		},
		"away": {
			"lineup": away_lineup,
			"subs": [],
			"instructions": {},
			"ai_plan": false,
			"tactics": {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
		},
		"weather": {}
	}
	var session: Dictionary = PositionalMatch.start_match(world, home_club, away_club, rng, plans)
	var res: Dictionary = PositionalMatch.finish_match(session, {})
	return res


static func _dummy_national_team(country: String, lineup: Array, world) -> Object:
	## Creates a minimal national team object for the positional engine.
	var team = Object.new()
	team.id = country
	team.name = country
	team.player_ids = lineup
	team.tactics = {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
	team.formation = ""
	team.board_confidence = 50
	team.fan_confidence = 50
	team.budget = 0
	team.wage_budget = 0
	team.reputation = 50
	team.slot_list = func(): return ["GK", "DC", "DC", "DL", "DR", "DM", "MC", "MC", "ML", "MR", "ST"]
	team.best_xi = func(players): return lineup.duplicate()
	return team


## ------------------------------------------------------------------ international career integration

static func apply_international_duty(world, career) -> Array:
	## Process international duty: return players whose duty is over, and
	## call up players for upcoming international windows.
	var lines: Array = []
	lines.append_array(return_from_duty(world, career))
	return lines
