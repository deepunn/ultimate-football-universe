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

const DT := 1.0                # match seconds per tick
const TICKS := 5400            # 90 minutes
const HALF_TICKS := 2700       # 45 minutes per half
const RECORD_EVERY := 5       # ticks -> recorded position frame
const HALF_L := 52.5
const HALF_W := 34.0
const GOAL_HALF_W := 3.66
const GOAL_H := 2.44
const BALL_R := 0.11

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
var _minute := 0
var _pause := 0
var _kickoff_side := 0
var _tick_of_recent_pass := -100
var _last_pass_receiver := -1
var _last_pass_tick := -100
var _mark_cache := {}
var _mark_cache_tick := -10
var _kick_tick := -10
var _home_tac := {}
var _away_tac := {}
var _tick_now := 0
var _protection_side := -1
var _protection_until := -1


static func simulate(world, home, away, rng) -> Dictionary:
	## Two independently simulated halves with the teams' roles swapped at the
	## break (like changing ends). This keeps every emergent effect symmetric:
	## neither club can benefit from a persistent numerical bias of one side.
	var S = load("res://scripts/sim/positional_match.gd")
	var first = S.new()
	var r1: Dictionary = first.run_half(world, home, away, rng, 0)
	var second = S.new()
	var r2: Dictionary = second.run_half(world, away, home, rng, 45)
	return S.merge_halves(r1, r2, home, away)


func run_half(world, home, away, rng, minute_offset: int) -> Dictionary:
	_world = world
	_rng = rng
	_home_club = home
	_away_club = away
	_home_tac = home.tactics
	_away_tac = away.tactics
	_setup(home, away)
	for tick in range(HALF_TICKS):
		_minute = minute_offset + int(float(tick) * DT / 60.0)
		_tick(tick)
		_ball_frames.append(float(_ball["pos"].x))
		_ball_frames.append(float(_ball["pos"].y))
		_ball_frames.append(float(_ball["pos"].z))
		if tick % RECORD_EVERY == 0:
			_record()
	return _build_half_result(home, away)


static func merge_halves(r1: Dictionary, r2: Dictionary, home, away) -> Dictionary:
	## r1 is home vs away, r2 is away vs home (second half). Scores, events,
	## stats and the position timeline are stitched back together.
	var hg: int = int(r1["home_goals"]) + int(r2["away_goals"])
	var ag: int = int(r1["away_goals"]) + int(r2["home_goals"])
	var events: Array = []
	for ev in r1["events"]:
		events.append(ev)
	for ev in r2["events"]:
		var e: Dictionary = ev.duplicate(true)
		e["team"] = "away" if str(e["team"]) == "home" else "home"
		events.append(e)
	events.sort_custom(func(a, b): return int(a["minute"]) < int(b["minute"]))
	# Insert the half-time marker after the first-half events.
	var halftime := {"minute": 45, "type": "half", "team": "home", "player": "", "assist": "", "x": 0.0, "z": 52.5, "text": "Half time  %d-%d" % [int(r1["home_goals"]), int(r1["away_goals"])]}
	events.append(halftime)
	events.sort_custom(func(a, b): return int(a["minute"]) < int(b["minute"]))
	var stats := {"home": _sum_stats(r1["stats"]["home"], r2["stats"]["away"]), "away": _sum_stats(r1["stats"]["away"], r2["stats"]["home"])}
	stats["home"]["possession"] = int(round((float(r1["stats"]["home"]["possession"]) + float(r2["stats"]["away"]["possession"])) * 0.5))
	stats["away"]["possession"] = 100 - int(stats["home"]["possession"])
	for k in ["home", "away"]:
		stats[k]["xg"] = snappedf(float(stats[k]["xg"]), 0.01)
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
	return {
		"home_id": home.id, "away_id": away.id,
		"home_name": home.name, "away_name": away.name,
		"home_goals": hg, "away_goals": ag,
		"events": events, "stats": stats,
		"lineups": {"home": r1["lineups"]["home"], "away": r1["lineups"]["away"]},
		"ratings": r1["ratings"],
		"engine": "positional",
		"timeline": {"dt": DT, "record_every": RECORD_EVERY, "ticks": TICKS, "players": players_all, "ball": ball_all},
	}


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

