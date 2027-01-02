extends RefCounted
## Club rivalries, derby records, season archives, legends and historical
## records. State lives on `career.club_history` with safe defaults so older
## saves load without migration. Nothing here consumes RNG or changes the
## existing news/finance flow unless the caller publishes returned text.

const Rng = preload("res://scripts/core/rng.gd")


static func _stable_hash(text: String) -> int:
	var h: int = 2166136261
	for i in range(text.length()):
		h = int((h ^ text.unicode_at(i)) & 0xffffffff)
		h = int((h * 16777619) & 0xffffffff)
	return h


static func ensure(career) -> Dictionary:
	if career == null:
		return {}
	var raw = career.get("club_history")
	var state: Dictionary = (raw as Dictionary).duplicate(true) if raw is Dictionary else {}
	if not (state.get("rivals") is Array):
		state["rivals"] = []
	if not (state.get("seasons") is Array):
		state["seasons"] = []
	if not (state.get("champions") is Array):
		state["champions"] = []
	if not (state.get("legends") is Array):
		state["legends"] = []
	if not (state.get("records") is Dictionary):
		state["records"] = {}
	var rec: Dictionary = state["records"]
	if not (rec.get("biggest_win") is Dictionary):
		rec["biggest_win"] = {}
	if not (rec.get("heaviest_loss") is Dictionary):
		rec["heaviest_loss"] = {}
	rec["best_finish"] = maxi(0, int(rec.get("best_finish", 0)))
	rec["titles"] = maxi(0, int(rec.get("titles", 0)))
	rec["seasons_archived"] = maxi(0, int(rec.get("seasons_archived", 0)))
	rec["highest_points"] = maxi(0, int(rec.get("highest_points", 0)))
	rec["biggest_win_margin"] = maxi(0, int(rec.get("biggest_win_margin", 0)))
	rec["heaviest_loss_margin"] = maxi(0, int(rec.get("heaviest_loss_margin", 0)))
	state["records"] = rec
	state["rival_club_id"] = str(state.get("rival_club_id", ""))
	state["rival_league_id"] = str(state.get("rival_league_id", ""))
	career.set("club_history", state)
	return state


static func _rival_entry(career, club_id: String, club_name: String) -> Dictionary:
	var state := ensure(career)
	for r in state.get("rivals", []):
		if r is Dictionary and str(r.get("club_id", "")) == str(club_id):
			return r
	var entry := {
		"club_id": str(club_id), "club_name": str(club_name),
		"played": 0, "wins": 0, "draws": 0, "losses": 0,
		"gf": 0, "ga": 0, "last_results": [],
	}
	state["rivals"].append(entry)
	career.set("club_history", state)
	return entry


static func ensure_rivals(world, career) -> Array:
	## Seeds two deterministic rival clubs from the user's league when needed.
	if career == null:
		return []
	var state := ensure(career)
	var club = career.current_club() if career.has_method("current_club") else null
	if world == null or club == null:
		return state.get("rivals", [])
	var league_id: String = str(club.league_id)
	if str(state.get("rival_league_id", "")) == league_id and not state.get("rivals", []).is_empty():
		return state["rivals"]
	var league = world.leagues.get(league_id)
	if league == null:
		return state.get("rivals", [])
	var pool: Array = []
	for cid in league.club_ids:
		var cid_s: String = str(cid)
		if cid_s == str(club.id) or not world.clubs.has(cid_s):
			continue
		var c = world.clubs[cid_s]
		var diff: int = absi(int(c.reputation) - int(club.reputation))
		# Stable pseudo-random salt so rivals vary by save, not just table order.
		var salt: int = _stable_hash("%s|%s|%d" % [str(club.id), cid_s, int(world.seed_value)]) % 17
		pool.append({"club": c, "rank": diff * 3 + salt})
	pool.sort_custom(func(a, b):
		if int(a["rank"]) != int(b["rank"]):
			return int(a["rank"]) < int(b["rank"])
		return str(a["club"].id) < str(b["club"].id))
	var existing := {}
	for r in state.get("rivals", []):
		if r is Dictionary:
			existing[str(r.get("club_id", ""))] = true
	state["rivals"] = []
	state["rival_club_id"] = ""
	state["rival_league_id"] = league_id
	var picked := 0
	for item in pool:
		if picked >= 2:
			break
		var c = item["club"]
		var keep: Dictionary = {}
		for old in ensure(career).get("rivals", []):
			if old is Dictionary and str(old.get("club_id", "")) == str(c.id):
				keep = old
				break
		var entry: Dictionary = keep if not keep.is_empty() else {
			"club_id": str(c.id), "club_name": str(c.name),
			"played": 0, "wins": 0, "draws": 0, "losses": 0,
			"gf": 0, "ga": 0, "last_results": [],
		}
		entry["club_name"] = str(c.name)
		state["rivals"].append(entry)
		if picked == 0:
			state["rival_club_id"] = str(c.id)
		picked += 1
	career.set("club_history", state)
	return state["rivals"]


