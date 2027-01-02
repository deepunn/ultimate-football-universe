extends RefCounted
## Positional match simulation: every player on the pitch is an agent with a
## position, stamina and role; the ball is a physical object that players can
## pass, shoot, dribble, intercept and tackle. The result (score, events, stats)
## and the recorded player/ball positions come from this one authoritative
## simulation, so the 3D presentation shows exactly what happened.
##
## Used for the user's match. AI-vs-AI league matches keep using the fast
## statistical engine (MatchEngine) so a whole world round stays cheap.

const Rng = preload("res://scripts/core/rng.gd")
const PlayerData = preload("res://scripts/data/player.gd")
const ClubData = preload("res://scripts/data/club.gd")
const Instructions = preload("res://scripts/core/instructions.gd")
const AiManager = preload("res://scripts/sim/ai_manager.gd")
const PlayerRealism = preload("res://scripts/core/player_realism.gd")

const DT := 1.0                # match seconds per tick
const TICKS := 5400            # 90 minutes
const HALF_TICKS := 2700       # 45 minutes per half
const RECORD_EVERY := 5       # ticks -> recorded position frame
const HALF_L := 52.5
const HALF_W := 34.0
const GOAL_HALF_W := 3.66
const GOAL_H := 2.44
const BALL_R := 0.11
const PENALTY_REBOUND_CHANCE := 0.55
const PENALTY_CENTRE_SHARE := 0.12
const SHORT_CORNER_CHANCE := 0.30
const INDIRECT_FK_CHANCE := 0.35
const REVIEW_MINUTES := [10, 20, 30, 40, 50, 60, 70, 80, 86]

# Extra time: two 15-minute halves (30 minutes total) for cup knockout ties.
# DT=1.0 => 60 ticks/minute, so 15 min = 900 ticks.
const ET_HALF_TICKS := 900       # 15 minutes per extra-time half
const ET_HALF_MINUTES := 15
const PENALTY_SHOOTOUT_KICKS := 5
const PENALTY_SCORE_CHANCE := 0.76
const PENALTY_SUDDEN_DEATH_CHANCE := 0.72

# Referee personalities: affect card/foul thresholds.
# "strict" shows cards more easily, "lenient" lets play flow, "balanced" is neutral.
const REFEREE_PERSONALITIES := {
	"strict": {"yellow_mult": 1.35, "red_mult": 1.25, "foul_tolerance": 0.85},
	"lenient": {"yellow_mult": 0.75, "red_mult": 0.70, "foul_tolerance": 1.20},
	"balanced": {"yellow_mult": 1.00, "red_mult": 1.00, "foul_tolerance": 1.00},
}
const REFEREE_NAMES := ["strict", "lenient", "balanced"]

const ROLE_OF := {
	"GK": "GK", "DC": "DEF", "DL": "DEF", "DR": "DEF", "DM": "MID",
	"MC": "MID", "ML": "MID", "MR": "MID", "AMC": "ATT",
	"AML": "ATT", "AMR": "ATT", "ST": "ATT",
}

const FORMATION_POS := {
	"GK": Vector2(0, -48),
	"DL": Vector2(-26, -32), "DR": Vector2(26, -32),
	"DC1": Vector2(-9, -35), "DC2": Vector2(9, -35), "DC3": Vector2(0, -36),
	"DM1": Vector2(0, -20), "DM2": Vector2(12, -20),
	"ML": Vector2(-24, -10), "MR": Vector2(24, -10),
	"MC1": Vector2(-12, -10), "MC2": Vector2(12, -10), "MC3": Vector2(0, -8),
	"AMC": Vector2(0, 0),
	"AML": Vector2(-24, 8), "AMR": Vector2(24, 8),
	"ST1": Vector2(0, 20), "ST2": Vector2(6, 28),
}

var _world
var _rng
var _players: Array = []       # 22 runtime agents
var _owner := -1               # index of the player controlling the ball, -1 if loose
var _ball := {"pos": Vector3(0, BALL_R, 0), "vel": Vector3.ZERO}
var _last_kicker := -1
var _passer := -1
var _shot_by := -1
var _shot_xg := 0.0
var _shot_active := false
var _shot_saved := false
var _home_goals := 0
var _away_goals := 0
var _events: Array = []
var _home_xi: Array = []
var _away_xi: Array = []
var _home_club
var _away_club
var _stats := {}
var _poss_ticks := [0, 0]
var _frames := PackedFloat32Array()
var _ball_frames := PackedFloat32Array()
var _minute := 0.0
var _pause := 0
var _kickoff_side := 0
var _tick_of_recent_pass := -100
var _last_pass_receiver := -1
var _last_pass_tick := -100
var _mark_cache := {}
var _tac_cache := {}
var _mark_cache_tick := -10
var _kick_tick := -10
var _home_tac := {}
var _away_tac := {}
var _tick_now := 0
var _protection_side := -1
var _protection_until := -1
var _half_start := 0
var _player_stats := {}
var _sub_log: Array = []
var _set_piece := ""
var _set_piece_taker := -1
var _set_piece_mate := -1
var _weather := {}
static var _referee: String = "balanced"  # strict / lenient / balanced
var _injuries: Array = []
var _instr_maps: Array = [{}, {}]   # side -> {player_id: instruction id}
var _ai_instr_side := [false, false] # side -> AI owns the individual instructions
var _third_man_idx := -1            # designated third-man runner in a combination
var _third_man_until := -100
var _pass_is_third_man := false
var _stance := [{}, {}]             # side -> current coach review stance
var _review_history: Array = []
var _review_done := {}
var _score_base := [0, 0]           # aggregate score before this half (reviews only)
var _run_roles := {}                # idx -> off-ball run role for this tick
var _run_prev_roles := {}           # idx -> role last tick (transition counters)
var _run_cooldowns := {}
var _last_gk_release := ""          # "short" / "long" / "counter" (diagnostics)
var _last_assist_passer := -1       # last completed passer to the current owner (xA)
var _last_assist_tick := -100


static func tactic_factors(tac: Dictionary) -> Dictionary:
	## How team instructions feed the positional engine: tempo drives how
	## often players make decisions and how fast they tire, width stretches
	## the shape. Neutral (3) is exactly 1.0 for width/stamina.
	var tempo: int = clampi(int(tac.get("tempo", 3)), 1, 5)
	var width: int = clampi(int(tac.get("width", 3)), 1, 5)
	var press: int = clampi(int(tac.get("pressing", 3)), 1, 5)
	return {
		"decision": clampf(0.5 + float(tempo - 3) * 0.075, 0.25, 0.70),
		"width": clampf(1.0 + float(width - 3) * 0.09, 0.75, 1.25),
		"stamina": clampf((1.0 + float(tempo - 3) * 0.06) * (1.0 + float(press - 3) * 0.05), 0.65, 1.35),
	}


static func simulate(world, home, away, rng, plans_in: Dictionary = {}, extra_time: bool = false) -> Dictionary:
	## Two independently simulated halves with the teams' roles swapped at the
	## break (like changing ends). This keeps every emergent effect symmetric:
	## neither club can benefit from a persistent numerical bias of one side.
	## plans_in optionally carries per-side instructions ("home"/"away"):
	##   {"ai": bool, "ht_subs": [{out, in}], "subs": [{minute, out, in}],
	##    "formation2": "...", "tactics2": {...}, "team_talk": "calm"}
	## "ai" defaults to true, which lets the in-match AI manage substitutions
	## and tactical changes for that side.
	## extra_time: when true and the score is level after 90 minutes, two
	## 15-minute extra-time halves are played; if still level, a penalty
	## shootout decides the winner (cup knockout flow).
	var session: Dictionary = start_match(world, home, away, rng, plans_in)
	var res: Dictionary = finish_match(session, {}, extra_time)
	return res


static func start_match(world, home, away, rng, plans_in: Dictionary = {}) -> Dictionary:
	## Plays the first half and returns a session for finish_match(). The
	## session keeps the same RNG object so the second half continues the same
	## deterministic stream as simulate().
	var S = load("res://scripts/sim/positional_match.gd")
	var InMatchAI = load("res://scripts/sim/in_match_ai.gd")
	var sides := {"home": home, "away": away}
	var pre := {}
	for key in ["home", "away"]:
		pre[key] = InMatchAI.pre_match(world, sides[key], key, plans_in.get(key, {}))
	var hp1 := {}
	for key in ["home", "away"]:
		var subs1: Array = pre[key]["subs"].duplicate(true)
		for s in plans_in.get(key, {}).get("subs", []):
			if int(s.get("minute", 60)) < 45:
				subs1.append(s)
		hp1[key] = {
			"lineup": pre[key]["lineup"], "subs": subs1,
			"instructions": plans_in.get(key, {}).get("instructions", {}),
			"ai_plan": bool(plans_in.get(key, {}).get("ai_plan", false)),
			"live_changes": plans_in.get(key, {}).get("live_changes", []).duplicate(true),
		}
	hp1["weather"] = plans_in.get("weather", {})
	# Referee personality: chosen per match, affects card/foul thresholds.
	_referee = REFEREE_NAMES[absi(hash(home.id + away.id)) % REFEREE_NAMES.size()]
	var first = S.new()
	var r1: Dictionary = first.run_half(world, home, away, rng, 0, hp1)
	return {
		"r1": r1, "pre": pre, "plans_in": plans_in.duplicate(true), "rng": rng,
		"home": home, "away": away, "world": world,
		"referee": _referee,
	}


static func finish_match(session: Dictionary, user_plan: Dictionary = {}, extra_time: bool = false) -> Dictionary:
	## Plays the second half for a session started by start_match() (roles
	## swapped), merges the halves, applies match stats and returns the full
	## result. user_plan may carry:
	##   {"side": "home"/"away", "team_talk": "calm", "ht_subs": [{out, in}]}
	## The team talk changes the second-half tactics and stamina of that side
	## and applies post-match morale to the players who featured.
	## extra_time: when true and the score is level after 90 minutes, two
	## 15-minute extra-time halves are played; if still level, a penalty
	## shootout decides the winner.
	var S = load("res://scripts/sim/positional_match.gd")
	var InMatchAI = load("res://scripts/sim/in_match_ai.gd")
	var TeamTalk = load("res://scripts/core/team_talk.gd")
	var world = session["world"]
	var home = session["home"]
	var away = session["away"]
	var rng = session["rng"]
	var r1: Dictionary = session["r1"]
	var pre: Dictionary = session["pre"]
	var plans_in: Dictionary = session["plans_in"]
	var sides := {"home": home, "away": away}
	var user_side: String = str(user_plan.get("side", ""))
	if user_side == "home" or user_side == "away":
		if not plans_in.has(user_side):
			plans_in[user_side] = {}
		var up: Dictionary = plans_in[user_side]
		if user_plan.has("ht_subs"):
			var merged_ht: Array = up.get("ht_subs", []).duplicate(true)
			for sub in user_plan["ht_subs"]:
				merged_ht.append(sub)
			up["ht_subs"] = merged_ht
		if user_plan.has("formation2") and str(user_plan["formation2"]) != "":
			up["formation2"] = str(user_plan["formation2"])
		if user_plan.has("tactics2") and typeof(user_plan["tactics2"]) == TYPE_DICTIONARY:
			up["tactics2"] = user_plan["tactics2"].duplicate(true)
		if user_plan.has("team_talk") and str(user_plan["team_talk"]) != "":
			up["team_talk"] = str(user_plan["team_talk"])
	var score_h := int(r1["home_goals"])
	var score_a := int(r1["away_goals"])
	# --- second half: arguments are (away, home), so match sides are swapped
	var hp2 := {}
	var ht_plans := {}
	var talk_applied := {}
	for key in ["home", "away"]:
		var half_key := "away" if key == "home" else "home"
		var gf: int = score_h if key == "home" else score_a
		var ga: int = score_a if key == "home" else score_h
		var used := 0
		for sub in r1["subs"]:
			if str(sub.get("team", "")) == key:
				used += 1
		var ht_lineup: Array = r1.get("end_lineups", r1["lineups"]).get(key, r1["lineups"][key])
		var given: Dictionary = plans_in.get(key, {}).duplicate(true)
		# Players sent off in the first half cannot be used or substituted in
		# the second half (their slot stays empty so the team plays short).
		var sent_off: Array = []
		var injured: Array = []
		for ev in r1.get("events", []):
			var etype: String = str(ev.get("type", ""))
			if str(ev.get("team", "")) != key:
				continue
			var eid: String = str(ev.get("player", ""))
			if eid == "":
				continue
			if etype == "red" and not sent_off.has(eid):
				sent_off.append(eid)
			elif etype == "injury" and not injured.has(eid):
				injured.append(eid)
		if not sent_off.is_empty():
			given["sent_off"] = sent_off
		if not injured.is_empty():
			given["injured"] = injured
		var ht: Dictionary = InMatchAI.halftime(world, sides[key], key, gf, ga, ht_lineup, given, used, pre[key]["planned"])
		var talk_id: String = str(given.get("team_talk", ""))
		var eff := {}
		if talk_id != "":
			eff = TeamTalk.effect(talk_id, gf > ga, gf - ga)
			var tactics2: Dictionary = ht["tactics"].duplicate()
			var tdelta: Dictionary = eff.get("tactics", {})
			for tk in tdelta.keys():
				tactics2[tk] = clampi(int(tactics2.get(tk, 3)) + int(tdelta[tk]), 1, 5)
			ht["tactics"] = tactics2
			var sd: float = float(eff.get("stamina", 0.0))
			if not is_zero_approx(sd):
				var stmap: Dictionary = ht["stamina"]
				for sk in stmap.keys():
					stmap[sk] = clampf(float(stmap[sk]) + sd, 0.5, 1.0)
			talk_applied = {"id": str(eff["id"]), "label": str(eff["label"]), "note": str(eff["note"]), "side": key, "tactics": eff["tactics"].duplicate(), "stamina": sd, "result_morale": eff.get("result_morale", {}).duplicate(), "morale": int(eff.get("morale", 0)), "leading": gf > ga}
		var unavailable: Array = sent_off.duplicate()
		for iid in injured:
			if not unavailable.has(iid):
				unavailable.append(iid)
		var instr_second: Dictionary = plans_in.get(key, {}).get("instructions", {})
		if bool(given.get("ai_plan", false)) and ht.has("instructions") and not ht["instructions"].is_empty():
			instr_second = ht["instructions"]
		var second_changes: Array = []
		for ch in given.get("live_changes", []):
			if typeof(ch) == TYPE_DICTIONARY and int(ch.get("minute", 0)) > 45:
				second_changes.append(ch.duplicate(true))
		hp2[half_key] = {
			"lineup": ht["lineup"], "formation": ht["formation"],
			"tactics": ht["tactics"], "stamina": ht["stamina"], "subs": ht["subs"],
			"unavailable": unavailable, "injured": injured,
			"instructions": instr_second,
			"ai_plan": bool(given.get("ai_plan", false)),
			"live_changes": second_changes,
		}
		ht_plans[key] = {"ht_subs": ht["ht_subs"]}
	hp2["weather"] = plans_in.get("weather", {})
	# The second half swaps the ends, so its side 0 is the original away side.
	hp2["start_goals"] = {"home": score_a, "away": score_h}
	var second = S.new()
	var r2: Dictionary = second.run_half(world, away, home, rng, 45, hp2)
	var res: Dictionary = S.merge_halves(r1, r2, home, away, ht_plans, world)
	# A player sent off in the first half cannot appear in later first-half
	# events; drop any stale event after the dismissal (guards injected test
	# scenarios and any ordering edge in recorded events).
	var red_minute := {}
	for ev in r1.get("events", []):
		if str(ev.get("type", "")) == "red":
			var rpid: String = str(ev.get("player", ""))
			if rpid != "" and (not red_minute.has(rpid) or int(ev.get("minute", 0)) < int(red_minute[rpid])):
				red_minute[rpid] = int(ev.get("minute", 0))
	if not red_minute.is_empty():
		var clean_events: Array = []
		for ev in res["events"]:
			var etype: String = str(ev.get("type", ""))
			var eplayer: String = str(ev.get("player", ""))
			if etype != "red" and red_minute.has(eplayer) and int(ev.get("minute", 0)) > int(red_minute[eplayer]) and int(ev.get("minute", 0)) < 45:
				continue
			clean_events.append(ev)
		res["events"] = clean_events
	var defer_world: bool = bool(user_plan.get("defer_world", false))
	if not defer_world:
		# World stats are applied after ET (see below) so ET goals/apps count.
		pass
	if not talk_applied.is_empty():
		var tkey: String = str(talk_applied["side"])
		var tg: int = int(res["home_goals"]) if tkey == "home" else int(res["away_goals"])
		var og: int = int(res["away_goals"]) if tkey == "home" else int(res["home_goals"])
		var dm: int = TeamTalk.post_match_morale(str(talk_applied["id"]), bool(talk_applied["leading"]), tg, og)
		talk_applied["morale"] = dm
		if dm != 0 and not defer_world:
			for pid in res["player_stats"].keys():
				if not world.players.has(pid):
					continue
				var pst: Dictionary = res["player_stats"][pid]
				if int(pst.get("minutes", 0)) > 0 and str(pst.get("team", "")) == tkey:
					var wp = world.players[pid]
					wp.morale = clampi(int(wp.morale) + dm, 0, 100)
		res["team_talk"] = {
			"id": str(talk_applied["id"]), "label": str(talk_applied["label"]), "note": str(talk_applied["note"]),
			"side": tkey, "tactics": talk_applied["tactics"], "stamina": float(talk_applied["stamina"]),
			"morale": dm,
		}
		res["events"].append({"minute": 45.998, "type": "talk", "team": tkey, "player": "", "assist": "", "x": 0.0, "z": 52.5, "text": "Team talk: %s" % str(talk_applied["label"])})
		res["events"].sort_custom(func(a, b): return float(a.get("minute", 0)) < float(b.get("minute", 0)))
	res["weather"] = plans_in.get("weather", {}).duplicate(true)
	# --- Extra time for cup knockout ties ---------------------------------
	if extra_time and int(res["home_goals"]) == int(res["away_goals"]):
		res["went_to_et"] = true
		var et_rng = session["rng"]
		# Build ET plans from the end-of-90 state: carry forward the on-pitch
		# XI (end_lineups), current tactics/instructions/weather, and exclude
		# sent-off or injured players. Use the correct "ai_plan" key.
		var et_plans = {}
		var weather = res.get("weather", plans_in.get("weather", {}))
		for key in ["home", "away"]:
			var end_xi: Array = res.get("end_lineups", {}).get(key, [])
			var end_set: Array = []
			for pid in end_xi:
				var pid_s: String = str(pid)
				# Skip sent-off or injured players from ET.
				var p = world.players.get(pid_s) if world != null else null
				if p != null and int(p.injury_days) > 0:
					continue
				end_set.append(pid_s)
			et_plans[key] = {
				"lineup": end_set,
				"subs": [],
				"instructions": plans_in.get(key, {}).get("instructions", {}).duplicate(true),
				"tactics": plans_in.get(key, {}).get("tactics", {}).duplicate(true),
				"stamina": res.get("stamina", {}),
				"weather": weather.duplicate(true),
				"ai_plan": bool(plans_in.get(key, {}).get("ai_plan", false)),
			}
		# Period 3: home vs away, minute offset 90.
		var et_first = S.new()
		var et_r1 = et_first.run_half(world, home, away, et_rng, 90, et_plans, ET_HALF_TICKS)
		# Period 4: away vs home (sides swapped), minute offset 105.
		var et_second = S.new()
		var et_plans_swapped = {}
		et_plans_swapped["home"] = et_plans["away"]
		et_plans_swapped["away"] = et_plans["home"]
		var et_r2 = et_second.run_half(world, away, home, et_rng, 105, et_plans_swapped, ET_HALF_TICKS)
		# ET goals: et_r1 is home-vs-away, et_r2 is away-vs-home (swap et_r2).
		var et_hg: int = int(et_r1["home_goals"]) + int(et_r2["away_goals"])
		var et_ag: int = int(et_r1["away_goals"]) + int(et_r2["home_goals"])
		res["home_goals"] = int(res["home_goals"]) + et_hg
		res["away_goals"] = int(res["away_goals"]) + et_ag
		res["et_home_goals"] = et_hg
		res["et_away_goals"] = et_ag
		# ET events: et_r1 events are correct; swap et_r2 team labels.
		for ev in et_r1["events"]:
			res["events"].append(ev.duplicate(true))
		for ev in et_r2["events"]:
			var e: Dictionary = ev.duplicate(true)
			e["team"] = "away" if str(e["team"]) == "home" else "home"
			res["events"].append(e)
		res["events"].sort_custom(func(a, b): return float(a.get("minute", 0)) < float(b.get("minute", 0)))
		# ET stats merge (float-safe; swap et_r2 home/away to original home/away).
		for side in ["home", "away"]:
			var other: String = "away" if side == "home" else "home"
			for k in et_r1["stats"][side].keys():
				if k == "possession":
					continue
				var v1: float = float(res["stats"][side].get(k, 0.0))
				var v2: float = float(et_r1["stats"][side].get(k, 0.0))
				var v3: float = float(et_r2["stats"][other].get(k, 0.0))
				res["stats"][side][k] = snappedf(v1 + v2 + v3, 0.01)
		res["stats"]["home"]["possession"] = int(round((float(res["stats"]["home"]["possession"]) + float(et_r1["stats"]["home"]["possession"]) + float(et_r2["stats"]["away"]["possession"])) / 3.0))
		res["stats"]["away"]["possession"] = 100 - int(res["stats"]["home"]["possession"])
		res["stats"]["home"]["xg"] = snappedf(float(res["stats"]["home"]["xg"]) + float(et_r1["stats"]["home"]["xg"]) + float(et_r2["stats"]["away"]["xg"]), 0.01)
		res["stats"]["away"]["xg"] = snappedf(float(res["stats"]["away"]["xg"]) + float(et_r1["stats"]["away"]["xg"]) + float(et_r2["stats"]["home"]["xg"]), 0.01)
		res["added_time_3"] = int(et_r1.get("added_time", 0))
		res["added_time_4"] = int(et_r2.get("added_time", 0))
		# Merge ET player stats into the combined result (float-safe for xG/xA).
		var et_player_stats: Dictionary = {}
		for pid in et_r1.get("player_stats", {}).keys():
			et_player_stats[pid] = et_r1["player_stats"][pid].duplicate(true)
		for pid in et_r2.get("player_stats", {}).keys():
			var pid_s: String = str(pid)
			var st2: Dictionary = et_r2["player_stats"][pid]
			if not et_player_stats.has(pid_s):
				et_player_stats[pid_s] = st2.duplicate(true)
			else:
				var dst: Dictionary = et_player_stats[pid_s]
				dst["minutes"] = int(dst.get("minutes", 0)) + int(st2.get("minutes", 0))
				var acts_src: Dictionary = st2.get("acts", {})
				var acts_dst: Dictionary = dst.get("acts", {})
				for ak in acts_src.keys():
					if typeof(acts_src[ak]) == TYPE_INT or typeof(acts_src[ak]) == TYPE_FLOAT:
						acts_dst[ak] = int(acts_dst.get(ak, 0)) + int(acts_src[ak])
		res["player_stats"] = et_player_stats
		# Merge ET timeline into the combined timeline.
		var et_timeline_players: PackedFloat32Array = et_r1.get("timeline", {}).get("players", PackedFloat32Array())
		var et_timeline_ball: PackedFloat32Array = et_r1.get("timeline", {}).get("ball", PackedFloat32Array())
		var et_t2_players: PackedFloat32Array = et_r2.get("timeline", {}).get("players", PackedFloat32Array())
		var et_t2_ball: PackedFloat32Array = et_r2.get("timeline", {}).get("ball", PackedFloat32Array())
		var cur_tl: Dictionary = res.get("timeline", {})
		var cur_players: PackedFloat32Array = cur_tl.get("players", PackedFloat32Array())
		var cur_ball: PackedFloat32Array = cur_tl.get("ball", PackedFloat32Array())
		cur_players.append_array(et_timeline_players)
		cur_players.append_array(et_t2_players)
		cur_ball.append_array(et_timeline_ball)
		cur_ball.append_array(et_t2_ball)
		cur_tl["players"] = cur_players
		cur_tl["ball"] = cur_ball
		cur_tl["ticks"] = int(cur_tl.get("ticks", 0)) + int(et_r1.get("timeline", {}).get("ticks", 0)) + int(et_r2.get("timeline", {}).get("ticks", 0))
		res["timeline"] = cur_tl
		# Merge ET subs and stamina.
		var et_subs: Array = res.get("subs", []).duplicate(true)
		for sub in et_r1.get("subs", []):
			et_subs.append(sub.duplicate(true))
		for sub in et_r2.get("subs", []):
			var e: Dictionary = sub.duplicate(true)
			# Swap out/in team labels for second ET period.
			et_subs.append(e)
		res["subs"] = et_subs
		var et_stamina: Dictionary = res.get("stamina", {}).duplicate(true)
		for pid in et_r1.get("stamina", {}).keys():
			et_stamina[pid] = et_r1["stamina"][pid]
		for pid in et_r2.get("stamina", {}).keys():
			et_stamina[str(pid)] = et_r2["stamina"][pid]
		res["stamina"] = et_stamina
		# Update end_lineups to ET end-of-period state.
		res["end_lineups"] = {"home": et_r1.get("end_lineups", {}).get("home", []), "away": et_r2.get("end_lineups", {}).get("away", [])}
		# Merge ET plan history.
		var et_plan_history: Array = res.get("plan_history", []).duplicate(true)
		for ph in et_r1.get("plan_history", []):
			et_plan_history.append(ph.duplicate(true))
		for ph in et_r2.get("plan_history", []):
			et_plan_history.append(ph.duplicate(true))
		res["plan_history"] = et_plan_history
		# Final result after extra time.
		var is_draw: bool = int(res["home_goals"]) == int(res["away_goals"])
		res["draw"] = is_draw
		res["is_draw"] = is_draw
		res["winner_id"] = "" if is_draw else str(home.id if int(res["home_goals"]) > int(res["away_goals"]) else away.id)
		res["winner_name"] = "" if is_draw else str(home.name if int(res["home_goals"]) > int(res["away_goals"]) else away.name)
		# Penalties if still level after extra time.
		if is_draw:
			res["went_to_pens"] = true
			var pens: Array = _penalty_shootout(et_rng)
			res["pens_home"] = pens[0]
			res["pens_away"] = pens[1]
			if int(pens[0]) > int(pens[1]):
				res["winner_id"] = home.id
				res["winner_name"] = home.name
			else:
				res["winner_id"] = away.id
				res["winner_name"] = away.name
			res["draw"] = false
			res["is_draw"] = false
	# Apply world stats once, after ET (if any), so ET goals/apps count.
	if not defer_world:
		apply_match_stats(world, res, rng)
	# --- Post-match tactical analysis ---------------------------------------
	# Adds possession phases, attacking third entries, defensive duels,
	# and referee info so the presentation layer can show a full match report.
	var match_analysis: Dictionary = {}
	match_analysis["referee"] = str(session.get("referee", "balanced"))
	match_analysis["referee_personality"] = str(session.get("referee", "balanced"))
	# Attacking third entries (pos.z > 52.5 means in attacking half for home)
	var attacks_home: int = 0
	var attacks_away: int = 0
	for ev in res.get("events", []):
		if str(ev.get("type", "")) in ["shot", "cross", "goal", "save", "penalty"]:
			var pos_z: float = float(ev.get("z", 0.0))
			var team: String = str(ev.get("team", ""))
			if team == "home" and pos_z > 52.5:
				attacks_home += 1
			elif team == "away" and pos_z < 52.5:
				attacks_away += 1
	match_analysis["attacks_home"] = attacks_home
	match_analysis["attacks_away"] = attacks_away
	# Duels: tackles + interceptions + aerial duels (headers)
	var duels_home: int = int(res["stats"]["home"].get("tackles", 0)) + int(res["stats"]["home"].get("interceptions", 0)) + int(res["stats"]["home"].get("aerial_duels", 0))
	var duels_away: int = int(res["stats"]["away"].get("tackles", 0)) + int(res["stats"]["away"].get("interceptions", 0)) + int(res["stats"]["away"].get("aerial_duels", 0))
	match_analysis["duels_home"] = duels_home
	match_analysis["duels_away"] = duels_away
	# Possession phases: count distinct possession spells per side
	var possession_phases_home: int = 0
	var possession_phases_away: int = 0
	var last_poss_side: String = ""
	for ev in res.get("events", []):
		if str(ev.get("type", "")) in ["pass", "shot", "cross", "tackle", "interception", "foul"]:
			var team: String = str(ev.get("team", ""))
			if team != last_poss_side:
				if team == "home":
					possession_phases_home += 1
				elif team == "away":
					possession_phases_away += 1
				last_poss_side = team
	match_analysis["possession_phases_home"] = possession_phases_home
	match_analysis["possession_phases_away"] = possession_phases_away
	# Key moments: goals, penalties, red cards, injuries
	var key_moments: Array = []
	for ev in res.get("events", []):
		var etype: String = str(ev.get("type", ""))
		if etype in ["goal", "red", "penalty", "injury"]:
			key_moments.append(ev.duplicate(true))
	match_analysis["key_moments"] = key_moments
	res["match_analysis"] = match_analysis
	return res