func _setup(home, away) -> void:
	_home_xi = home.best_xi(_world.players)
	_away_xi = away.best_xi(_world.players)
	var home_slots: Array = home.slot_list()
	var away_slots: Array = away.slot_list()
	for side in [0, 1]:
		var xi: Array = _home_xi if side == 0 else _away_xi
		var slots: Array = home_slots if side == 0 else away_slots
		var club = home if side == 0 else away
		var used := {}
		for i in range(xi.size()):
			var p = _world.players[xi[i]]
			var slot: String = str(slots[i]) if i < slots.size() else p.position
			var key := slot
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
			_players.append({
				"id": p.id, "side": side, "p": p, "slot": slot, "role": role,
				"base": base, "pos": base, "face": Vector2(0, 1.0 if side == 0 else -1.0),
				"stamina": clampf(0.75 + cond * 0.25, 0.7, 1.0),
				"max_speed": 5.4 + pace * 0.025,
				"yellow": 0, "sent_off": false, "dist": 0.0,
				"club": club,
			})
	_stats = {
		"home": _empty_stats(), "away": _empty_stats(),
	}
	_reset_kickoff(0)


func _empty_stats() -> Dictionary:
	return {"possession": 0, "shots": 0, "on_target": 0, "xg": 0.0, "fouls": 0, "corners": 0,
		"yellow": 0, "red": 0, "passes": 0, "completed": 0, "pass_accuracy": 0, "saves": 0}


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


func _team_tac(side: int) -> Dictionary:
	return _home_tac if side == 0 else _away_tac


# ------------------------------------------------------------------ players

func _update_players(dt: float, poss_side: int, tick: int) -> void:
	var ball2 := Vector2(_ball["pos"].x, _ball["pos"].z)
	# Who chases the ball: the two closest outfield players of each side.
	var chasers := [[], []]
	for side in [0, 1]:
		var cand: Array = []
		for i in range(22):
			var pl = _players[i]
			if int(pl["side"]) != side or pl["role"] == "GK" or pl["sent_off"]:
				continue
			cand.append([Vector2(pl["pos"]).distance_to(ball2), i])
		cand.sort_custom(func(a, b): return a[0] < b[0])
		for k in range(mini(2, cand.size())):
			chasers[side].append(int(cand[k][1]))
	if tick - _mark_cache_tick >= 3:
		_mark_cache_tick = tick
		_mark_cache = _compute_marks()
	for i in range(22):
		var pl = _players[i]
		if pl["sent_off"]:
			continue
		var side: int = pl["side"]
		var sign := 1.0 if side == 0 else -1.0
		var target: Vector2
		if pl["role"] == "GK":
			var goal_z: float = -HALF_L if side == 0 else HALF_L
			var depth: float = clampf(1.5 + absf(ball2.y - goal_z) * 0.03, 1.0, 6.0)
			target = Vector2(clampf(ball2.x * 0.55, -4.5, 4.5), goal_z + sign * depth)
			# Sweeper behaviour: only come out when the ball is really close.
			if absf(ball2.y - goal_z) < 12.0 and (_owner < 0 or int(_players[_owner]["side"]) != side):
				target = ball2
		elif i == _owner:
			target = _dribble_target(pl)
		elif chasers[side].has(i):
			target = ball2
		else:
			var base: Vector2 = pl["base"]
			target = base
			target.y += ball2.y * 0.30
			target.x += ball2.x * 0.18
			if poss_side == side:
				target.y += sign * (5.0 + float(_team_tac(side).get("mentality", 3)) * 1.2)
			else:
				target.y -= sign * 4.0
			if pl["role"] == "DEF" and _mark_cache.has(i):
				target = target.lerp(_mark_cache[i], 0.55)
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
		pl["stamina"] = maxf(0.35, float(pl["stamina"]) - step * 0.00022)