static func rivals(world, career) -> Array:
	return ensure_rivals(world, career)


static func is_rival(world, career, club_id: String) -> bool:
	for r in ensure_rivals(world, career):
		if str(r.get("club_id", "")) == str(club_id):
			return true
	return false


static func is_derby(world, career, home_id: String, away_id: String) -> bool:
	## A derby is any match between the user's club and one of its rivals.
	if career == null:
		return false
	var user_id: String = str(career.get("club_id")) if career.get("club_id") != null else ""
	if user_id == "":
		var club = career.current_club() if career.has_method("current_club") else null
		user_id = str(club.id) if club != null else ""
	for pair in [[str(home_id), str(away_id)], [str(away_id), str(home_id)]]:
		if pair[0] == user_id and is_rival(world, career, pair[1]):
			return true
	return false


static func record_result(world, career, res: Dictionary) -> Dictionary:
	## Updates derby and record book state after a simulated match.
	## Silent: does not add news or consume RNG.
	if career == null or not (res is Dictionary):
		return {}
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return {}
	var user_id: String = str(club.id)
	var home_id: String = str(res.get("home_id", ""))
	var away_id: String = str(res.get("away_id", ""))
	if home_id != user_id and away_id != user_id:
		return {}
	var is_home: bool = home_id == user_id
	var ours: int = int(res.get("home_goals", 0)) if is_home else int(res.get("away_goals", 0))
	var theirs: int = int(res.get("away_goals", 0)) if is_home else int(res.get("home_goals", 0))
	var state := ensure(career)
	var rec: Dictionary = state["records"]
	var result: Dictionary = {}
	# Derby update when the opponent is a rival.
	var opp_id: String = away_id if is_home else home_id
	var rivals_list: Array = ensure_rivals(world, career)
	for r in rivals_list:
		if r is Dictionary and str(r.get("club_id", "")) == opp_id:
			r["played"] = int(r.get("played", 0)) + 1
			r["gf"] = int(r.get("gf", 0)) + ours
			r["ga"] = int(r.get("ga", 0)) + theirs
			if ours > theirs:
				r["wins"] = int(r.get("wins", 0)) + 1
			elif ours < theirs:
				r["losses"] = int(r.get("losses", 0)) + 1
			else:
				r["draws"] = int(r.get("draws", 0)) + 1
			var recent: Array = r.get("last_results", [])
			if not (recent is Array):
				recent = []
			var opp_name: String = str(r.get("club_name", "Rival"))
			var home_name: String = str(club.name) if is_home else opp_name
			var away_name: String = opp_name if is_home else str(club.name)
			recent.push_front({
				"date": str(career.date_string()), "season": int(world.season) if world != null else 0,
				"home": home_name, "away": away_name,
				"hg": int(res.get("home_goals", 0)), "ag": int(res.get("away_goals", 0)),
			})
			if recent.size() > 8:
				recent.resize(8)
			r["last_results"] = recent
			result = {"derby": true, "rival_id": opp_id, "rival_name": opp_name}
			break
	if state.get("rivals", []) != rivals_list:
		state["rivals"] = rivals_list
	# Record book: biggest win and heaviest loss by margin.
	var margin: int = ours - theirs
	if margin > 0 and margin > int(rec.get("biggest_win_margin", 0)):
		rec["biggest_win_margin"] = margin
		rec["biggest_win"] = {
			"season": int(world.season) if world != null else int(career.date_year),
			"score": "%d-%d" % [ours, theirs],
			"opponent_id": opp_id,
			"opponent_name": _club_name(world, opp_id),
			"margin": margin,
		}
	if margin < 0 and -margin > int(rec.get("heaviest_loss_margin", 0)):
		rec["heaviest_loss_margin"] = -margin
		rec["heaviest_loss"] = {
			"season": int(world.season) if world != null else int(career.date_year),
			"score": "%d-%d" % [ours, theirs],
			"opponent_id": opp_id,
			"opponent_name": _club_name(world, opp_id),
			"margin": -margin,
		}
	state["records"] = rec
	career.set("club_history", state)
	return result


