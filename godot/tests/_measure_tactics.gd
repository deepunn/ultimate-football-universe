extends SceneTree
## Tactical effect measurement harness (developer tool, not part of CI).
## Runs the same N matches with identical seeds for each tactic setting and
## prints averaged stats for the side whose instructions changed, so engine
## changes can be measured before/after.
## Run: godot --headless --path godot --script res://tests/_measure_tactics.gd

const Rng = preload("res://scripts/core/rng.gd")
const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")

const MATCHES := 10
const KEYS := ["mentality", "pressing", "tempo", "width", "passing_risk"]


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	print("== tactical measurement (%d matches per setting) ==" % MATCHES)
	var keys: Array = KEYS
	var env_keys := OS.get_environment("UFU_MEASURE_KEYS")
	if env_keys != "":
		keys = env_keys.split(",")
	var base := _measure({})
	print("baseline      %s" % _fmt(base))
	for key in keys:
		var lo := _measure({key: 1})
		var hi := _measure({key: 5})
		print("%-12s1 %s" % [key, _fmt(lo)])
		print("%-12s5 %s" % [key, _fmt(hi)])
	print("== done in %d ms ==" % (Time.get_ticks_msec() - t0))
	quit(0)


func _measure(overrides: Dictionary) -> Dictionary:
	var world = WorldGenerator.generate(2026, ["TR"])
	var league = world.leagues["TR_L1"]
	var home = world.clubs[league.club_ids[0]]
	var away = world.clubs[league.club_ids[2]]
	for key in overrides.keys():
		home.tactics[key] = int(overrides[key])
	var sums := {"goals": 0, "shots": 0, "on_target": 0, "xg": 0.0, "poss": 0, "passes": 0,
		"completed": 0, "tackles": 0, "fouls": 0, "corners": 0, "saves": 0, "opp_goals": 0,
		"opp_passes": 0, "opp_completed": 0, "opp_shots": 0}
	for i in range(MATCHES):
		# Keep both squads healthy between matches so every match fields 11.
		for cid in league.club_ids:
			for pid in world.clubs[cid].player_ids:
				var p = world.players[pid]
				p.injury_days = 0
				p.fitness = 100
		var r: Dictionary = PositionalMatch.simulate(world, home, away, Rng.new(1000 + i * 17))
		var h: Dictionary = r["stats"]["home"]
		var a: Dictionary = r["stats"]["away"]
		sums["goals"] += int(r["home_goals"])
		sums["opp_goals"] += int(r["away_goals"])
		sums["shots"] += int(h.get("shots", 0))
		sums["on_target"] += int(h.get("on_target", 0))
		sums["xg"] += float(h.get("xg", 0.0))
		sums["poss"] += int(h.get("possession", 0))
		sums["passes"] += int(h.get("passes", 0))
		sums["completed"] += int(h.get("completed", 0))
		sums["tackles"] += int(h.get("tackles", 0))
		sums["fouls"] += int(h.get("fouls", 0))
		sums["corners"] += int(h.get("corners", 0))
		sums["saves"] += int(h.get("saves", 0))
		sums["opp_shots"] += int(a.get("shots", 0))
		sums["opp_passes"] += int(a.get("passes", 0))
		sums["opp_completed"] += int(a.get("completed", 0))
	var out := {}
	for k in sums.keys():
		out[k] = int(round(float(sums[k]) / float(MATCHES) * 10.0)) / 10.0 if k == "xg" else int(round(float(sums[k]) / float(MATCHES)))
	out["pass_pct"] = int(round(100.0 * float(sums["completed"]) / maxf(1.0, float(sums["passes"]))))
	out["opp_pass_pct"] = int(round(100.0 * float(sums["opp_completed"]) / maxf(1.0, float(sums["opp_passes"]))))
	return out


func _fmt(m: Dictionary) -> String:
	return "G %d-%d | sh %d ot %d xg %.1f | poss %d | pass %d (%d%%) | opp pass %d%% | tk %d foul %d ck %d sv %d" % [
		int(m["goals"]), int(m["opp_goals"]), int(m["shots"]), int(m["on_target"]), float(m["xg"]),
		int(m["poss"]), int(m["passes"]), int(m["pass_pct"]), int(m["opp_pass_pct"]),
		int(m["tackles"]), int(m["fouls"]), int(m["corners"]), int(m["saves"])]
