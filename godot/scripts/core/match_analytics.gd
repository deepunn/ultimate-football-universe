extends RefCounted
## Match analytics computed from real simulation data (events, stats, timeline).
## Nothing is fabricated: every number comes from the positional match engine.
## Heatmaps, passing networks, xG/xA, PPDA and opponent weaknesses are derived
## from the recorded match result dictionary produced by PositionalMatch.

const HALF_L := 52.5
const HALF_W := 34.0
const HEAT_GRID := 12   # cells across the half-pitch width; full pitch = 2*HEAT_GRID

## Round a float to d decimal places (GDScript round() takes only 1 arg).
static func _round_d(v: float, d: int) -> float:
	var p: float = pow(10.0, float(d))
	return round(v * p) / p


static func _is_tr() -> bool:
	return str(TranslationServer.get_locale()).to_lower().begins_with("tr")


static func _player_name(match: Dictionary, pid: String) -> String:
	for pr in match.get("player_ratings", []):
		if str(pr.get("id", "")) == pid:
			var sname: String = str(pr.get("short_name", "")).strip_edges()
			if sname != "":
				return sname
			var n: String = str(pr.get("name", "")).strip_edges()
			if n != "":
				return n
	return pid

## ------------------------------------------------------------------ shared helpers

static func _event_side(ev: Dictionary) -> String:
	## Events carry "home"/"away" as text; older/merged data may carry 0/1.
	var t = ev.get("team", "")
	if typeof(t) == TYPE_INT or typeof(t) == TYPE_FLOAT:
		return "home" if int(t) == 0 else "away"
	return str(t)


static func _slot_for_player(match: Dictionary, pid: String) -> int:
	## Rig slot (0..21) for a player id: home XI 0..10, away XI 11..21.
	if pid.is_valid_int():
		return int(pid)
	for key in ["lineups", "end_lineups"]:
		var lu: Dictionary = match.get(key, {})
		var home_lu: Array = lu.get("home", [])
		for i in range(home_lu.size()):
			if str(home_lu[i]) == pid:
				return i
		var away_lu: Array = lu.get("away", [])
		for i in range(away_lu.size()):
			if str(away_lu[i]) == pid:
				return 11 + i
	return -1


static func _pass_receiver_id(match: Dictionary, ev: Dictionary) -> String:
	## Receiver of a pass event: direct id when present, else resolve the
	## engine's slot index using the half (second half swaps ends).
	var direct: String = str(ev.get("pass_to_id", ""))
	if direct != "":
		return direct
	var idx: int = int(ev.get("pass_to", -1))
	if idx < 0 or idx >= 22:
		return ""
	var side: String = _event_side(ev)
	var first_half: bool = int(ev.get("minute", 0)) < 45
	# First half: home XI is slots 0..10, away XI slots 11..21.
	# Second half (ends swapped): home XI is slots 11..21, away XI slots 0..10.
	var li: int = -1
	if side == "home":
		li = idx if first_half else idx - 11
	else:
		li = idx - 11 if first_half else idx
	var arr: Array = match.get("lineups", {}).get(side, [])
	if li >= 0 and li < arr.size():
		return str(arr[li])
	return ""


## ------------------------------------------------------------------ heatmap

static func player_heatmap(match: Dictionary, pid: String) -> Array:
	## Returns a HEAT_GRID x HEAT_GRID grid of visit counts for one player
	## across the full pitch (x: -HALF_W..HALF_W, y: -HALF_L..HALF_L).
	var grid: Array = []
	for r in range(HEAT_GRID * 2):
		var row: Array = []
		for c in range(HEAT_GRID * 2):
			row.append(0)
		grid.append(row)
	var tl: Dictionary = match.get("timeline", {})
	var frames: PackedFloat32Array = tl.get("players", PackedFloat32Array())
	var nframes: int = frames.size() / 44
	if nframes == 0:
		return grid
	var slot: int = _slot_for_player(match, pid)
	if slot < 0 or slot >= 22:
		return grid
	var stride: int = 44
	var base: int = slot * 2
	for f in range(nframes):
		var o: int = f * stride
		var x: float = frames[o + base]
		var y: float = frames[o + base + 1]
		var cx: int = clampi(int((x + HALF_W) / (HALF_W * 2.0) * float(HEAT_GRID * 2)), 0, HEAT_GRID * 2 - 1)
		var cy: int = clampi(int((y + HALF_L) / (HALF_L * 2.0) * float(HEAT_GRID * 2)), 0, HEAT_GRID * 2 - 1)
		grid[cy][cx] += 1
	return grid