static func _club_name(world, club_id: String) -> String:
	if world != null and world.clubs.has(str(club_id)):
		return str(world.clubs[str(club_id)].name)
	return str(club_id)


static func archive_season(world, career, final_table: Array, user_pos: int, champion: String) -> Dictionary:
	## Stores a season summary (position, points, top scorer/assists in the
	## user's league, champion) and refreshes club legends. Idempotent for the
	## same season: re-archiving updates the existing entry.
	if career == null:
		return {}
	var state := ensure(career)
	ensure_rivals(world, career)
	state = ensure(career)
	var season: int = int(world.season) if world != null else int(career.date_year)
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return {}
	var row := {}
	if final_table is Array:
		for r in final_table:
			if r is Dictionary and bool(r.get("is_user", false)):
				row = r
				break
	var objective_met := false
	if career.season_archive is Array and not career.season_archive.is_empty():
		var last_entry = career.season_archive[career.season_archive.size() - 1]
		if last_entry is Dictionary and int(last_entry.get("season", -1)) == season:
			objective_met = bool(last_entry.get("objective_met", false))
	var entry := {
		"season": season,
		"club_id": str(club.id),
		"club_name": str(club.name),
		"position": int(user_pos) if int(user_pos) > 0 else int(row.get("pos", 0)),
		"points": int(row.get("pts", 0)),
		"played": int(row.get("played", 0)),
		"won": int(row.get("won", 0)),
		"drawn": int(row.get("drawn", 0)),
		"lost": int(row.get("lost", 0)),
		"gf": int(row.get("gf", 0)),
		"ga": int(row.get("ga", 0)),
		"champion": str(champion),
		"objective_met": objective_met,
		"top_scorer": _league_leader(world, club, "goals"),
		"top_assists": _league_leader(world, club, "assists"),
	}
	var replaced := false
	for i in range(state["seasons"].size()):
		if state["seasons"][i] is Dictionary and int(state["seasons"][i].get("season", -1)) == season:
			state["seasons"][i] = entry
			replaced = true
			break
	if not replaced:
		state["seasons"].append(entry)
		if state["seasons"].size() > 30:
			state["seasons"].pop_front()
	# Champions archive.
	var champ_entry := {"season": season, "champion": str(champion), "club_position": int(entry["position"])}
	var champ_exists := false
	for i in range(state["champions"].size()):
		if state["champions"][i] is Dictionary and int(state["champions"][i].get("season", -1)) == season:
			state["champions"][i] = champ_entry
			champ_exists = true
			break
	if not champ_exists:
		state["champions"].append(champ_entry)
		if state["champions"].size() > 30:
			state["champions"].pop_front()
	# Records.
	var rec: Dictionary = state["records"]
	var pos: int = int(entry["position"])
	if pos > 0 and (int(rec.get("best_finish", 0)) == 0 or pos < int(rec.get("best_finish", 0))):
		rec["best_finish"] = pos
	if pos == 1:
		rec["titles"] = int(rec.get("titles", 0)) + (0 if replaced else 1)
	if int(entry["points"]) > int(rec.get("highest_points", 0)):
		rec["highest_points"] = int(entry["points"])
	rec["seasons_archived"] = state["seasons"].size()
	state["records"] = rec
	_update_legends(world, career, state, club)
	state["updated_season"] = season
	career.set("club_history", state)
	return entry