func _compute_marks() -> Dictionary:
	var out := {}
	for i in range(22):
		var pl = _players[i]
		if pl["role"] != "DEF" or pl["sent_off"]:
			continue
		var side: int = pl["side"]
		var goal := Vector2(0, -HALF_L if side == 0 else HALF_L)
		var best = null
		var best_d := 1e9
		for j in range(22):
			var op = _players[j]
			if int(op["side"]) == side or op["role"] == "GK" or op["sent_off"]:
				continue
			var d: float = Vector2(op["pos"]).distance_to(Vector2(pl["pos"]))
			if d < best_d:
				best_d = d
				best = op
		if best != null and best_d < 30.0:
			var opp: Vector2 = best["pos"]
			out[i] = opp + (goal - opp).normalized() * 2.2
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
		if int(op["side"]) == int(pl["side"]) or op["sent_off"]:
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
	for s in range(sub):
		var v: Vector3 = _ball["vel"]
		v.y -= 9.81 * h
		_ball["pos"] += v * h
		v.x *= 0.997
		v.z *= 0.997
		if _ball["pos"].y <= BALL_R:
			_ball["pos"].y = BALL_R
			v.y = -v.y * 0.5
			v.x *= 0.95
			v.z *= 0.95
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
		if pl["sent_off"]:
			continue
		if i == _last_kicker and _tick_now - _kick_tick < 3:
			continue
		var reach: float = 2.6 if pl["role"] == "GK" else 1.5
		var d: float = (pl["pos"] as Vector2).distance_to(Vector2(bp.x, bp.z))
		if d < reach and (best < 0 or d < best_d):
			best_d = d
			best = i
	if best < 0:
		return false
	var pl = _players[best]
	var skill: float = 0.30 + float(pl["p"].attr("ball_control")) / 260.0 + float(pl["p"].attr("first_touch")) / 520.0
	var per_tick: float = skill * clampf(14.0 / maxf(speed, 4.0), 0.12, 0.9)
	if pl["role"] == "GK":
		per_tick = maxf(per_tick, 0.85)
	# Converted to the per-substep chance (6 physics substeps per tick).
	var control_prob: float = 1.0 - pow(1.0 - clampf(per_tick, 0.02, 0.9), 1.0 / 6.0)
	if not _rng.chance(control_prob):
		return false
	var side: int = pl["side"]
	# Offside: a pass received by an offside player is penalised.
	if best == _last_pass_receiver and _offside_at_pass:
		_add_event("offside", side, best, "%d'  Offside  %s" % [_minute, pl["p"].short_name()])
		_restart(pl["pos"], 1 - side)
		return false
	# A pass reaching its intended receiver counts as completed.
	if best == _last_pass_receiver and _tick_now - _last_pass_tick <= 8:
		var key := "home" if int(_players[_last_kicker]["side"]) == 0 else "away"
		_stats[key]["completed"] += 1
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
			_gk_distribute(pl)
		return
	if _tick_now < _protection_until and int(pl["side"]) == _protection_side:
		_pass(pl, _short_pass(_owner))
		return
	if not _rng.chance(0.5):
		return  # decisions are not made every single tick
	var pressure := _pressure_on(_owner)
	var tac: Dictionary = _team_tac(int(pl["side"]))
	var sign := 1.0 if int(pl["side"]) == 0 else -1.0
	var pos: Vector2 = pl["pos"]
	var goal := Vector2(0, sign * HALF_L)
	var goal_dist: float = pos.distance_to(goal)
	# Shoot?
	if goal_dist < 30.0:
		var angle: float = _goal_angle(pos, sign)
		var shoot_p: float = (30.0 - goal_dist) / 30.0 * 0.24 * angle
		shoot_p *= 0.6 + float(pl["p"].attr("finishing")) / 140.0
		shoot_p *= 1.0 + (float(tac.get("mentality", 3)) - 3.0) * 0.10
		shoot_p *= clampf(1.15 - pressure * 0.25, 0.3, 1.2)
		if goal_dist < 12.0:
			shoot_p = maxf(shoot_p, 0.5)
		if goal_dist < 8.0:
			shoot_p = 1.0
		if _rng.chance(shoot_p):
			_shoot(pl)
			return
	# Pass?
	var pass_opt: Dictionary = _best_pass(_owner, pressure, tac)
	if not pass_opt.is_empty() and _rng.chance(float(pass_opt["prob"]) + pressure * 0.2):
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
		if int(mate["side"]) != int(pl["side"]) or mate["sent_off"]:
			continue
		var d: float = (mate["pos"] as Vector2).distance_to(pl["pos"])
		if d < bd and d >= 2.0:
			bd = d
			best = j
	if best < 0:
		return {}
	return {"idx": best, "score": 0.0, "prob": 1.0}


