extends RefCounted
## Backroom staff: one specialist per role, hired from a deterministic
## candidate pool. Staff cost a weekly wage and improve the system they own:
##   coach    -> first-team training development
##   gk_coach -> academy development
##   fitness  -> weekly fitness recovery
##   scout    -> scouting report quality
##   physio   -> injury recovery days
## State lives on the career (`staff`, `staff_pool`) with empty defaults for
## older saves, so the save format keeps working unchanged.

const Names = preload("res://scripts/data/names.gd")

const ROLES := ["coach", "gk_coach", "fitness", "scout", "physio"]
const ROLE_LABELS := {
	"coach": "First-Team Coach", "gk_coach": "Goalkeeping Coach",
	"fitness": "Fitness Coach", "scout": "Chief Scout", "physio": "Club Physio",
}
const ROLE_EFFECT := {
	"coach": "Speeds up first-team training development.",
	"gk_coach": "Speeds up academy development.",
	"fitness": "Restores extra fitness every week.",
	"scout": "Sharpens scouting reports.",
	"physio": "Shortens injury recovery.",
}
const POOL_SIZE := 10
const CONTRACT_YEARS := 3
const MIN_QUALITY := 30
const MAX_QUALITY := 92


static func quality_cap(career) -> int:
	## Better clubs attract better staff.
	var rep: int = int(career.current_club().reputation) if career.current_club() != null else 50
	return clampi(40 + rep / 2, 40, MAX_QUALITY)


static func wage_for(role: String, quality: int) -> int:
	var base: int = {"coach": 6000, "gk_coach": 4200, "fitness": 3500, "scout": 4000, "physio": 3800}.get(role, 4000)
	var q: int = clampi(quality, MIN_QUALITY, MAX_QUALITY)
	return maxi(0, base + int(float(q) * 45.0))


static func generate_pool(career, rng, count: int = POOL_SIZE) -> Array:
	## Deterministic candidate pool: each candidate has a role, a quality and
	## a wage. Names come from the world's country pools.
	var pool: Array = []
	if rng == null:
		return pool
	var cap: int = quality_cap(career)
	var country: Dictionary = Names.COUNTRIES[0]
	var club = career.current_club()
	if club != null:
		for c in Names.COUNTRIES:
			if str(c.get("code", "")) == str(club.country):
				country = c
				break
	var firsts: Array = country.get("first", ["Alex"])
	var lasts: Array = country.get("last", ["Stone"])
	if firsts.is_empty():
		firsts = ["Alex"]
	if lasts.is_empty():
		lasts = ["Stone"]
	var season_num: int = int(career.world.season) if (career != null and career.world != null) else 0
	var safe_count: int = maxi(1, count)
	for i in range(safe_count):
		var role: String = ROLES[i % ROLES.size()]
		var quality: int = clampi(rng.range_i(MIN_QUALITY, cap), MIN_QUALITY, MAX_QUALITY)
		var nm: String = "%s %s" % [str(firsts[rng.range_i(0, firsts.size() - 1)]), str(lasts[rng.range_i(0, lasts.size() - 1)])]
		pool.append({
			"id": "stf_%d_%d_%s" % [season_num, i, role],
			"name": nm, "role": role, "quality": quality,
			"wage": wage_for(role, quality), "years": CONTRACT_YEARS,
		})
	return pool


static func ensure_pool(career, rng) -> void:
	## Regenerates the pool when it is empty (new career, season start, or an
	## old save loaded without staff state).
	if career == null or rng == null:
		return
	if not (career.staff_pool is Array):
		career.staff_pool = []
	if career.staff_pool.is_empty():
		career.staff_pool = generate_pool(career, rng)


static func hire(career, candidate_id: String) -> Dictionary:
	## Hires a candidate into the (one) slot of his role. No transfer fee:
	## the cost is his weekly wage against the club's wage budget.
	if career == null:
		return {"ok": false, "reason": "No active career."}
	if not (career.staff is Dictionary):
		career.staff = {}
	if not (career.staff_pool is Array):
		career.staff_pool = []
	var idx := -1
	for i in range(career.staff_pool.size()):
		var entry = career.staff_pool[i]
		if entry is Dictionary and str(entry.get("id", "")) == candidate_id:
			idx = i
			break
	if idx < 0:
		return {"ok": false, "reason": "That candidate is no longer available."}
	var cand: Dictionary = career.staff_pool[idx]
	var role: String = str(cand.get("role", ""))
	if not ROLES.has(role):
		return {"ok": false, "reason": "Unknown staff role."}
	if career.staff.has(role):
		var current: Dictionary = career.staff.get(role, {})
		var current_name: String = str(current.get("name", "someone"))
		return {"ok": false, "reason": "You already employ %s as %s. Dismiss them first." % [current_name, ROLE_LABELS.get(role, role)]}
	var club = career.current_club()
	if club == null:
		return {"ok": false, "reason": "No active club."}
	var cand_wage: int = maxi(0, int(cand.get("wage", 0)))
	var new_staff_wage: int = weekly_wage(career) + cand_wage
	# Staff wages are a club commitment; keep total wage commitments within budget.
	if int(club.wage_budget) > 0 and (_player_wage_bill(career) + new_staff_wage) > int(club.wage_budget):
		return {"ok": false, "reason": "The wage budget cannot cover %s's salary (%s/wk)." % [str(cand.get("name", "this candidate")), str(cand_wage)]}
	var years: int = clampi(int(cand.get("years", CONTRACT_YEARS)), 1, 5)
	career.staff[role] = {
		"id": str(cand.get("id", candidate_id)), "name": str(cand.get("name", "Staff Member")), "role": role,
		"quality": clampi(int(cand.get("quality", MIN_QUALITY)), MIN_QUALITY, MAX_QUALITY), "wage": cand_wage,
		"years": years,
	}
	career.staff_pool.remove_at(idx)
	career.add_news("Staff: %s hired as %s (quality %d, %s/wk, %d-yr deal)." % [str(cand.get("name", "Staff Member")), ROLE_LABELS.get(role, role), int(career.staff[role]["quality"]), str(cand_wage), years])
	return {"ok": true, "role": role, "name": str(career.staff[role]["name"])}


