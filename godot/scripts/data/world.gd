extends RefCounted
## The generated football world: countries, leagues, clubs and players.

const LeagueData = preload("res://scripts/data/league.gd")
const ClubData = preload("res://scripts/data/club.gd")
const PlayerData = preload("res://scripts/data/player.gd")

var version := 1
var seed_value := 0
var season := 2026
var countries := []       # [{code, name}]
var league_order := []    # league ids in display order
var leagues := {}         # id -> LeagueData
var clubs := {}           # id -> ClubData
var players := {}         # id -> PlayerData


func league(id: String):
	return leagues.get(id)


func club(id: String):
	return clubs.get(id)


func player(id: String):
	return players.get(id)


func clubs_in_league(league_id: String) -> Array:
	var l = leagues.get(league_id)
	if l == null:
		return []
	var out: Array = []
	for cid in l.club_ids:
		if clubs.has(cid):
			out.append(clubs[cid])
	return out


func squad_of(club_id: String) -> Array:
	var c = clubs.get(club_id)
	if c == null:
		return []
	var out: Array = []
	for pid in c.player_ids:
		if players.has(pid):
			out.append(players[pid])
	return out


func top_scorers(league_id: String, limit: int = 10) -> Array:
	var l = leagues.get(league_id)
	if l == null:
		return []
	var list: Array = []
	for cid in l.club_ids:
		var c = clubs.get(cid)
		if c == null:
			continue
		for pid in c.player_ids:
			if players.has(pid):
				var p = players[pid]
				if int(p.season_stats.get("goals", 0)) > 0:
					list.append(p)
	list.sort_custom(func(a, b): return int(a.season_stats.get("goals", 0)) > int(b.season_stats.get("goals", 0)))
	return list.slice(0, limit)


func to_dict() -> Dictionary:
	var ldict := {}
	for lid in leagues.keys():
		ldict[lid] = leagues[lid].to_dict()
	var cdict := {}
	for cid in clubs.keys():
		cdict[cid] = clubs[cid].to_dict()
	var pdict := {}
	for pid in players.keys():
		pdict[pid] = players[pid].to_dict()
	return {
		"version": version, "seed": seed_value, "season": season, "countries": countries.duplicate(true),
		"league_order": league_order.duplicate(), "leagues": ldict, "clubs": cdict, "players": pdict,
	}


static func from_dict(d: Dictionary):
	var w = load("res://scripts/data/world.gd").new()
	w.version = int(d.get("version", 1))
	w.seed_value = int(d.get("seed", 0))
	w.season = int(d.get("season", 2026))
	w.countries = d.get("countries", []).duplicate(true)
	w.league_order = d.get("league_order", []).duplicate()
	for lid in d.get("leagues", {}).keys():
		w.leagues[lid] = LeagueData.from_dict(d["leagues"][lid])
	for cid in d.get("clubs", {}).keys():
		w.clubs[cid] = ClubData.from_dict(d["clubs"][cid])
	for pid in d.get("players", {}).keys():
		w.players[pid] = PlayerData.from_dict(d["players"][pid])
	return w
