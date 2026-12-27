extends RefCounted
## Youth academy: prospects are real players stored in the world with
## club_id set to the club, but they are not in the first-team squad
## (club.player_ids) until promoted. Each season a new intake arrives.
## Prospects are tracked by id in career.youth_ids and are persisted with
## the world save.

const PlayerData = preload("res://scripts/data/player.gd")
const Transfers = preload("res://scripts/core/transfers.gd")

const INTAKE_SIZE := 5
const MAX_ACADEMY := 8
const POS_POOL := ["GK", "DC", "DL", "DR", "DM", "MC", "ML", "MR", "AMC", "AML", "AMR", "ST"]
const FIRST_NAMES := ["Luca", "Mateo", "Noah", "Elias", "Emre", "Can", "Liam", "Oscar", "Hugo", "Adam", "Leo", "Marco", "Ivan", "Diego", "Yusuf", "Kaan", "Arda", "Milan", "Theo", "Nico"]
const LAST_NAMES := ["Silva", "Costa", "Yılmaz", "Demir", "Rossi", "Müller", "García", "Martin", "Dubois", "Bakker", "Novak", "Horvat", "King", "Walker", "Cruz", "Sato", "Aydın", "Şahin", "Kaya", "Fischer"]


static func ensure_intake(world, career, rng, force: bool = false) -> Array:
	## Removes stale ids, then generates a fresh intake when the academy is
	## empty, after a season rollover (force) or to top up to INTAKE_SIZE.
	## Returns the ids of newly generated prospects.
	var kept: Array = []
	var club = career.current_club()
	for pid in career.youth_ids:
		if world.players.has(pid) and not club.player_ids.has(pid):
			kept.append(pid)
	career.youth_ids = kept
	if not force and kept.size() >= INTAKE_SIZE:
		return []
	if kept.size() >= MAX_ACADEMY:
		return []
	var want: int = INTAKE_SIZE if force else INTAKE_SIZE - kept.size()
	want = mini(want, MAX_ACADEMY - kept.size())
	if want <= 0:
		return []
	var ids: Array = generate(world, club, rng, want)
	for pid in ids:
		career.youth_ids.append(pid)
	return ids


static func generate(world, club, rng, count: int = INTAKE_SIZE) -> Array:
	var out: Array = []
	var has_gk := false
	for i in range(count):
		var pos: String = POS_POOL[rng.range_i(0, POS_POOL.size() - 1)]
		if i == 0 and not has_gk:
			pos = "GK"
			has_gk = true
		var p = _prospect(world, club, pos, rng)
		world.players[p.id] = p
		out.append(p.id)
	return out


static func _prospect(world, club, pos: String, rng):
	var p = PlayerData.new()
	p.id = world.next_player_id()
	p.first_name = FIRST_NAMES[rng.range_i(0, FIRST_NAMES.size() - 1)]
	p.last_name = LAST_NAMES[rng.range_i(0, LAST_NAMES.size() - 1)]
	p.country = club.country
	p.position = pos
	p.age = rng.range_i(15, 18)
	# Prospects are not attached to a senior squad until promoted; keeping
	# club_id empty also keeps them out of club.player_ids in the compact
	# real-world save format, which rebuilds squads from club_id.
	p.club_id = ""
	p.squad_number = 0
	p.foot = "Left" if rng.chance(0.22) else "Right"
	p.personality = {
		"ambition": rng.range_i(40, 85), "loyalty": rng.range_i(50, 90),
		"temperament": rng.range_i(35, 75), "professionalism": rng.range_i(40, 85),
	}
	var rep: int = int(club.reputation)
	var target: float = clampf(18.0 + 0.42 * float(rep) + rng.range_f(-5.0, 5.0), 22.0, 68.0)
	p.attrs.resize(PlayerData.ATTR_KEYS.size())
	for i in range(PlayerData.ATTR_KEYS.size()):
		var key: String = PlayerData.ATTR_KEYS[i]
		var v: float = target + rng.range_f(-8.0, 8.0)
		if key in PlayerData.GK_KEYS and pos != "GK":
			v = target - 45.0 + rng.range_f(-6.0, 6.0)
		elif key in PlayerData.GK_KEYS:
			v = target - 4.0 + rng.range_f(-5.0, 5.0)
		p.attrs[i] = clampi(int(round(v)), 5, 99)
	p.overall = p.compute_overall()
	p.potential = clampi(p.overall + rng.range_i(8, 28) + rep / 14, p.overall, 93)
	p.wage = int(round((250.0 + float(p.overall) * 8.0) / 50.0)) * 50
	p.contract_years = 3
	p.morale = 78
	p.form = 60
	p.fitness = 100
	p.recompute_value()
	return p