static func fire(career, role: String) -> Dictionary:
	if career == null or not (career.staff is Dictionary):
		return {"ok": false, "reason": "No staff data available."}
	if not career.staff.has(role):
		return {"ok": false, "reason": "No one is employed as %s." % ROLE_LABELS.get(role, role)}
	var gone_raw = career.staff.get(role, {})
	var gone: Dictionary = gone_raw if gone_raw is Dictionary else {}
	career.staff.erase(role)
	var nm: String = str(gone.get("name", "Staff member"))
	var role_label: String = ROLE_LABELS.get(role, role)
	career.add_news("Staff: %s (%s) has left the club." % [nm, role_label])
	return {"ok": true, "name": nm, "role": role}


static func weekly_wage(career) -> int:
	var total := 0
	if career == null or not (career.staff is Dictionary):
		return 0
	for role in career.staff.keys():
		var entry = career.staff.get(role, {})
		if entry is Dictionary:
			total += maxi(0, int(entry.get("wage", 0)))
	return total


static func _player_wage_bill(career) -> int:
	var total := 0
	if career == null:
		return 0
	var world = career.world
	var club = career.current_club()
	if world == null or club == null:
		return 0
	for pid in club.player_ids:
		if world.players.has(pid):
			total += maxi(0, int(world.players[pid].wage))
	return total


static func quality_of(career, role: String) -> int:
	if career == null or not (career.staff is Dictionary):
		return 0
	if not career.staff.has(role):
		return 0
	var entry = career.staff.get(role, {})
	if not (entry is Dictionary):
		return 0
	return clampi(int(entry.get("quality", 0)), 0, MAX_QUALITY)


static func training_multiplier(career) -> float:
	return 1.0 + float(quality_of(career, "coach")) / 600.0


static func youth_multiplier(career) -> float:
	return 1.0 + float(quality_of(career, "gk_coach")) / 700.0


static func fitness_bonus(career) -> int:
	return int(float(quality_of(career, "fitness")) / 25.0)


static func scouting_bonus(career) -> int:
	return int(float(quality_of(career, "scout")) / 10.0)


static func physio_days(career) -> int:
	return int(float(quality_of(career, "physio")) / 30.0)


static func medical_weekly(world, career) -> Array:
	## Physio: extra injury recovery and fitness on top of the Medical Centre.
	var lines: Array = []
	var club = career.current_club() if career != null else null
	if world == null or club == null:
		return lines
	var days: int = physio_days(career)
	var fit: int = fitness_bonus(career)
	if days <= 0 and fit <= 0:
		return lines
	var recovered := 0
	var treated := 0
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p == null:
			continue
		var injury_days_at_start: int = int(p.injury_days)
		var healed_this_pass: bool = false
		if injury_days_at_start > 0 and days > 0:
			treated += 1
			p.injury_days = maxi(0, injury_days_at_start - days)
			if int(p.injury_days) == 0:
				recovered += 1
				healed_this_pass = true
				lines.append("Physio: %s has recovered and is available for selection." % p.short_name())
		elif injury_days_at_start == 0 and not healed_this_pass and fit > 0:
			p.fitness = mini(100, int(p.fitness) + fit)
	if treated > 0:
		lines.append("Physio: treatment shortened recovery for %d injured player(s) (-%d day(s))." % [treated, days])
	elif days > 0:
		# No injured players to treat this week; keep quiet to avoid noisy logs.
		pass
	return lines


static func season_rollover(career) -> Array:
	## Contracts tick down; expired staff leave and their role reopens.
	var lines: Array = []
	if career == null or not (career.staff is Dictionary):
		if career != null:
			career.staff_pool = []
		return lines
	var roles: Array = career.staff.keys()
	roles.sort() # deterministic
	for role in roles:
		var raw = career.staff.get(role, {})
		var m: Dictionary = raw if raw is Dictionary else {}
		if m.is_empty():
			career.staff.erase(role)
			continue
		m["years"] = int(m.get("years", CONTRACT_YEARS)) - 1
		career.staff[role] = m
		if int(m["years"]) <= 0:
			lines.append("Staff: %s's contract expired (%s). The role is now vacant." % [str(m.get("name", "Staff member")), ROLE_LABELS.get(role, role)])
			career.staff.erase(role)
	# Force a fresh candidate pool next time it is requested.
	career.staff_pool = []
	return lines