func _pressure_on(idx: int) -> float:
	var pl = _players[idx]
	var pos: Vector2 = pl["pos"]
	var nearest := 1e9
	for j in range(22):
		var op = _players[j]
		if int(op["side"]) == int(pl["side"]) or op["sent_off"]:
			continue
		nearest = minf(nearest, Vector2(op["pos"]).distance_to(pos))
	return clampf((8.0 - nearest) / 8.0, 0.0, 1.0)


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
	var best: Dictionary = {}
	var best_score := -1e9
	for j in range(22):
		if j == idx:
			continue
		var mate = _players[j]
		if int(mate["side"]) != side or mate["sent_off"]:
			continue
		var mpos: Vector2 = mate["pos"]
		var d: float = pos.distance_to(mpos)
		if d < 4.0 or d > 48.0:
			continue
		if not _lane_open(pos, mpos, side):
			continue
		var progress: float = (mpos.y - pos.y) * (1.0 if side == 0 else -1.0)
		var score: float = progress * 0.06 - d * 0.012 + float(mate["p"].overall) * 0.02
		score += (1.0 if mate["role"] == "ATT" else 0.0) * 0.35
		score += (float(risk) - 3.0) * progress * 0.004
		if score > best_score:
			best_score = score
			best = {"idx": j, "score": score}
	if best.is_empty():
		return {}
	# Higher probability when under pressure or when the option is much better.
	var prob: float = clampf(0.18 + pressure * 0.45 + best_score * 0.01, 0.05, 0.85)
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
		if int(op["side"]) == side or op["sent_off"]:
			continue
		var rel: Vector2 = Vector2(op["pos"]) - from
		var along: float = rel.dot(dir)
		if along < 0.5 or along > length - 0.5:
			continue
		var perp: float = absf(rel.cross(dir))
		if perp < 1.6:
			return false
	return true


func _pass(passer, opt: Dictionary) -> void:
	var receiver = _players[int(opt["idx"])]
	var target: Vector2 = receiver["pos"] + receiver["face"] * 2.0
	target.x = clampf(target.x, -HALF_W + 1.0, HALF_W - 1.0)
	target.y = clampf(target.y, -HALF_L + 1.0, HALF_L - 1.0)
	var dist: float = Vector2(passer["pos"]).distance_to(target)
	var acc: float = float(passer["p"].attr("passing")) * 0.5 + float(passer["p"].attr("vision")) * 0.3
	var error: float = clampf(6.0 - acc * 0.05, 0.8, 5.0) * (0.6 + dist / 40.0)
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
	_stats["home" if passer["side"] == 0 else "away"]["passes"] += 1
	# Passing accuracy is tracked when the intended receiver gets it.
	passer["last_pass_target"] = int(opt["idx"])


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
		if int(op["side"]) == int(carrier["side"]) or op["sent_off"]:
			continue
		var d: float = (op["pos"] as Vector2).distance_to(carrier["pos"])
		if d > 2.4:
			continue
		var press: int = int(_team_tac(int(op["side"])).get("pressing", 3))
		if not _rng.chance(0.22 + float(press) * 0.035):
			continue
		var def_skill: float = float(op["p"].attr("tackling")) * 0.5 + float(op["p"].attr("marking")) * 0.3 + float(op["p"].attr("anticipation")) * 0.2
		var atk_skill: float = float(carrier["p"].attr("dribbling")) * 0.45 + float(carrier["p"].attr("ball_control")) * 0.35 + float(carrier["p"].attr("agility")) * 0.2
		if _rng.chance(clampf(def_skill / (def_skill + atk_skill), 0.30, 0.78)):
			# Defender wins the ball.
			_owner = j
			_last_kicker = j
			_shot_active = false
		elif _rng.chance(0.24):
			_foul(op, carrier)
		return


func _foul(fouler, victim) -> void:
	var side: int = fouler["side"]
	var st: Dictionary = _stats["home" if side == 0 else "away"]
	st["fouls"] += 1
	var pos: Vector2 = victim["pos"]
	var sign := 1.0 if side == 0 else -1.0
	var own_goal := Vector2(0, -sign * HALF_L)
	var penalty: bool = pos.distance_to(own_goal) < 16.5 and absf(pos.x) < 20.16
	if _rng.chance(0.07 if penalty else 0.20):
		fouler["yellow"] = int(fouler["yellow"]) + 1
		st["yellow"] += 1
		_add_event("yellow", side, _players.find(fouler), "%d'  Yellow card  %s" % [_minute, fouler["p"].short_name()], pos.x, pos.y)
		if int(fouler["yellow"]) >= 2 and not fouler["sent_off"]:
			fouler["sent_off"] = true
			st["red"] += 1
			_add_event("red", side, _players.find(fouler), "%d'  Second yellow  %s" % [_minute, fouler["p"].short_name()], pos.x, pos.y)
	if penalty:
		_penalty(victim, side)
	else:
		_restart(pos, victim["side"], _owner)


