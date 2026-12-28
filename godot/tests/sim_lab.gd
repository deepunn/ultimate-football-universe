extends SceneTree
## UFU Simulation Laboratory — headless batch match simulation.
##
## Runs deterministic batches of matches through the match engine, aggregates
## real football statistics and writes machine-readable JSON reports.
##
## The statistical MatchEngine is used for batch throughput; the positional
## engine is reserved for small validation samples because it is per-agent and
## much slower.
##
## Completely independent of career saves: every experiment builds a fresh
## world and never touches user:// saves, so real careers are never corrupted.
##
## Usage (headless, Termux-compatible):
##   godot --headless --path godot --script res://tests/sim_lab.gd
##
## Environment overrides:
##   UFU_LAB_MATCHES   number of matches per scenario (default 1000)
##   UFU_LAB_SEED      base RNG seed (default 2026)
##   UFU_LAB_REPORT    output JSON path (default /tmp/ufu_lab_report.json)

const Rng = preload("res://scripts/core/rng.gd")
const WorldGenerator = preload("res://scripts/data/world_generator.gd")
const MatchEngine = preload("res://scripts/sim/match_engine.gd")

const DEFAULT_MATCHES := 1000
const DEFAULT_SEED := 2026

## Real-football acceptance bands per match (both sides combined), used for
## automated anomaly detection.
const BANDS := {
	"goals_per_match": [2.3, 3.4],
	"shots_per_match": [18.0, 32.0],
	"shots_on_target_pct": [28.0, 42.0],
	"save_pct": [62.0, 76.0],
	"pass_completion_pct": [75.0, 88.0],
	"fouls_per_match": [18.0, 32.0],
	"corners_per_match": [7.0, 13.0],
	"offsides_per_match": [2.0, 6.0],
	"xg_per_match": [2.2, 3.2],
}

var _matches := 0
var _seed := 0
var _report_path := ""
var _anomalies: Array = []


func _init() -> void:
	var env_matches := OS.get_environment("UFU_LAB_MATCHES")
	var env_seed := OS.get_environment("UFU_LAB_SEED")
	var env_report := OS.get_environment("UFU_LAB_REPORT")
	_matches = int(env_matches) if env_matches != "" else DEFAULT_MATCHES
	_seed = int(env_seed) if env_seed != "" else DEFAULT_SEED
	_report_path = env_report if env_report != "" else "/tmp/ufu_lab_report.json"
	print("== UFU Simulation Laboratory ==")
	print("matches=%d seed=%d report=%s" % [_matches, _seed, _report_path])

	var base_tac := {"mentality": 3, "pressing": 3, "tempo": 3, "width": 3, "passing_risk": 3}
	var equal := _run_scenario("equal_teams_base_tactics", base_tac.duplicate(), base_tac.duplicate())
	_check_bands("equal_teams_base_tactics", equal)

	var high_press := {"mentality": 4, "pressing": 5, "tempo": 4, "width": 4, "passing_risk": 4}
	var low_block := {"mentality": 2, "pressing": 2, "tempo": 2, "width": 2, "passing_risk": 2}
	var clash := _run_scenario("high_press_vs_low_block", high_press, low_block)
	_check_bands("high_press_vs_low_block", clash)

	var report: Dictionary = {
		"laboratory": "ufu_sim_lab",
		"engine": "match_engine",
		"matches_per_scenario": _matches,
		"seed": _seed,
		"scenarios": {
			"equal_teams_base_tactics": equal,
			"high_press_vs_low_block": clash,
		},
		"bands": BANDS,
		"anomalies": _anomalies,
	}
	_write_report(report)
	print("== laboratory complete: %d anomalies detected ==" % [_anomalies.size()])
	for a in _anomalies:
		print("  ANOMALY: %s" % a)
	quit(1 if _anomalies.size() > 0 else 0)