static func team_heatmap(match: Dictionary, side: String) -> Array:
	## Aggregate heatmap for all 11 players of a side (home=0, away=1).
	var grid: Array = []
	for r in range(HEAT_GRID * 2):
		var row: Array = []
		for c in range(HEAT_GRID * 2):
			row.append(0)
		grid.append(row)
	var tl: Dictionary = match.get("timeline", {})
	var frames: PackedFloat32Array = tl.get("players", PackedFloat32Array())
	var nframes: int = frames.size() / 44
	if nframes == 0:
		return grid
	var side_idx: int = 0 if side == "home" else 1
	var start: int = side_idx * 11
	var end: int = start + 11
	var stride: int = 44
	for f in range(nframes):
		var o: int = f * stride
		for s in range(start, end):
			var base: int = s * 2
			var x: float = frames[o + base]
			var y: float = frames[o + base + 1]
			var cx: int = clampi(int((x + HALF_W) / (HALF_W * 2.0) * float(HEAT_GRID * 2)), 0, HEAT_GRID * 2 - 1)
			var cy: int = clampi(int((y + HALF_L) / (HALF_L * 2.0) * float(HEAT_GRID * 2)), 0, HEAT_GRID * 2 - 1)
			grid[cy][cx] += 1
	return grid


## ------------------------------------------------------------------ passing network

static func passing_network(match: Dictionary, side: String) -> Dictionary:
	## Build a passing network from pass events: nodes = players (by id), edges
	## = completed passes between them with count and total xG-weighted value.
	var events: Array = match.get("events", [])
	var nodes: Dictionary = {}
	var edges: Dictionary = {}
	var ratings: Array = match.get("player_ratings", [])
	for pr in ratings:
		var pid: String = str(pr["id"])
		if str(pr["team"]) != side:
			continue
		nodes[pid] = {"id": pid, "name": str(pr.get("short_name", pid)), "x": 0.0, "y": 0.0,
			"passes": 0, "received": 0}
	# Use pass event locations for node positions (passer x,z at pass time).
	for ev in events:
		if str(ev.get("type", "")) != "pass":
			continue
		if _event_side(ev) != side:
			continue
		var frm: String = str(ev.get("player", ""))
		var to: String = _pass_receiver_id(match, ev)
		if frm == "" or to == "":
			continue
		var xg: float = float(ev.get("xg", 0.0))
		var ex: float = float(ev.get("x", 0.0))
		var ez: float = float(ev.get("z", 0.0))
		var tx: float = float(ev.get("pass_ex", ex))
		var tz: float = float(ev.get("pass_ez", ez))
		if not nodes.has(frm):
			nodes[frm] = {"id": frm, "name": str(ev.get("text", "").split("->")[0].strip_edges()), "x": ex, "y": ez, "passes": 0, "received": 0}
		if not nodes.has(to):
			nodes[to] = {"id": to, "name": str(ev.get("text", "").split("->")[1].strip_edges()) if ev.get("text", "").find("->") >= 0 else to, "x": tx, "y": tz, "passes": 0, "received": 0}
		var n: Dictionary = nodes[frm]
		n["passes"] = int(n.get("passes", 0)) + 1
		n["x"] = ex
		n["y"] = ez
		var r: Dictionary = nodes[to]
		r["received"] = int(r.get("received", 0)) + 1
		r["x"] = tx
		r["y"] = tz
		var key: String = frm + "|" + to
		if not edges.has(key):
			edges[key] = {"from": frm, "to": to, "count": 0, "xg": 0.0}
		var e: Dictionary = edges[key]
		e["count"] = int(e.get("count", 0)) + 1
		e["xg"] = float(e.get("xg", 0.0)) + xg
	var out_nodes: Array = []
	for pid in nodes.keys():
		out_nodes.append(nodes[pid].duplicate())
	var out_edges: Array = []
	for k in edges.keys():
		out_edges.append(edges[k].duplicate())
	return {"nodes": out_nodes, "edges": out_edges}


## ------------------------------------------------------------------ xG / xA

static func _is_shot_event(ev: Dictionary) -> bool:
	var etype: String = str(ev.get("type", ""))
	return etype == "goal" or etype == "miss" or etype == "save"


static func _shot_belongs_to_side(ev: Dictionary, side: String) -> bool:
	## Goal/miss events carry the shooting side; save events carry the defending
	## side (the keeper who made the save), so a save counts as a shot for the
	## opposing side.
	if not _is_shot_event(ev):
		return false
	var event_side: String = _event_side(ev)
	if str(ev.get("type", "")) == "save":
		return event_side != side
	return event_side == side