func _penalty(victim, defending_side: int) -> void:
	var atk_side: int = victim["side"]
	var taker_idx := -1
	var best := -1.0
	for i in range(22):
		var pl = _players[i]
		if int(pl["side"]) != atk_side or pl["sent_off"]:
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
	var score_chance := 0.76 + (float(taker["p"].attr("composure")) - 70.0) * 0.002
	if gk_idx >= 0:
		score_chance -= (float(_players[gk_idx]["p"].attr("reflexes")) - 70.0) * 0.002
	if _rng.chance(clampf(score_chance, 0.55, 0.9)):
		if atk_side == 0:
			_home_goals += 1
		else:
			_away_goals += 1
		_add_event("goal", atk_side, taker_idx, "%d-%d" % [_home_goals, _away_goals], spot.x, spot.y, taker["id"])
		_pause = 2
		_reset_kickoff(defending_side)
	else:
		if gk_idx >= 0:
			_add_event("save", defending_side, gk_idx, "%d'  Penalty saved!  %s" % [_minute, _players[gk_idx]["p"].short_name()], spot.x, spot.y)
		_pause = 2
		_owner = gk_idx if gk_idx >= 0 else _nearest_player(spot, defending_side)
		_ball["pos"] = Vector3(spot.x, BALL_R, spot.y)
		_ball["vel"] = Vector3.ZERO


func _is_offside(receiver) -> bool:
	var side: int = receiver["side"]
	var sign := 1.0 if side == 0 else -1.0
	var rpos: Vector2 = receiver["pos"]
	# Ball must be played forward of the receiver's own half.
	if rpos.y * sign < 0.0:
		return false
	var defenders := []
	for j in range(22):
		var op = _players[j]
		if int(op["side"]) == side or op["sent_off"]:
			continue
		defenders.append(float(Vector2(op["pos"]).y) * sign)
	defenders.sort()
	defenders.reverse()
	# Second-last defender line (measured in attacking direction).
	var line: float = defenders[1] if defenders.size() >= 2 else (defenders[0] if defenders.size() == 1 else HALF_L)
	return rpos.y * sign > line + 0.5


func _shoot(pl) -> void:
	var side: int = pl["side"]
	var sign := 1.0 if side == 0 else -1.0
	var pos: Vector2 = pl["pos"]
	var goal_x: float = _rng.range_f(-GOAL_HALF_W * 0.95, GOAL_HALF_W * 0.95)
	var goal_y: float = _rng.range_f(0.2, GOAL_H)
	var target := Vector3(goal_x, goal_y, sign * HALF_L)
	var skill: float = float(pl["p"].attr("finishing")) * 0.5 + float(pl["p"].attr("shooting")) * 0.25 + float(pl["p"].attr("composure")) * 0.25
	var dist: float = pos.distance_to(Vector2(0, sign * HALF_L))
	var spread: float = clampf(13.0 - skill * 0.10, 3.0, 11.0) * (0.6 + dist / 25.0)
	spread *= clampf(1.25 - _pressure_on(_players.find(pl)) * 0.35, 0.6, 1.3)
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
	_shot_xg = _estimate_xg(pos, sign)
	var st: Dictionary = _stats["home" if side == 0 else "away"]
	st["shots"] += 1
	st["xg"] += _shot_xg
	if target.x >= -GOAL_HALF_W and target.x <= GOAL_HALF_W and target.y <= GOAL_H and target.y >= 0.0:
		st["on_target"] += 1


func _estimate_xg(pos: Vector2, sign: float) -> float:
	var goal := Vector2(0, sign * HALF_L)
	var d: float = pos.distance_to(goal)
	var angle: float = _goal_angle(pos, sign)
	return clampf(0.35 * exp(-d / 16.0) * angle, 0.01, 0.5)


