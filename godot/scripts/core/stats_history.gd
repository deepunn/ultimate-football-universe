extends RefCounted
## Historical statistics: season-by-season archive, club/league records,
## season comparisons and career leaderboards. State lives on
## `career.stats_history` with safe defaults and does not consume RNG.

const Rng = preload("res://scripts/core/rng.gd")


static func ensure(career) -> Dictionary:
	if career == null:
		return {}
	var raw = career.get("stats_history")
	var state: Dictionary = (raw as Dictionary).duplicate(true) if raw is Dictionary else {}
	if not (state.get("seasons") is Array):
		state["seasons"] = []
	if not (state.get("records") is Dictionary):
		state["records"] = {}
	var rec: Dictionary = state["records"]
	rec["seasons_archived"] = maxi(0, int(rec.get("seasons_archived", 0)))
	rec["best_finish"] = maxi(0, int(rec.get("best_finish", 0)))
	rec["highest_points"] = maxi(0, int(rec.get("highest_points", 0)))
	rec["most_goals"] = maxi(0, int(rec.get("most_goals", 0)))
	rec["top_scorer_goals"] = maxi(0, int(rec.get("top_scorer_goals", 0)))
	rec["titles"] = maxi(0, int(rec.get("titles", 0)))
	if not (rec.get("top_scorer") is Dictionary):
		rec["top_scorer"] = {}
	state["records"] = rec
	career.set("stats_history", state)
	return state


static func _league_leader(world, league, stat_key: String) -> Dictionary:
	if world == null or league == null:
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
					"club_name": str(c.name), "goals": v if stat_key == "goals" else 0,
					"assists": v if stat_key == "assists" else 0, "value": v,
				}
	return best


