extends SceneTree
## Match calibration measurement (developer tool, not part of CI).
## Plays N identical-seed matches with both squads healthy and prints the
## aggregate lines the engine is calibrated against, next to the
## real-football band each line should land in (open-football calibration
## bands, see OPEN_FOOTBALL_RESEARCH.md).
## Run: godot --headless --path godot --script res://tests/_measure_match.gd
## Optional: UFU_MEASURE_N=<matches>, UFU_MEASURE_SEED=<seed>

const Rng = preload("res://scripts/core/rng.gd")
const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const PositionalMatch = preload("res://scripts/sim/positional_match.gd")

const MATCHES := 10
const SEED := 2026

# name -> [low, high] real-football acceptance band per match (both sides).
const BANDS := {
	"goals": [2.3, 3.4],
	"shots": [18.0, 32.0],
	"shots_on_target_%": [28.0, 42.0],
	"save_%": [62.0, 76.0],
	"pass_completion_%": [75.0, 88.0],
	"fouls": [18.0, 32.0],
	"corners": [7.0, 13.0],
	"offsides": [2.0, 6.0],
	"penalties": [0.18, 0.35],
}


func _init() -> void:
	var n: int = int(OS.get_environment("UFU_MEASURE_N")) if OS.get_environment("UFU_MEASURE_N") != "" else MATCHES
	var seed: int = int(OS.get_environment("UFU_MEASURE_SEED")) if OS.get_environment("UFU_MEASURE_SEED") != "" else SEED
	var t0 := Time.get_ticks_msec()
	var world = WorldGenerator.generate(seed, ["TR"])
	var league = world.leagues["TR_L1"]
	var home = world.clubs[league.club_ids[0]]
	var away = world.clubs[league.club_ids[2]]
	var s := {"goals": 0, "shots": 0, "on_target": 0, "xg": 0.0, "passes": 0, "completed": 0,
		"fouls": 0, "corners": 0, "offsides": 0, "penalties": 0, "saves": 0, "poss": 0,
		"yellow": 0, "red": 0, "tackles": 0, "interceptions": 0}
	for i in range(n):
		for cid in league.club_ids:
			for pid in world.clubs[cid].player_ids:
				var p = world.players[pid]
				p.injury_days = 0
				p.fitness = 100
		var r: Dictionary = PositionalMatch.simulate(world, home, away, Rng.new(seed + i * 17))
		s["goals"] += int(r["home_goals"]) + int(r["away_goals"])
		for side in ["home", "away"]:
			var st: Dictionary = r["stats"][side]
			s["shots"] += int(st.get("shots", 0))
			s["on_target"] += int(st.get("on_target", 0))
			s["xg"] += float(st.get("xg", 0.0))
			s["passes"] += int(st.get("passes", 0))
			s["completed"] += int(st.get("completed", 0))
			s["fouls"] += int(st.get("fouls", 0))
			s["corners"] += int(st.get("corners", 0))
			s["saves"] += int(st.get("saves", 0))
			s["tackles"] += int(st.get("tackles", 0))
			s["interceptions"] += int(st.get("interceptions", 0))
			s["yellow"] += int(st.get("yellow", 0))
			s["red"] += int(st.get("red", 0))
		s["poss"] += int(r["stats"]["home"].get("possession", 50))
		for ev in r["events"]:
			match str(ev.get("type", "")):
				"offside": s["offsides"] += 1
				"penalty": s["penalties"] += 1
	print("== match calibration (%d matches, seed %d) ==" % [n, seed])
	var lines := {
		"goals": float(s["goals"]) / n,
		"shots": float(s["shots"]) / n,
		"shots_on_target_%": 100.0 * float(s["on_target"]) / maxf(1.0, float(s["shots"])),
		"save_%": 100.0 * float(s["saves"]) / maxf(1.0, float(s["on_target"])),
		"pass_completion_%": 100.0 * float(s["completed"]) / maxf(1.0, float(s["passes"])),
		"fouls": float(s["fouls"]) / n,
		"corners": float(s["corners"]) / n,
		"offsides": float(s["offsides"]) / n,
		"penalties": float(s["penalties"]) / n,
	}
	var keys: Array = BANDS.keys()
	for k in keys:
		var v: float = float(lines[k])
		var band: Array = BANDS[k]
		var mark: String = "OK  " if v >= float(band[0]) and v <= float(band[1]) else "OUT "
		print("%s %-20s %7.2f   band %.2f-%.2f" % [mark, k, v, band[0], band[1]])
	print("-- unbanded: xG/match %.2f  home possession %.1f%%  tackles %.1f  interceptions %.1f  yellows %.2f  reds %.2f" % [
		float(s["xg"]) / n, float(s["poss"]) / n, float(s["tackles"]) / n,
		float(s["interceptions"]) / n, float(s["yellow"]) / n, float(s["red"]) / n])
	print("== done in %d ms ==" % (Time.get_ticks_msec() - t0))
	quit(0)
