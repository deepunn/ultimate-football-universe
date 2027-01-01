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
	if world == null or world.players == null:
		return out
	for pid in world.players.keys():
		var p = world.players.get(pid)
		if p == null:
			continue
		if str(p.country) != str(country_code):
			continue
		if int(p.injury_days) > 0:
			continue
		out.append(pid)
	out.sort_custom(func(a, b):
		var pa = world.players.get(a)
		var pb = world.players.get(b)
		var oa: int = int(pa.overall) if pa != null else -1
		var ob: int = int(pb.overall) if pb != null else -1
		if oa != ob:
			return oa > ob
		return str(a) < str(b)
	)
	if max_size <= 0:
		return out
	return out.slice(0, mini(max_size, out.size()))


static func call_up(world, career, player_id: String, weeks: int = 2) -> Dictionary:
	## Call up a player to national team duty. The player is unavailable for
	## club matches for `weeks` weeks. Returns success/failure.
	if world == null or career == null:
		return {"ok": false, "reason": "Career state unavailable."}
	if world.players == null or world.clubs == null:
		return {"ok": false, "reason": "Career state unavailable."}
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	if str(player.club_id) == "":
		return {"ok": false, "reason": "Player is not at a club."}
	var club = world.clubs.get(str(player.club_id))
	if club == null:
		return {"ok": false, "reason": "Player's club not found."}
	var roster = club.player_ids
	if roster == null:
		roster = []
	if not roster.has(player_id):
		return {"ok": false, "reason": "Player is not in the club squad."}
	var current_round: int = current_league_round(career)
	if is_on_international_duty(player, current_round):
		return {"ok": false, "reason": "Player is already on international duty."}
	if roster.size() <= Transfers.MIN_SQUAD:
		return {"ok": false, "reason": "Cannot call up: squad would fall below minimum."}
	# Mark player as on international duty and temporarily remove from club squad.
	if not (player.season_stats is Dictionary):
		player.season_stats = {}
	player.season_stats["intl_duty_until"] = current_round + maxi(1, int(weeks))
	player.season_stats["intl_country"] = str(player.country)
	player.season_stats["intl_club_id"] = str(club.id)
	roster.erase(player_id)
	club.player_ids = roster
	if world.has_method("invalidate_strength"):
		world.invalidate_strength(str(club.id))
	return {"ok": true, "player": player_id, "weeks": maxi(1, int(weeks)), "reason": "Called up to national team."}


static func current_league_round(career) -> int:
	if career == null or not career.has_method("current_league"):
		return 0
	var league = career.current_league()
	if league == null:
		return 0
	return int(league.round_index)


static func duty_until(player) -> int:
	## Explicit helper: returns the round index until which duty lasts (0 = none).
	if player == null:
		return 0
	var stats = player.season_stats
	if not (stats is Dictionary):
		return 0
	return int(stats.get("intl_duty_until", 0))


static func has_international_duty_metadata(player) -> bool:
	## True when any international-duty marker is present (timer or metadata).
	if player == null:
		return false
	var stats = player.season_stats
	if not (stats is Dictionary):
		return false
	return int(stats.get("intl_duty_until", 0)) > 0 or stats.has("intl_country") or stats.has("intl_club_id")


static func clear_international_duty_flags(player) -> void:
	## Explicit helper: clears all international-duty metadata from a player.
	if player == null:
		return
	var stats = player.season_stats
	if not (stats is Dictionary):
		return
	stats.erase("intl_duty_until")
	stats.erase("intl_country")
	stats.erase("intl_club_id")


static func _duty_club_id(player) -> String:
	## Explicit helper: club that owns the player's duty/return rights.
	if player == null:
		return ""
	var stats = player.season_stats
	if stats is Dictionary:
		var stored: String = str(stats.get("intl_club_id", ""))
		if stored != "":
			return stored
	return str(player.club_id)


static func _club(world, club_id: String):
	if world == null or world.clubs == null or str(club_id) == "":
		return null
	return world.clubs.get(str(club_id))


static func _restore_player_to_club_roster(world, club, player_id: String) -> bool:
	## Restores a player to a club roster if missing. Returns true when restored.
	if club == null or str(player_id) == "":
		return false
	var roster = club.player_ids
	if roster == null:
		roster = []
	if not roster.has(player_id):
		roster.append(player_id)
		club.player_ids = roster
		if world != null and world.has_method("invalidate_strength"):
			world.invalidate_strength(str(club.id))
		return true
	return false


