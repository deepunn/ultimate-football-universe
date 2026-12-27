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
	if world == null or career == null or rng == null:
		return []
	var club = career.current_club()
	if club == null:
		return []
	# Prune stale/invalid prospects. Over-age prospects are graduated out of
	# the academy but left in the world as unattached players so history is
	# preserved and they can still surface as free agents.
	var kept: Array = []
	var seen := {}
	for pid in career.youth_ids:
		var sid: String = str(pid)
		if sid == "" or seen.has(sid):
			continue
		seen[sid] = true
		if not world.players.has(sid):
			continue
		var p = world.players[sid]
		if p == null:
			continue
		# If already in the senior squad, it is no longer an academy prospect.
		if club.player_ids.has(sid):
			continue
		# Defensive: prospects should remain unattached until promotion.
		if str(p.club_id) != "" and str(p.club_id) != str(club.id):
			continue
		if str(p.club_id) == str(club.id):
			# Inconsistent state (club-owned but not in squad): keep as prospect
			# by detaching from senior ownership.
			p.club_id = ""
		if int(p.age) > 21:
			# Too old for academy; release to the free pool.
			p.club_id = ""
			continue
		kept.append(sid)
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
		var sid := str(pid)
		if sid == "" or career.youth_ids.has(sid):
			continue
		career.youth_ids.append(sid)
	return ids


static func generate(world, club, rng, count: int = INTAKE_SIZE) -> Array:
	var out: Array = []
	if world == null or club == null or rng == null or count <= 0:
		return out
	var has_gk := false
	for i in range(count):
		var pos: String = _pick_intake_position(rng, i, count, has_gk)
		if pos == "GK":
			has_gk = true
		var p = _prospect(world, club, pos, rng)
		if p == null:
			continue
		world.players[p.id] = p
		out.append(p.id)
	return out


static func _pick_intake_position(rng, index: int, count: int, has_gk: bool) -> String:
	# Ensure a goalkeeper exists in realistic-sized intakes and avoid
	# goalkeeper-heavy classes.
	if not has_gk and (index == 0 or (count >= 4 and index == count - 1)):
		return "GK"
	var pos: String = POS_POOL[rng.range_i(0, POS_POOL.size() - 1)]
	if pos == "GK" and has_gk:
		pos = POS_POOL[rng.range_i(1, POS_POOL.size() - 1)]
	return pos


static func _prospect(world, club, pos: String, rng):
	if world == null or club == null or rng == null:
		return null
	var p = PlayerData.new()
	p.id = world.next_player_id()
	p.first_name = FIRST_NAMES[rng.range_i(0, FIRST_NAMES.size() - 1)]
	p.last_name = LAST_NAMES[rng.range_i(0, LAST_NAMES.size() - 1)]
	p.country = club.country
	p.position = pos
	# Younger prospects are slightly rarer but have higher upside.
	var age_roll: int = rng.range_i(1, 100)
	if age_roll <= 15:
		p.age = 15
	elif age_roll <= 45:
		p.age = 16
	elif age_roll <= 80:
		p.age = 17
	else:
		p.age = 18
	# Prospects are not attached to a senior squad until promoted; keeping
	# club_id empty also keeps them out of club.player_ids in the compact
	# real-world save format, which rebuilds squads from club_id.
	p.club_id = ""
	p.squad_number = 0
	p.foot = "Left" if rng.chance(0.22) else "Right"
	p.personality = {
		"ambition": rng.range_i(40, 90), "loyalty": rng.range_i(45, 90),
		"temperament": rng.range_i(35, 80), "professionalism": rng.range_i(35, 90),
	}
	var rep: int = int(club.reputation)
	# Better academies produce slightly better prospects, but with variance.
	var base_target: float = 17.0 + 0.40 * float(rep) + rng.range_f(-6.0, 6.0)
	var age_factor: float = float(18 - int(p.age)) * 1.2
	var target: float = clampf(base_target - age_factor, 20.0, 68.0)
	p.attrs.resize(PlayerData.ATTR_KEYS.size())
	for i in range(PlayerData.ATTR_KEYS.size()):
		var key: String = PlayerData.ATTR_KEYS[i]
		var v: float = target + rng.range_f(-9.0, 9.0)
		if key in PlayerData.GK_KEYS and pos != "GK":
			v = target - 45.0 + rng.range_f(-6.0, 6.0)
		elif key in PlayerData.GK_KEYS:
			v = target + 2.0 + rng.range_f(-6.0, 6.0)
		elif pos == "GK" and not (key in PlayerData.GK_KEYS):
			# Youth keepers are still raw outfield-wise.
			if key == "passing" or key == "first_touch" or key == "composure":
				v = target - 8.0 + rng.range_f(-5.0, 5.0)
		p.attrs[i] = clampi(int(round(v)), 5, 99)
	p.overall = p.compute_overall()
	var upside: int = rng.range_i(8, 26) + rep / 16 + maxi(0, 17 - int(p.age)) * 2
	p.potential = clampi(int(p.overall) + upside, int(p.overall), 93)
	p.wage = int(round((200.0 + float(p.overall) * 7.0) / 50.0)) * 50
	p.contract_years = 3
	p.morale = clampi(rng.range_i(72, 84), 1, 99)
	p.form = clampi(rng.range_i(52, 66), 1, 99)
	p.fitness = clampi(rng.range_i(92, 100), 1, 100)
	p.recompute_value()
	return p