func run_half(world, home, away, rng, minute_offset: int, half_plan: Dictionary = {}, tick_count: int = HALF_TICKS) -> Dictionary:
	_world = world
	_rng = rng
	_home_club = home
	_away_club = away
	_home_tac = home.tactics
	_away_tac = away.tactics
	_half_start = minute_offset
	_setup(home, away, half_plan)
	_minute = minute_offset
	_run_review(0, "kickoff")
	_run_review(1, "kickoff")
	var pending: Array = []
	for key in ["home", "away"]:
		for s in half_plan.get(key, {}).get("subs", []):
			pending.append({"minute": int(s.get("minute", 60)), "side": 0 if key == "home" else 1, "out": str(s.get("out", "")), "in": str(s.get("in", ""))})
	pending.sort_custom(func(a, b): return int(a["minute"]) < int(b["minute"]))
	var sub_i := 0
	# Live tactical interventions: formation/tactics/team-talk applied at a
	# minute during the half (human manager changes from the touchline panel).
	var pending_changes: Array = []
	for key in ["home", "away"]:
		var cside: int = 0 if key == "home" else 1
		for ch in half_plan.get(key, {}).get("live_changes", []):
			if typeof(ch) != TYPE_DICTIONARY:
				continue
			var c: Dictionary = ch.duplicate(true)
			c["side"] = cside
			pending_changes.append(c)
	pending_changes.sort_custom(func(a, b): return int(a.get("minute", 0)) < int(b.get("minute", 0)))
	var chg_i := 0
	var half_len: int = tick_count  # ticks this half (2700 for regulation, 1800 for ET)
	for tick in range(half_len):
		_minute = minute_offset + int(float(tick) * DT / 60.0)
		# Allow subs/changes at natural breaks (not mid-restart) for realism.
		if _pause <= 0:
			while sub_i < pending.size() and int(pending[sub_i]["minute"]) <= _minute:
				_execute_sub(pending[sub_i])
				sub_i += 1
			while chg_i < pending_changes.size() and int(pending_changes[chg_i].get("minute", 0)) <= _minute:
				_apply_live_change(pending_changes[chg_i])
				chg_i += 1
		_tick(tick)
		_ball_frames.append(float(_ball["pos"].x))
		_ball_frames.append(float(_ball["pos"].y))
		_ball_frames.append(float(_ball["pos"].z))
		if tick % RECORD_EVERY == 0:
			_record()
	# Stoppage time only for regulation halves (not extra time).
	var stoppage_minutes: int = 0
	var stoppage_ticks: int = 0
	if tick_count == HALF_TICKS:
		stoppage_minutes = _calc_added_time(minute_offset)
		stoppage_ticks = maxi(0, stoppage_minutes) * 60
	for st in range(stoppage_ticks):
		var frac: float = (float(st) + 1.0) / float(maxi(1, stoppage_ticks))
		# Keep event minutes compressed inside the half's added-time window so
		# merged timelines do not collide with the other half's minute range.
		_minute = float(minute_offset + (half_len / 60)) + frac * 0.99
		# But trigger scheduled subs/changes by logical stoppage minute.
		var stoppage_logical_minute: int = minute_offset + (half_len / 60) + int(floor(float(st) / 60.0))
		if _pause <= 0:
			while sub_i < pending.size() and int(pending[sub_i]["minute"]) <= stoppage_logical_minute:
				_execute_sub(pending[sub_i])
				sub_i += 1
			while chg_i < pending_changes.size() and int(pending_changes[chg_i].get("minute", 0)) <= stoppage_logical_minute:
				_apply_live_change(pending_changes[chg_i])
				chg_i += 1
		_tick(half_len + st)
		_ball_frames.append(float(_ball["pos"].x))
		_ball_frames.append(float(_ball["pos"].y))
		_ball_frames.append(float(_ball["pos"].z))
		if (half_len + st) % RECORD_EVERY == 0:
			_record()
	# Flush any due subs/changes deferred by a restart pause (rare edge case).
	_pause = 0
	var final_logical: int = minute_offset + (half_len / 60) + maxi(0, stoppage_minutes)
	while sub_i < pending.size() and int(pending[sub_i]["minute"]) <= final_logical:
		_execute_sub(pending[sub_i])
		sub_i += 1
	while chg_i < pending_changes.size() and int(pending_changes[chg_i].get("minute", 0)) <= final_logical:
		_apply_live_change(pending_changes[chg_i])
		chg_i += 1
	var end_minute: int = final_logical
	_finalize_all(end_minute)
	var hr: Dictionary = _build_half_result(home, away)
	hr["added_time"] = stoppage_minutes
	return hr


static func merge_halves(r1: Dictionary, r2: Dictionary, home, away, ht_plans: Dictionary = {}, world = null) -> Dictionary:
	## r1 is home vs away, r2 is away vs home (second half). Scores, events,
	## stats, player ratings and the position timeline are stitched back together.
	var hg: int = int(r1["home_goals"]) + int(r2["away_goals"])
	var ag: int = int(r1["away_goals"]) + int(r2["home_goals"])
	# Build the timeline with an explicit half boundary so the marker can never
	# appear before the last first-half stoppage event (and HT subs stay at 46).
	var at1: int = int(r1.get("added_time", 0))
	var events: Array = []
	var r1_events: Array = []
	for ev in r1["events"]:
		r1_events.append(ev.duplicate(true))
	_stable_sort_events(r1_events)
	var r2_events: Array = []
	for ev in r2["events"]:
		var e: Dictionary = ev.duplicate(true)
		e["team"] = "away" if str(e["team"]) == "home" else "home"
		r2_events.append(e)
	_stable_sort_events(r2_events)
	# Place marker just after the compressed stoppage window (stoppage events use
	# 45.0 + frac*0.99, so max 45.99) but before HT-sub markers at 46.
	var half_minute: float = 45.999 if at1 > 0 else 45.0
	var half_event := {"minute": half_minute, "type": "half", "team": "home", "player": "", "assist": "", "x": 0.0, "z": 52.5, "text": "Half time  %d-%d" % [int(r1["home_goals"]), int(r1["away_goals"])]}
	# Half-time substitutions decided at the break (kept at minute 46).
	var ht_sub_events: Array = []
	for key in ["home", "away"]:
		for sub in ht_plans.get(key, {}).get("ht_subs", []):
			var out_id: String = str(sub.get("out", ""))
			var in_id: String = str(sub.get("in", ""))
			if out_id == "" or in_id == "":
				continue
			var on = world.players.get(out_id) if world != null else null
			var inn = world.players.get(in_id) if world != null else null
			var out_name: String = on.short_name() if on != null else out_id
			var in_name: String = inn.short_name() if inn != null else in_id
			ht_sub_events.append({"minute": 46, "type": "sub", "team": key, "player": in_id, "out": out_id, "assist": "", "x": 0.0, "z": 52.5, "text": "Sub: %s for %s" % [in_name, out_name]})
	# Merge HT subs with second-half events by minute (HT subs first on ties) so
	# their minute stays 46 while the half marker remains before all of them.
	var merged2: Array = []
	var hi: int = 0
	var rj: int = 0
	while hi < ht_sub_events.size() and rj < r2_events.size():
		# HT subs happen at the break, before any 2nd-half play at the same minute.
		if float(ht_sub_events[hi].get("minute", 0)) <= float(r2_events[rj].get("minute", 0)):
			merged2.append(ht_sub_events[hi])
			hi += 1
		else:
			merged2.append(r2_events[rj])
			rj += 1
	while hi < ht_sub_events.size():
		merged2.append(ht_sub_events[hi])
		hi += 1
	while rj < r2_events.size():
		merged2.append(r2_events[rj])
		rj += 1
	events.append_array(r1_events)
	events.append(half_event)
	events.append_array(merged2)
	var stats := {"home": _sum_stats(r1["stats"]["home"], r2["stats"]["away"]), "away": _sum_stats(r1["stats"]["away"], r2["stats"]["home"])}
	stats["home"]["possession"] = int(round((float(r1["stats"]["home"]["possession"]) + float(r2["stats"]["away"]["possession"])) * 0.5))
	stats["away"]["possession"] = 100 - int(stats["home"]["possession"])
	for k in ["home", "away"]:
		stats[k]["xg"] = snappedf(float(stats[k]["xg"]), 0.01)
		var opp_passes_m: float = float(stats[k].get("opp_passes_own_half", 0))
		stats[k]["ppda"] = snappedf(float(stats[k].get("def_actions_opp_half", 0)) / opp_passes_m, 0.01) if opp_passes_m > 0.0 else 0.0
	# Timeline: first half frames are [home XI][away XI]; second half frames are
	# [away XI][home XI] and must be reordered to match the rig order.
	var frames2: PackedFloat32Array = r2["timeline"]["players"]
	var frames2_ordered := PackedFloat32Array()
	frames2_ordered.resize(frames2.size())
	var frame_stride: int = 44
	var nframes: int = frames2.size() / frame_stride
	for f in range(nframes):
		var o: int = f * frame_stride
		for k in range(22):
			var dst_block: int = 11 if k < 11 else 0
			var dst_k: int = k if k < 11 else k - 11
			var dst: int = o + (dst_block + dst_k) * 2
			frames2_ordered[dst] = frames2[o + k * 2]
			frames2_ordered[dst + 1] = frames2[o + k * 2 + 1]
	var players_all := PackedFloat32Array()
	players_all.append_array(r1["timeline"]["players"])
	players_all.append_array(frames2_ordered)
	var ball_all := PackedFloat32Array()
	ball_all.append_array(r1["timeline"]["ball"])
	ball_all.append_array(r2["timeline"]["ball"])
	# Combine per-player actions and minutes across both halves.
	var combined := {}
	for which in [0, 1]:
		var hr: Dictionary = r1 if which == 0 else r2
		for pid in hr.get("player_stats", {}).keys():
			var st: Dictionary = hr["player_stats"][pid]
			var team: String = str(st.get("team", "home"))
			if which == 1:
				team = "away" if team == "home" else "home"
			if not combined.has(pid):
				combined[pid] = {"team": team, "minutes": 0, "assists": 0, "yellow": 0, "red": 0,
					"acts": {"pass_try": 0, "pass_ok": 0, "shots": 0, "goals": 0, "tackles": 0, "saves": 0, "conceded": 0}}
			var dst2: Dictionary = combined[pid]
			dst2["minutes"] = int(dst2["minutes"]) + int(st.get("minutes", 0))
			var acts: Dictionary = st.get("acts", {})
			for ak in acts.keys():
				if typeof(acts[ak]) == TYPE_INT or typeof(acts[ak]) == TYPE_FLOAT:
					dst2["acts"][ak] = int(dst2["acts"].get(ak, 0)) + int(acts[ak])
	if world != null:
		for pid in combined.keys():
			if world.players.has(pid):
				var wp = world.players[pid]
				combined[pid]["position"] = str(wp.position)
				combined[pid]["overall"] = int(wp.overall)
	# Assists and cards come from the event list.
	for ev in events:
		var t: String = str(ev.get("type", ""))
		var pid2: String = str(ev.get("player", ""))
		if t == "goal":
			var aid: String = str(ev.get("assist", ""))
			if aid != "" and combined.has(aid):
				combined[aid]["assists"] = int(combined[aid].get("assists", 0)) + 1
		elif t == "yellow" and combined.has(pid2):
			combined[pid2]["yellow"] = int(combined[pid2].get("yellow", 0)) + 1
		elif t == "red" and combined.has(pid2):
			combined[pid2]["red"] = int(combined[pid2].get("red", 0)) + 1
	# Match ratings and man of the match.
	var player_ratings: Array = []
	var tot := [0.0, 0.0]
	var cnt := [0, 0]
	for pid in combined.keys():
		var st2: Dictionary = combined[pid]
		var team2: String = str(st2["team"])
		var tg: int = hg if team2 == "home" else ag
		var og: int = ag if team2 == "home" else hg
		var rating: float = rating_for(st2["acts"], int(st2["minutes"]), tg, og, str(st2.get("position", "")) == "GK", int(st2.get("yellow", 0)), int(st2.get("red", 0)), int(st2.get("assists", 0)))
		st2["rating"] = rating
		var p = world.players.get(pid) if world != null else null
		player_ratings.append({
			"id": pid, "name": p.full_name() if p != null else pid, "short_name": p.short_name() if p != null else pid,
			"number": int(p.squad_number) if p != null else 0,
			"position": str(st2.get("position", "")),
			"team": team2, "rating": rating, "minutes": int(st2["minutes"]),
			"goals": int(st2["acts"].get("goals", 0)), "assists": int(st2.get("assists", 0)),
			"shots": int(st2["acts"].get("shots", 0)), "tackles": int(st2["acts"].get("tackles", 0)),
			"saves": int(st2["acts"].get("saves", 0)), "passes": int(st2["acts"].get("pass_ok", 0)),
			"yellow": int(st2.get("yellow", 0)), "red": int(st2.get("red", 0)),
			"xg": float(st2["acts"].get("xg", 0.0)), "xa": float(st2["acts"].get("xa", 0.0)),
		})
		var ti := 0 if team2 == "home" else 1
		tot[ti] += rating
		cnt[ti] += 1
	player_ratings.sort_custom(func(a, b):
		if float(a["rating"]) != float(b["rating"]):
			return float(a["rating"]) > float(b["rating"])
		var sa: int = int(a["goals"]) * 1000 + int(a["assists"]) * 100 + int(a["minutes"])
		var sb: int = int(b["goals"]) * 1000 + int(b["assists"]) * 100 + int(b["minutes"])
		if sa != sb:
			return sa > sb
		return str(a["id"]) < str(b["id"]))
	var motm := ""
	if player_ratings.size() > 0:
		motm = str(player_ratings[0]["id"])
		# Man of the match normally comes from the winning side: if the top
		# rated player lost, prefer the best player on the winning team when
		# they are within 0.2 of the top rating.
		var winner := "home" if hg > ag else ("away" if ag > hg else "")
		if winner != "" and str(player_ratings[0]["team"]) != winner:
			for pr in player_ratings:
				if str(pr["team"]) == winner and float(pr["rating"]) >= float(player_ratings[0]["rating"]) - 0.2:
					motm = str(pr["id"])
					break
	# Coach review plan history, team labels normalised to the first-half
	# home/away order (second-half roles are swapped).
	var plan_history: Array = []
	for entry in r1.get("plan_history", []):
		plan_history.append(entry.duplicate(true))
	for entry in r2.get("plan_history", []):
		var pe: Dictionary = entry.duplicate(true)
		pe["team"] = "away" if str(pe.get("team", "")) == "home" else "home"
		plan_history.append(pe)
	plan_history.sort_custom(func(a, b):
		if int(a["minute"]) != int(b["minute"]):
			return int(a["minute"]) < int(b["minute"])
		return str(a["team"]) < str(b["team"]))
	var stamina_all := {}
	for pid in r1.get("stamina", {}).keys():
		stamina_all[pid] = float(r1["stamina"][pid])
	for pid in r2.get("stamina", {}).keys():
		stamina_all[pid] = float(r2["stamina"][pid])
	var added_1: int = int(r1.get("added_time", 0))
	var added_2: int = int(r2.get("added_time", 0))
	return {
		"home_id": home.id, "away_id": away.id,
		"home_name": home.name, "away_name": away.name,
		"home_goals": hg, "away_goals": ag,
		"events": events, "stats": stats, "stamina": stamina_all,
		"lineups": {"home": r1["lineups"]["home"], "away": r1["lineups"]["away"]},
		"ratings": {"home": snappedf(tot[0] / maxf(1.0, float(cnt[0])), 0.1), "away": snappedf(tot[1] / maxf(1.0, float(cnt[1])), 0.1)},
		"player_ratings": player_ratings, "motm": motm, "player_stats": combined,
		"engine": "positional", "plan_history": plan_history,
		"added_time_1": added_1, "added_time_2": added_2, "added_time": added_2,
		"timeline": {"dt": DT, "record_every": RECORD_EVERY, "ticks": TICKS, "players": players_all, "ball": ball_all},
	}