static func archive_season(world, career, final_table: Array, user_pos: int, champion: String) -> Dictionary:
	## Stores the completed season and updates historical records. Idempotent
	## for the same season number.
	if career == null or world == null:
		return {}
	var state := ensure(career)
	var season: int = int(world.season)
	var club = career.current_club() if career.has_method("current_club") else null
	var league = career.current_league() if career.has_method("current_league") else null
	if club == null or league == null:
		return {}
	var row := {}
	if final_table is Array:
		for r in final_table:
			if r is Dictionary and bool(r.get("is_user", false)):
				row = r
				break
	var pos: int = int(user_pos) if int(user_pos) > 0 else int(row.get("pos", 0))
	var entry := {
		"season": season,
		"club_id": str(club.id),
		"club_name": str(club.name),
		"league_name": str(league.name),
		"position": pos,
		"played": int(row.get("played", 0)),
		"won": int(row.get("won", 0)),
		"drawn": int(row.get("drawn", 0)),
		"lost": int(row.get("lost", 0)),
		"gf": int(row.get("gf", 0)),
		"ga": int(row.get("ga", 0)),
		"pts": int(row.get("pts", 0)),
		"champion": str(champion),
		"top_scorer": _league_leader(world, league, "goals"),
		"top_assists": _league_leader(world, league, "assists"),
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
	var rec: Dictionary = state["records"]
	if pos > 0 and (int(rec.get("best_finish", 0)) == 0 or pos < int(rec.get("best_finish", 0))):
		rec["best_finish"] = pos
	if pos == 1:
		rec["titles"] = int(rec.get("titles", 0)) + (0 if replaced else 1)
	if int(entry["pts"]) > int(rec.get("highest_points", 0)):
		rec["highest_points"] = int(entry["pts"])
	if int(entry["gf"]) > int(rec.get("most_goals", 0)):
		rec["most_goals"] = int(entry["gf"])
	var ts: Dictionary = entry.get("top_scorer", {})
	if not ts.is_empty() and int(ts.get("goals", 0)) > int(rec.get("top_scorer_goals", 0)):
		rec["top_scorer_goals"] = int(ts.get("goals", 0))
		rec["top_scorer"] = {
			"name": str(ts.get("name", "")), "goals": int(ts.get("goals", 0)),
			"season": season, "club_name": str(ts.get("club_name", "")),
		}
	rec["seasons_archived"] = state["seasons"].size()
	state["records"] = rec
	career.set("stats_history", state)
	return entry


static func seasons(career) -> Array:
	return ensure(career).get("seasons", [])


static func season_entry(career, season: int) -> Dictionary:
	for s in ensure(career).get("seasons", []):
		if s is Dictionary and int(s.get("season", -1)) == int(season):
			return s
	return {}


static func compare(career, season_a: int, season_b: int) -> Dictionary:
	## Compares two archived seasons. Deltas are season_b minus season_a, so a
	## negative position delta means an improvement in league standing.
	var a: Dictionary = season_entry(career, season_a)
	var b: Dictionary = season_entry(career, season_b)
	if a.is_empty() or b.is_empty():
		return {"ok": false, "reason": "Both seasons must be archived to compare."}
	return {
		"ok": true,
		"season_a": season_a, "season_b": season_b,
		"position_delta": int(b.get("position", 0)) - int(a.get("position", 0)),
		"points_delta": int(b.get("pts", 0)) - int(a.get("pts", 0)),
		"gf_delta": int(b.get("gf", 0)) - int(a.get("gf", 0)),
		"ga_delta": int(b.get("ga", 0)) - int(a.get("ga", 0)),
		"won_delta": int(b.get("won", 0)) - int(a.get("won", 0)),
		"top_scorer_a": a.get("top_scorer", {}),
		"top_scorer_b": b.get("top_scorer", {}),
	}


static func records(career) -> Dictionary:
	return ensure(career).get("records", {})


static func player_leaders(world, career, limit: int = 10) -> Dictionary:
	## Current-season and career leaders for the user's club squad.
	var out := {"season_goals": [], "season_assists": [], "career_apps": [], "career_goals": []}
	if world == null or career == null:
		return out
	var club = career.current_club()
	if club == null:
		return out
	var rows: Array = []
	for pid in club.player_ids:
		var p = world.players.get(str(pid))
		if p == null:
			continue
		var ss: Dictionary = p.season_stats if p.season_stats is Dictionary else {}
		var cs: Dictionary = p.career_stats if p.career_stats is Dictionary else {}
		rows.append({
			"player_id": str(p.id), "name": p.short_name(),
			"season_goals": int(ss.get("goals", 0)), "season_assists": int(ss.get("assists", 0)),
			"season_apps": int(ss.get("apps", 0)),
			"career_goals": int(cs.get("goals", 0)), "career_apps": int(cs.get("apps", 0)),
		})
	var specs := [
		["season_goals", "season_goals"], ["season_assists", "season_assists"],
		["career_apps", "career_apps"], ["career_goals", "career_goals"],
	]
	for spec in specs:
		var key: String = str(spec[0])
		var sorted_rows: Array = rows.duplicate()
		sorted_rows.sort_custom(func(x, y):
			if int(x[key]) != int(y[key]):
				return int(x[key]) > int(y[key])
			return str(x["player_id"]) < str(y["player_id"]))
		out[key] = sorted_rows.slice(0, maxi(1, int(limit)))
	return out


static func summary(career) -> Dictionary:
	var state := ensure(career)
	var rec: Dictionary = state.get("records", {})
	var ts: Dictionary = rec.get("top_scorer", {})
	var top_text := "-"
	if not ts.is_empty():
		top_text = "%s (%d, %d)" % [str(ts.get("name", "-")), int(ts.get("goals", 0)), int(ts.get("season", 0))]
	return {
		"seasons_archived": int(rec.get("seasons_archived", 0)),
		"best_finish": int(rec.get("best_finish", 0)),
		"titles": int(rec.get("titles", 0)),
		"highest_points": int(rec.get("highest_points", 0)),
		"most_goals": int(rec.get("most_goals", 0)),
		"top_scorer": top_text,
	}