func _gk_distribute(gk) -> void:
	# Prefer a short pass to a defender/midfielder; otherwise a long clearance.
	var side: int = gk["side"]
	var best := -1
	var bd := 1e9
	for j in range(22):
		var pl = _players[j]
		if int(pl["side"]) != side or j == _players.find(gk):
			continue
		var d: float = Vector2(pl["pos"]).distance_to(Vector2(gk["pos"]))
		if d < bd and d > 5.0:
			bd = d
			best = j
	if best >= 0 and _rng.chance(0.7):
		var target: Vector2 = _players[best]["pos"]
		_ball["vel"] = Vector3(target.x - _ball["pos"].x, 4.0, target.y - _ball["pos"].z).normalized() * clampf(bd / 1.2, 10.0, 30.0)
	else:
		var sign := 1.0 if side == 0 else -1.0
		var target2 := Vector2(_rng.range_f(-25, 25), sign * _rng.range_f(5, 30))
		_ball["vel"] = Vector3(target2.x - _ball["pos"].x, 5.0, target2.y - _ball["pos"].z).normalized() * 26.0
	_owner = -1
	_last_kicker = _players.find(gk)
	_kick_tick = _tick_now
	_pause = 0


# ------------------------------------------------------------------ goal / bounds

func _resolve_goal_line() -> void:
	var bp: Vector3 = _ball["pos"]
	var scoring_home: bool = bp.z > HALF_L
	var in_goal: bool = absf(bp.x) <= GOAL_HALF_W and bp.y <= GOAL_H
	var attack_side: int = 0 if scoring_home else 1
	if in_goal and not _shot_active:
		# A slow or deflected ball rolling in: the keeper gathers it.
		var claimant := _gk_index(1 - attack_side)
		if claimant >= 0 and _rng.chance(0.92):
			_owner = claimant
			_ball["pos"] = Vector3(_players[claimant]["pos"].x, BALL_R, _players[claimant]["pos"].y)
			_ball["vel"] = Vector3.ZERO
			_pause = 1
			return
	if not in_goal:
		if _shot_active and _shot_by >= 0:
			var shooter = _players[_shot_by]
			_add_event("miss", attack_side, _shot_by, "%d'  Off target  %s" % [_minute, shooter["p"].short_name()], bp.x, bp.z)
			_shot_active = false
			_shot_by = -1
		_goal_kick(scoring_home)
		return
	# Goalkeeper save check (once per shot).
	if _shot_active and not _shot_saved:
		var gk_idx := _gk_index(1 - attack_side)
		var gk = _players[gk_idx] if gk_idx >= 0 else null
		if gk != null:
			var dx: float = absf(bp.x - Vector2(gk["pos"]).x)
			var q: float = float(gk["p"].attr("reflexes")) * 0.4 + float(gk["p"].attr("one_on_ones")) * 0.25 + float(gk["p"].attr("handling")) * 0.2 + float(gk["p"].attr("aerial_reach")) * 0.15
			var save_p: float = clampf(0.92 - dx * 0.05, 0.18, 0.92) * clampf(q / 76.0, 0.6, 1.08)
			_shot_saved = true
			if _rng.chance(save_p):
				_stats["home" if 1 - attack_side == 0 else "away"]["saves"] += 1
				_add_event("save", 1 - attack_side, gk_idx, "%d'  Save!  %s" % [_minute, gk["p"].short_name()], bp.x, bp.z)
				_ball["vel"] = Vector3(_rng.range_f(-6, 6), 2.0, -bp.z * 0.12)
				_ball["pos"].z = clampf(bp.z, -HALF_L + 0.3, HALF_L - 0.3)
				_shot_active = false
				return
	if scoring_home:
		_home_goals += 1
	else:
		_away_goals += 1
	var scorer_idx: int = _shot_by if _shot_by >= 0 else _last_kicker
	var scorer = _players[scorer_idx] if scorer_idx >= 0 else null
	var assist := ""
	if _passer >= 0 and _tick_now - _last_pass_tick <= 6 and _passer != scorer_idx:
		assist = _players[_passer]["id"]
	var sname: String = scorer["p"].full_name() if scorer != null else "Unknown"
	_add_event("goal", attack_side, scorer_idx,
		"%d-%d" % [_home_goals, _away_goals], bp.x, bp.z, scorer["id"] if scorer != null else "", assist)
	_shot_active = false
	_shot_by = -1
	_pause = 3
	_reset_kickoff(1 - attack_side)