static func _league_leader(world, user_club, stat_key: String) -> Dictionary:
	## Finds the top scorer/assist provider in the user's league. Scans only
	## the clubs in that league (keeps rollover work bounded).
	if world == null or user_club == null:
		return {}
	var league = world.leagues.get(str(user_club.league_id))
	if league == null:
		return {}
	var best: Dictionary = {}
	var best_val := 0
	var ids: Array = league.club_ids.duplicate()
	ids.sort()
	for cid in ids:
		var c = world.clubs.get(str(cid))
		if c == null or not (c.player_ids is Array):
			continue
		for pid in c.player_ids:
			var p = world.players.get(str(pid))
			if p == null:
				continue
			var v: int = int(p.season_stats.get(stat_key, 0)) if p.season_stats is Dictionary else 0
			if v > best_val or (v == best_val and v > 0 and str(pid) < str(best.get("player_id", "zzzz"))):
				best_val = v
				best = {
					"player_id": str(pid), "name": p.short_name(), "club_id": str(c.id),
					"club_name": str(c.name), "value": v,
				}
	return best


static func _update_legends(world, career, state: Dictionary, club) -> void:
	if world == null or club == null or not (club.player_ids is Array):
		return
	var candidates: Array = []
	for pid in club.player_ids:
		var p = world.players.get(str(pid))
		if p == null:
			continue
		var cs: Dictionary = p.career_stats if p.career_stats is Dictionary else {}
		var goals: int = int(cs.get("goals", 0))
		var apps: int = int(cs.get("apps", 0))
		var score: int = goals * 4 + apps + int(p.overall) / 2 + int(p.leadership) / 6
		candidates.append({"player": p, "score": score, "goals": goals, "apps": apps})
	candidates.sort_custom(func(a, b):
		if int(a["score"]) != int(b["score"]):
			return int(a["score"]) > int(b["score"])
		return str(a["player"].id) < str(b["player"].id))
	var legends: Array = state["legends"]
	for i in range(mini(3, candidates.size())):
		var c = candidates[i]
		var p = c["player"]
		var found := -1
		for j in range(legends.size()):
			if legends[j] is Dictionary and str(legends[j].get("player_id", "")) == str(p.id):
				found = j
				break
		var entry := {
			"player_id": str(p.id), "name": p.full_name(), "club_id": str(club.id),
			"overall": int(p.overall), "peak_overall": int(p.overall),
			"career_goals": int(c["goals"]), "career_apps": int(c["apps"]),
			"legacy_score": int(c["score"]),
		}
		if found >= 0:
			var old: Dictionary = legends[found]
			entry["peak_overall"] = maxi(int(old.get("peak_overall", 0)), int(p.overall))
			legends[found] = entry
		else:
			legends.append(entry)
	legends.sort_custom(func(a, b):
		if int(a.get("legacy_score", 0)) != int(b.get("legacy_score", 0)):
			return int(a.get("legacy_score", 0)) > int(b.get("legacy_score", 0))
		return str(a.get("player_id", "")) < str(b.get("player_id", "")))
	if legends.size() > 12:
		legends.resize(12)
	state["legends"] = legends


static func derby_for(career, rival_id: String) -> Dictionary:
	for r in ensure(career).get("rivals", []):
		if r is Dictionary and str(r.get("club_id", "")) == str(rival_id):
			return r
	return {}


static func seasons(career) -> Array:
	return ensure(career).get("seasons", [])


static func champions(career) -> Array:
	return ensure(career).get("champions", [])


static func legends(career) -> Array:
	return ensure(career).get("legends", [])


static func records(career) -> Dictionary:
	return ensure(career).get("records", {})


static func summary(career) -> Dictionary:
	var state := ensure(career)
	var rival_names: Array = []
	for r in state.get("rivals", []):
		if r is Dictionary:
			rival_names.append(str(r.get("club_name", "")))
	var rec: Dictionary = state.get("records", {})
	var title_legend := ""
	if not state.get("legends", []).is_empty() and state["legends"][0] is Dictionary:
		title_legend = str(state["legends"][0].get("name", ""))
	return {
		"rivals": rival_names,
		"seasons_archived": int(rec.get("seasons_archived", 0)),
		"best_finish": int(rec.get("best_finish", 0)),
		"titles": int(rec.get("titles", 0)),
		"highest_points": int(rec.get("highest_points", 0)),
		"top_legend": title_legend,
	}