static func can_promote(world, career, player_id: String) -> Dictionary:
	var club = career.current_club()
	if club == null or world == null or career == null:
		return {"ok": false, "reason": "Career state unavailable."}
	if not career.youth_ids.has(player_id) or not world.players.has(player_id):
		return {"ok": false, "reason": "Not an academy prospect."}
	if club.player_ids.size() >= Transfers.MAX_SQUAD:
		return {"ok": false, "reason": "First-team squad is full (%d players)." % Transfers.MAX_SQUAD}
	var p = world.players[player_id]
	if p == null:
		return {"ok": false, "reason": "Not an academy prospect."}
	if Transfers.wage_bill(world, club) + int(p.wage) > int(club.wage_budget):
		return {"ok": false, "reason": "Wage budget cannot cover %s per week." % _short_money(int(p.wage))}
	return {"ok": true, "reason": ""}


static func promote(world, career, player_id: String) -> Dictionary:
	var check: Dictionary = can_promote(world, career, player_id)
	if not check["ok"]:
		return check
	var club = career.current_club()
	var p = world.players.get(player_id)
	if p == null or club == null:
		return {"ok": false, "reason": "Not an academy prospect."}
	p.club_id = club.id
	club.player_ids.append(player_id)
	career.youth_ids.erase(player_id)
	p.squad_number = Transfers._free_number(world, club)
	p.morale = maxi(int(p.morale), 82)
	world.invalidate_strength(club.id)
	return {"ok": true, "player": p, "reason": ""}


static func release(world, career, player_id: String) -> Dictionary:
	if not career.youth_ids.has(player_id):
		return {"ok": false, "reason": "Not an academy prospect."}
	career.youth_ids.erase(player_id)
	var p = world.players.get(player_id)
	var name: String = p.full_name() if p != null else player_id
	if p != null:
		world.players.erase(player_id)
	return {"ok": true, "name": name, "reason": ""}


static func weekly(world, career, rng, facility_mult: float = 1.0) -> Array:
	## Weekly academy training: a small chance for each prospect to improve one
	## position-relevant attribute. Returns lines describing improvements.
	var lines: Array = []
	if world == null or career == null or rng == null:
		return lines
	for pid in career.youth_ids:
		if not world.players.has(pid):
			continue
		var p = world.players[pid]
		if p == null:
			continue
		if int(p.injury_days) > 0:
			continue
		if int(p.overall) >= int(p.potential):
			continue
		if not rng.chance(clampf(0.30 * facility_mult, 0.0, 0.9)):
			continue
		var w: Dictionary = p.pos_weights()
		var pool: Array = []
		var weights: Array = []
		for key in w.keys():
			if PlayerData.ATTR_INDEX.has(str(key)):
				pool.append(str(key))
				weights.append(maxf(float(w[key]), 0.0))
		if pool.is_empty():
			continue
		var idx: int = rng.weighted_index(weights)
		if idx < 0 or idx >= pool.size():
			idx = rng.range_i(0, pool.size() - 1)
		var key: String = str(pool[idx])
		var before: int = int(p.attr(key))
		if before >= 95 or before >= int(p.potential):
			continue
		p.set_attr(key, before + 1)
		var new_overall: int = p.compute_overall()
		if new_overall > int(p.potential) + 1:
			p.set_attr(key, before)
			p.overall = p.compute_overall()
			continue
		p.overall = new_overall
		p.recompute_value()
		if rng.chance(0.25):
			lines.append("Academy: %s improved %s to %d." % [p.short_name(), key.replace("_", " "), int(p.attr(key))])
	return lines


static func _short_money(v: int) -> String:
	if v >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if v >= 1_000:
		return "€%.1fK" % (float(v) / 1_000.0)
	return "€%d" % v
