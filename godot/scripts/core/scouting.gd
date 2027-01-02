extends RefCounted
const Staff = preload("res://scripts/core/staff.gd")
const PartnerClubs = preload("res://scripts/core/partner_clubs.gd")
## Scouting: send scouts to watch transfer targets. After two match weeks a
## report arrives with estimated ability ranges; accuracy depends on scout
## quality and the player's age (younger players are harder to judge, so their
## potential range is wider). Reports and active assignments are stored on the
## career and persisted.

const Rng = preload("res://scripts/core/rng.gd")

const COST := 25000
const DURATION := 2
const MAX_ACTIVE := 3


static func _reports(career) -> Dictionary:
	if career == null or not (career.scout_reports is Dictionary):
		return {}
	return career.scout_reports


static func _assignments(career) -> Array:
	if career == null or not (career.scout_assignments is Array):
		return []
	return career.scout_assignments


static func _stable_hash(text: String) -> int:
	# FNV-1a 32-bit, stable across engine versions (unlike String.hash()).
	var h: int = 2166136261
	for i in range(text.length()):
		h = int((h ^ text.unicode_at(i)) & 0xffffffff)
		h = int((h * 16777619) & 0xffffffff)
	return h


static func report_for(career, player_id: String) -> Dictionary:
	var rep = _reports(career).get(player_id, {})
	return rep if rep is Dictionary else {}


static func assignment_for(career, player_id: String) -> Dictionary:
	for a in _assignments(career):
		if a is Dictionary and str(a.get("player_id", "")) == player_id:
			return a
	return {}


static func can_scout(world, career, player_id: String) -> Dictionary:
	if world == null or career == null:
		return {"ok": false, "reason": "Career state unavailable."}
	var p = world.players.get(player_id)
	if p == null:
		return {"ok": false, "reason": "Player not found."}
	if str(p.club_id) == str(career.club_id):
		return {"ok": false, "reason": "This player is already at your club."}
	if _reports(career).has(player_id):
		return {"ok": false, "reason": "A scout report is already on file for this player."}
	if not assignment_for(career, player_id).is_empty():
		return {"ok": false, "reason": "A scout is already watching this player."}
	if _assignments(career).size() >= MAX_ACTIVE:
		return {"ok": false, "reason": "All scouts are busy (%d active assignments)." % MAX_ACTIVE}
	var club = career.current_club()
	if club == null:
		return {"ok": false, "reason": "Career state unavailable."}
	if int(club.budget) < COST:
		return {"ok": false, "reason": "Not enough budget (scouting costs %s)." % _short_money(COST)}
	return {"ok": true, "cost": COST, "reason": ""}


static func start(world, career, player_id: String) -> Dictionary:
	var check: Dictionary = can_scout(world, career, player_id)
	if not check["ok"]:
		return check
	var club = career.current_club()
	if club == null:
		return {"ok": false, "reason": "Career state unavailable."}
	club.budget -= COST
	if not (career.scout_assignments is Array):
		career.scout_assignments = []
	career.scout_assignments.append({
		"player_id": str(player_id),
		"rounds_left": DURATION,
		"started": career.date_string(),
	})
	return {"ok": true, "cost": COST, "reason": ""}


static func advance(world, career) -> Array:
	## Called once per match week. Decrements active assignments and produces
	## reports for completed ones. Returns news lines for completed reports.
	var lines: Array = []
	if world == null or career == null:
		return lines
	if not (career.scout_assignments is Array):
		career.scout_assignments = []
	if not (career.scout_reports is Dictionary):
		career.scout_reports = {}
	var remaining: Array = []
	for a in career.scout_assignments:
		if not (a is Dictionary):
			continue
		var pid: String = str(a.get("player_id", ""))
		if pid == "" or not world.players.has(pid):
			# Player no longer exists; drop the assignment quietly.
			continue
		var left: int = int(a.get("rounds_left", 1)) - 1
		if left > 0:
			var next_a: Dictionary = a.duplicate()
			next_a["rounds_left"] = left
			next_a["player_id"] = pid
			remaining.append(next_a)
			continue
		var rep: Dictionary = _make_report(world, career, pid)
		if not rep.is_empty():
			career.scout_reports[pid] = rep
			lines.append(str(rep.get("text", "Scout report ready for %s." % pid)))
	career.scout_assignments = remaining
	return lines


static func _make_report(world, career, player_id: String) -> Dictionary:
	var p = world.players.get(player_id)
	if p == null:
		return {}
	var league = career.current_league() if career != null else null
	var round_index: int = maxi(0, int(league.round_index)) if league != null else 0
	var season: int = int(world.season)
	var seed_value: int = int(world.seed_value)
	# Use a stable hash so report generation is deterministic across engine versions.
	var rng = Rng.new(seed_value * 97 + _stable_hash(str(player_id)) * 31 + season * 17 + round_index * 7)
	var q: int = clampi(int(career.scout_quality) + Staff.scouting_bonus(career) + PartnerClubs.scouting_bonus(career), 20, 95)
	var spread: int = maxi(1, int(round(6.0 - float(q) * 0.045)))
	var overall: int = clampi(int(p.overall), 1, 99)
	var potential: int = clampi(int(p.potential), overall, 99)
	var age: int = clampi(int(p.age), 14, 45)

	var o_lo: int = clampi(overall - rng.range_i(0, spread), 1, 99)
	var o_hi: int = clampi(overall + rng.range_i(0, spread), o_lo, 99)

	var age_uncertainty: int = 5
	if age <= 18:
		age_uncertainty = 10
	elif age <= 21:
		age_uncertainty = 8
	elif age <= 24:
		age_uncertainty = 5
	elif age <= 29:
		age_uncertainty = 2
	else:
		age_uncertainty = 1
	var pot_spread: int = spread + age_uncertainty
	# Mature players have limited hidden upside; keep the projection tight and realistic.
	if age >= 28:
		pot_spread = mini(pot_spread, maxi(1, int(ceil(float(spread) * 0.5))))
	var p_lo: int = clampi(potential - rng.range_i(0, pot_spread), overall, 99)
	var p_hi: int = clampi(potential + rng.range_i(0, pot_spread), p_lo, 99)
	if age >= 30:
		p_hi = mini(p_hi, maxi(potential, overall + 2))

	var confidence := "High"
	if q >= 75:
		confidence = "High"
	elif q >= 50:
		confidence = "Medium"
	else:
		confidence = "Low"

	var club_name := "Free agent"
	var club = world.clubs.get(p.club_id)
	if club != null:
		club_name = str(club.name)

	var note := ""
	if age <= 21:
		note = " Long-term projection is less certain at this age."
	elif age >= 30:
		note = " Player is close to an established level."

	var player_name: String = str(p.full_name()) if p.has_method("full_name") else str(player_id)
	var position_text: String = str(p.position)
	var text := "Scout report: %s (%s, age %d, %s). Current ability: %d-%d. Potential ceiling: %d-%d. Scouting confidence: %s.%s" % [
		player_name, position_text, age, club_name, o_lo, o_hi, p_lo, p_hi, confidence, note
	]
	return {
		"player_id": str(player_id),
		"overall_lo": o_lo,
		"overall_hi": o_hi,
		"potential_lo": p_lo,
		"potential_hi": p_hi,
		"confidence": confidence,
		"round": round_index,
		"date": career.date_string(),
		"text": text,
	}


static func _short_money(v: int) -> String:
	if v >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if v >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v