static func _remove_player_from_club_roster(world, club, player_id: String) -> bool:
	## Removes a player from a club roster if present. Returns true when removed.
	if club == null or str(player_id) == "":
		return false
	var roster = club.player_ids
	if roster == null:
		return false
	if roster.has(player_id):
		roster.erase(player_id)
		club.player_ids = roster
		if world != null and world.has_method("invalidate_strength"):
			world.invalidate_strength(str(club.id))
		return true
	return false


static func is_on_international_duty(player, current_round: int) -> bool:
	## Check if a player is currently on international duty.
	var until: int = duty_until(player)
	return until > int(current_round)


static func return_from_duty(world, career) -> Array:
	## Return players from international duty when their weeks are up.
	## Global: applies to all clubs, not just the user's current club.
	var lines: Array = []
	if world == null or career == null or world.players == null:
		return lines
	var current_round: int = current_league_round(career)
	# Scan world players because called-up players are temporarily removed from
	# club.player_ids to make them unavailable for club matches.
	for pid in world.players.keys():
		var p = world.players.get(pid)
		if p == null:
			continue
		var until: int = duty_until(p)
		if until > current_round:
			continue
		if until <= 0:
			# No active timer; defensively clear stale duty metadata if present.
			if has_international_duty_metadata(p):
				clear_international_duty_flags(p)
			continue
		var duty_club_id: String = str(_duty_club_id(p))
		# Clear duty flags regardless of whether we can restore roster membership.
		clear_international_duty_flags(p)
		if duty_club_id == "":
			continue
		# Only return to the same club; if the player moved, do not force them back.
		if str(p.club_id) != duty_club_id:
			continue
		var club = _club(world, duty_club_id)
		if club == null:
			continue
		if _restore_player_to_club_roster(world, club, pid):
			lines.append("%s returned from international duty." % p.short_name())
	return lines


static func reconcile_duty_rosters(world, career) -> Array:
	## Restore roster consistency after save/load.
	## - Active duty: player must be absent from their duty club roster (club_id unchanged).
	## - Expired duty: clear flags and restore player to their duty club roster.
	## Global: applies to all clubs.
	var lines: Array = []
	if world == null or career == null or world.players == null:
		return lines
	var current_round: int = current_league_round(career)
	for pid in world.players.keys():
		var pid_str: String = str(pid)
		if pid_str == "":
			continue
		var p = world.players.get(pid)
		if p == null:
			continue
		var until: int = duty_until(p)
		if until <= 0:
			# No active/expired duty marker; nothing to reconcile.
			# Defensive cleanup if stale metadata exists without a timer.
			if has_international_duty_metadata(p):
				clear_international_duty_flags(p)
			continue

		var duty_club_id: String = str(_duty_club_id(p))
		var club = _club(world, duty_club_id)

		if until > current_round:
			# Active duty: ensure removed from duty club roster.
			# If player moved clubs or the duty club entry was removed, clear stale duty flags.
			if duty_club_id == "" or str(p.club_id) != duty_club_id or club == null:
				clear_international_duty_flags(p)
				continue
			if not (p.season_stats is Dictionary):
				p.season_stats = {}
			p.season_stats["intl_duty_until"] = until
			p.season_stats["intl_club_id"] = duty_club_id
			_remove_player_from_club_roster(world, club, pid_str)
			continue

		# Duty expired: clear flags and restore to duty club if appropriate.
		clear_international_duty_flags(p)
		if club == null or duty_club_id == "":
			continue
		if str(p.club_id) != duty_club_id:
			continue
		if _restore_player_to_club_roster(world, club, pid_str):
			lines.append("%s returned from international duty." % p.short_name())
	return lines


static func clear_duty_for_season_boundary(world) -> Array:
	## Clear all international duty flags at a season boundary and restore players.
	## Use when season/round counters reset so stale duty state does not leak.
	var lines: Array = []
	if world == null or world.players == null:
		return lines
	for pid in world.players.keys():
		var pid_str: String = str(pid)
		if pid_str == "":
			continue
		var p = world.players.get(pid)
		if p == null:
			continue
		if not has_international_duty_metadata(p):
			continue
		var duty_club_id: String = str(_duty_club_id(p))
		# Clear duty flags regardless of whether roster restoration is possible.
		clear_international_duty_flags(p)
		if duty_club_id == "":
			continue
		if str(p.club_id) != duty_club_id:
			continue
		var club = _club(world, duty_club_id)
		if club == null:
			continue
		if _restore_player_to_club_roster(world, club, pid_str):
			lines.append("%s returned from international duty (season boundary)." % p.short_name())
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
