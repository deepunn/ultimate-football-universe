extends RefCounted
## National teams: national squads, call-ups, international competitions,
## and match simulation. Players can be called up to their national team,
## making them unavailable for club duty during international windows.
## All international matches use the positional engine for real results.

const PlayerData = preload("res://scripts/data/player.gd")
const ClubData = preload("res://scripts/data/club.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")
const Rng = preload("res://scripts/core/rng.gd")
const Transfers = preload("res://scripts/core/transfers.gd")

const INTERNATIONAL_WINDOW_MONTHS := [3, 6, 9, 11]  # approx international windows

## ------------------------------------------------------------------ squad selection

static func national_squad(world, country_code: String, max_size: int = 23) -> Array:
	## Build a national squad for a country: all players with that country
	## who are not injured, sorted by overall rating.
	var out: Array = []
	if world == null:
		return out
	for pid in world.players.keys():
		var p = world.players[pid]
		if p == null:
			continue
		if str(p.country) != str(country_code):
			continue
		if int(p.injury_days) > 0:
			continue
		out.append(pid)
	out.sort_custom(func(a, b):
		var pa = world.players[a]
		var pb = world.players[b]
		return int(pa.overall) > int(pb.overall)
	)
	if max_size <= 0:
		return out
	return out.slice(0, mini(max_size, out.size()))


static func call_up(world, career, player_id: String, weeks: int = 2) -> Dictionary:
	## Call up a player to national team duty. The player is unavailable for
	## club matches for `weeks` weeks. Returns success/failure.
	if world == null or career == null:
		return {"ok": false, "reason": "Career state unavailable."}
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
	var current_round: int = int(current_league_round(career))
	if is_on_international_duty(player, current_round):
		return {"ok": false, "reason": "Player is already on international duty."}
	if club.player_ids.size() <= Transfers.MIN_SQUAD:
		return {"ok": false, "reason": "Cannot call up: squad would fall below minimum."}
	# Mark player as on international duty and temporarily remove from club squad.
	player.season_stats["intl_duty_until"] = current_round + maxi(1, int(weeks))
	player.season_stats["intl_country"] = str(player.country)
	player.season_stats["intl_club_id"] = str(club.id)
	club.player_ids.erase(player_id)
	world.invalidate_strength(str(club.id))
	return {"ok": true, "player": player_id, "weeks": maxi(1, int(weeks)), "reason": "Called up to national team."}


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
	if world == null or career == null:
		return lines
	var current_round: int = current_league_round(career)
	var club = career.current_club()
	if club == null:
		return lines
	# Scan world players because called-up players are temporarily removed from
	# club.player_ids to make them unavailable for club matches.
	for pid in world.players.keys():
		var p = world.players.get(pid)
		if p == null:
			continue
		var until: int = int(p.season_stats.get("intl_duty_until", 0))
		if until <= 0 or until > current_round:
			continue
		var duty_club_id: String = str(p.season_stats.get("intl_club_id", p.club_id))
		if duty_club_id != str(club.id):
			continue
		# Only return to the same club; if the player moved, just clear duty flags.
		p.season_stats.erase("intl_duty_until")
		p.season_stats.erase("intl_country")
		p.season_stats.erase("intl_club_id")
		if str(p.club_id) == str(club.id):
			if not club.player_ids.has(pid):
				club.player_ids.append(pid)
				world.invalidate_strength(str(club.id))
				lines.append("%s returned from international duty." % p.short_name())
		else:
			# Player no longer belongs to this club; avoid forcing them back.
			pass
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
	## Uses ClubData so properties are real (plain Object cannot hold dynamic fields).
	var team = ClubData.new()
	team.id = str(country)
	team.name = str(country)
	team.short_name = str(country)
	team.country = str(country)
	team.player_ids = lineup.duplicate()
	team.tactics = {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
	team.formation = ""
	team.board_confidence = 50
	team.fan_confidence = 50
	team.budget = 0
	team.wage_budget = 0
	team.reputation = 50
	return team


## ------------------------------------------------------------------ international career integration

static func apply_international_duty(world, career) -> Array:
	## Process international duty: return players whose duty is over, and
	## call up players for upcoming international windows.
	var lines: Array = []
	lines.append_array(return_from_duty(world, career))
	return lines