static func shot_map(match: Dictionary, side: String) -> Dictionary:
	## Returns all shot events for a side with xG, outcome and location.
	## Locations use the presentation convention: x in [-22, 22], z in [0, 105].
	var events: Array = match.get("events", [])
	var shots: Array = []
	for ev in events:
		if not _shot_belongs_to_side(ev, side):
			continue
		var etype: String = str(ev.get("type", ""))
		var xg: float = float(ev.get("xg", 0.0))
		shots.append({"minute": int(ev.get("minute", 0)), "player": str(ev.get("player", "")),
			"x": float(ev.get("x", 0.0)), "z": float(ev.get("z", 0.0)),
			"xg": xg, "type": etype, "assist": str(ev.get("assist", ""))})
	return {"shots": shots, "total_xg": _round_d(float(match.get("stats", {}).get(side, {}).get("xg", 0.0)), 2)}


static func team_summary(match: Dictionary, side: String) -> Dictionary:
	## Aggregate team stats plus xA for a side.
	var side_idx: int = 0 if side == "home" else 1
	var st: Dictionary = match.get("stats", {}).get(side, {})
	var ratings: Array = match.get("player_ratings", [])
	var xa: float = 0.0
	var xg: float = 0.0
	var shots: int = 0
	var on_target: int = 0
	var passes: int = 0
	var completed: int = 0
	var tackles: int = 0
	for pr in ratings:
		if str(pr["team"]) != side:
			continue
		xa += float(pr.get("xa", 0.0))
		xg += float(pr.get("xg", 0.0)) if pr.has("xg") else 0.0
		shots += int(pr.get("shots", 0))
		passes += int(pr.get("passes", 0))
		tackles += int(pr.get("tackles", 0))
	on_target = int(st.get("on_target", 0))
	passes = int(st.get("passes", 0))
	completed = int(st.get("completed", 0))
	tackles = int(st.get("tackles", 0))
	var acc: float = 0.0
	if passes > 0:
		acc = _round_d(100.0 * float(completed) / float(passes), 1)
	var ppda: float = 0.0
	var opp_passes: float = float(st.get("opp_passes_own_half", 0.0))
	var def_actions: float = float(st.get("def_actions_opp_half", 0.0))
	if opp_passes > 0:
		ppda = _round_d(def_actions / opp_passes, 2)
	if ppda <= 0.0:
		ppda = float(st.get("ppda", 0.0))
	if st.has("xa"):
		xa = float(st.get("xa", xa))
	return {"possession": int(st.get("possession", 50)), "shots": int(st.get("shots", shots)),
		"on_target": on_target, "xg": float(st.get("xg", xg)), "xa": _round_d(xa, 2),
		"passes": passes, "completed": completed, "accuracy": acc,
		"fouls": int(st.get("fouls", 0)), "corners": int(st.get("corners", 0)),
		"tackles": tackles, "saves": int(st.get("saves", 0)), "ppda": ppda,
		"third_man": int(st.get("third_man", 0))}


## ------------------------------------------------------------------ opponent weaknesses

static func opponent_weaknesses(match: Dictionary, side: String) -> Dictionary:
	## Infer opponent weak zones from where the user side's shots originate.
	var events: Array = match.get("events", [])
	var shot_zones: Array = []
	for ev in events:
		if _shot_belongs_to_side(ev, side):
			shot_zones.append({"x": float(ev.get("x", 0.0)), "z": float(ev.get("z", 0.0)),
				"xg": float(ev.get("xg", 0.0)), "type": str(ev.get("type", ""))})
	var opp_side: String = "away" if side == "home" else "home"
	var opp_st: Dictionary = match.get("stats", {}).get(opp_side, {})
	var opp_ppda: float = float(opp_st.get("ppda", 0.0))
	if opp_ppda <= 0.0 and float(opp_st.get("opp_passes_own_half", 0)) > 0.0:
		opp_ppda = _round_d(float(opp_st.get("def_actions_opp_half", 0)) / float(opp_st.get("opp_passes_own_half", 0)), 2)
	return {"shots": shot_zones, "opp_passes_own_half": int(opp_st.get("opp_passes_own_half", 0)),
		"def_actions_opp_half": int(opp_st.get("def_actions_opp_half", 0)),
		"ppda": opp_ppda}


## ------------------------------------------------------------------ match report