func _goal_kick(attacking_home: bool) -> void:
	# Ball over the goal line outside the goal: goal kick for the defending side.
	var defending_side: int = 1 if attacking_home else 0
	var gk_idx := _gk_index(defending_side)
	var corner: bool = _last_kicker >= 0 and int(_players[_last_kicker]["side"]) == defending_side
	if corner:
		_stats["home" if 1 - defending_side == 0 else "away"]["corners"] += 1
		var spot := Vector2(-HALF_W + 1.0 if _ball["pos"].x < 0 else HALF_W - 1.0, HALF_L - 1.0 if attacking_home else -HALF_L + 1.0)
		var taker := _nearest_player(spot, 1 - defending_side)
		_restart(spot, 1 - defending_side, taker)
		# Corner: cross toward the box.
		_ball["vel"] = Vector3(-spot.x * 0.4, 6.0, (-spot.y) * 0.35)
		_owner = -1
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
	_shot_active = false
	_ball["pos"] = Vector3(spot.x, BALL_R, spot.y)
	_ball["vel"] = Vector3.ZERO
	_players[idx]["pos"] = spot
	_pause = 1


func _reset_kickoff(side: int) -> void:
	for i in range(22):
		var pl = _players[i]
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
		if int(_players[i]["side"]) == side and _players[i]["role"] == "ATT":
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
		if int(pl["side"]) != side or pl["sent_off"]:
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


func _add_event(type: String, side: int, player_idx: int, text: String, bx: float = 0.0, bz: float = 0.0, player_id: String = "", assist: String = "") -> void:
	var pid: String = player_id
	if pid == "" and player_idx >= 0 and player_idx < 22:
		pid = _players[player_idx]["id"]
	# Convert to the presentation convention: x in [-22, 22], z in [0, 105]
	# measured in the attacking direction of the event's team.
	var ex: float = bx if side == 0 else -bx
	var ez: float = (bz + HALF_L) if side == 0 else (HALF_L - bz)
	_events.append({
		"minute": _minute, "type": type, "team": "home" if side == 0 else "away",
		"player": pid, "assist": assist, "x": clampf(ex, -22.0, 22.0), "z": clampf(ez, 0.0, 105.0),
		"text": text,
	})


# ------------------------------------------------------------------ recording

func _record() -> void:
	for i in range(22):
		var pl = _players[i]
		_frames.append(float(pl["pos"].x))
		_frames.append(float(pl["pos"].y))


# ------------------------------------------------------------------ result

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
	# Apply to player state (apps, goals, assists, fitness).
	_apply_player_stats()
	_events.sort_custom(func(a, b): return int(a["minute"]) < int(b["minute"]))
	return {
		"home_id": home.id, "away_id": away.id,
		"home_name": home.name, "away_name": away.name,
		"home_goals": _home_goals, "away_goals": _away_goals,
		"events": _events, "stats": _stats,
		"lineups": {"home": _home_xi, "away": _away_xi},
		"ratings": {"home": _team_rating(0), "away": _team_rating(1)},
		"engine": "positional",
		"timeline": {
			"dt": DT, "record_every": RECORD_EVERY, "ticks": HALF_TICKS,
			"players": _frames, "ball": _ball_frames,
		},
	}


func _team_rating(side: int) -> float:
	var total := 0.0
	var n := 0
	for i in range(22):
		if int(_players[i]["side"]) == side:
			total += float(_players[i]["p"].overall)
			n += 1
	return total / maxf(1.0, float(n))


func _apply_player_stats() -> void:
	var played := {}
	for i in range(22):
		var pl = _players[i]
		var p = pl["p"]
		played[p.id] = pl
		p.season_stats["apps"] = int(p.season_stats.get("apps", 0)) + 1
		p.career_stats["apps"] = int(p.career_stats.get("apps", 0)) + 1
		p.fitness = maxi(30, int(p.fitness) - _rng.range_i(8, 16))
	for ev in _events:
		if ev["type"] == "goal":
			var pid: String = str(ev.get("player", ""))
			if played.has(pid):
				var sc = played[pid]["p"]
				sc.season_stats["goals"] = int(sc.season_stats.get("goals", 0)) + 1
				sc.career_stats["goals"] = int(sc.career_stats.get("goals", 0)) + 1
				sc.morale = mini(100, int(sc.morale) + 2)
			var aid: String = str(ev.get("assist", ""))
			if aid != "" and played.has(aid):
				var a = played[aid]["p"]
				a.season_stats["assists"] = int(a.season_stats.get("assists", 0)) + 1
				a.career_stats["assists"] = int(a.career_stats.get("assists", 0)) + 1
