extends SceneTree

const Rng = preload("res://scripts/core/rng.gd")
const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")

func _init() -> void:
	var world = WorldGenerator.generate(2026, ["TR"])
	var league = world.leagues["TR_L1"]
	var home = world.clubs[league.club_ids[0]]
	var away = world.clubs[league.club_ids[2]]
	var keys := ["dbg_offpass", "dbg_offevents", "dbg_ibpass", "dbg_ibpass_off", "dbg_ibcarrier_off", "dbg_ibcarrier_on"]
	var tot := {}
	for k in keys: tot[k] = 0
	var n := 4
	for i in range(n):
		for cid in league.club_ids:
			for pid in world.clubs[cid].player_ids:
				var p = world.players[pid]
				p.injury_days = 0
				p.fitness = 100
		var r: Dictionary = PositionalMatch.simulate(world, home, away, Rng.new(2026 + i * 17))
		for side in ["home", "away"]:
			var s: Dictionary = r["stats"][side]
			for k in keys:
				if s.has(k): tot[k] += int(s[k])
	print("DBG n=", n)
	for k in keys:
		print("  ", k, " = ", float(tot[k])/n)
	quit(0)