static func match_report(match: Dictionary, user_club_id: String) -> Dictionary:
	## Build a written-style match report entirely from real simulation data.
	var is_home: bool = str(match.get("home_id", "")) == str(user_club_id)
	var ours: int = int(match.get("home_goals", 0)) if is_home else int(match.get("away_goals", 0))
	var theirs: int = int(match.get("away_goals", 0)) if is_home else int(match.get("home_goals", 0))
	var outcome: String = "win" if ours > theirs else ("loss" if ours < theirs else "draw")
	var home_name: String = str(match.get("home_name", "Home"))
	var away_name: String = str(match.get("away_name", "Away"))
	var weather: Dictionary = match.get("weather", {})
	var tr: bool = _is_tr()
	var summary: Array = []
	var scoreline: String = "%s %d-%d %s" % [home_name, int(match.get("home_goals", 0)), int(match.get("away_goals", 0)), away_name]
	if tr:
		summary.append("Maç sonucu: %s" % scoreline)
	else:
		summary.append("Full time: %s" % scoreline)
	if not weather.is_empty():
		var w_label: String = str(weather.get("label", "Clear"))
		var w_temp: int = int(weather.get("temp_c", 15))
		if tr:
			summary.append("Hava durumu: %s, %d\u00b0C." % [w_label, w_temp])
		else:
			summary.append("Conditions: %s, %d\u00b0C." % [w_label, w_temp])
	# Goals
	var goals: Array = []
	for ev in match.get("events", []):
		if ev.get("type") == "goal":
			var scorer: String = _player_name(match, str(ev.get("player", "")))
			goals.append("%s %d'" % [scorer, int(ev.get("minute", 0))])
	if not goals.is_empty():
		if tr:
			summary.append("Goller: " + ", ".join(goals))
		else:
			summary.append("Goals: " + ", ".join(goals))
	# Key stats (from the same team summary the analytics tables use)
	var u_sum: Dictionary = team_summary(match, "home" if is_home else "away")
	var poss: int = int(u_sum.get("possession", 50))
	var shots: int = int(u_sum.get("shots", 0))
	var on_target: int = int(u_sum.get("on_target", 0))
	var xg: float = float(u_sum.get("xg", 0.0))
	var xa: float = float(u_sum.get("xa", 0.0))
	var completed: int = int(u_sum.get("completed", 0))
	var passes: int = int(u_sum.get("passes", 0))
	var acc: float = float(u_sum.get("accuracy", 0.0))
	var fouls: int = int(u_sum.get("fouls", 0))
	var corners: int = int(u_sum.get("corners", 0))
	var ppda: float = float(u_sum.get("ppda", 0.0))
	if tr:
		summary.append("Topa sahip olma: %%%d · Şut: %d (%d isabet) · xG: %.2f · xA: %.2f · Pas: %d/%d (%%%.0f isabet) · Faul: %d · Korner: %d · PPDA: %.2f"
			% [poss, shots, on_target, xg, xa, completed, passes, acc, fouls, corners, ppda])
		match outcome:
			"win":
				summary.append("Genel değerlendirme: Takım, oyunun kontrolünü elinde tutarak hak edilmiş bir galibiyet aldı.")
			"loss":
				summary.append("Genel değerlendirme: Sonuç olumsuz olsa da maçın verileri, iyileştirilmesi gereken alanları net biçimde ortaya koyuyor.")
			_:
				summary.append("Genel değerlendirme: Dengeli geçen mücadelede iki takım da belirgin bir üstünlük sağlayamadı.")
	else:
		summary.append("Possession: %d%% · Shots: %d (%d on target) · xG: %.2f · xA: %.2f · Passes: %d/%d (%.0f%% accuracy) · Fouls: %d · Corners: %d · PPDA: %.2f"
			% [poss, shots, on_target, xg, xa, completed, passes, acc, fouls, corners, ppda])
		match outcome:
			"win":
				summary.append("Overall assessment: The team controlled key phases and earned a deserved win.")
			"loss":
				summary.append("Overall assessment: The result went against us, but the underlying numbers point to clear areas for improvement.")
			_:
				summary.append("Overall assessment: It was a balanced contest, with neither side creating a decisive edge.")
	# MOTM
	var motm_id: String = str(match.get("motm", ""))
	var motm_name: String = ""
	var motm_rating: float = 0.0
	for pr in match.get("player_ratings", []):
		if str(pr["id"]) == motm_id:
			motm_name = str(pr.get("short_name", motm_id))
			motm_rating = float(pr.get("rating", 0.0))
			break
	if motm_name != "":
		if tr:
			summary.append("Maçın oyuncusu: %s (%.1f puan)." % [motm_name, motm_rating])
		else:
			summary.append("Player of the Match: %s (rating %.1f)." % [motm_name, motm_rating])
	return {"outcome": outcome, "ours": ours, "theirs": theirs, "summary": summary,
		"home_name": home_name, "away_name": away_name}
