extends SceneTree

const Rng = preload("res://scripts/core/rng.gd")
const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")

func _init() -> void:
	var wr = WorldGenerator.generate(777, ["TR"])
	var lr = wr.leagues["TR_L1"]
	var hr = wr.clubs[lr.club_ids[0]]
	var ar = wr.clubs[lr.club_ids[1]]
	var sr: Dictionary = PositionalMatch.start_match(wr, hr, ar, Rng.new(11), {"away": {"ai": false}})
	var r1r: Dictionary = sr["r1"]
	var red_pid: String = str(r1r["end_lineups"]["away"][5])
	var red_minute := 23
	r1r["events"].append({"minute": red_minute, "type": "red", "team": "away", "player": red_pid, "assist": "", "x": 0.0, "z": 52.5, "text": "Red card"})
	if r1r["player_stats"].has(red_pid):
		r1r["player_stats"][red_pid]["minutes"] = red_minute
	var red_bench: Array = []
	for pid in ar.player_ids:
		if not r1r["end_lineups"]["away"].has(pid) and int(wr.players[pid].injury_days) == 0:
			red_bench.append(pid)
	var red_in: String = str(red_bench[0]) if red_bench.size() > 0 else ""
	print("red_pid=", red_pid, " name=", wr.players[red_pid].short_name(), " red_in=", red_in)
	var red_res: Dictionary = PositionalMatch.finish_match(sr, {"side": "away", "ht_subs": [{"out": red_pid, "in": red_in}]})
	for ev in red_res["events"]:
		if str(ev.get("player", "")) == red_pid or str(ev.get("out", "")) == red_pid or str(ev.get("assist", "")) == red_pid:
			print("EV ", ev)
	print("minutes=", red_res["player_stats"].get(red_pid, {}).get("minutes", -1))
	quit(0)