static func can_promote(world, career, player_id: String) -> Dictionary:
	var club = career.current_club()
	if club == null or world == null or career == null:
		return {"ok": false, "reason": "Career state unavailable."}
	var sid := str(player_id)
	if sid == "" or not career.youth_ids.has(sid) or not world.players.has(sid):
		return {"ok": false, "reason": "Not an academy prospect."}
	if club.player_ids.has(sid):
		return {"ok": false, "reason": "Player is already in the first-team squad."}
	if club.player_ids.size() >= Transfers.MAX_SQUAD:
		return {"ok": false, "reason": "First-team squad is full (%d players)." % Transfers.MAX_SQUAD}
	var p = world.players[sid]
	if p == null:
		return {"ok": false, "reason": "Not an academy prospect."}
	# Defensive: prospect must not be attached to another senior squad.
	var current_cid := str(p.club_id)
	if current_cid != "" and current_cid != str(club.id):
		return {"ok": false, "reason": "Player is attached to another club."}
	if Transfers.wage_bill(world, club) + int(p.wage) > int(club.wage_budget):
		return {"ok": false, "reason": "Wage budget cannot cover %s per week." % _short_money(int(p.wage))}
	return {"ok": true, "reason": ""}


static func promote(world, career, player_id: String) -> Dictionary:
	var check: Dictionary = can_promote(world, career, player_id)
	if not check["ok"]:
		return check
	var club = career.current_club()
	var sid := str(player_id)
	var p = world.players.get(sid)
	if p == null or club == null:
		return {"ok": false, "reason": "Not an academy prospect."}
	# Defensive cleanup: ensure no other club still lists this player.
	for cid in world.clubs.keys():
		var other = world.clubs.get(cid)
		if other == null or str(cid) == str(club.id):
			continue
		if other.player_ids is Array and other.player_ids.has(sid):
			other.player_ids.erase(sid)
			world.invalidate_strength(str(cid))
	p.club_id = str(club.id)
	if not club.player_ids.has(sid):
		club.player_ids.append(sid)
	if career.youth_ids.has(sid):
		career.youth_ids.erase(sid)
	if career.free_agent_ids is Array and career.free_agent_ids.has(sid):
		career.free_agent_ids.erase(sid)
	p.squad_number = Transfers._free_number(world, club)
	p.morale = clampi(maxi(int(p.morale), 82), 1, 99)
	p.form = clampi(maxi(int(p.form), 58), 1, 99)
	p.fitness = clampi(maxi(int(p.fitness), 90), 1, 100)
	if int(p.contract_years) < 2:
		p.contract_years = 2
	p.recompute_value()
	world.invalidate_strength(str(club.id))
	return {"ok": true, "player": p, "reason": ""}


static func release(world, career, player_id: String) -> Dictionary:
	var sid := str(player_id)
	if career == null or world == null or not career.youth_ids.has(sid):
		return {"ok": false, "reason": "Not an academy prospect."}
	var p = world.players.get(sid)
	if p == null:
		career.youth_ids.erase(sid)
		return {"ok": true, "name": sid, "reason": ""}
	var club = career.current_club()
	if club != null and club.player_ids.has(sid):
		return {"ok": false, "reason": "Player is in the first-team squad."}
	# Release to free pool (do not erase player from world to preserve refs/history).
	career.youth_ids.erase(sid)
	p.club_id = ""
	p.squad_number = 0
	if p.get("is_loaned") != null:
		p.is_loaned = false
	if p.get("on_loan_from_club_id") != null:
		p.on_loan_from_club_id = ""
	if p.get("loan_end_year") != null:
		p.loan_end_year = 0
	if career.free_agent_ids is Array and not career.free_agent_ids.has(sid):
		career.free_agent_ids.append(sid)
	return {"ok": true, "name": p.full_name(), "reason": ""}