func _run_scenario(name: String, home_tac: Dictionary, away_tac: Dictionary) -> Dictionary:
	## Plays `_matches` matches between two clubs of the same league with
	## deterministic per-match seeds, returning aggregated statistics.
	var world = WorldGenerator.generate(_seed, ["TR"])
	var league = world.leagues["TR_L1"]
	var home_base = world.clubs[league.club_ids[0]]
	var away_base = world.clubs[league.club_ids[2]]

	var total_goals := 0
	var total_shots := 0
	var total_sot := 0
	var total_xg := 0.0
	var total_passes := 0
	var total_completed := 0
	var total_fouls := 0
	var total_corners := 0
	var total_saves := 0
	var home_wins := 0
	var away_wins := 0
	var draws := 0

	for i in range(_matches):
		var r = MatchEngine.simulate(world, home_base, away_base, Rng.new(_seed + 1000 + i))
		var st: Dictionary = r.get("stats", {})
		var hs: Dictionary = st.get("home", {})
		var as_: Dictionary = st.get("away", {})
		total_goals += int(r.get("home_goals", 0)) + int(r.get("away_goals", 0))
		total_shots += int(hs.get("shots", 0)) + int(as_.get("shots", 0))
		total_sot += int(hs.get("on_target", 0)) + int(as_.get("on_target", 0))
		total_xg += float(hs.get("xg", 0.0)) + float(as_.get("xg", 0.0))
		total_passes += int(hs.get("passes", 0)) + int(as_.get("passes", 0))
		total_completed += int(hs.get("completed", 0)) + int(as_.get("completed", 0))
		total_fouls += int(hs.get("fouls", 0)) + int(as_.get("fouls", 0))
		total_corners += int(hs.get("corners", 0)) + int(as_.get("corners", 0))
		total_saves += int(hs.get("saves", 0)) + int(as_.get("saves", 0))
		if int(r.get("home_goals", 0)) > int(r.get("away_goals", 0)):
			home_wins += 1
		elif int(r.get("home_goals", 0)) < int(r.get("away_goals", 0)):
			away_wins += 1
		else:
			draws += 1

	var n := maxf(1.0, float(_matches))
	var pass_pct := 0.0
	if total_passes > 0:
		pass_pct = 100.0 * float(total_completed) / float(total_passes)
	var sot_pct := 0.0
	if total_shots > 0:
		sot_pct = 100.0 * float(total_sot) / float(total_shots)
	var save_pct := 0.0
	if total_sot > 0:
		save_pct = 100.0 * float(total_saves) / float(total_sot)

	var result: Dictionary = {
		"matches": _matches,
		"goals_per_match": round(float(total_goals) / n * 100.0) / 100.0,
		"shots_per_match": round(float(total_shots) / n * 100.0) / 100.0,
		"shots_on_target_pct": round(sot_pct * 100.0) / 100.0,
		"save_pct": round(save_pct * 100.0) / 100.0,
		"pass_completion_pct": round(pass_pct * 100.0) / 100.0,
		"fouls_per_match": round(float(total_fouls) / n * 100.0) / 100.0,
		"corners_per_match": round(float(total_corners) / n * 100.0) / 100.0,
		"offsides_per_match": 0.0,
		"xg_per_match": round(float(total_xg) / n * 100.0) / 100.0,
		"home_wins": home_wins,
		"away_wins": away_wins,
		"draws": draws,
		"home_win_pct": round(100.0 * float(home_wins) / n * 100.0) / 100.0,
	}
	return result


func _check_bands(label: String, stats: Dictionary) -> void:
	for key in BANDS.keys():
		if not stats.has(key):
			continue
		var band: Array = BANDS.get(key)
		var v: float = float(stats.get(key, 0.0))
		var lo: float = float(band[0])
		var hi: float = float(band[1])
		if v < lo or v > hi:
			_anomalies.append("%s: %s = %.2f (band %.2f..%.2f)" % [label, key, v, lo, hi])


func _write_report(report: Dictionary) -> void:
	var dir := _report_path.get_base_dir()
	if dir != "" and not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_absolute(dir)
	var f := FileAccess.open(_report_path, FileAccess.WRITE)
	if f == null:
		print("WARNING: could not write report to %s" % [_report_path])
		return
	var text: String = JSON.stringify(report)
	f.store_string(text)
	f.store_string("\n")
	f.close()
	print("report written: %s (%d bytes)" % [_report_path, text.length()])
