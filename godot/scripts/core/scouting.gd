extends RefCounted
const Staff = preload("res://scripts/core/staff.gd")
## Scouting: send scouts to watch transfer targets. After two match weeks a
## report arrives with estimated ability ranges; accuracy depends on scout
## quality and the player's age (younger players have more uncertain potential).
## Reports and active assignments are stored on the career and persisted.

const Rng = preload("res://scripts/core/rng.gd")

const COST := 25000
const DURATION := 2
const MAX_ACTIVE := 3


static func report_for(career, player_id: String) -> Dictionary:
	return career.scout_reports.get(player_id, {})


static func assignment_for(career, player_id: String) -> Dictionary:
	for a in career.scout_assignments:
		if str(a.get("player_id", "")) == player_id:
			return a
	return {}


static func can_scout(world, career, player_id: String) -> Dictionary:
	var p = world.players.get(player_id)
	if p == null:
		return {"ok": false, "reason": "Player not found."}
	if p.club_id == career.club_id:
		return {"ok": false, "reason": "Already at your club."}
	if career.scout_reports.has(player_id):
		return {"ok": false, "reason": "Report already on file."}
	if not assignment_for(career, player_id).is_empty():
		return {"ok": false, "reason": "A scout is already watching this player."}
	if career.scout_assignments.size() >= MAX_ACTIVE:
		return {"ok": false, "reason": "All scouts are busy (%d active)." % MAX_ACTIVE}
	var club = career.current_club()
	if int(club.budget) < COST:
		return {"ok": false, "reason": "Not enough budget (scouting costs %s)." % _short_money(COST)}
	return {"ok": true, "cost": COST, "reason": ""}


static func start(world, career, player_id: String) -> Dictionary:
	var check: Dictionary = can_scout(world, career, player_id)
	if not check["ok"]:
		return check
	career.current_club().budget -= COST
	career.scout_assignments.append({"player_id": player_id, "rounds_left": DURATION, "started": career.date_string()})
	return {"ok": true, "cost": COST, "reason": ""}


static func advance(world, career) -> Array:
	## Called once per match week. Decrements active assignments and produces
	## reports for completed ones. Returns news lines for completed reports.
	var lines: Array = []
	var remaining: Array = []
	for a in career.scout_assignments:
		var pid: String = str(a.get("player_id", ""))
		if not world.players.has(pid):
			continue
		var left: int = int(a.get("rounds_left", 1)) - 1
		if left > 0:
			a["rounds_left"] = left
			remaining.append(a)
			continue
		var rep: Dictionary = _make_report(world, career, pid)
		if not rep.is_empty():
			career.scout_reports[pid] = rep
			lines.append(str(rep["text"]))
	career.scout_assignments = remaining
	return lines


static func _make_report(world, career, player_id: String) -> Dictionary:
	var p = world.players.get(player_id)
	if p == null:
		return {}
	var rng = Rng.new(world.seed_value * 97 + hash(player_id) * 31 + world.season * 17 + career.current_league().round_index * 7)
	var q: int = clampi(int(career.scout_quality) + Staff.scouting_bonus(career), 20, 95)
	var spread: int = maxi(1, int(round(6.0 - float(q) * 0.045)))
	var o_lo: int = clampi(int(p.overall) - rng.range_i(0, spread), 1, 99)
	var o_hi: int = clampi(int(p.overall) + rng.range_i(0, spread), o_lo, 99)
	var pot_spread: int = spread + (8 if int(p.age) <= 21 else 3)
	var p_lo: int = clampi(int(p.potential) - rng.range_i(0, pot_spread), int(p.overall), 99)
	var p_hi: int = clampi(int(p.potential) + rng.range_i(0, pot_spread), p_lo, 99)
	var confidence := "High" if q >= 75 else ("Medium" if q >= 50 else "Low")
	var club_name := "Free agent"
	var club = world.clubs.get(p.club_id)
	if club != null:
		club_name = club.name
	var text := "Scout report: %s (%s, %d) at %s. Overall %d-%d, potential %d-%d (%s confidence)." % [
		p.full_name(), p.position, int(p.age), club_name, o_lo, o_hi, p_lo, p_hi, confidence]
	return {
		"player_id": player_id, "overall_lo": o_lo, "overall_hi": o_hi,
		"potential_lo": p_lo, "potential_hi": p_hi, "confidence": confidence,
		"round": int(career.current_league().round_index), "date": career.date_string(), "text": text,
	}


static func _short_money(v: int) -> String:
	if v >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if v >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v