static func weekly(world, career, rng, facility_mult: float = 1.0) -> Array:
	## Weekly academy training: a small chance for each prospect to improve one
	## position-relevant attribute. Returns lines describing improvements.
	var lines: Array = []
	if world == null or career == null or rng == null:
		return lines
	for pid in career.youth_ids.duplicate():
		var sid := str(pid)
		if not world.players.has(sid):
			continue
		var p = world.players[sid]
		if p == null:
			continue
		if int(p.injury_days) > 0 or int(p.fitness) < 55:
			continue
		if int(p.overall) >= int(p.potential):
			# Mature academy players can still stabilise form/morale slightly.
			if rng.chance(0.10):
				p.form = clampi(int(p.form) + 1, 1, 99)
			continue
		var growth_chance: float = _growth_chance(p, facility_mult)
		if not rng.chance(clampf(growth_chance, 0.0, 0.95)):
			# No attribute gain, but good sessions can lift sharpness proxies.
			if rng.chance(0.08):
				p.morale = clampi(int(p.morale) + 1, 1, 99)
			continue
		var key: String = _pick_growth_attr(p, rng)
		if key == "":
			continue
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
		# Development confidence boost is small but realistic.
		if rng.chance(0.35):
			p.morale = clampi(int(p.morale) + 1, 1, 99)
		if rng.chance(0.20):
			p.form = clampi(int(p.form) + 1, 1, 99)
		if rng.chance(0.25):
			lines.append("Academy: %s improved %s to %d." % [p.short_name(), key.replace("_", " "), int(p.attr(key))])
	return lines


static func _growth_chance(p, facility_mult: float) -> float:
	var age: int = int(p.age)
	var age_mult: float = 1.0
	if age <= 16:
		age_mult = 1.20
	elif age == 17:
		age_mult = 1.10
	elif age == 18:
		age_mult = 1.00
	elif age == 19:
		age_mult = 0.85
	else:
		age_mult = 0.65
	var personality: Dictionary = p.personality if typeof(p.personality) == TYPE_DICTIONARY else {}
	var prof: float = float(personality.get("professionalism", 55))
	var amb: float = float(personality.get("ambition", 55))
	var mentality_mult: float = clampf(0.75 + (prof + amb) / 400.0, 0.70, 1.25)
	var gap: int = maxi(0, int(p.potential) - int(p.overall))
	var gap_mult: float = clampf(0.75 + float(gap) / 40.0, 0.75, 1.30)
	return 0.28 * facility_mult * age_mult * mentality_mult * gap_mult


static func _pick_growth_attr(p, rng) -> String:
	var w: Dictionary = p.pos_weights()
	var pool: Array = []
	var weights: Array = []
	for key in w.keys():
		var skey := str(key)
		if not PlayerData.ATTR_INDEX.has(skey):
			continue
		var current: int = int(p.attr(skey))
		if current >= 95 or current >= int(p.potential):
			continue
		pool.append(skey)
		# Bias toward relevant attrs but keep some variety.
		var base_w: float = maxf(float(w[key]), 0.05)
		# Slightly prefer weaker relevant attributes for realism.
		var weakness_bonus: float = 1.0 + clampf(float(int(p.potential) - current) / 60.0, 0.0, 0.35)
		weights.append(base_w * weakness_bonus)
	if pool.is_empty():
		# Fallback: any trainable attribute.
		for i in range(PlayerData.ATTR_KEYS.size()):
			var key2: String = PlayerData.ATTR_KEYS[i]
			var current2: int = int(p.attr(key2))
			if current2 >= 95 or current2 >= int(p.potential):
				continue
			pool.append(key2)
			weights.append(1.0)
	if pool.is_empty():
		return ""
	var idx: int = rng.weighted_index(weights)
	if idx < 0 or idx >= pool.size():
		idx = rng.range_i(0, pool.size() - 1)
	return str(pool[idx])


static func _short_money(v: int) -> String:
	var amount: int = int(v)
	if amount >= 1_000_000:
		return "€%.1fM" % (float(amount) / 1_000_000.0)
	if amount >= 1_000:
		return "€%.1fK" % (float(amount) / 1_000.0)
	return "€%d" % amount