static func _stable_sort_events(arr: Array) -> void:
	## Stable insertion sort by minute so same-minute events keep simulation order.
	for i in range(1, arr.size()):
		var key: Dictionary = arr[i]
		var km: float = float(key.get("minute", 0.0))
		var j: int = i - 1
		while j >= 0 and float(arr[j].get("minute", 0.0)) > km:
			arr[j + 1] = arr[j]
			j -= 1
		arr[j + 1] = key


static func _sum_stats(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for k in a.keys():
		if k == "possession":
			continue
		if typeof(a[k]) == TYPE_INT:
			out[k] = int(a[k]) + int(b.get(k, 0))
		elif typeof(a[k]) == TYPE_FLOAT:
			out[k] = float(a[k]) + float(b.get(k, 0.0))
		else:
			out[k] = a[k]
	out["possession"] = 50
	out["pass_accuracy"] = clampi(int(round(100.0 * float(out.get("completed", 0)) / maxf(1.0, float(out.get("passes", 0))))), 0, 100)
	return out


# ------------------------------------------------------------------ setup

func _setup(home, away, half_plan: Dictionary = {}) -> void:
	var wth = half_plan.get("weather", {})
	_weather = wth if typeof(wth) == TYPE_DICTIONARY else {}
	_home_xi = []
	_away_xi = []
	# Reset per-half state so a reused instance starts clean.
	_players.clear()
	_events = []
	_home_goals = 0
	_away_goals = 0
	_poss_ticks = [0, 0]
	_frames = PackedFloat32Array()
	_ball_frames = PackedFloat32Array()
	_injuries = []
	_third_man_idx = -1
	_third_man_until = -100
	_pass_is_third_man = false
	_stance = [{}, {}]
	_review_history = []
	_review_done = {}
	_run_roles = {}
	_run_prev_roles = {}
	_run_cooldowns = {}
	_last_gk_release = ""
	_passer = -1
	_last_pass_receiver = -1
	_last_pass_tick = -100
	_offside_at_pass = false
	var sg = half_plan.get("start_goals", {})
	if typeof(sg) == TYPE_DICTIONARY:
		_score_base = [int(sg.get("home", 0)), int(sg.get("away", 0))]
	else:
		_score_base = [0, 0]
	for side in [0, 1]:
		var key := "home" if side == 0 else "away"
		var club = home if side == 0 else away
		var plan: Dictionary = half_plan.get(key, {})
		var formation: String = str(plan.get("formation", ""))
		var slots: Array = club.slot_list() if formation == "" else ClubData.FORMATION_SLOTS.get(formation, club.slot_list())
		# Normalize slot names: ensure "ST" is used for striker (some formations use "FW")
		for i in range(slots.size()):
			if slots[i] == "FW":
				slots[i] = "ST"
		var xi: Array = plan.get("lineup", [])
		if xi.size() < 11:
			xi = club.best_xi(_world.players)
		xi = xi.duplicate()
		# Emergency cover: a club fields whoever is registered. If injuries
		# leave fewer than eleven available, the rest of the squad fills the
		# shirts (a real club does not play with eight men because the others
		# are carrying knocks).
		if xi.size() < 11:
			var rest: Array = []
			for pid in club.player_ids:
				if _world.players.has(pid) and not xi.has(pid):
					rest.append(_world.players[pid])
			rest.sort_custom(func(a, b): return int(a.overall) > int(b.overall))
			for p in rest:
				if xi.size() >= 11:
					break
				xi.append(p.id)
		# Hard guarantee of eleven slots: a degenerate club with fewer than
		# eleven registered players gets off-pitch placeholder slots so the
		# 22-slot engine loops can never index out of bounds.
		var emergency_id: String = xi[0] if xi.size() > 0 else ""
		while xi.size() < 11:
			xi.append("__unavailable_%d_%d" % [side, xi.size()])
		if side == 0:
			_home_xi = xi
		else:
			_away_xi = xi
		var tac_override: Dictionary = plan.get("tactics", {})
		if not tac_override.is_empty():
			if side == 0:
				_home_tac = tac_override
			else:
				_away_tac = tac_override
		_instr_maps[side] = plan.get("instructions", {}) if typeof(plan.get("instructions", {})) == TYPE_DICTIONARY else {}
		_ai_instr_side[side] = bool(plan.get("ai_plan", false))
		var stamina_map: Dictionary = plan.get("stamina", {})
		var unavailable := {}
		for uid in plan.get("unavailable", []):
			unavailable[str(uid)] = true
		var injured_set := {}
		for uid in plan.get("injured", []):
			injured_set[str(uid)] = true
		var used := {}
		for i in range(xi.size()):
			if not _world.players.has(xi[i]):
				# Placeholder for a degenerate short squad: an off-pitch slot.
				var filler = _world.players.get(emergency_id)
				if filler == null:
					continue
				_players.append({
					"id": str(xi[i]), "side": side, "p": filler, "slot": "NA", "role": "MID",
					"instr_id": Instructions.DEFAULT, "instr": Instructions.combined_factors(Instructions.DEFAULT, ""),
					"base": Vector2(400.0, 400.0), "pos": Vector2(400.0, 400.0), "face": Vector2(0, 1),
					"stamina": 0.35, "max_speed": 1.0, "yellow": 0, "sent_off": true,
					"injured": false, "dist": 0.0, "acts": _empty_acts(), "on_minute": _half_start,
					"subbed_off": true, "from_bench": false, "finalized": true, "club": club,
				})
				continue
			var p = _world.players[xi[i]]
			var slot: String = str(slots[i]) if i < slots.size() else p.position
			var count: int = int(used.get(slot, 0)) + 1
			used[slot] = count
			var base: Vector2 = _base_for(slot, count)
			if side == 1:
				base = Vector2(-base.x, -base.y)
			var role: String = ROLE_OF.get(slot, "MID")
			if slot == "GK":
				role = "GK"
			var cond: float = (float(p.fitness) / 100.0) * 0.5 + (float(p.morale) / 100.0) * 0.3 + (float(p.form) / 100.0) * 0.2
			var pace: float = p.attr("pace")
			var fresh: float = clampf(0.75 + cond * 0.25, 0.7, 1.0)
			var stamina: float = clampf(float(stamina_map[p.id]), 0.5, 1.0) if stamina_map.has(p.id) else fresh
			# A player sent off before the break stays in the lineup slot (so
			# the side plays a player short) but is parked off the pitch and
			# never recorded for second-half minutes or actions.
			var banned: bool = unavailable.has(str(p.id))
			var is_injured: bool = banned and injured_set.has(str(p.id))
			if banned:
				base = Vector2(400.0, 400.0)
			var opp_club = away if side == 0 else home
			var step_up: float = clampf((float(opp_club.reputation) - float(club.reputation)) / maxf(1.0, float(club.reputation)) * 0.5, -0.3, 0.3)
			var occasion: float = clampf(float(half_plan.get("importance", 0.0)), 0.0, 1.0)
			var conf: float = clampf(0.5 + (float(p.morale) - 50.0) / 200.0 + (float(p.form) - 50.0) / 200.0, 0.0, 1.0)
			# Carried match confidence (0-100, 50 neutral) nudges the head state.
			conf = clampf(conf + (float(clampi(int(p.confidence), 0, 100)) - 50.0) / 500.0, 0.0, 1.0)
			var nerves: float = clampf(0.5 - float(p.attr("pressure")) / 200.0 - float(p.attr("composure")) / 400.0 + step_up * 0.4 + occasion * 0.2, 0.0, 1.0)
			# Strong dressing-room leaders stay calmer on the big occasion.
			nerves = clampf(nerves - (float(clampi(int(p.leadership), 0, 100)) - 50.0) / 700.0, 0.0, 1.0)
			var instr_id: String = str(_instr_maps[side].get(p.id, Instructions.DEFAULT))
			if not Instructions.valid(instr_id):
				instr_id = Instructions.DEFAULT
			_players.append({
				"id": p.id, "side": side, "p": p, "slot": slot, "role": role,
				"confidence": conf, "nerves": nerves,
				"instr_id": instr_id, "instr": Instructions.combined_factors(instr_id, p.role),
				"base": base, "pos": base, "face": Vector2(0, 1.0 if side == 0 else -1.0),
				"stamina": stamina,
				"max_speed": 5.4 + pace * 0.025,
				"yellow": 0, "sent_off": banned and not is_injured, "injured": is_injured, "dist": 0.0,
				"acts": _empty_acts(),
				"on_minute": _half_start, "subbed_off": false, "from_bench": false,
				"finalized": banned,
				"club": club,
			})
	_stats = {
		"home": _empty_stats(), "away": _empty_stats(),
	}
	_player_stats = {}
	_sub_log = []
	# Keep players already off (sent off) away from the kickoff positioning.
	for i in range(_players.size()):
		if bool(_players[i].get("finalized", false)):
			_players[i]["base"] = _players[i]["pos"]
	_reset_kickoff(0)
	for i in range(_players.size()):
		if bool(_players[i].get("finalized", false)):
			_players[i]["base"] = _players[i]["pos"]


func _empty_acts() -> Dictionary:
	return {"pass_try": 0, "pass_ok": 0, "shots": 0, "goals": 0, "tackles": 0, "saves": 0, "conceded": 0}




func _finalize_player(pl: Dictionary, end_minute: int) -> void:
	## Records the minutes and actions for the current occupant of a slot once.
	## A player who leaves early (substitution at 60') or is sent off keeps the
	## minutes up to that moment; the slot's next occupant is finalized later.
	if bool(pl.get("finalized", false)):
		return
	pl["finalized"] = true
	var pid: String = str(pl["id"])
	var minutes: int = maxi(0, end_minute - int(pl.get("on_minute", 0)))
	var team_key: String = "home" if int(pl["side"]) == 0 else "away"
	_player_stats[pid] = {"acts": pl["acts"].duplicate(), "minutes": minutes, "team": team_key}


func _finalize_all(end_minute: int) -> void:
	for i in range(22):
		_finalize_player(_players[i], end_minute)


static func psychology_modifier(confidence: float, nerves: float) -> float:
	## Bounded execution modifier from the head: nervous players make more
	## errors, confident ones fewer. Neutral (0.5/0.5) is exactly 1.0.
	return clampf(1.0 + (nerves - 0.5) * 0.24 - (confidence - 0.5) * 0.16, 0.86, 1.14)


func _psy(idx: int) -> float:
	if idx < 0 or idx >= _players.size():
		return 1.0
	return psychology_modifier(float(_players[idx].get("confidence", 0.5)), float(_players[idx].get("nerves", 0.5)))


func _off(pl) -> bool:
	## True when the player cannot take part: sent off or injured.
	return bool(pl.get("sent_off", false)) or bool(pl.get("injured", false))


func _injure_random(pl) -> void:
	if _off(pl):
		return
	var days: int = _rng.range_i(2, 10)
	if _rng.chance(0.22):
		days = _rng.range_i(12, 45)
	_injure(pl, days)


func _injure(pl, days: int) -> void:
	## The player leaves the pitch immediately; their minutes stop here and
	## their slot can only be filled by a substitution.
	pl["injured"] = true
	_finalize_player(pl, _minute)
	if _owner >= 0 and _players[_owner] == pl:
		_owner = -1
		_ball["vel"] = Vector3.ZERO
	pl["pos"] = Vector2(400, 400)
	_injuries.append({"player": pl["id"], "side": int(pl["side"]), "minute": _minute, "days": days})
	_add_event("injury", int(pl["side"]), _players.find(pl), "%d'  Injury  %s  (%d days out)" % [_minute, pl["p"].short_name(), days], 0.0, 0.0)
	var ev: Dictionary = _events[_events.size() - 1]
	ev["days"] = days


func _execute_sub(s: Dictionary) -> void:
	var side: int = int(s.get("side", 0))
	var out_id: String = str(s.get("out", ""))
	var in_id: String = str(s.get("in", ""))
	var idx := -1
	for i in range(22):
		var pl0 = _players[i]
		if int(pl0["side"]) == side and str(pl0["id"]) == out_id and not bool(pl0.get("subbed_off", false)):
			idx = i
			break
	if idx < 0 or out_id == in_id or not _world.players.has(in_id):
		return
	var newcomer = _world.players[in_id]
	if int(newcomer.injury_days) > 0:
		return
	for i in range(22):
		if int(_players[i]["side"]) == side and str(_players[i]["id"]) == in_id:
			return
	var pl = _players[idx]
	if bool(pl.get("sent_off", false)):
		return
	var out_p = _world.players.get(out_id)
	var incoming_slot: String = str(pl["slot"])
	# A goalkeeper may only be replaced by a goalkeeper.
	if incoming_slot == "GK" and str(newcomer.position) != "GK":
		return
	_finalize_player(pl, _minute)
	pl["id"] = in_id
	pl["p"] = newcomer
	pl["stamina"] = 1.0
	pl["max_speed"] = 5.4 + float(newcomer.attr("pace")) * 0.025
	pl["acts"] = _empty_acts()
	pl["on_minute"] = int(s.get("minute", _minute))
	pl["subbed_off"] = false
	pl["from_bench"] = true
	pl["finalized"] = false
	var iid: String = str(_instr_maps[side].get(in_id, Instructions.DEFAULT))
	if not Instructions.valid(iid):
		iid = Instructions.DEFAULT
	pl["instr_id"] = iid
	pl["instr"] = Instructions.combined_factors(iid, newcomer.role)
	var old_name: String = out_p.short_name() if out_p != null else out_id
	_add_event("sub", side, idx, "Sub: %s for %s" % [newcomer.short_name(), old_name])
	var ev: Dictionary = _events[_events.size() - 1]
	ev["out"] = out_id
	ev["player"] = in_id
	_sub_log.append({"minute": _minute, "team": "home" if side == 0 else "away", "in": in_id, "out": out_id})


static func _pos_group(pos: String) -> String:
	match pos:
		"GK":
			return "GK"
		"DC", "DL", "DR":
			return "DEF"
		"DM", "MC", "ML", "MR":
			return "MID"
		"AMC", "AML", "AMR", "ST":
			return "ATT"
	return "MID"


func _apply_live_change(ch: Dictionary) -> void:
	## Applies a touchline intervention at the minute it happens: a new
	## formation, tactical sliders or a team talk. Used by live re-simulation.
	var side: int = int(ch.get("side", 0))
	if side < 0 or side > 1:
		return
	if ch.has("tactics") and typeof(ch["tactics"]) == TYPE_DICTIONARY:
		var base: Dictionary = _home_tac if side == 0 else _away_tac
		var nt: Dictionary = base.duplicate()
		for k in ch["tactics"].keys():
			nt[k] = clampi(int(ch["tactics"][k]), 1, 5)
		if side == 0:
			_home_tac = nt
		else:
			_away_tac = nt
		_tac_cache.erase(side)
	if ch.has("formation") and str(ch["formation"]) != "":
		_change_formation(side, str(ch["formation"]))
	if ch.has("team_talk") and str(ch["team_talk"]) != "" and str(ch["team_talk"]) != "none":
		_apply_live_talk(side, str(ch["team_talk"]))


func _change_formation(side: int, formation: String) -> void:
	## Re-assigns the on-pitch players to a new formation's slots and anchors
	## them to the new base positions without teleporting them across the pitch.
	if not ClubData.FORMATION_SLOTS.has(formation):
		return
	var slots: Array = ClubData.FORMATION_SLOTS[formation]
	var active: Array = []
	for i in range(22):
		var pl = _players[i]
		if int(pl["side"]) != side:
			continue
		if bool(pl.get("finalized", false)) or bool(pl.get("subbed_off", false)) or _off(pl):
			continue
		active.append(i)
	if active.size() < 2:
		return
	var assigned := {}
	var used := {}
	var gk_slot_i: int = slots.find("GK")
	var gk_idx := -1
	for i in active:
		if str(_players[i]["slot"]) == "GK" or str(_players[i]["p"].position) == "GK":
			gk_idx = i
			break
	if gk_slot_i >= 0 and gk_idx >= 0:
		assigned[gk_slot_i] = gk_idx
		used[gk_idx] = true
	for si in range(slots.size()):
		if assigned.has(si):
			continue
		var slot: String = str(slots[si])
		var role: String = str(ROLE_OF.get(slot, "MID"))
		var best_i := -1
		var best_score := -999.0
		for i in active:
			if used.has(i):
				continue
			var pl = _players[i]
			var old_slot: String = str(pl["slot"])
			var old_role: String = str(pl.get("role", ROLE_OF.get(old_slot, "MID")))
			var nat_pos: String = str(pl["p"].position)
			var score := 0.0
			if old_slot == slot:
				score += 6.0
			if old_role == role:
				score += 3.0
			if nat_pos == slot:
				score += 4.0
			elif _pos_group(nat_pos) == role:
				score += 2.0
			elif (role == "DEF" and _pos_group(nat_pos) == "MID") or (role == "ATT" and _pos_group(nat_pos) == "MID"):
				score += 0.8
			score += float(pl["p"].overall) * 0.01
			if score > best_score:
				best_score = score
				best_i = i
		if best_i >= 0:
			assigned[si] = best_i
			used[best_i] = true
	var counts := {}
	for si in assigned.keys():
		var slot2: String = str(slots[si])
		var cnt: int = int(counts.get(slot2, 0)) + 1
		counts[slot2] = cnt
		var pl2 = _players[int(assigned[si])]
		pl2["slot"] = slot2
		pl2["role"] = "GK" if slot2 == "GK" else str(ROLE_OF.get(slot2, "MID"))
		var b: Vector2 = _base_for(slot2, cnt)
		if side == 1:
			b = Vector2(-b.x, -b.y)
		pl2["base"] = b


func _apply_live_talk(side: int, talk_id: String) -> void:
	var TeamTalk = load("res://scripts/core/team_talk.gd")
	var gf: int = _side_score(side)
	var ga: int = _side_score(1 - side)
	var eff: Dictionary = TeamTalk.effect(talk_id, gf > ga, gf - ga)
	var tdelta: Dictionary = eff.get("tactics", {})
	if not tdelta.is_empty():
		var base: Dictionary = _home_tac if side == 0 else _away_tac
		var nt: Dictionary = base.duplicate()
		for tk in tdelta.keys():
			nt[tk] = clampi(int(nt.get(tk, 3)) + int(tdelta[tk]), 1, 5)
		if side == 0:
			_home_tac = nt
		else:
			_away_tac = nt
		_tac_cache.erase(side)
	var sd: float = float(eff.get("stamina", 0.0))
	var morale: int = int(eff.get("morale", 0))
	for i in range(22):
		var pl = _players[i]
		if int(pl["side"]) == side and not _off(pl):
			pl["stamina"] = clampf(float(pl["stamina"]) + sd, 0.5, 1.0)
			pl["confidence"] = clampf(float(pl.get("confidence", 0.5)) + 0.035 * float(morale), 0.0, 1.0)
	_add_event("talk", side, -1, "Team talk: %s" % str(eff["label"]), 0.0, 0.0)


func _empty_stats() -> Dictionary:
	return {"possession": 0, "shots": 0, "on_target": 0, "xg": 0.0, "xa": 0.0, "fouls": 0, "corners": 0,
		"yellow": 0, "red": 0, "passes": 0, "completed": 0, "interceptions": 0, "pass_accuracy": 0, "saves": 0, "tackles": 0, "crosses": 0,
		"runs_behind": 0, "overlaps": 0, "underlaps": 0, "check_runs": 0, "third_man_runs": 0, "third_man": 0,
		"gk_short": 0, "gk_long": 0, "gk_counter": 0,
		"def_actions_opp_half": 0, "opp_passes_own_half": 0, "ppda": 0.0}


func _base_for(slot: String, count: int) -> Vector2:
	var key := slot
	if slot == "DC":
		key = "DC%d" % mini(count, 3)
	elif slot == "DM":
		key = "DM%d" % mini(count, 2)
	elif slot == "MC":
		key = "MC%d" % mini(count, 3)
	elif slot == "ST":
		key = "ST%d" % mini(count, 2)
	if key == "DC3":
		return Vector2(0, -36)
	return FORMATION_POS.get(key, Vector2(0, 0))


# ------------------------------------------------------------------ main tick

func _tick(tick: int) -> void:
	_tick_now = tick
	_tac_cache = {}
	# Periodic coach review points: both benches reassess the match situation.
	if REVIEW_MINUTES.has(_minute) and not _review_done.has(_minute):
		_review_done[_minute] = true
		_run_review(0, "clock")
		_run_review(1, "clock")
	if _pause > 0:
		_pause -= 1
		return
	var poss_side := _possession_side()
	_update_players(DT, poss_side, tick)
	_ball_step(DT)
	if _owner >= 0:
		var os: int = _players[_owner]["side"]
		_poss_ticks[os] += 1
		_owner_decide(tick)
		_try_tackles(tick)
	_check_bounds()


func _possession_side() -> int:
	if _owner >= 0:
		return int(_players[_owner]["side"])
	if _last_kicker >= 0:
		return int(_players[_last_kicker]["side"])
	return 0


func _men_on(side: int) -> int:
	## Players of the side still able to take part (sent off or injured leave
	## the pitch, so a side can genuinely be short).
	var n := 0
	for i in range(22):
		var pl = _players[i]
		if int(pl["side"]) == side and not _off(pl):
			n += 1
	return n


static func penalty_side_delta(shot_side: int, keeper_side: int) -> float:
	## Conversion adjustment when the keeper commits to a side (shot_side and
	## keeper_side: -1, 0 centre, +1). A keeper who guesses right lowers the
	## chance; going the wrong way or a cool centre penalty raises it.
	if shot_side == 0:
		return -0.22 if keeper_side == 0 else 0.10
	if keeper_side == shot_side:
		return -0.18
	return 0.07


static func coach_stance(goals_for: int, goals_against: int, minute: int, man_diff: int, squad_fit: float = 1.0) -> Dictionary:
	## What a coach changes as the match situation moves - reviewed at
	## scheduled review points during the half instead of only at half time.
	## Returns deltas to the team's own instructions (empty when nothing
	## should change). squad_fit is the average outfield stamina (0-1).
	var d: int = goals_for - goals_against
	var out := {}
	if d <= -1:
		out["mentality"] = 2 if d <= -2 else 1
		out["tempo"] = 1
		out["pressing"] = 1 if d <= -2 else 0
	elif d >= 2:
		out["mentality"] = -2
		out["tempo"] = -1
	elif d == 1 and minute >= 75:
		out["mentality"] = -1
		out["tempo"] = -1
	elif d == 0 and minute >= 85:
		out["tempo"] = 1
	# A man down: do not chase the game with the same numbers.
	if man_diff < 0:
		out["pressing"] = int(out.get("pressing", 0)) - 1
		out["mentality"] = int(out.get("mentality", 0)) - 1
	# Tired legs: ease the press, and the tempo once the tank is really low.
	if squad_fit < 0.60:
		out["pressing"] = int(out.get("pressing", 0)) - 1
	if squad_fit < 0.48:
		out["tempo"] = int(out.get("tempo", 0)) - 1
	for k in out.keys().duplicate():
		if int(out[k]) == 0:
			out.erase(k)
	return out


func _squad_fit(side: int) -> float:
	## Average remaining stamina of the side's outfield players on the pitch.
	var total := 0.0
	var n := 0
	for i in range(22):
		var pl = _players[i]
		if int(pl["side"]) != side or _off(pl) or pl["role"] == "GK":
			continue
		total += float(pl["stamina"])
		n += 1
	return total / float(n) if n > 0 else 1.0


func _side_score(side: int) -> int:
	if side == 0:
		return int(_score_base[0]) + _home_goals
	return int(_score_base[1]) + _away_goals


func _run_review(side: int, trigger: String = "clock") -> Dictionary:
	## One coach review for a side: reads score, minute, man count and squad
	## fit, applies the resulting stance and records it in the plan history.
	## The score is the aggregate match score (first half included).
	var gf: int = _side_score(side)
	var ga: int = _side_score(1 - side)
	var md: int = _men_on(side) - _men_on(1 - side)
	var fit: float = _squad_fit(side)
	var stance: Dictionary = coach_stance(gf, ga, _minute, md, fit)
	_stance[side] = stance
	_tac_cache.erase(side)
	_refresh_ai_instructions(side, gf - ga, md, fit)
	# AI-managed sides also adjust their team instructions live: a good manager
	# pushes forward when trailing, protects a lead, sits deep a man down, and
	# keeps it simple when exhausted. The human side keeps its own tactics.
	# Only adapt after kickoff (minute > 0) so pre-match tactics stay intact.
	if _minute > 0 and bool(_ai_instr_side[side]):
		var club: Object = _home_club if side == 0 else _away_club
		var quality: float = AiManager.manager_quality(club)
		var club_rep: float = AiManager._club_rep(_world, club.id)
		var new_tac: Dictionary = AiManager.adapt_tactics_in_match(
			_home_tac if side == 0 else _away_tac, gf - ga, _minute, md, fit,
			quality, side == 0, club_rep)
		if side == 0:
			_home_tac = new_tac
		else:
			_away_tac = new_tac
		_tac_cache.erase(side)
	var team_key := "home" if side == 0 else "away"
	var entry := {"minute": _minute, "team": team_key, "trigger": trigger,
		"score_for": gf, "score_against": ga, "man_diff": md,
		"squad_fit": snappedf(fit, 0.01), "stance": stance.duplicate()}
	if not _review_history.is_empty():
		var last: Dictionary = _review_history[_review_history.size() - 1]
		if int(last.get("minute", -1)) == _minute and str(last.get("team", "")) == team_key and str(last.get("trigger", "")) == trigger:
			_review_history[_review_history.size() - 1] = entry
			return stance
	_review_history.append(entry)
	return stance


static func _situational_tactics_for_instructions(base: Dictionary, score_diff: int, man_diff: int, squad_fit: float) -> Dictionary:
	## The AI manager reads the match before redrawing duties: protect a lead,
	## chase a deficit, and calm the press when short-handed or exhausted.
	var out: Dictionary = base.duplicate()
	var m: int = clampi(int(out.get("mentality", 3)), 1, 5)
	var pr: int = clampi(int(out.get("pressing", 3)), 1, 5)
	var te: int = clampi(int(out.get("tempo", 3)), 1, 5)
	if score_diff <= -2:
		m = clampi(m + 2, 4, 5)  # Trailing by two or more: force attacking mentality
		te = clampi(te + 1, 1, 5)
		pr = clampi(pr + 1, 1, 5)
	elif score_diff == -1:
		m = clampi(m + 1, 1, 5)
		te = clampi(te + 1, 1, 5)
	elif score_diff >= 2:
		m = clampi(m - 2, 1, 5)
		te = clampi(te - 1, 1, 5)
		pr = clampi(pr - 1, 1, 5)
	elif score_diff == 1:
		m = clampi(m - 1, 1, 5)
	if man_diff < 0:
		m = clampi(m - 1, 1, 5)
		pr = clampi(pr - 1, 1, 5)
	if squad_fit < 0.55:
		pr = clampi(pr - 1, 1, 5)
		te = clampi(te - 1, 1, 5)
	out["mentality"] = m
	out["pressing"] = pr
	out["tempo"] = te
	return out


func _refresh_ai_instructions(side: int, score_diff: int, man_diff: int, squad_fit: float) -> void:
	## Redraws individual duties for an AI-managed side during the match (the
	## human side keeps its own instructions). The engine reads factors from
	## the player objects, so the refresh applies to the live on-pitch players.
	if side < 0 or side >= 2 or not bool(_ai_instr_side[side]):
		return
	var base_tac: Dictionary = _home_tac if side == 0 else _away_tac
	var tac: Dictionary = _situational_tactics_for_instructions(base_tac, score_diff, man_diff, squad_fit)
	var map: Dictionary = _instr_maps[side].duplicate()
	for i in range(22):
		var pl = _players[i]
		if int(pl["side"]) != side or _off(pl):
			continue
		var slot: String = str(pl.get("slot", pl.get("role", "MID")))
		var iid: String = _instruction_for_slot(slot, pl, tac)
		map[pl["id"]] = iid
		pl["instr_id"] = iid
		pl["instr"] = Instructions.combined_factors(iid, pl["p"].role)
	_instr_maps[side] = map


static func _instruction_for_slot(slot: String, pl: Dictionary, tactics: Dictionary) -> String:
	## A compact situational duty picker for live AI refresh (mirrors the
	## manager's role logic without needing the world/club objects).
	var mentality: int = clampi(int(tactics.get("mentality", 3)), 1, 5)
	var pressing: int = clampi(int(tactics.get("pressing", 3)), 1, 5)
	var tempo: int = clampi(int(tactics.get("tempo", 3)), 1, 5)
	var width: int = clampi(int(tactics.get("width", 3)), 1, 5)
	var risk: int = clampi(int(tactics.get("passing_risk", 3)), 1, 5)
	var p = pl.get("p")
	match slot:
		"GK":
			if mentality >= 3 and tempo >= 4 and risk >= 3:
				return "pass"
			return Instructions.DEFAULT
		"DC":
			if mentality <= 2:
				return "defend"
			if pressing >= 4 and p != null and int(p.attr("anticipation")) >= 55:
				return "tight"
			if tempo <= 2 and risk <= 2:
				return "zonal"
			if pressing >= 4:
				return "defend"
			return Instructions.DEFAULT
		"DL", "DR":
			if mentality <= 2:
				return "defend"
			if width >= 4 or tempo >= 4:
				return "wide"
			if width <= 2:
				return "inside"
			if mentality >= 4:
				return "attack"
			return Instructions.DEFAULT
		"DM":
			if mentality <= 2 or man_down_hold(mentality, pressing):
				return "hold"
			if pressing >= 4:
				return "press"
			return "hold" if mentality >= 4 else Instructions.DEFAULT
		"MC":
			if mentality <= 2:
				return "hold"
			if pressing >= 4:
				return "press"
			if tempo <= 2 and risk <= 2:
				return "pass"
			if mentality >= 4 and tempo >= 4:
				return "attack"
			return Instructions.DEFAULT
		"ML", "MR":
			if mentality <= 2:
				return "defend"
			if width >= 4:
				return "wide"
			if width <= 2:
				return "inside"
			return "attack" if mentality >= 4 else Instructions.DEFAULT
		"AMC":
			if mentality >= 4 and tempo >= 4:
				return "shoot"
			if pressing >= 4:
				return "press"
			if tempo <= 2:
				return "pass"
			return "attack" if mentality >= 4 else Instructions.DEFAULT
		"AML", "AMR":
			if width >= 4:
				return "wide"
			if width <= 2:
				return "inside"
			if mentality >= 4 or tempo >= 4:
				return "shoot"
			return "attack" if mentality == 3 and pressing >= 4 else Instructions.DEFAULT
		"ST", "FW":
			if mentality <= 2:
				return "defend"
			if mentality >= 4 or tempo >= 4:
				return "shoot"
			if pressing >= 4 and mentality <= 3:
				return "press"
			if tempo <= 2 and risk <= 2:
				return "hold"
			return "attack" if mentality >= 3 else Instructions.DEFAULT
		_:
			return Instructions.DEFAULT


static func man_down_hold(mentality: int, pressing: int) -> bool:
	return mentality <= 2 and pressing <= 2


func _team_tac(side: int) -> Dictionary:
	## The side's own instructions with the coach's current stance applied.
	if _tac_cache.has(side):
		return _tac_cache[side]
	var base: Dictionary = _home_tac if side == 0 else _away_tac
	var stance: Dictionary = _stance[side] if side >= 0 and side < 2 else {}
	if stance.is_empty():
		_tac_cache[side] = base
		return base
	var out: Dictionary = base.duplicate()
	for k in stance.keys():
		out[k] = clampi(int(out.get(k, 3)) + int(stance[k]), 1, 5)
	_tac_cache[side] = out
	return out


# ------------------------------------------------------------------ players

func _chase_set(ball2: Vector2) -> Array:
	## Who chases the ball: the two closest outfield players of each side, plus
	## any player told to press and minus a player told to hold his shape
	## (unless he is the closest already).
	var chasers := [[], []]
	for side in [0, 1]:
		var cand: Array = []
		for i in range(22):
			var pl = _players[i]
			if int(pl["side"]) != side or pl["role"] == "GK" or _off(pl):
				continue
			cand.append([Vector2(pl["pos"]).distance_to(ball2), i])
		cand.sort_custom(func(a, b): return a[0] < b[0])
		for k in range(mini(2, cand.size())):
			chasers[side].append(int(cand[k][1]))
	for i in range(22):
		var pl0 = _players[i]
		if _off(pl0) or pl0["role"] == "GK":
			continue
		var ch: int = int(pl0["instr"].get("chase", 0))
		var sd: int = int(pl0["side"])
		if ch > 0 and not chasers[sd].has(i):
			chasers[sd].append(i)
		elif ch < 0 and chasers[sd].has(i) and int(chasers[sd][0]) != i:
			chasers[sd].erase(i)
	return chasers


func _assign_runs(poss_side: int, ball2: Vector2, offside_lines: Dictionary, tick: int) -> Dictionary:
	## Off-ball movement plan for the side in possession: a timed run in behind
	## to the offside line, a drop/check to offer a short option when deep or
	## pressed, a full-back overlap with the winger rotating inside, an inside
	## underlap from midfield, and the designated third-man runner after a
	## completed pass. All of it is deterministic from positions and attributes.
	var roles := {}
	if _owner < 0:
		return roles
	var owner_side: int = int(_players[_owner]["side"])
	if owner_side != poss_side:
		return roles
	var sign := 1.0 if owner_side == 0 else -1.0
	var line: float = float(offside_lines[owner_side])
	var ball_depth: float = ball2.y * sign
	var pressure := _pressure_on(_owner)
	# Designated third-man runner from the previous completed pass.
	if _third_man_idx >= 0 and _third_man_idx < 22 and _tick_now <= _third_man_until:
		var tm = _players[_third_man_idx]
		if not _off(tm) and int(tm["side"]) == owner_side and _third_man_idx != _owner:
			roles[_third_man_idx] = "third_man"
	elif _third_man_idx >= 0 and _tick_now > _third_man_until:
		_third_man_idx = -1
	# Run in behind: the quickest forward/winger times a run to the last line.
	if ball_depth > -6.0 and line - ball_depth > 6.0 and tick % 20 < 16:
		var best_run := -1
		var best_run_sc := 56.0
		for i in range(22):
			var pl = _players[i]
			if int(pl["side"]) != owner_side or _off(pl) or i == _owner or pl["role"] == "GK":
				continue
			if pl["role"] != "ATT" and not (pl["role"] == "MID" and absf(float(Vector2(pl["base"]).x)) > 16.0):
				continue
			var bdepth: float = float(Vector2(pl["base"]).y) * sign
			if bdepth > line - 1.5:
				continue
			var sc: float = float(pl["p"].attr("pace")) * 0.5 + float(pl["p"].attr("acceleration")) * 0.3 + float(pl["p"].attr("anticipation")) * 0.2
			sc *= clampf(float(pl["stamina"]), 0.6, 1.0)
			if sc > best_run_sc:
				best_run_sc = sc
				best_run = i
		if best_run >= 0:
			roles[best_run] = "in_behind"
	# Drop/check: a midfielder or forward comes short when the ball is deep or
	# the carrier is under pressure.
	if ball_depth < -6.0 or pressure > 0.45:
		var check_best := -1
		var check_gap := 999.0
		for i in range(22):
			var pl2 = _players[i]
			if int(pl2["side"]) != owner_side or _off(pl2) or i == _owner or pl2["role"] == "GK":
				continue
			if pl2["role"] != "MID" and pl2["role"] != "ATT":
				continue
			var depth2: float = float(Vector2(pl2["pos"]).y) * sign
			if depth2 < ball_depth + 4.0:
				continue
			var gap: float = depth2 - ball_depth
			if gap < check_gap:
				check_gap = gap
				check_best = i
		if check_best >= 0:
			roles[check_best] = "drop"
	# Overlap/underlap/rotation when the ball is wide in the attacking half.
	if ball_depth > 2.0 and absf(ball2.x) > 11.0:
		var flank := -1.0 if ball2.x < 0.0 else 1.0
		var fb_best := -1
		var winger_best := -1
		var mid_best := -1
		var mid_gap := 999.0
		for i in range(22):
			var pl3 = _players[i]
			if int(pl3["side"]) != owner_side or _off(pl3) or i == _owner or pl3["role"] == "GK":
				continue
			var slot := str(pl3.get("slot", ""))
			var pp: Vector2 = pl3["pos"]
			if slot == ("DL" if flank < 0.0 else "DR"):
				fb_best = i
			if slot == ("AML" if flank < 0.0 else "AMR") or slot == ("ML" if flank < 0.0 else "MR"):
				winger_best = i
			if pl3["role"] == "MID" and float(pp.x) * flank > -4.0:
				var gap3: float = absf(float(pp.x) - flank * 10.0) + absf(float(pp.y - ball2.y)) * 0.3
				if gap3 < mid_gap:
					mid_gap = gap3
					mid_best = i
		if fb_best >= 0 and not roles.has(fb_best):
			roles[fb_best] = "overlap"
			if winger_best >= 0 and winger_best != fb_best and not roles.has(winger_best):
				roles[winger_best] = "rotate"
		if mid_best >= 0 and not roles.has(mid_best):
			roles[mid_best] = "underlap"
	return roles


func _track_runs(roles: Dictionary) -> void:
	## Counts each off-ball run once when it starts (role transition), with a
	## short per-player, per-role cooldown so a role flickering on and off
	## because the player briefly joins the chase set is not counted again.
	for i in range(22):
		var cur := str(roles.get(i, ""))
		var prev := str(_run_prev_roles.get(i, ""))
		if cur != "" and cur != prev:
			var cool_key := "%d:%s" % [i, cur]
			if _tick_now >= int(_run_cooldowns.get(cool_key, -100)):
				var st: Dictionary = _stats["home" if int(_players[i]["side"]) == 0 else "away"]
				match cur:
					"in_behind": st["runs_behind"] += 1
					"overlap": st["overlaps"] += 1
					"underlap": st["underlaps"] += 1
					"drop": st["check_runs"] += 1
					"third_man": st["third_man_runs"] += 1
				_run_cooldowns[cool_key] = _tick_now + 25
		_run_prev_roles[i] = cur


func _update_players(dt: float, poss_side: int, tick: int) -> void:
	var ball2 := Vector2(_ball["pos"].x, _ball["pos"].z)
	# Who chases the ball (see _chase_set).
	var chasers := _chase_set(ball2)
	# The intended receiver of a pass also moves toward the ball.
	if _owner < 0 and _last_pass_receiver >= 0 and _tick_now - _last_pass_tick <= 20:
		var rp = _players[_last_pass_receiver]
		if not _off(rp) and not chasers[int(rp["side"])].has(_last_pass_receiver):
			chasers[int(rp["side"])].append(_last_pass_receiver)
	if tick - _mark_cache_tick >= 3:
		_mark_cache_tick = tick
		_mark_cache = _compute_marks(poss_side)
	# One offside line per side per tick (shared by every attacker).
	var offside_lines := {0: _offside_line(0), 1: _offside_line(1)}
	# Off-ball runs for the side in possession (owner and chasers excluded).
	var roles: Dictionary = _assign_runs(poss_side, ball2, offside_lines, tick)
	var planned_roles: Dictionary = roles.duplicate()
	for ri in roles.keys().duplicate():
		var ridx: int = int(ri)
		if ridx == _owner or chasers[int(_players[ridx]["side"])].has(ridx):
			roles.erase(ri)
	_track_runs(planned_roles)
	_run_roles = roles
	for i in range(22):
		var pl = _players[i]
		if _off(pl):
			continue
		var side: int = pl["side"]
		var sign := 1.0 if side == 0 else -1.0
		var fac: Dictionary = tactic_factors(_team_tac(side))
		var ins: Dictionary = pl.get("instr", Instructions.factors(Instructions.DEFAULT))
		var target: Vector2
		if pl["role"] == "GK":
			var goal_z: float = -HALF_L if side == 0 else HALF_L
			var depth: float = clampf(1.5 + absf(ball2.y - goal_z) * 0.03, 1.0, 6.0)
			target = Vector2(clampf(ball2.x * 0.85, -4.5, 4.5), goal_z + sign * depth)
			# Sweeper behaviour: only come out when the ball is really close.
			if absf(ball2.y - goal_z) < 12.0 and (_owner < 0 or int(_players[_owner]["side"]) != side):
				target = ball2
		elif i == _owner:
			target = _dribble_target(pl)
		elif chasers[side].has(i):
			target = ball2
		else:
			var base: Vector2 = pl["base"]
			# Width is an attacking instruction: the side stretches with the ball
			# and stays compact without it. An individual instruction scales the
			# player's own shape on top.
			if poss_side == side:
				base.x *= float(fac["width"]) * float(ins["x"])
			else:
				base.x *= 1.0 + (float(_team_tac(side).get("width", 3)) - 3.0) * 0.02
			target = base
			target.y += ball2.y * 0.30
			target.x += ball2.x * 0.18
			if poss_side == side:
				target.y += sign * (5.0 + float(_team_tac(side).get("mentality", 3)) * 1.2 + float(ins["y"]))
				# Time the run to the last defender instead of standing beyond
				# him: an attacker holds the offside line while the ball is
				# behind it, so he is available instead of flagging himself.
				if pl["role"] != "DEF":
					var line: float = float(offside_lines[side])
					if target.y * sign > line - 0.5:
						target.y = (line - 0.5) * sign
				# Off-ball movement: drift away from the nearest opponent to
				# offer a cleaner passing option.
				var nearest_d := 1e9
				var nearest_p := Vector2.ZERO
				for j in range(22):
					var op = _players[j]
					if int(op["side"]) == side or _off(op):
						continue
					var dd: float = target.distance_to(op["pos"])
					if dd < nearest_d:
						nearest_d = dd
						nearest_p = op["pos"]
				if nearest_d < 6.0:
					target += (target - nearest_p).normalized() * (6.0 - nearest_d) * 0.6
				# Off-ball run roles (see _assign_runs) move the target.
				var run_role := str(roles.get(i, ""))
				if run_role != "":
					var rline: float = float(offside_lines[side])
					var flank: float = -1.0 if ball2.x < 0.0 else 1.0
					match run_role:
						"in_behind":
							# Attack the space on the last defender's shoulder. The run is
							# re-timed in short phases: sometimes the forward goes early
							# and strays beyond the line, sometimes he holds it onside.
							# Poor anticipation makes the mistimed phase worse.
							var stray: bool = (int(tick / 15) + i) % 2 == 0
							var line_offset: float = 0.9 if stray else -0.35
							if stray and float(pl["p"].attr("anticipation")) < 65.0:
								line_offset += 0.4
							target.y = sign * maxf(target.y * sign, rline + line_offset)
							var chan: float = 13.0 * (1.0 if target.x >= 0.0 else -1.0)
							target.x = lerpf(target.x, chan, 0.35)
						"third_man":
							# Third-man runner attacks the space ahead of the receiver.
							var td: float = minf(rline - 0.1, maxf(target.y * sign + 5.0, ball2.y * sign + 11.0))
							target.y = sign * td
							target.x = lerpf(target.x, 10.0 * (1.0 if target.x >= 0.0 else -1.0), 0.30)
						"drop":
							# Come short toward the ball to offer a check option.
							var ddepth: float = maxf(-40.0, minf(target.y * sign, ball2.y * sign + 11.0))
							target = Vector2(lerpf(target.x, ball2.x * 0.8, 0.35), sign * ddepth)
						"overlap":
							# Full-back goes outside and beyond the ball on the flank.
							var od: float = minf(rline - 0.5, maxf(ball2.y * sign + 4.0, target.y * sign + 8.0))
							target = Vector2(flank * (HALF_W - 6.0), sign * od)
						"rotate":
							# Winger rotates into the half-space while the full-back overlaps.
							target.x = lerpf(target.x, flank * 8.0, 0.45)
							target.y += sign * 2.5
						"underlap":
							# Midfielder underlaps inside the winger into the half-space.
							target.x = lerpf(target.x, flank * 11.0, 0.60)
							var ud: float = minf(rline - 0.5, maxf(target.y * sign + 4.0, ball2.y * sign + 6.0))
							target.y = sign * ud
			else:
				# Defensive line: higher mentality holds a higher line. An
				# individual duty still shapes where the player sits.
				target.y += sign * (float(_team_tac(side).get("mentality", 3)) - 3.0) * 1.8
				target.y += sign * float(ins["y"]) * 0.5
				target.y -= sign * 4.0
			if pl["role"] == "DEF" and _mark_cache.has(i):
				target = target.lerp(_mark_cache[i], float(ins["mark"]))
			elif pl["role"] == "MID":
				target = target.lerp(Vector2(ball2.x * 0.6, target.y), 0.25)
		target.x = clampf(target.x, -HALF_W + 1.0, HALF_W - 1.0)
		target.y = clampf(target.y, -HALF_L + 1.0, HALF_L - 1.0)
		var to: Vector2 = target - pl["pos"]
		var d: float = to.length()
		var cond := 0.55 + 0.45 * float(pl["stamina"])
		var speed: float = float(pl["max_speed"]) * cond
		if i == _owner:
			speed *= 0.80
		var step: float = minf(d, speed * dt)
		if d > 0.01:
			pl["pos"] += to / d * step
			pl["face"] = to / d
			pl["dist"] = float(pl["dist"]) + step
		pl["stamina"] = maxf(0.35, float(pl["stamina"]) - step * 0.00022 * float(fac["stamina"]) * float(ins["stamina"]) * float(_weather.get("stamina", 1.0)))


func _compute_marks(poss_side: int) -> Dictionary:
	## Marking, pressing and covering duties belong only to the side that
	## does not hold the ball; the side in possession keeps no marking
	## duties (open-football teamplay possession rule).
	var out := {}
	var mark_cache_prev := _mark_cache
	_mark_cache = {}
	for i in range(22):
		var pl = _players[i]
		if pl["role"] != "DEF" or _off(pl) or int(pl["side"]) == poss_side:
			continue
		var side: int = pl["side"]
		var sign := 1.0 if side == 0 else -1.0
		var goal := Vector2(0, -HALF_L if side == 0 else HALF_L)
		# Find the closest attacker (not GK) to mark man-to-man
		var best = null
		var best_d := 1e9
		for j in range(22):
			var op = _players[j]
			if int(op["side"]) == side or op["role"] == "GK" or _off(op):
				continue
			var d: float = Vector2(op["pos"]).distance_to(Vector2(pl["pos"]))
			if d < best_d:
				best_d = d
				best = op
		if best != null:
			var opp_pos: Vector2 = best["pos"]
			# Mark goal-side: position between the opponent and our goal
			var mark_pos: Vector2 = opp_pos + (goal - opp_pos).normalized() * clampf(2.2, 0.8, 4.0)
			out[i] = mark_pos
			_mark_cache[i] = mark_pos
	# Carry over previous marks for players not re-assigned this tick
	for i in range(22):
		if not out.has(i) and mark_cache_prev.has(i):
			var pl = _players[i]
			if pl != null and int(pl["side"]) != poss_side and pl["role"] == "DEF" and not _off(pl):
				out[i] = mark_cache_prev[i]
	return out


func _dribble_target(pl) -> Vector2:
	var sign := 1.0 if int(pl["side"]) == 0 else -1.0
	var goal := Vector2(0, sign * HALF_L)
	var dir: Vector2 = (goal - Vector2(pl["pos"])).normalized()
	# Avoid the nearest opponent by curving away.
	var nearest = null
	var nd := 1e9
	for j in range(22):
		var op = _players[j]
		if int(op["side"]) == int(pl["side"]) or _off(op):
			continue
		var d: float = Vector2(op["pos"]).distance_to(Vector2(pl["pos"]))
		if d < nd:
			nd = d
			nearest = op
	if nearest != null and nd < 6.0:
		var away: Vector2 = (Vector2(pl["pos"]) - Vector2(nearest["pos"])).normalized()
		dir = (dir + away * 1.4).normalized()
	return Vector2(pl["pos"]) + dir * 6.0


# ------------------------------------------------------------------ ball physics

func _ball_step(dt: float) -> void:
	if _owner >= 0:
		var pl = _players[_owner]
		var face: Vector2 = pl["face"]
		_ball["pos"] = Vector3((pl["pos"] as Vector2).x + face.x * 0.55, BALL_R + 0.05, (pl["pos"] as Vector2).y + face.y * 0.55)
		_ball["vel"] = Vector3.ZERO
		return
	var sub := 6
	var h := dt / float(sub)
	var wind := Vector2(float(_weather.get("wind_x", 0.0)), float(_weather.get("wind_z", 0.0)))
	for s in range(sub):
		var v: Vector3 = _ball["vel"]
		v.y -= 9.81 * h
		v.x += wind.x * h * 0.10
		v.z += wind.y * h * 0.10
		_ball["pos"] += v * h
		v.x *= 0.997
		v.z *= 0.997
		if _ball["pos"].y <= BALL_R:
			_ball["pos"].y = BALL_R
			if v.y < -0.5:
				# A real bounce loses energy; only a landing does this.
				v.y = -v.y * 0.5
				v.x *= 0.95
				v.z *= 0.95
			else:
				# Rolling on the grass: light friction, not a bounce every
				# substep (which used to kill long passes before they arrived).
				v.y = 0.0
				v.x *= 0.996
				v.z *= 0.996
		_ball["vel"] = v
		# Check every substep so fast balls cannot tunnel through players or the goal line.
		if absf(_ball["pos"].z) >= HALF_L:
			_resolve_goal_line()
			return
		if _try_pickup():
			return


# ------------------------------------------------------------------ possession

func _try_pickup() -> bool:
	if _owner >= 0:
		return false
	var bp: Vector3 = _ball["pos"]
	var speed: float = Vector2(_ball["vel"].x, _ball["vel"].z).length()
	if bp.y > 2.2:
		return false
	var best := -1
	var best_d := 0.0
	for i in range(22):
		var pl = _players[i]
		if _off(pl):
			continue
		if i == _last_kicker and _tick_now - _kick_tick < 3:
			continue
		# A fast ball is hard to cut out: only the man it is meant for can
		# adjust to it, everyone else needs it to come within a stride.
		var reach: float = 2.6 if pl["role"] == "GK" else clampf(1.8 - speed * 0.06, 0.5, 1.5)
		if i == _last_pass_receiver and _owner < 0:
			reach += 2.2
		var d: float = (pl["pos"] as Vector2).distance_to(Vector2(bp.x, bp.z))
		if d < reach and (best < 0 or d < best_d):
			best_d = d
			best = i
	if best < 0:
		return false
	var pl = _players[best]
	# Converted to the per-substep chance (6 physics substeps per tick).
	var control_prob: float
	if best == _last_pass_receiver and _owner < 0:
		# The man the pass is meant for is expecting it: he controls it.
		control_prob = clampf(0.56 - speed * 0.009, 0.30, 0.56)
	else:
		var skill: float = 0.30 + float(pl["p"].attr("ball_control")) / 260.0 + float(pl["p"].attr("first_touch")) / 520.0
		var per_tick: float = skill * clampf(10.0 / maxf(speed, 5.0), 0.06, 0.65) * float(_weather.get("control", 1.0))
		control_prob = 1.0 - pow(1.0 - clampf(per_tick, 0.02, 0.9), 1.0 / 6.0)
	if pl["role"] == "GK":
		control_prob = maxf(control_prob, 0.85)
	control_prob *= float(_weather.get("control", 1.0)) if best != _last_pass_receiver else 1.0
	if not _rng.chance(control_prob):
		return false
	var side: int = pl["side"]
	# Offside: a pass received by an offside player is penalised.
	if best == _last_pass_receiver and _offside_at_pass:
		_add_event("offside", side, best, "%d'  Offside  %s" % [_minute, pl["p"].short_name()])
		_restart(pl["pos"], 1 - side)
		return false
	# The first player to touch a pass decides its outcome: a teammate means
	# completed, an opponent means intercepted. (Counting only the intended
	# receiver used to under-report completions badly.)
	if _passer >= 0 and _last_kicker == _passer:
		var key := "home" if int(_players[_passer]["side"]) == 0 else "away"
		if int(pl["side"]) == int(_players[_passer]["side"]):
			_stats[key]["completed"] += 1
			_players[_passer]["acts"]["pass_ok"] += 1
			if _pass_is_third_man:
				_stats[key]["third_man"] += 1
				_pass_is_third_man = false
			# Real pass event for passing-network analytics.
			var prx: float = float(_players[_passer]["pos"].x)
			var prz: float = float(_players[_passer]["pos"].y)
			var rrx: float = float(pl["pos"].x)
			var rrz: float = float(pl["pos"].y)
			var pside: int = int(_players[_passer]["side"])
			var pex: float = clampf(rrx if pside == 0 else -rrx, -22.0, 22.0)
			var pez: float = clampf((rrz + HALF_L) if pside == 0 else (HALF_L - rrz), 0.0, 105.0)
			# PPDA: this completed pass was played in the passing team's own half.
			if (prz < 0.0 and pside == 0) or (prz > 0.0 and pside == 1):
				var opp_st: Dictionary = _stats["home" if pside == 1 else "away"]
				opp_st["opp_passes_own_half"] = int(opp_st.get("opp_passes_own_half", 0)) + 1
			_add_event("pass", pside, _passer,
				"%d'  Pass  %s -> %s" % [_minute, _players[_passer]["p"].short_name(), pl["p"].short_name()],
				prx, prz, "", "", {"pass_to": best, "pass_to_id": str(pl["id"]), "pass_x": rrx, "pass_z": rrz, "pass_ex": pex, "pass_ez": pez, "third_man": _pass_is_third_man})
			# A completed pass sets up the third-man combination: a teammate
			# ahead of the receiver runs into space for the next ball.
			if _players[_passer]["role"] != "GK" and _passer != best:
				_choose_third_man(best, _passer)
			_last_assist_passer = _passer
			_last_assist_tick = _tick_now
		else:
			_stats[key]["interceptions"] += 1
			# PPDA: an interception in the opponent's half is a pressing action.
			var int_side: int = int(pl["side"])
			if ((pl["pos"] as Vector2).y > 0.0 and int_side == 0) or ((pl["pos"] as Vector2).y < 0.0 and int_side == 1):
				var int_st: Dictionary = _stats["home" if int_side == 0 else "away"]
				int_st["def_actions_opp_half"] = int(int_st.get("def_actions_opp_half", 0)) + 1
			_players[_passer]["confidence"] = clampf(float(_players[_passer].get("confidence", 0.5)) - 0.02, 0.0, 1.0)
			_pass_is_third_man = false
			_third_man_idx = -1
	_owner = best
	_last_kicker = best
	if _shot_active:
		_shot_active = false
	# GK distribution: hold briefly then pass.
	if pl["role"] == "GK":
		_pause = 1
	return true


var _offside_at_pass := false


# ------------------------------------------------------------------ decisions

func _owner_decide(tick: int) -> void:
	var pl = _players[_owner]
	if pl["role"] == "GK":
		if _pause <= 0:
			_gk_distribute(pl, _owner)
		return
	if _set_piece != "" and _owner == _set_piece_taker:
		_execute_set_piece()
		return
	if _tick_now < _protection_until and int(pl["side"]) == _protection_side:
		_pass(pl, _short_pass(_owner))
		return
	if not _rng.chance(float(tactic_factors(_team_tac(int(pl["side"])))["decision"])):
		return  # decisions are not made every single tick
	var pressure := _pressure_on(_owner)
	var tac: Dictionary = _team_tac(int(pl["side"]))
	var ins: Dictionary = pl.get("instr", Instructions.factors(Instructions.DEFAULT))
	var sign := 1.0 if int(pl["side"]) == 0 else -1.0
	var pos: Vector2 = pl["pos"]
	var goal := Vector2(0, sign * HALF_L)
	var goal_dist: float = pos.distance_to(goal)
	var man_diff: int = _men_on(int(pl["side"])) - _men_on(1 - int(pl["side"]))
	var squad_fit: float = _squad_fit(int(pl["side"]))
	# Calculate situational urgency based on match context
	var urgency: float = 1.0
	var score_diff: int = int(_score_base[0 if int(pl["side"]) == 0 else 1]) + int(_home_goals if int(pl["side"]) == 0 else _away_goals) - (int(_score_base[1 if int(pl["side"]) == 0 else 0]) + int(_away_goals if int(pl["side"]) == 0 else _home_goals))
	if score_diff <= -2 and _minute > 55:
		urgency = 1.3  # chasing game late - more aggressive
	elif score_diff >= 2 and _minute > 65:
		urgency = 0.8  # protecting lead - more conservative
	elif man_diff < 0:
		urgency = 0.7  # man down - more cautious
	# Stamina fatigue: tired players decide slower, shoot less accurately and
	# press less. A tired striker loses shooting appetite; a tired defender
	# holds off and a tired midfielder keeps it simple.
	var stam: float = clampf(float(pl["stamina"]), 0.35, 1.0)
	var fatigue: float = 1.0 - stam  # 0 fresh .. 0.65 exhausted
	var decide_penalty: float = 1.0 - fatigue * 0.25  # up to -25% decision frequency
	# Shoot decision
	if goal_dist < 26.0:
		var angle: float = _goal_angle(pos, sign)
		var shoot_p: float = (24.0 - goal_dist) / 24.0 * 0.040 * angle
		shoot_p *= 0.55 + float(pl["p"].attr("finishing")) / 150.0
		shoot_p *= 1.0 + (float(tac.get("mentality", 3)) - 3.0) * 0.12
		shoot_p *= 1.0 + (float(tac.get("tempo", 3)) - 3.0) * 0.14
		shoot_p *= clampf(1.2 - pressure * 0.3, 0.25, 1.3)
		# Urgency affects shooting: trailing teams shoot more, leading teams protect
		shoot_p *= urgency
		# Tired players shoot less: legs are heavy, technique drops off.
		shoot_p *= clampf(0.90 + stam * 0.10, 0.8, 1.0)
		# Role matters: strikers are shooters, defenders usually recycle.
		shoot_p *= 1.18 if pl["role"] == "ATT" else (0.80 if pl["role"] == "DEF" else 1.0)
		# Close range makes a shot likelier
		if goal_dist < 12.0:
			shoot_p = maxf(shoot_p, 0.06)
		if goal_dist < 8.0:
			shoot_p = maxf(shoot_p, 0.14)
		if goal_dist < 5.0:
			shoot_p = maxf(shoot_p, 0.20)
		# Individual instruction tilts shot vs pass
		shoot_p *= float(ins["shoot"])
		# Clinical finisher trait: better conversion
		if pl.has("traits") and pl.get("traits").has("clinical_finisher"):
			shoot_p *= 1.15
		# GK instruction: keepers don't shoot unless desperate
		if pl["role"] == "GK":
			shoot_p *= 0.15
		if _rng.chance(shoot_p):
			_shoot(pl)
			return
	# Cross from wide areas: width decides how often the side stretches play
	# and delivers early instead of always coming inside.
	if absf(pos.x) > 15.0 and pos.y * sign > 8.0 and goal_dist < 38.0:
		var width_i: int = int(tac.get("width", 3))
		var cross_chance: float = 0.028 + float(width_i - 1) * 0.014
		cross_chance *= urgency  # chasing teams cross more
		cross_chance *= clampf(0.90 + stam * 0.10, 0.8, 1.0)  # tired wings cross less
		if _rng.chance(cross_chance):
			_arrange_box(int(pl["side"]), 4, _owner)
			_cross_into_box(_owner)
			_stats["home" if int(pl["side"]) == 0 else "away"]["crosses"] = int(_stats["home" if int(pl["side"]) == 0 else "away"].get("crosses", 0)) + 1
			return
	# Pass?
	var pass_opt: Dictionary = _best_pass(_owner, pressure, tac)
	if not pass_opt.is_empty():
		var pass_p: float = clampf((float(pass_opt["prob"]) + pressure * 0.22) * float(ins["pass"]), 0.05, 0.95)
		# Urgency affects passing: trailing teams pass faster/longer, leading teams keep possession
		if score_diff <= -1:
			pass_p *= 1.05  # chasing: more ambitious passing
		elif score_diff >= 1:
			pass_p *= 0.95  # protecting: safer passing
		# Fatigued passers keep it shorter and safer: long risky passes drop off.
		pass_p *= clampf(0.90 + stam * 0.10, 0.8, 1.0)
		# Playmaker trait: better passing decisions
		if pl.has("traits") and pl.get("traits").has("playmaker"):
			pass_p *= 1.15
		if _rng.chance(pass_p):
			_pass(pl, pass_opt)
			return
	# Dribble: keep the ball, target handled by movement.


func _short_pass(idx: int) -> Dictionary:
	var pl = _players[idx]
	var best := -1
	var bd := 1e9
	for j in range(22):
		if j == idx:
			continue
		var mate = _players[j]
		if int(mate["side"]) != int(pl["side"]) or _off(mate):
			continue
		var d: float = (mate["pos"] as Vector2).distance_to(pl["pos"])
		if d < bd and d >= 2.0:
			bd = d
			best = j
	if best < 0:
		return {}
	return {"idx": best, "score": 0.0, "prob": 1.0}


func _choose_third_man(receiver_idx: int, passer_idx: int) -> void:
	## After a completed pass A -> B, pick the best third man C ahead of the
	## receiver and onside, so B can play the combination pass into his run.
	## Deterministic from positions, roles and lane openness.
	var receiver = _players[receiver_idx]
	var side: int = int(receiver["side"])
	var sign := 1.0 if side == 0 else -1.0
	var rpos: Vector2 = receiver["pos"]
	var line: float = _offside_line(side)
	var ball_depth: float = float(_ball["pos"].z) * sign
	_third_man_idx = -1
	_third_man_until = -100
	var best := -1
	var best_score := -1e9
	for j in range(22):
		if j == receiver_idx or j == passer_idx:
			continue
		var mate = _players[j]
		if int(mate["side"]) != side or _off(mate) or mate["role"] == "GK":
			continue
		var mpos: Vector2 = mate["pos"]
		var depth: float = mpos.y * sign
		# Must be ahead of both the receiver and the ball, and onside.
		if depth <= maxf(rpos.y * sign, ball_depth) + 1.0:
			continue
		if depth > line - 0.8:
			continue
		var nearest := 1e9
		for k in range(22):
			var op = _players[k]
			if int(op["side"]) == side or _off(op):
				continue
			nearest = minf(nearest, mpos.distance_to(op["pos"]))
		var sc: float = clampf((nearest - 1.0) / 6.0, 0.0, 1.0) * 0.55
		sc += clampf((depth - maxf(rpos.y * sign, ball_depth)) / 20.0, 0.0, 1.0) * 0.35
		if mate["role"] == "ATT":
			sc += 0.25
		elif mate["role"] == "MID":
			sc += 0.12
		if _lane_open(rpos, mpos, side):
			sc += 0.25
		if sc > best_score:
			best_score = sc
			best = j
	if best >= 0:
		_third_man_idx = best
		_third_man_until = _tick_now + 35


func _pressure_on(idx: int) -> float:
	var pl = _players[idx]
	var pos: Vector2 = pl["pos"]
	var side: int = int(pl["side"])
	var sign := 1.0 if side == 0 else -1.0
	var nearest := 1e9
	var near_count: float = 0.0
	for j in range(22):
		var op = _players[j]
		if int(op["side"]) == side or _off(op):
			continue
		var d: float = Vector2(op["pos"]).distance_to(pos)
		nearest = minf(nearest, d)
		# Count how many defenders are near the ball carrier
		if d < 6.0:
			near_count += 1.0
		if d < 3.0:
			near_count += 1.0  # Extra weight for very close pressure
	# Base pressure from nearest defender
	var base_pressure: float = clampf((8.0 - nearest) / 8.0, 0.0, 1.0)
	# Pressing tactic multiplier
	var press: int = int(_team_tac(side).get("pressing", 3))
	var press_factor: float = 0.72 + float(press) * 0.11
	# Multiple defenders pressing = higher pressure (coordinated press)
	var numbers_factor: float = clampf(1.0 + near_count * 0.18, 0.0, 2.0)
	# Squad stamina affects pressing ability
	var squad_fit: float = _squad_fit(side)
	var stamina_factor: float = clampf(0.7 + squad_fit * 0.4, 0.5, 1.2)
	return clampf(base_pressure * press_factor * numbers_factor * stamina_factor, 0.0, 1.5)


func _goal_angle(pos: Vector2, sign: float) -> float:
	## 1.0 from directly in front of the goal, lower from tight angles.
	var goal := Vector2(0, sign * HALF_L)
	var d: Vector2 = (goal - pos)
	var dist: float = maxf(d.length(), 1.0)
	var lateral: float = absf(pos.x)
	return clampf(1.0 - lateral / maxf(dist, 6.0) * 0.7, 0.15, 1.0)


func _best_pass(idx: int, pressure: float, tac: Dictionary) -> Dictionary:
	var pl = _players[idx]
	var side: int = pl["side"]
	var pos: Vector2 = pl["pos"]
	var risk: int = int(tac.get("passing_risk", 3))
	var tempo: int = int(tac.get("tempo", 3))
	var mentality: int = int(tac.get("mentality", 3))
	var width: int = int(tac.get("width", 3))
	var best: Dictionary = {}
	var best_score := -1e9
	var passing_skill: float = float(pl["p"].attr("passing")) + float(pl["p"].attr("vision")) * 0.5 + float(pl["p"].attr("technique")) * 0.3
	var skill_factor: float = clampf(0.5 + passing_skill / 150.0, 0.4, 1.6)
	for j in range(22):
		if j == idx:
			continue
		var mate = _players[j]
		if int(mate["side"]) != side or _off(mate):
			continue
		var mpos: Vector2 = mate["pos"]
		var d: float = pos.distance_to(mpos)
		if d < 4.0 or d > 52.0:
			continue
		var runner_behind: bool = str(_run_roles.get(j, "")) == "in_behind"
		var lane_ok: bool = _lane_open(pos, mpos, side)
		if not lane_ok and not runner_behind:
			continue
		var progress: float = (mpos.y - pos.y) * (1.0 if side == 0 else -1.0)
		# Base score: progress forward, penalize long distance quadratically
		var score: float = progress * 0.05 - d * 0.045 - pow(d / 32.0, 2.0) * 0.9
		# Better players are better passing targets
		score += float(mate["p"].overall) * 0.025
		# Tempo affects pass selection: higher tempo = more direct, faster passes
		score += progress * float(tempo - 3) * 0.014
		# Mentality affects pass selection: more attacking = more forward passes
		score += (float(mentality) - 3.0) * 0.03 * progress
		# Attackers are good passing targets in attacking areas
		score += (1.0 if mate["role"] == "ATT" else 0.0) * 0.4
		# Passing risk affects risk/reward tradeoff
		score += (float(risk) - 3.0) * progress * 0.05
		# Width affects lateral passing: higher width = more crosses/wide passes
		score += absf(mpos.x - pos.x) * 0.006 * float(width - 3)
		# A third-man runner is the intended target of the combination
		if j == _third_man_idx and _tick_now <= _third_man_until:
			score += 0.5
		if runner_behind:
			# A through ball is worth attempting even through a crowded lane
			score += 0.9 if lane_ok else 0.5
		# Prefer receivers with space: closely marked teammates are intercepted
		var crowding := 0.0
		var nearest_opp := 1e9
		for k in range(22):
			var op = _players[k]
			if int(op["side"]) == side or _off(op):
				continue
			var od: float = mpos.distance_to(op["pos"])
			if od < 4.0:
				crowding += 4.0 - od
			nearest_opp = minf(nearest_opp, od)
		score -= crowding * 0.12
		# Bonus for open space around receiver
		if nearest_opp > 6.0:
			score += 0.15
		elif nearest_opp > 3.0:
			score += 0.05
		# Penalty for passes into heavy traffic
		if crowding > 6.0 and not runner_behind:
			score -= 0.5
		if score > best_score:
			best_score = score
			best = {"idx": j, "score": score}
	if best.is_empty():
		return {}
	# Higher probability when under pressure or when the option is much better.
	# Skill affects decision quality: better passers make better choices
	var prob: float = clampf(0.20 + pressure * 0.5 + best_score * 0.015 + skill_factor * 0.1, 0.04, 0.92)
	if int(best["idx"]) == _third_man_idx and _tick_now <= _third_man_until:
		prob = minf(0.95, prob + 0.10)
	# Check if best player is a runner behind (need to check again since it's out of scope)
	var best_player = _players[int(best["idx"])]
	var runner_behind_best: bool = str(_run_roles.get(int(best["idx"]), "")) == "in_behind"
	if runner_behind_best and _tick_now <= _third_man_until:
		prob = minf(0.95, prob + 0.05)
	best["prob"] = prob
	return best


func _lane_open(from: Vector2, to: Vector2, side: int) -> bool:
	var dir: Vector2 = (to - from)
	var length: float = dir.length()
	if length < 0.1:
		return true
	dir /= length
	for j in range(22):
		var op = _players[j]
		if int(op["side"]) == side or _off(op):
			continue
		var rel: Vector2 = Vector2(op["pos"]) - from
		var along: float = rel.dot(dir)
		if along < 0.5 or along > length - 0.5:
			continue
		var perp: float = absf(rel.cross(dir))
		# A defender can reach a stride sideways: a lane is only open when he
		# could not get a touch on the ball as it goes past.
		if perp < 5.0:
			return false
	return true


func _pass(passer, opt: Dictionary) -> void:
	var receiver = _players[int(opt["idx"])]
	# Lead the receiver toward where he is running so the ball meets him
	# instead of the patch of grass he left.
	# Aimed at the receiver's feet: the receiver is the one who comes to
	# meet the ball (a predicted lead measured worse on paired matches).
	var target: Vector2 = receiver["pos"]
	target.x = clampf(target.x, -HALF_W + 1.0, HALF_W - 1.0)
	target.y = clampf(target.y, -HALF_L + 1.0, HALF_L - 1.0)
	var dist: float = Vector2(passer["pos"]).distance_to(target)
	var skill: float = float(passer["p"].attr("passing")) * 0.55 + float(passer["p"].attr("vision")) * 0.25 + float(passer["p"].attr("technique")) * 0.20
	var pressured: float = _pressure_on(_owner) if _owner >= 0 else 0.0
	var risk: int = int(_team_tac(int(passer["side"])).get("passing_risk", 3))
	# Tired passers misplace more: error grows as stamina drops.
	var stam: float = clampf(float(passer["stamina"]), 0.35, 1.0)
	var fatigue_err: float = 1.0 + (1.0 - stam) * 0.3  # up to +30% error when exhausted
	var error: float = clampf(3.2 - skill * 0.030, 0.4, 2.2) * (0.55 + dist / 90.0) * float(_weather.get("pass_error", 1.0)) * (1.0 + pressured * 0.40) * (1.0 + float(risk - 3) * 0.15) * _psy(_players.find(passer)) * fatigue_err
	var aim: Vector2 = target + Vector2(_rng.range_f(-error, error), _rng.range_f(-error, error))
	var flight: float = clampf(dist / 16.0, 0.15, 2.0)
	var speed: float = clampf(dist / flight, 8.0, 32.0)
	var dir3: Vector3 = Vector3(aim.x - _ball["pos"].x, 0, aim.y - _ball["pos"].z).normalized()
	_ball["vel"] = dir3 * speed + Vector3(0, clampf(dist * 0.05, 0.0, 4.0), 0)
	_owner = -1
	_last_kicker = _players.find(passer)
	_kick_tick = _tick_now
	_passer = int(_last_kicker)
	_last_pass_receiver = int(opt["idx"])
	_last_pass_tick = _tick_now
	_offside_at_pass = _is_offside(receiver)
	_pass_is_third_man = _third_man_idx >= 0 and _tick_now <= _third_man_until and int(opt["idx"]) == _third_man_idx
	if _third_man_idx >= 0 and not _pass_is_third_man:
		_third_man_idx = -1
	_stats["home" if passer["side"] == 0 else "away"]["passes"] += 1
	# Passing accuracy is tracked when the intended receiver gets it.
	passer["last_pass_target"] = int(opt["idx"])
	passer["acts"]["pass_try"] += 1


func _try_tackles(tick: int) -> void:
	if _owner < 0 or _pause > 0:
		return
	if _tick_now < _protection_until:
		return
	var carrier = _players[_owner]
	if carrier["role"] == "GK":
		return
	for j in range(22):
		var op = _players[j]
		if int(op["side"]) == int(carrier["side"]) or _off(op):
			continue
		var d: float = (op["pos"] as Vector2).distance_to(carrier["pos"])
		if d > 2.4:
			continue
		var press: int = int(_team_tac(int(op["side"])).get("pressing", 3))
		# Defenders are careful inside their own box (no cheap penalties).
		var sign_def := 1.0 if int(op["side"]) == 0 else -1.0
		var in_own_box: bool = (op["pos"] as Vector2).distance_to(Vector2(0, -sign_def * HALF_L)) < 16.5
		var attempt: float = 0.22 + float(press) * 0.035
		attempt *= float(op.get("instr", {}).get("tackle", 1.0))
		# Ball winner trait: better at winning tackles
		if op.has("traits") and op.get("traits").has("ball_winner"):
			attempt *= 1.15
		var penalty_zone: bool = (op["pos"] as Vector2).distance_to(Vector2(0, -sign_def * HALF_L)) < 13.0 and absf((op["pos"] as Vector2).x) < 20.16
		if in_own_box:
			attempt *= 0.15
		if not _rng.chance(attempt):
			continue
		var def_skill: float = float(op["p"].attr("tackling")) * 0.5 + float(op["p"].attr("marking")) * 0.3 + float(op["p"].attr("anticipation")) * 0.2
		var atk_skill: float = float(carrier["p"].attr("dribbling")) * 0.45 + float(carrier["p"].attr("ball_control")) * 0.35 + float(carrier["p"].attr("agility")) * 0.2
		var win_p: float = clampf(def_skill / (def_skill + atk_skill) + float(press - 3) * 0.03, 0.30, 0.80)
		if _rng.chance(win_p):
			# Defender wins the ball.
			op["acts"]["tackles"] += 1
			var tac_st: Dictionary = _stats["home" if int(op["side"]) == 0 else "away"]
			tac_st["tackles"] += 1
			# PPDA: a tackle won in the opponent's half is a pressing action.
			if ((op["pos"] as Vector2).y > 0.0 and int(op["side"]) == 0) or ((op["pos"] as Vector2).y < 0.0 and int(op["side"]) == 1):
				tac_st["def_actions_opp_half"] = int(tac_st.get("def_actions_opp_half", 0)) + 1
			_owner = j
			_last_kicker = j
			_passer = -1
			_pass_is_third_man = false
			_third_man_idx = -1
			_shot_active = false
			if _rng.chance(0.02):
				_injure_random(carrier)
		elif _rng.chance(0.07 if penalty_zone else 0.60):
			_foul(op, carrier)
		return


func _foul(fouler, victim) -> void:
	var side: int = fouler["side"]
	var st: Dictionary = _stats["home" if side == 0 else "away"]
	st["fouls"] += 1
	# PPDA: a foul committed in the opponent's half is a pressing action.
	if ((fouler["pos"] as Vector2).y > 0.0 and side == 0) or ((fouler["pos"] as Vector2).y < 0.0 and side == 1):
		st["def_actions_opp_half"] = int(st.get("def_actions_opp_half", 0)) + 1
	var pos: Vector2 = victim["pos"]
	var sign := 1.0 if side == 0 else -1.0
	var own_goal := Vector2(0, -sign * HALF_L)
	var penalty: bool = pos.distance_to(own_goal) < 13.0 and absf(pos.x) < 20.16
	var card_chance: float = 0.07 if penalty else 0.20
	# Referee personality: strict shows cards more easily, lenient lets play flow.
	var ref_mult: Dictionary = REFEREE_PERSONALITIES.get(_referee, REFEREE_PERSONALITIES["balanced"])
	card_chance *= ref_mult.get("yellow_mult", 1.0)
	# Slightly more bookings as tension rises late in the match (realism, small).
	var late_bonus: float = 0.0
	if _minute >= 75:
		late_bonus += 0.03
	if _minute >= 88:
		late_bonus += 0.02
	card_chance = clampf(card_chance + late_bonus, 0.0, 0.35)
	if _rng.chance(card_chance):
		fouler["yellow"] = int(fouler["yellow"]) + 1
		st["yellow"] += 1
		_add_event("yellow", side, _players.find(fouler), "%d'  Yellow card  %s" % [_minute, fouler["p"].short_name()], pos.x, pos.y)
		if int(fouler["yellow"]) >= 2 and not fouler["sent_off"]:
			fouler["sent_off"] = true
			st["red"] += 1
			_add_event("red", side, _players.find(fouler), "%d'  Red card (second yellow)  %s" % [_minute, fouler["p"].short_name()], pos.x, pos.y)
			_finalize_player(fouler, _minute)
			_run_review(0, "red")
			_run_review(1, "red")
	if penalty:
		_penalty(victim, side)
	else:
		_free_kick(victim, pos)
	var injury_chance: float = 0.04
	if _minute >= 70:
		injury_chance += 0.01
	if _rng.chance(injury_chance):
		_injure_random(victim)


func _penalty(victim, defending_side: int) -> void:
	var atk_side: int = victim["side"]
	var taker_idx := -1
	var best := -1.0
	for i in range(22):
		var pl = _players[i]
		if int(pl["side"]) != atk_side or _off(pl):
			continue
		var v: float = float(pl["p"].attr("finishing")) + float(pl["p"].attr("composure"))
		if v > best:
			best = v
			taker_idx = i
	if taker_idx < 0:
		return
	var spot := Vector2(0, HALF_L - 11.0 if atk_side == 0 else -HALF_L + 11.0)
	var gk_idx := _gk_index(defending_side)
	var taker = _players[taker_idx]
	var score_chance := 0.80 + (float(taker["p"].attr("finishing")) - 70.0) * 0.0015 + (float(taker["p"].attr("composure")) - 70.0) * 0.002
	var gk_reflex := 70.0
	if gk_idx >= 0:
		gk_reflex = float(_players[gk_idx]["p"].attr("reflexes"))
		score_chance -= (gk_reflex - 70.0) * 0.002
	# The taker picks a side (or goes down the middle); the keeper commits.
	var side_roll: float = _rng.randf()
	var shot_side := 0
	if side_roll < PENALTY_CENTRE_SHARE:
		shot_side = 0
	elif side_roll < PENALTY_CENTRE_SHARE + (1.0 - PENALTY_CENTRE_SHARE) * 0.5:
		shot_side = -1
	else:
		shot_side = 1
	var keeper_side := 0
	if gk_idx >= 0:
		var gk = _players[gk_idx]
		var read: float = clampf(0.48 + (float(gk["p"].attr("anticipation")) - float(taker["p"].attr("composure"))) * 0.004 + (gk_reflex - 70.0) * 0.0025, 0.34, 0.68)
		if shot_side == 0:
			if _rng.chance(read):
				keeper_side = 0
			else:
				keeper_side = -1 if _rng.chance(0.5) else 1
		elif _rng.chance(read):
			keeper_side = shot_side
		else:
			var dive_roll: float = _rng.randf()
			if dive_roll < 0.20:
				keeper_side = 0
			elif dive_roll < 0.90:
				keeper_side = -shot_side
			else:
				keeper_side = shot_side
	score_chance += penalty_side_delta(shot_side, keeper_side)
	_add_event("penalty", atk_side, taker_idx, "%d'  Penalty!  %s" % [_minute, taker["p"].short_name()], spot.x, spot.y, "", "", {"shot_side": shot_side, "keeper_side": keeper_side})
	var pst: Dictionary = _stats["home" if atk_side == 0 else "away"]
	pst["shots"] += 1
	pst["on_target"] += 1
	pst["xg"] += 0.76
	taker["acts"]["shots"] += 1
	if _rng.chance(clampf(score_chance, 0.55, 0.9)):
		if atk_side == 0:
			_home_goals += 1
		else:
			_away_goals += 1
		taker["acts"]["goals"] += 1
		_run_review(0, "goal")
		_run_review(1, "goal")
		_add_event("goal", atk_side, taker_idx, "%d-%d" % [_home_goals, _away_goals], spot.x, spot.y, taker["id"])
		_pause = 2
		_reset_kickoff(defending_side)
	else:
		var sign := 1.0 if atk_side == 0 else -1.0
		var rebound: bool = gk_idx >= 0 and _rng.chance(PENALTY_REBOUND_CHANCE)
		if gk_idx >= 0:
			_players[gk_idx]["acts"]["saves"] += 1
			_stats["home" if defending_side == 0 else "away"]["saves"] += 1
			_add_event("save", defending_side, gk_idx, "%d'  Penalty saved!  %s" % [_minute, _players[gk_idx]["p"].short_name()], spot.x, spot.y, "", "", {"penalty": true, "rebound": rebound})
		_ball["pos"] = Vector3(spot.x, BALL_R, spot.y)
		if rebound:
			# The keeper parries it back into play: a scramble follows instead
			# of a dead ball.
			var target := Vector3(_rng.range_f(-8.0, 8.0), _rng.range_f(1.5, 4.0), -sign * _rng.range_f(4.0, 12.0))
			_ball["vel"] = (target - _ball["pos"]).normalized() * _rng.range_f(8.0, 14.0)
			_owner = -1
			_last_kicker = gk_idx
			_kick_tick = _tick_now
			_pause = 1
		else:
			_pause = 2
			_owner = gk_idx if gk_idx >= 0 else _nearest_player(spot, defending_side)
			_ball["vel"] = Vector3.ZERO


func _best_taker(side: int, attrs: Array, exclude: int = -1) -> int:
	var best := -1
	var best_score := -1.0
	for i in range(22):
		if i == exclude:
			continue
		var pl = _players[i]
		if int(pl["side"]) != side or _off(pl) or pl["role"] == "GK":
			continue
		var score := 0.0
		for a in attrs:
			score += float(pl["p"].attr(str(a)))
		score *= clampf(float(pl["stamina"]), 0.5, 1.0)
		if score > best_score:
			best_score = score
			best = i
	return best


func _arrange_box(attacking_side: int, count: int, exclude: int = -1) -> void:
	## Places attackers in the box for a cross and defenders goal-side of them.
	var sign := 1.0 if attacking_side == 0 else -1.0
	var goal_y := sign * HALF_L
	var att: Array = []
	var dfn: Array = []
	for i in range(22):
		if i == exclude:
			continue
		var pl = _players[i]
		if _off(pl) or pl["role"] == "GK":
			continue
		if int(pl["side"]) == attacking_side:
			att.append([float(pl["p"].attr("heading")) + float(pl["p"].attr("jumping")) * 0.8 + float(pl["p"].attr("strength")) * 0.4, i])
		else:
			dfn.append([float(pl["p"].attr("marking")) + float(pl["p"].attr("heading")) * 0.6, i])
	att.sort_custom(func(a, b): return a[0] > b[0])
	dfn.sort_custom(func(a, b): return a[0] > b[0])
	var xs := [-6.5, 0.0, 6.5, -3.5, 3.5]
	var ys := [5.5, 7.5, 6.0, 10.5, 9.0]
	for k in range(mini(count, att.size())):
		_players[int(att[k][1])]["pos"] = Vector2(float(xs[k]), goal_y - sign * float(ys[k]))
	for k in range(mini(count, dfn.size())):
		_players[int(dfn[k][1])]["pos"] = Vector2(float(xs[k]) * 0.9, goal_y - sign * (float(ys[k]) - 1.4))


func _corner(attacking_side: int, spot: Vector2) -> void:
	_stats["home" if attacking_side == 0 else "away"]["corners"] += 1
	var taker := _best_taker(attacking_side, ["crossing", "technique", "passing"])
	if taker < 0:
		return
	_arrange_box(attacking_side, 5, taker)
	_restart(spot, attacking_side, taker)
	# Some corners are played short to a teammate instead of crossed.
	var short: bool = _rng.chance(SHORT_CORNER_CHANCE)
	_add_event("corner", attacking_side, taker, "%d'  Corner  %s" % [_minute, _players[taker]["p"].short_name()], spot.x, spot.y, "", "", {"short": short})
	_set_piece = "corner_short" if short else "corner"
	_set_piece_taker = taker
	if short:
		var sign := 1.0 if attacking_side == 0 else -1.0
		var dir: Vector2 = (Vector2(0, sign * HALF_L) - spot).normalized()
		var short_pos: Vector2 = spot + dir * 8.0
		var mate := -1
		var bd := 1e9
		for i in range(22):
			var pl = _players[i]
			if i == taker or int(pl["side"]) != attacking_side or _off(pl) or pl["role"] == "GK":
				continue
			var d: float = (pl["pos"] as Vector2).distance_to(short_pos)
			if d < bd:
				bd = d
				mate = i
		if mate >= 0:
			_players[mate]["pos"] = short_pos
			_players[mate]["face"] = dir
			_set_piece_mate = mate


func _free_kick(victim, pos: Vector2) -> void:
	var side: int = victim["side"]
	var taker := _best_taker(side, ["shooting", "technique", "passing"])
	if taker < 0:
		_restart(pos, side)
		return
	var sign := 1.0 if side == 0 else -1.0
	var goal := Vector2(0, sign * HALF_L)
	var dist: float = pos.distance_to(goal)
	var angle: float = _goal_angle(pos, sign)
	_restart(pos, side, taker)
	if dist < 32.0 and angle > 0.15 and pos.y * sign > -10.0:
		_set_piece = "freekick_shot"
		_set_piece_taker = taker
	elif pos.y * sign > 0.0:
		# A lay-off (indirect) or a cross, depending on range.
		if dist < 45.0 and _rng.chance(INDIRECT_FK_CHANCE):
			_set_piece = "freekick_indirect"
		else:
			_set_piece = "freekick_cross"
		_set_piece_taker = taker


func _execute_set_piece() -> void:
	var kind := _set_piece
	var taker := _set_piece_taker
	var mate := _set_piece_mate
	_set_piece = ""
	_set_piece_taker = -1
	_set_piece_mate = -1
	if taker < 0 or taker >= 22:
		return
	var pl = _players[taker]
	pl["pos"] = Vector2(_ball["pos"].x, _ball["pos"].z)
	var pp: Vector2 = pl["pos"]
	match kind:
		"corner":
			_cross_into_box(taker)
		"corner_short":
			if mate >= 0 and mate < 22:
				_pass(pl, {"idx": mate})
		"freekick_shot":
			_add_event("freekick", int(pl["side"]), taker, "%d'  Free kick  %s" % [_minute, pl["p"].short_name()], pp.x, pp.y)
			_arrange_wall(pl, 3)
			_shoot(pl, true)
		"freekick_cross":
			_add_event("freekick", int(pl["side"]), taker, "%d'  Free kick  %s" % [_minute, pl["p"].short_name()], pp.x, pp.y)
			_arrange_box(int(pl["side"]), 4, taker)
			_cross_into_box(taker)
		"freekick_indirect":
			var side: int = int(pl["side"])
			_add_event("freekick", side, taker, "%d'  Free kick  %s" % [_minute, pl["p"].short_name()], pp.x, pp.y, "", "", {"indirect": true})
			var lay_mate := _best_taker(side, ["shooting", "technique", "composure"], taker)
			if lay_mate >= 0:
				var sign := 1.0 if side == 0 else -1.0
				var goal := Vector2(0, sign * HALF_L)
				var lay: Vector2 = pp + (goal - pp).normalized() * 3.0 + Vector2(_rng.range_f(-1.5, 1.5), _rng.range_f(-1.5, 1.5))
				_players[lay_mate]["pos"] = lay
				_players[lay_mate]["face"] = (goal - lay).normalized()
				_pass(pl, {"idx": lay_mate})
			else:
				_shoot(pl, true)


func _cross_into_box(taker_idx: int) -> void:
	var pl = _players[taker_idx]
	var side: int = pl["side"]
	var sign := 1.0 if side == 0 else -1.0
	var goal_y := sign * HALF_L
	var from: Vector3 = _ball["pos"]
	var cross_skill: float = float(pl["p"].attr("crossing")) * 0.6 + float(pl["p"].attr("technique")) * 0.25 + float(pl["p"].attr("passing")) * 0.15
	var err: float = clampf((80.0 - cross_skill) * 0.10, 0.0, 3.5)
	var target := Vector3(_rng.range_f(-4.0, 4.0) + _rng.range_f(-err, err), _rng.range_f(1.8, 3.2), goal_y - sign * _rng.range_f(5.0, 8.5))
	var dir: Vector3 = (target - from).normalized()
	var speed: float = 16.0 + cross_skill * 0.08
	_ball["vel"] = dir * speed + Vector3(0, 2.5, 0)
	_owner = -1
	_last_kicker = taker_idx
	_kick_tick = _tick_now
	_passer = taker_idx
	_last_pass_tick = _tick_now
	_last_pass_receiver = -1
	_shot_active = false


func _arrange_wall(shooter, count: int) -> void:
	## Lines defenders up 9.15 m from the ball, between it and the goal.
	var from := Vector2(_ball["pos"].x, _ball["pos"].z)
	var sign := 1.0 if int(shooter["side"]) == 0 else -1.0
	var goal := Vector2(0, sign * HALF_L)
	var dir := (goal - from).normalized()
	if dir.length() < 0.1:
		return
	var perp := Vector2(-dir.y, dir.x)
	var cand: Array = []
	for i in range(22):
		var op = _players[i]
		if int(op["side"]) == int(shooter["side"]) or _off(op) or op["role"] == "GK":
			continue
		cand.append([(Vector2(op["pos"]) as Vector2).distance_to(from), i])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var n: int = mini(count, cand.size())
	for k in range(n):
		var off: float = (float(k) - (float(n) - 1.0) * 0.5) * 1.0
		_players[int(cand[k][1])]["pos"] = from + dir * 9.15 + perp * off


func _wall_count(shooter) -> int:
	var from: Vector2 = shooter["pos"]
	var n := 0
	for i in range(22):
		var op = _players[i]
		if int(op["side"]) == int(shooter["side"]) or _off(op) or op["role"] == "GK":
			continue
		if (Vector2(op["pos"]) as Vector2).distance_to(from) < 9.6:
			n += 1
	return n


func _offside_line(side: int) -> float:
	## The second-last defender's depth in the attacking direction of `side`
	## (a large number when there is no defending line).
	var sign := 1.0 if side == 0 else -1.0
	var depths: Array = []
	for j in range(22):
		var op = _players[j]
		if int(op["side"]) == side or _off(op):
			continue
		depths.append(float((Vector2(op["pos"]).y) * sign))
	depths.sort()
	depths.reverse()
	if depths.size() >= 2:
		return float(depths[1])
	if depths.size() == 1:
		return float(depths[0])
	return HALF_L


func _is_offside(receiver) -> bool:
	var side: int = receiver["side"]
	var sign := 1.0 if side == 0 else -1.0
	var rpos: Vector2 = receiver["pos"]
	# Ball must be played forward of the receiver's own half.
	if rpos.y * sign < 0.0:
		return false
	# A player level with or behind the ball is never offside.
	if rpos.y * sign <= float(_ball["pos"].z) * sign:
		return false
	var defenders := []
	for j in range(22):
		var op = _players[j]
		if int(op["side"]) == side or _off(op):
			continue
		defenders.append(float(Vector2(op["pos"]).y) * sign)
	defenders.sort()
	defenders.reverse()
	# Second-last defender line (measured in attacking direction).
	var line: float = defenders[1] if defenders.size() >= 2 else (defenders[0] if defenders.size() == 1 else HALF_L)
	return rpos.y * sign > line + 0.5


func _shoot(pl, fk: bool = false) -> void:
	var side: int = pl["side"]
	var sign := 1.0 if side == 0 else -1.0
	var pos: Vector2 = pl["pos"]
	var goal_x: float = _rng.range_f(-GOAL_HALF_W * 0.95, GOAL_HALF_W * 0.95)
	var goal_y: float = _rng.range_f(0.2, GOAL_H)
	var target := Vector3(goal_x, goal_y, sign * HALF_L)
	var skill: float
	if fk:
		skill = float(pl["p"].attr("shooting")) * 0.45 + float(pl["p"].attr("technique")) * 0.35 + float(pl["p"].attr("composure")) * 0.20
	else:
		skill = float(pl["p"].attr("finishing")) * 0.5 + float(pl["p"].attr("shooting")) * 0.25 + float(pl["p"].attr("composure")) * 0.25
	var dist: float = pos.distance_to(Vector2(0, sign * HALF_L))
	var spread: float = clampf(13.0 - skill * 0.10, 3.0, 11.0) * (0.55 + dist / 34.0) * 0.88
	spread *= clampf(1.25 - _pressure_on(_players.find(pl)) * 0.35, 0.6, 1.3)
	if fk:
		spread *= 1.0 + float(_wall_count(pl)) * 0.10
	# Tired strikers shoot with less accuracy: legs are heavy.
	var stam: float = clampf(float(pl["stamina"]), 0.35, 1.0)
	spread *= clampf(1.0 + (1.0 - stam) * 0.35, 1.0, 1.6)
	spread *= float(_weather.get("shot_spread", 1.0)) * _psy(_players.find(pl))
	target.x += _rng.range_f(-spread, spread)
	target.y += _rng.range_f(-spread * 0.5, spread * 0.5)
	var from := Vector2(_ball["pos"].x, _ball["pos"].z)
	var dir3: Vector3 = (target - Vector3(from.x, 0, from.y)).normalized()
	var speed: float = 22.0 + float(pl["p"].attr("shooting")) * 0.12
	_ball["vel"] = dir3 * speed + Vector3(0, 1.5, 0)
	_owner = -1
	_last_kicker = _players.find(pl)
	_kick_tick = _tick_now
	_shot_by = int(_last_kicker)
	_shot_active = true
	_shot_saved = false
	_shot_xg = _estimate_xg(pos, sign) * (0.6 if fk else 1.0)
	pl["acts"]["shots"] += 1
	pl["acts"]["xg"] = float(pl["acts"].get("xg", 0.0)) + _shot_xg
	var st: Dictionary = _stats["home" if side == 0 else "away"]
	st["shots"] += 1
	st["xg"] += _shot_xg
	# xA: credit the passer who supplied this shot (real simulation data).
	if _last_assist_passer >= 0 and _last_assist_passer != _players.find(pl):
		if _tick_now - _last_assist_tick <= 90:
			var passer = _players[_last_assist_passer]
			if int(passer["side"]) == side and not _off(passer):
				passer["acts"]["xa"] = float(passer["acts"].get("xa", 0.0)) + _shot_xg
				st["xa"] = float(st.get("xa", 0.0)) + _shot_xg


func _estimate_xg(pos: Vector2, sign: float) -> float:
	var goal := Vector2(0, sign * HALF_L)
	var d: float = pos.distance_to(goal)
	var angle: float = _goal_angle(pos, sign)
	return clampf(0.22 * exp(-d / 16.0) * angle, 0.01, 0.5)


static func gk_release_weights(short_score: float, long_score: float, counter_score: float,
		pressure: float, tactics: Dictionary, instruction_id: String = "balanced",
		score_diff: int = 0, minute: int = 0) -> Dictionary:
	## Bounded release probabilities for a goalkeeper: patient short build-up,
	## a longer clearance or a quick counter when the opponents are out of
	## shape. Pressure pushes him long; a "pass" instruction favours short
	## build-up; chasing late or a high line opens the counter.
	var tempo: int = clampi(int(tactics.get("tempo", 3)), 1, 5)
	var risk: int = clampi(int(tactics.get("passing_risk", 3)), 1, 5)
	var ment: int = clampi(int(tactics.get("mentality", 3)), 1, 5)
	var direct: float = float(tempo - 3) * 0.10 + float(risk - 3) * 0.06 + float(ment - 3) * 0.04
	var press: float = clampf(pressure, 0.0, 1.0)
	var w_short: float = maxf(0.0, 0.55 + clampf(short_score, -1.0, 1.5) * 0.35 - press * 0.38 - direct * 0.20)
	var w_long: float = maxf(0.05, 0.34 + clampf(long_score, 0.0, 1.3) * 0.25 + press * 0.32 + direct * 0.16)
	var w_counter: float = 0.0
	if counter_score > 0.0:
		w_counter = maxf(0.0, counter_score * 0.50 + direct * 0.10)
	match str(instruction_id):
		"pass":
			w_short *= 1.65
			w_long *= 0.60
			w_counter *= 0.70
		"shoot":
			w_counter *= 1.35
			w_long *= 1.10
			w_short *= 0.75
		"hold", "defend":
			w_short *= 0.70
			w_long *= 1.20
		"attack":
			w_counter *= 1.20
		_:
			pass
	if score_diff < 0 and minute >= 60:
		var urgency: float = clampf(float(minute - 55) / 30.0, 0.0, 1.0)
		w_counter *= 1.0 + urgency * 0.50
		w_long *= 1.0 + urgency * 0.25
		w_short *= 1.0 - urgency * 0.25
	elif score_diff > 0 and minute >= 70:
		var protect: float = clampf(float(minute - 65) / 25.0, 0.0, 1.0)
		w_short *= 1.0 + protect * 0.25
		w_long *= 1.0 - protect * 0.10
	var total: float = w_short + w_long + w_counter
	if total <= 0.0001:
		return {"short": 0.0, "long": 1.0, "counter": 0.0}
	return {"short": w_short / total, "long": w_long / total, "counter": w_counter / total}


func _gk_short_best(gi: int) -> Dictionary:
	## Best short build-up option: open teammate with an open lane and some
	## forward progress, valued by the keeper's passing/vision/composure.
	var gk = _players[gi]
	var side: int = int(gk["side"])
	var sign := 1.0 if side == 0 else -1.0
	var gpos: Vector2 = gk["pos"]
	var kq: float = (float(gk["p"].attr("passing")) + float(gk["p"].attr("vision")) + float(gk["p"].attr("composure"))) / 300.0
	var best := {}
	var best_score := -1e9
	for j in range(22):
		if j == gi:
			continue
		var mate = _players[j]
		if int(mate["side"]) != side or _off(mate) or mate["role"] == "GK":
			continue
		var mpos: Vector2 = mate["pos"]
		var d: float = gpos.distance_to(mpos)
		if d < 5.0 or d > 38.0:
			continue
		var nearest := 1e9
		var crowd := 0.0
		for k in range(22):
			var op = _players[k]
			if int(op["side"]) == side or _off(op):
				continue
			var od: float = mpos.distance_to(op["pos"])
			nearest = minf(nearest, od)
			if od < 4.0:
				crowd += 4.0 - od
		var openness: float = clampf((nearest - 1.5) / 6.0, 0.0, 1.0)
		var progress: float = (mpos.y - gpos.y) * sign
		var score: float = openness * 0.75 - minf(crowd, 4.0) * 0.10 + clampf(progress, -12.0, 28.0) * 0.012
		if _lane_open(gpos, mpos, side):
			score += 0.25
		else:
			score -= 0.65
		if mate["role"] == "DEF" or mate["role"] == "MID":
			score += 0.15
		if d > 26.0:
			score -= (d - 26.0) * 0.035
		score *= 0.80 + kq * 0.40
		if score > best_score:
			best_score = score
			best = {"idx": j, "score": score}
	if best.is_empty():
		return {}
	best["score"] = clampf(best_score, -1.0, 1.5)
	return best


func _gk_long_best(gi: int) -> Dictionary:
	## Best long clearance target: a forward/midfielder who can attack the
	## ball in the air, with some space and progress up the pitch.
	var gk = _players[gi]
	var side: int = int(gk["side"])
	var sign := 1.0 if side == 0 else -1.0
	var gpos: Vector2 = gk["pos"]
	var best := {}
	var best_score := -1e9
	for j in range(22):
		if j == gi:
			continue
		var mate = _players[j]
		if int(mate["side"]) != side or _off(mate) or mate["role"] == "GK":
			continue
		var mpos: Vector2 = mate["pos"]
		var progress: float = (mpos.y - gpos.y) * sign
		if progress < -8.0:
			continue
		var nearest := 1e9
		for k in range(22):
			var op = _players[k]
			if int(op["side"]) == side or _off(op):
				continue
			nearest = minf(nearest, mpos.distance_to(op["pos"]))
		var openness: float = clampf((nearest - 1.5) / 7.0, 0.0, 1.0)
		var aerial: float = float(mate["p"].attr("heading")) * 0.40 + float(mate["p"].attr("jumping")) * 0.25 + float(mate["p"].attr("strength")) * 0.20 + float(mate["p"].attr("pace")) * 0.15
		var score: float = clampf(aerial / 100.0, 0.0, 1.0) * 0.55 + openness * 0.20 + clampf(progress / 45.0, 0.0, 1.0) * 0.35
		if mate["role"] == "ATT":
			score += 0.12
		elif mate["role"] == "DEF":
			score -= 0.08
		if _is_offside(mate):
			score -= 0.30
		if score > best_score:
			best_score = score
			best = {"idx": j, "score": score}
	if best.is_empty():
		return {}
	best["score"] = clampf(best_score, 0.0, 1.3)
	return best


func _gk_counter_best(gi: int) -> Dictionary:
	## Counter release: when the opponents have committed players forward or
	## hold a high line, find an onside runner with room behind the defence.
	var gk = _players[gi]
	var side: int = int(gk["side"])
	var sign := 1.0 if side == 0 else -1.0
	var gpos: Vector2 = gk["pos"]
	var line: float = _offside_line(side)
	var space_behind: float = HALF_L - line
	var opp_committed := 0
	for k in range(22):
		var op = _players[k]
		if int(op["side"]) == side or _off(op) or op["role"] == "GK":
			continue
		if float(Vector2(op["pos"]).y) * sign < 0.0:
			opp_committed += 1
	var high_line: float = clampf((space_behind - 12.0) / 24.0, 0.0, 1.0)
	if opp_committed < 3 and high_line < 0.30:
		return {}
	var best := -1
	var best_score := -1e9
	var gdepth: float = gpos.y * sign
	for j in range(22):
		if j == gi:
			continue
		var mate = _players[j]
		if int(mate["side"]) != side or _off(mate) or mate["role"] == "GK":
			continue
		if mate["role"] != "ATT" and mate["role"] != "MID":
			continue
		var mpos: Vector2 = mate["pos"]
		var depth: float = mpos.y * sign
		if depth < gdepth + 8.0:
			continue
		var room: float = line - depth
		if room < 3.0:
			continue
		if _is_offside(mate):
			continue
		var pace: float = float(mate["p"].attr("pace")) + float(mate["p"].attr("acceleration"))
		var nearest := 1e9
		for k in range(22):
			var op2 = _players[k]
			if int(op2["side"]) == side or _off(op2):
				continue
			nearest = minf(nearest, mpos.distance_to(op2["pos"]))
		var sc: float = clampf(room / 22.0, 0.0, 1.0) * 0.50 + clampf(pace / 180.0, 0.0, 1.0) * 0.45
		sc += clampf((depth - gdepth) / 60.0, 0.0, 1.0) * 0.25
		if mate["role"] == "ATT":
			sc += 0.15
		if _lane_open(gpos, mpos, side):
			sc += 0.20
		sc += clampf((nearest - 1.5) / 8.0, 0.0, 1.0) * 0.15
		if sc > best_score:
			best_score = sc
			best = j
	if best < 0:
		return {}
	var score: float = clampf(0.15 + high_line * 0.50 + clampf(float(opp_committed) / 6.0, 0.0, 1.0) * 0.35 + best_score * 0.25, 0.0, 1.3)
	return {"idx": best, "score": score}


func _gk_distribute(gk, gi_idx: int = -1) -> void:
	## Goalkeeper distribution: score the short build-up, long clearance and
	## counter release options, pick one with bounded weights (pressure,
	## tactics, keeper instruction, match state) and play it. Every release
	## goes through the same pass/interception tracking as open play.
	var gi: int = gi_idx if gi_idx >= 0 and gi_idx < 22 else _players.find(gk)
	if gi < 0 or gi >= 22:
		return
	var side: int = int(gk["side"])
	var sign := 1.0 if side == 0 else -1.0
	var gpos: Vector2 = gk["pos"]
	var st: Dictionary = _stats["home" if side == 0 else "away"]
	var tac: Dictionary = _team_tac(side)
	var nearest := 1e9
	for k in range(22):
		var op = _players[k]
		if int(op["side"]) == side or _off(op):
			continue
		nearest = minf(nearest, gpos.distance_to(op["pos"]))
	var pressure: float = clampf((10.0 - nearest) / 10.0, 0.0, 1.0)
	var score_diff: int = _side_score(side) - _side_score(1 - side)
	var short_opt: Dictionary = _gk_short_best(gi)
	var long_opt: Dictionary = _gk_long_best(gi)
	var counter_opt: Dictionary = _gk_counter_best(gi)
	var w: Dictionary = gk_release_weights(
		float(short_opt.get("score", -1.0)),
		float(long_opt.get("score", 0.20)),
		float(counter_opt.get("score", 0.0)),
		pressure, tac, str(gk.get("instr_id", Instructions.DEFAULT)), score_diff, _minute)
	if short_opt.is_empty():
		w["short"] = 0.0
	if counter_opt.is_empty():
		w["counter"] = 0.0
	var total: float = float(w["short"]) + float(w["long"]) + float(w["counter"])
	if total <= 0.0001:
		w = {"short": 0.0, "long": 1.0, "counter": 0.0}
		total = 1.0
	var roll: float = _rng.randf() * total
	var kind := "long"
	if roll < float(w["short"]):
		kind = "short"
	elif roll < float(w["short"]) + float(w["counter"]):
		kind = "counter"
	_last_gk_release = kind
	st["gk_" + kind] = int(st.get("gk_" + kind, 0)) + 1
	if kind == "short":
		_owner = gi
		_pass_is_third_man = false
		_third_man_idx = -1
		_pass(gk, {"idx": int(short_opt["idx"])})
		_pause = 0
		return
	_passer = gi
	_pass_is_third_man = false
	_third_man_idx = -1
	_last_kicker = gi
	_kick_tick = _tick_now
	_last_pass_tick = _tick_now
	if kind == "counter":
		var ridx: int = int(counter_opt["idx"])
		var runner = _players[ridx]
		var rpos: Vector2 = runner["pos"]
		var line: float = _offside_line(side)
		var pace: float = float(runner["p"].attr("pace"))
		var depth: float = rpos.y * sign
		var lead_depth: float = minf(line - 1.0, depth + 6.0 + pace * 0.06)
		var channel: float = rpos.x
		if absf(channel) < 4.0:
			channel += 3.5
		else:
			channel += 2.0 * (1.0 if channel < 0.0 else -1.0)
		var target := Vector2(channel, sign * lead_depth)
		var kskill: float = float(gk["p"].attr("kicking")) * 0.45 + float(gk["p"].attr("passing")) * 0.35 + float(gk["p"].attr("vision")) * 0.20
		var err: float = clampf((86.0 - kskill) * 0.07, 0.3, 2.6) * (1.0 + pressure * 0.25)
		target.x += _rng.range_f(-err, err)
		target.y += _rng.range_f(-err, err)
		target.x = clampf(target.x, -HALF_W + 1.5, HALF_W - 1.5)
		target.y = clampf(target.y, -HALF_L + 2.0, HALF_L - 2.0)
		var from := Vector3(_ball["pos"].x, 0.0, _ball["pos"].z)
		var dir: Vector3 = Vector3(target.x - _ball["pos"].x, 0.0, target.y - _ball["pos"].z)
		var dist: float = dir.length()
		if dist > 0.1:
			dir /= dist
		var speed: float = clampf(15.0 + dist / 9.0, 17.0, 21.0)
		_ball["vel"] = dir * speed + Vector3(0.0, 1.6, 0.0)
		_owner = -1
		_last_pass_receiver = ridx
		_offside_at_pass = _is_offside(runner)
		st["passes"] += 1
		_pause = 0
		return
	# Long clearance: aimed at the best aerial/attacking target when there is
	# one, otherwise a punt downfield; the keeper's kicking sets the spread.
	var tidx: int = int(long_opt.get("idx", -1)) if not long_opt.is_empty() else -1
	var tpos: Vector2
	if tidx >= 0:
		var tgt = _players[tidx]
		var tp: Vector2 = tgt["pos"]
		# Clear into the channel ahead of the target so he can attack the
		# landing zone in stride instead of taking it standing still.
		var wide_dir: float = (1.0 if tp.x >= 0.0 else -1.0) if absf(tp.x) > 5.0 else (1.0 if _rng.chance(0.5) else -1.0)
		tpos = Vector2(tp.x + wide_dir * _rng.range_f(2.0, 8.0), tp.y + sign * (8.0 + _rng.range_f(0.0, 8.0)))
	else:
		tpos = Vector2(_rng.range_f(-25.0, 25.0), sign * _rng.range_f(5.0, 30.0))
	var lskill: float = float(gk["p"].attr("kicking")) * 0.50 + float(gk["p"].attr("passing")) * 0.25 + float(gk["p"].attr("composure")) * 0.25
	var lerr: float = clampf((88.0 - lskill) * 0.06, 0.4, 3.0) * (1.0 + pressure * 0.20)
	tpos.x += _rng.range_f(-lerr, lerr) * 1.4
	tpos.y += _rng.range_f(-lerr, lerr) * 1.2
	tpos.x = clampf(tpos.x, -HALF_W + 1.5, HALF_W - 1.5)
	tpos.y = clampf(tpos.y, -HALF_L + 2.0, HALF_L - 2.0)
	var dir3: Vector3 = Vector3(tpos.x - _ball["pos"].x, 0.0, tpos.y - _ball["pos"].z).normalized()
	var lspeed: float = 16.0 + float(gk["p"].attr("kicking")) * 0.035 + _rng.range_f(-1.0, 1.0)
	_ball["vel"] = dir3 * lspeed + Vector3(0.0, 5.0 + _rng.range_f(0.0, 2.0), 0.0)
	_owner = -1
	_last_pass_receiver = tidx
	_offside_at_pass = tidx >= 0 and _is_offside(_players[tidx])
	st["passes"] += 1
	_pause = 0


# ------------------------------------------------------------------ goal / bounds

func _resolve_goal_line() -> void:
	var bp: Vector3 = _ball["pos"]
	var scoring_home: bool = bp.z > HALF_L
	var in_goal: bool = absf(bp.x) <= GOAL_HALF_W and bp.y <= GOAL_H
	var attack_side: int = 0 if scoring_home else 1
	if in_goal and not _shot_active:
		# A ball crossing the line without a shot (a stray pass or cross) is
		# claimed by the keeper; it is not a goal.
		var claimant := _gk_index(1 - attack_side)
		if claimant >= 0:
			_owner = claimant
			_ball["pos"] = Vector3(_players[claimant]["pos"].x, BALL_R, _players[claimant]["pos"].y)
			_ball["vel"] = Vector3.ZERO
			_pause = 1
			return
	if not in_goal:
		if _shot_active and _shot_by >= 0:
			var shooter = _players[_shot_by]
			_add_event("miss", attack_side, _shot_by, "%d'  Off target  %s" % [_minute, shooter["p"].short_name()], bp.x, bp.z, "", "", {"xg": _shot_xg})
			_shot_active = false
			_shot_by = -1
			_shot_saved = false
			# A quarter of off-target shots are deflected behind for a corner.
			if _rng.chance(0.18):
				var def_idx: int = _nearest_player(Vector2(bp.x, clampf(bp.z, -HALF_L, HALF_L)), 1 - attack_side)
				if def_idx >= 0:
					_last_kicker = def_idx
					_goal_kick(scoring_home)
					return
		_goal_kick(scoring_home)
		return
	# A shot is only on target when the ball actually crosses the goal line
	# on target (it can be cut out or blocked on the way).
	if _shot_active or _shot_by >= 0:
		_stats["home" if attack_side == 0 else "away"]["on_target"] += 1
	# Goalkeeper save check (once per shot).
	if _shot_active and not _shot_saved:
		var gk_idx := _gk_index(1 - attack_side)
		var gk = _players[gk_idx] if gk_idx >= 0 else null
		if gk != null:
			var dx: float = absf(bp.x - Vector2(gk["pos"]).x)
			var q: float = float(gk["p"].attr("reflexes")) * 0.4 + float(gk["p"].attr("one_on_ones")) * 0.25 + float(gk["p"].attr("handling")) * 0.2 + float(gk["p"].attr("aerial_reach")) * 0.15
			var save_p: float = clampf(0.96 - dx * 0.05, 0.22, 0.94) * clampf(q / 70.0, 0.62, 1.10) * clampf(1.15 - bp.y * 0.25, 0.45, 1.10)
			_shot_saved = true
			if _rng.chance(save_p):
				_stats["home" if 1 - attack_side == 0 else "away"]["saves"] += 1
				gk["acts"]["saves"] += 1
				gk["confidence"] = clampf(float(gk.get("confidence", 0.5)) + 0.05, 0.0, 1.0)
				_add_event("save", 1 - attack_side, gk_idx, "%d'  Save!  %s" % [_minute, gk["p"].short_name()], bp.x, bp.z, "", "", {"xg": _shot_xg})
				# The shot is over once the keeper has dealt with it; clear the
				# shot state before a parried corner so the follow-up cannot be
				# counted as another on-target shot for the original shooter.
				_shot_active = false
				_shot_by = -1
				_shot_saved = false
				if _rng.chance(0.4):
					# Parried behind: a corner instead of a clean catch.
					var spot := Vector2(-HALF_W + 1.0 if bp.x < 0 else HALF_W - 1.0, HALF_L - 1.0 if scoring_home else -HALF_L + 1.0)
					_corner(1 - attack_side, spot)
					return
				_ball["vel"] = Vector3(_rng.range_f(-6, 6), 2.0, -bp.z * 0.12)
				_ball["pos"].z = clampf(bp.z, -HALF_L + 0.3, HALF_L - 0.3)
				return
	if scoring_home:
		_home_goals += 1
	else:
		_away_goals += 1
	_run_review(0, "goal")
	_run_review(1, "goal")
	var scorer_idx: int = _shot_by if _shot_by >= 0 else _last_kicker
	if scorer_idx >= 0:
		_players[scorer_idx]["acts"]["goals"] += 1
		_players[scorer_idx]["confidence"] = clampf(float(_players[scorer_idx].get("confidence", 0.5)) + 0.08, 0.0, 1.0)
	var def_gk := _gk_index(1 - attack_side)
	if def_gk >= 0:
		_players[def_gk]["acts"]["conceded"] += 1
		_players[def_gk]["confidence"] = clampf(float(_players[def_gk].get("confidence", 0.5)) - 0.03, 0.0, 1.0)
	var scorer = _players[scorer_idx] if scorer_idx >= 0 else null
	var assist := ""
	if _passer >= 0 and _tick_now - _last_pass_tick <= 6 and _passer != scorer_idx:
		assist = _players[_passer]["id"]
	var sname: String = scorer["p"].full_name() if scorer != null else "Unknown"
	_add_event("goal", attack_side, scorer_idx,
		"%d-%d" % [_home_goals, _away_goals], bp.x, bp.z, scorer["id"] if scorer != null else "", assist, {"xg": _shot_xg})
	_shot_active = false
	_shot_by = -1
	_shot_saved = false
	_pause = 3
	_reset_kickoff(1 - attack_side)


func _goal_kick(attacking_home: bool) -> void:
	# Ball over the goal line outside the goal: goal kick for the defending side.
	var defending_side: int = 1 if attacking_home else 0
	var gk_idx := _gk_index(defending_side)
	var corner: bool = _last_kicker >= 0 and int(_players[_last_kicker]["side"]) == defending_side
	if corner:
		var spot := Vector2(-HALF_W + 1.0 if _ball["pos"].x < 0 else HALF_W - 1.0, HALF_L - 1.0 if attacking_home else -HALF_L + 1.0)
		_corner(1 - defending_side, spot)
	elif gk_idx >= 0:
		_owner = gk_idx
		_ball["pos"] = Vector3(_players[gk_idx]["pos"].x, BALL_R, _players[gk_idx]["pos"].y)
		_ball["vel"] = Vector3.ZERO
		_pause = 1


func _check_bounds() -> void:
	var bp: Vector3 = _ball["pos"]
	if absf(bp.x) <= HALF_W or absf(bp.z) > HALF_L:
		return
	# Throw-in for the team that did not touch it last.
	var side: int = 0 if (_last_kicker < 0 or int(_players[_last_kicker]["side"]) == 1) else 1
	var spot := Vector2(signf(bp.x) * (HALF_W - 0.5), clampf(bp.z, -HALF_L + 2.0, HALF_L - 2.0))
	var taker := _nearest_player(spot, side)
	_restart(spot, side, taker)


func _restart(spot: Vector2, side: int, taker_idx: int = -1) -> void:
	var idx: int = taker_idx if taker_idx >= 0 else _nearest_player(spot, side)
	_owner = idx
	_last_kicker = idx
	_passer = -1
	_pass_is_third_man = false
	_third_man_idx = -1
	_shot_active = false
	_ball["pos"] = Vector3(spot.x, BALL_R, spot.y)
	_ball["vel"] = Vector3.ZERO
	_players[idx]["pos"] = spot
	_pause = 1


func _reset_kickoff(side: int) -> void:
	_set_piece = ""
	_set_piece_taker = -1
	_passer = -1
	_pass_is_third_man = false
	_third_man_idx = -1
	_third_man_until = -100
	for i in range(22):
		var pl = _players[i]
		if _off(pl):
			continue
		var b: Vector2 = pl["base"]
		# Both teams must be in their own half for a kickoff.
		if int(pl["side"]) == 0:
			b.y = clampf(b.y, -HALF_L + 2.0, -1.5)
		else:
			b.y = clampf(b.y, 1.5, HALF_L - 2.0)
		pl["pos"] = b
	_ball["pos"] = Vector3(0, BALL_R, 0)
	_ball["vel"] = Vector3.ZERO
	_shot_active = false
	_shot_by = -1
	var striker := -1
	for i in range(22):
		if int(_players[i]["side"]) == side and _players[i]["role"] == "ATT" and not _off(_players[i]):
			striker = i
			break
	if striker < 0:
		striker = _nearest_player(Vector2(0, 0), side)
	_owner = striker
	_last_kicker = striker
	_players[striker]["pos"] = Vector2(0, -1.0 if side == 0 else 1.0)
	_ball["pos"] = Vector3(0, BALL_R, 0)
	_pause = 2
	_protection_side = side
	_protection_until = _tick_now + 4


func _nearest_player(pos: Vector2, side: int) -> int:
	var best := -1
	var bd := 1e9
	for i in range(22):
		var pl = _players[i]
		if int(pl["side"]) != side or _off(pl):
			continue
		var d: float = Vector2(pl["pos"]).distance_to(pos)
		if d < bd:
			bd = d
			best = i
	return best


func _gk_index(side: int) -> int:
	for i in range(22):
		if int(_players[i]["side"]) == side and _players[i]["role"] == "GK":
			return i
	return -1


func _add_event(type: String, side: int, player_idx: int, text: String, bx: float = 0.0, bz: float = 0.0, player_id: String = "", assist: String = "", extra: Dictionary = {}) -> void:
	var pid: String = player_id
	if pid == "" and player_idx >= 0 and player_idx < 22:
		pid = _players[player_idx]["id"]
	# Convert to the presentation convention: x in [-22, 22], z in [0, 105]
	# measured in the attacking direction of the event's team.
	var ex: float = bx if side == 0 else -bx
	var ez: float = (bz + HALF_L) if side == 0 else (HALF_L - bz)
	var ev := {
		"minute": _minute, "type": type, "team": "home" if side == 0 else "away",
		"player": pid, "assist": assist, "x": clampf(ex, -22.0, 22.0), "z": clampf(ez, 0.0, 105.0),
		"text": text,
	}
	for k in extra.keys():
		ev[k] = extra[k]
	_events.append(ev)


# ------------------------------------------------------------------ recording

func _record() -> void:
	for i in range(22):
		var pl = _players[i]
		_frames.append(float(pl["pos"].x))
		_frames.append(float(pl["pos"].y))


# ------------------------------------------------------------------ result

func _calc_added_time(minute_offset: int) -> int:
	## Deterministic stoppage time from match events. Base is 1 minute in the
	## first half and 2 in the second; added for goals, cards, injuries and
	## substitutions already recorded this half. Bounded and deterministic (no RNG).
	var goals := 0
	var yellows := 0
	var reds := 0
	var injuries := 0
	var subs := 0
	var penalty_awards := 0
	for ev in _events:
		match str(ev.get("type", "")):
			"goal":
				goals += 1
			"penalty":
				# Penalty award/setup delay (a scored penalty also logs a "goal").
				penalty_awards += 1
			"yellow":
				yellows += 1
			"red":
				reds += 1
			"injury":
				injuries += 1
			"sub":
				subs += 1
	# Realistic allowances (fractions of a minute): goal ~30s, penalty setup ~20s,
	# yellow ~15s, red ~45s, injury ~60s, substitution ~20s.
	var extra: float = float(goals) * 0.5 + float(penalty_awards) * 0.33 + float(yellows) * 0.25 + float(reds) * 0.75 + float(injuries) * 1.0 + float(subs) * 0.33
	var base: int = 2 if minute_offset >= 45 else 1
	var total: int = base + int(floor(extra))
	# Keep it bounded: 1-4 first half, 2-7 second half.
	var max_added: int = 7 if minute_offset >= 45 else 4
	return clampi(total, 1, max_added)


func _build_half_result(home, away) -> Dictionary:
	var total: int = maxi(1, _poss_ticks[0] + _poss_ticks[1])
	var poss_h: int = int(round(100.0 * float(_poss_ticks[0]) / float(total)))
	_stats["home"]["possession"] = poss_h
	_stats["away"]["possession"] = 100 - poss_h
	_stats["home"]["xg"] = snappedf(_stats["home"]["xg"], 0.01)
	_stats["away"]["xg"] = snappedf(_stats["away"]["xg"], 0.01)
	for side_key in ["home", "away"]:
		var s: Dictionary = _stats[side_key]
		s["pass_accuracy"] = clampi(int(round(100.0 * float(s.get("completed", 0)) / maxf(1.0, float(s["passes"])))), 0, 100)
		var opp_p: float = float(s.get("opp_passes_own_half", 0))
		s["ppda"] = snappedf(float(s.get("def_actions_opp_half", 0)) / opp_p, 0.01) if opp_p > 0.0 else 0.0
	_stable_sort_events(_events)
	return {
		"home_id": home.id, "away_id": away.id,
		"home_name": home.name, "away_name": away.name,
		"home_goals": _home_goals, "away_goals": _away_goals,
		"events": _events, "stats": _stats,
		"lineups": {"home": _home_xi, "away": _away_xi},
		"ratings": {"home": _team_rating(0), "away": _team_rating(1)},
		"stamina": _stamina_map(),
		"player_stats": _player_stats.duplicate(true), "subs": _sub_log.duplicate(true),
		"end_lineups": {"home": _side_ids(0), "away": _side_ids(1)},
		"plan_history": _review_history.duplicate(true),
		"engine": "positional", "weather": _weather.duplicate(true),
		"timeline": {
			"dt": DT, "record_every": RECORD_EVERY, "ticks": HALF_TICKS,
			"players": _frames, "ball": _ball_frames,
		},
	}


func _stamina_map() -> Dictionary:
	## Remaining energy (0.35-1.0) for every player currently in a rig slot.
	var out := {}
	for i in range(22):
		var pl = _players[i]
		out[str(pl["id"])] = snappedf(clampf(float(pl.get("stamina", 1.0)), 0.0, 1.0), 0.01)
	return out


func _side_ids(side: int) -> Array:
	var out: Array = []
	for i in range(22):
		if int(_players[i]["side"]) == side:
			out.append(str(_players[i]["id"]))
	return out


func _team_rating(side: int) -> float:
	var total := 0.0
	var n := 0
	for i in range(22):
		if int(_players[i]["side"]) == side:
			total += float(_players[i]["p"].overall)
			n += 1
	return total / maxf(1.0, float(n))


static func rating_for(acts: Dictionary, minutes: int, team_goals: int, opp_goals: int, is_gk: bool, yellow: int = 0, red: int = 0, assists: int = 0) -> float:
	## Player match rating (3.0 - 10.0) from the actions recorded in the simulation.
	var mins: int = maxi(0, minutes)
	var r := 6.0
	var goals: int = int(acts.get("goals", 0))
	var shots: int = int(acts.get("shots", 0))
	var tackles: int = int(acts.get("tackles", 0))
	var saves: int = int(acts.get("saves", 0))
	var conceded: int = int(acts.get("conceded", 0))
	var pass_try: int = int(acts.get("pass_try", 0))
	var pass_ok: int = int(acts.get("pass_ok", 0))
	r += float(goals) * 1.0 + float(assists) * 0.6 + minf(float(saves) * 0.3, 1.2) + minf(float(tackles) * 0.12, 0.8)
	if pass_try >= 8:
		r += clampf((float(pass_ok) / float(maxi(1, pass_try)) - 0.7) * 1.6, -0.4, 0.6)
	elif pass_ok > 0:
		r += minf(float(pass_ok) * 0.04, 0.2)
	if is_gk:
		r -= float(conceded) * 0.25
	else:
		r += minf(float(shots) * 0.05, 0.2)
	if team_goals > opp_goals:
		r += 0.3
	elif team_goals == opp_goals:
		r += 0.1
	else:
		r -= 0.1
	r -= float(yellow) * 0.15 + float(red) * 0.6
	if mins < 15:
		r = 6.0 + (r - 6.0) * clampf(0.4 + float(mins) / 25.0, 0.1, 1.0)
	return clampf(snappedf(r, 0.1), 3.0, 10.0)


static func apply_match_stats(world, res: Dictionary, rng) -> void:
	## Applies appearances, goals, assists, fitness drain and morale to the
	## world once per match (substitutes included for the minutes they played).
	var combined: Dictionary = res.get("player_stats", {})
	for pid in combined.keys():
		if not world.players.has(pid):
			continue
		var p = world.players[pid]
		var minutes: int = int(combined[pid].get("minutes", 0))
		if minutes <= 0:
			continue
		p.season_stats["apps"] = int(p.season_stats.get("apps", 0)) + 1
		p.career_stats["apps"] = int(p.career_stats.get("apps", 0)) + 1
		var drain: int = int(round(float(rng.range_i(8, 16)) * float(minutes) / 90.0))
		p.fitness = maxi(30, int(p.fitness) - drain)
	for ev in res.get("events", []):
		if str(ev.get("type", "")) != "goal":
			continue
		var pid2: String = str(ev.get("player", ""))
		if world.players.has(pid2):
			var sc = world.players[pid2]
			sc.season_stats["goals"] = int(sc.season_stats.get("goals", 0)) + 1
			sc.career_stats["goals"] = int(sc.career_stats.get("goals", 0)) + 1
			sc.morale = mini(100, int(sc.morale) + 2)
		var aid: String = str(ev.get("assist", ""))
		if aid != "" and world.players.has(aid):
			var a = world.players[aid]
			a.season_stats["assists"] = int(a.season_stats.get("assists", 0)) + 1
			a.career_stats["assists"] = int(a.career_stats.get("assists", 0)) + 1
	for ev in res.get("events", []):
		if str(ev.get("type", "")) != "injury":
			continue
		var iid: String = str(ev.get("player", ""))
		if world.players.has(iid):
			var ip = world.players[iid]
			ip.injury_days = maxi(int(ip.injury_days), int(ev.get("days", 3)))
	var motm_id: String = str(res.get("motm", ""))
	if motm_id != "" and world.players.has(motm_id):
		var mp = world.players[motm_id]
		mp.morale = mini(100, int(mp.morale) + 3)
	# Player realism: confidence from ratings/result, dressing-room bonds.
	PlayerRealism.post_match_update(world, res)


static func apply_world_result(world, res: Dictionary, rng) -> void:
	## Applies the world side effects of a finished match exactly once. Used by
	## the interactive flow, where the second half may be re-simulated with
	## live touchline changes before the final result is committed.
	apply_match_stats(world, res, rng)
	var talk: Dictionary = res.get("team_talk", {})
	if talk.is_empty():
		return
	var dm: int = int(talk.get("morale", 0))
	var tkey: String = str(talk.get("side", ""))
	if dm == 0 or (tkey != "home" and tkey != "away"):
		return
	for pid in res.get("player_stats", {}).keys():
		if not world.players.has(pid):
			continue
		var pst: Dictionary = res["player_stats"][pid]
		if int(pst.get("minutes", 0)) > 0 and str(pst.get("team", "")) == tkey:
			var wp = world.players[pid]
			wp.morale = clampi(int(wp.morale) + dm, 0, 100)


static func _penalty_shootout(rng) -> Array:
	## Penalty shootout: 5 kicks each, then sudden death until a winner.
	## Returns [home_pens, away_pens] with a guaranteed winner.
	var hp := 0
	var ap := 0
	for i in range(PENALTY_SHOOTOUT_KICKS):
		if rng.chance(PENALTY_SCORE_CHANCE):
			hp += 1
		if rng.chance(PENALTY_SCORE_CHANCE):
			ap += 1
	var guard := 0
	while hp == ap and guard < 20:
		guard += 1
		if rng.chance(PENALTY_SUDDEN_DEATH_CHANCE):
			hp += 1
		if rng.chance(PENALTY_SUDDEN_DEATH_CHANCE):
			ap += 1
	if hp == ap:
		hp += 1
	return [hp, ap]
