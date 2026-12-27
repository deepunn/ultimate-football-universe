extends RefCounted
## Free agents: unattached players kept in a career-level pool
## (`career.free_agent_ids`). The pool is fed by contract expiries at the
## season rollover and topped up with generated players. Free agents live in
## the world with `club_id == ""` but never in a club squad until signed;
## signing costs wage only (no transfer fee) and can happen outside the
## transfer window. AI clubs may also sign from the pool.

const PlayerData = preload("res://scripts/data/player.gd")
const Transfers = preload("res://scripts/core/transfers.gd")

const POOL_TARGET := 16
const MAX_POOL := 48
const EXPIRY_CAP := 24
const POS_POOL := ["GK", "DC", "DL", "DR", "DM", "MC", "ML", "MR", "AMC", "AML", "AMR", "ST"]
const FIRST_NAMES := ["Luca", "Mateo", "Noah", "Elias", "Emre", "Can", "Liam", "Oscar", "Hugo", "Adam", "Leo", "Marco", "Ivan", "Diego", "Yusuf", "Kaan", "Arda", "Milan", "Theo", "Nico", "Sami", "Jonas", "Rui", "Tom"]
const LAST_NAMES := ["Silva", "Costa", "Yılmaz", "Demir", "Rossi", "Müller", "García", "Martin", "Dubois", "Bakker", "Novak", "Horvat", "King", "Walker", "Cruz", "Sato", "Aydın", "Şahin", "Kaya", "Fischer", "Moretti", "Andersen", "Lopez", "Brennan"]


static func pool_of(world, career) -> Array:
	## Free-agent player objects, strongest first.
	var out: Array = []
	if world == null or career == null:
		return out
	var ids = career.free_agent_ids
	if typeof(ids) != TYPE_ARRAY and typeof(ids) != TYPE_PACKED_STRING_ARRAY:
		return out
	for pid in ids:
		var p = world.players.get(str(pid)) if typeof(world.players) == TYPE_DICTIONARY else null
		if p != null and str(p.club_id) == "":
			out.append(p)
	out.sort_custom(func(a, b):
		if int(a.overall) != int(b.overall):
			return int(a.overall) > int(b.overall)
		return str(a.id) < str(b.id))
	return out


static func _ensure_ids(career) -> void:
	if career == null:
		return
	if typeof(career.free_agent_ids) != TYPE_ARRAY:
		career.free_agent_ids = []


static func _clean(world, career) -> void:
	## Drops stale pool entries (signed, deleted, or academy players).
	if career == null:
		return
	_ensure_ids(career)
	var kept: Array = []
	var seen := {}
	var youth_ids = career.youth_ids if typeof(career.youth_ids) == TYPE_ARRAY else []
	for raw in career.free_agent_ids:
		var pid := str(raw)
		if pid == "" or seen.has(pid):
			continue
		var p = world.players.get(pid) if world != null and typeof(world.players) == TYPE_DICTIONARY else null
		if p == null or str(p.club_id) != "" or youth_ids.has(pid):
			continue
		seen[pid] = true
		kept.append(pid)
	career.free_agent_ids = kept


static func sync(world, career) -> void:
	## Drops stale pool entries without creating new players (used on load so
	## a save roundtrips exactly).
	_clean(world, career)


static func ensure_pool(world, career, rng, target: int = POOL_TARGET) -> Array:
	## Cleans stale ids and tops the pool up: first by adopting unattached
	## players already in the world, then by generating new ones. Returns the
	## ids that were added.
	_clean(world, career)
	var added: Array = []
	if world == null or career == null or typeof(world.players) != TYPE_DICTIONARY:
		return added
	var wanted := clampi(int(target), 0, MAX_POOL)
	var youth_ids = career.youth_ids if typeof(career.youth_ids) == TYPE_ARRAY else []
	for pid in world.players.keys():
		if career.free_agent_ids.size() >= wanted:
			break
		var p = world.players[pid]
		if p == null or str(p.club_id) != "" or youth_ids.has(pid) or career.free_agent_ids.has(pid):
			continue
		career.free_agent_ids.append(str(pid))
	while career.free_agent_ids.size() < wanted and career.free_agent_ids.size() < MAX_POOL:
		if rng == null:
			break
		var p = _generate(world, rng)
		if p == null:
			break
		world.players[p.id] = p
		career.free_agent_ids.append(p.id)
		added.append(p.id)
	return added


static func _generate(world, rng) -> PlayerData:
	## Creates an unattached adult player. Attributes are synthetic (like the
	## academy), so the shipped real-world database is never modified.
	if world == null or rng == null:
		return null
	var p = PlayerData.new()
	p.id = str(world.next_player_id()) if world.has_method("next_player_id") else "FA_%d" % rng.range_i(100000, 999999)
	p.first_name = FIRST_NAMES[rng.range_i(0, FIRST_NAMES.size() - 1)]
	p.last_name = LAST_NAMES[rng.range_i(0, LAST_NAMES.size() - 1)]
	if typeof(world.countries) != TYPE_ARRAY or world.countries.is_empty():
		p.country = "Türkiye"
	else:
		var entry = world.countries[rng.range_i(0, world.countries.size() - 1)]
		if typeof(entry) == TYPE_DICTIONARY:
			p.country = str(entry.get("name", entry.get("code", "Türkiye")))
		else:
			p.country = "Türkiye"
	p.position = POS_POOL[rng.range_i(0, POS_POOL.size() - 1)]
	p.age = rng.range_i(21, 33)
	p.club_id = ""
	p.squad_number = 0
	p.foot = "Left" if rng.chance(0.22) else "Right"
	p.personality = {
		"ambition": rng.range_i(35, 85), "loyalty": rng.range_i(35, 85),
		"temperament": rng.range_i(30, 80), "professionalism": rng.range_i(35, 85),
	}
	var target: float = rng.range_f(42.0, 70.0)
	p.attrs.resize(PlayerData.ATTR_KEYS.size())
	for i in range(PlayerData.ATTR_KEYS.size()):
		var key: String = PlayerData.ATTR_KEYS[i]
		var v: float = target + rng.range_f(-8.0, 8.0)
		if key in PlayerData.GK_KEYS and p.position != "GK":
			v = target - 45.0 + rng.range_f(-6.0, 6.0)
		elif key in PlayerData.GK_KEYS:
			v = target - 4.0 + rng.range_f(-5.0, 5.0)
		p.attrs[i] = clampi(int(round(v)), 5, 99)
	p.overall = p.compute_overall()
	p.potential = clampi(p.overall + rng.range_i(0, 12), p.overall, 88)
	p.recompute_value()
	p.contract_years = rng.range_i(1, 3)
	p.morale = rng.range_i(55, 80)
	p.form = rng.range_i(45, 70)
	p.fitness = 100
	return p


static func _club_avg_overall(world, club) -> float:
	if club.player_ids.is_empty():
		return 50.0
	var total := 0.0
	var n := 0
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p != null:
			total += float(p.overall)
			n += 1
	return total / maxf(1.0, float(n))


static func process_contract_expiry(world, career) -> Array:
	## After the season rollover: players whose contracts ran out either renew
	## (key/young players, small squads, the user's club) or leave their club
	## and join the free-agent pool. Deterministic and capped so the pool
	## stays bounded. Returns the released player ids.
	var released: Array = []
	if world == null or career == null:
		return released
	_ensure_ids(career)
	if typeof(world.clubs) != TYPE_DICTIONARY:
		return released
	for cid in world.clubs.keys():
		var club = world.clubs[cid]
		if club == null or typeof(club.player_ids) != TYPE_ARRAY:
			continue
		var avg: float = _club_avg_overall(world, club)
		var changed := false
		for pid in club.player_ids.duplicate():
			var p = world.players.get(pid) if typeof(world.players) == TYPE_DICTIONARY else null
			if p == null or int(p.contract_years) > 0:
				continue
			if released.size() >= EXPIRY_CAP or career.free_agent_ids.size() >= MAX_POOL:
				p.contract_years = 1
				continue
			if str(cid) == str(career.club_id) or club.player_ids.size() <= Transfers.MIN_SQUAD + 1:
				p.contract_years = 1
				continue
			if int(p.age) <= 27 or int(p.overall) >= int(avg + 3.0):
				p.contract_years = 1
				continue
			var pid_str := str(pid)
			club.player_ids.erase(pid)
			p.club_id = ""
			p.squad_number = 0
			p.contract_years = 0
			if not career.free_agent_ids.has(pid_str):
				career.free_agent_ids.append(pid_str)
			released.append(pid_str)
			changed = true
		if changed and world.has_method("invalidate_strength"):
			world.invalidate_strength(str(cid))
	return released


static func can_sign(world, career, player_id: String) -> Dictionary:
	## Free agents need no transfer window: wage and squad rules only.
	var pid := str(player_id)
	var base := {"ok": false, "reason": "", "wage": 0, "fee": 0, "player_id": pid}
	if world == null or career == null:
		base["reason"] = "No career loaded."
		return base
	_ensure_ids(career)
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		base["reason"] = "No active club."
		return base
	var p = world.players.get(pid) if typeof(world.players) == TYPE_DICTIONARY else null
	if p == null:
		base["reason"] = "Player not found."
		return base
	if not career.free_agent_ids.has(pid) or str(p.club_id) != "":
		base["reason"] = "Not a free agent."
		return base
	if typeof(club.player_ids) != TYPE_ARRAY:
		base["reason"] = "Club squad data is invalid."
		return base
	if club.player_ids.size() >= Transfers.MAX_SQUAD:
		base["reason"] = "Squad limit reached (%d players)." % Transfers.MAX_SQUAD
		return base
	var wage := maxi(0, int(p.wage))
	base["wage"] = wage
	var bill: int = int(Transfers.wage_bill(world, club))
	if bill + wage > int(club.wage_budget):
		base["reason"] = "Wage budget exceeded (need %s/wk)." % Transfers._short_money(wage)
		return base
	base["ok"] = true
	base["player_name"] = p.full_name() if p.has_method("full_name") else str(p.id)
	return base


static func sign(world, career, player_id: String) -> Dictionary:
	## Signs a free agent for the user's club: wage only, no transfer fee.
	var pid := str(player_id)
	var check: Dictionary = can_sign(world, career, pid)
	if not check["ok"]:
		return check
	var club = career.current_club()
	var p = world.players[pid]
	_ensure_ids(career)
	career.free_agent_ids.erase(pid)
	if not club.player_ids.has(pid):
		club.player_ids.append(pid)
	p.club_id = str(club.id)
	p.squad_number = Transfers._free_number(world, club)
	p.contract_years = 3
	p.morale = mini(100, int(p.morale) + 10)
	if world.has_method("invalidate_strength"):
		world.invalidate_strength(str(club.id))
	return {"ok": true, "player": p, "wage": int(p.wage), "fee": 0, "reason": "", "player_id": pid, "player_name": p.full_name() if p.has_method("full_name") else str(p.id)}


static func ai_sign(world, career, rng, max_deals: int = 3, user_club_id: String = "") -> Array:
	## AI clubs occasionally pick up free agents (no fee, wage room only).
	## Returns news lines for notable signings.
	var lines: Array = []
	if world == null or career == null or rng == null:
		return lines
	_clean(world, career)
	if career.free_agent_ids.is_empty():
		return lines
	if typeof(world.clubs) != TYPE_DICTIONARY or world.clubs.is_empty():
		return lines
	var club_ids: Array = world.clubs.keys()
	var deals := 0
	var attempts := 0
	var max_attempts := maxi(1, int(max_deals)) * 20
	while deals < int(max_deals) and attempts < max_attempts and not career.free_agent_ids.is_empty():
		attempts += 1
		var club = world.clubs.get(club_ids[rng.range_i(0, club_ids.size() - 1)])
		if club == null or typeof(club.player_ids) != TYPE_ARRAY:
			continue
		if str(club.id) == str(user_club_id) or club.player_ids.size() >= Transfers.MAX_AI_SQUAD:
			continue
		var bill: int = int(Transfers.wage_bill(world, club))
		var best = null
		for raw_pid in career.free_agent_ids:
			var fpid := str(raw_pid)
			var fp = world.players.get(fpid) if typeof(world.players) == TYPE_DICTIONARY else null
			if fp == null:
				continue
			if bill + int(fp.wage) > int(club.wage_budget):
				continue
			if int(fp.overall) < int(club.reputation) - 30:
				continue
			if best == null or int(fp.overall) > int(best.overall):
				best = fp
		if best == null:
			continue
		career.free_agent_ids.erase(str(best.id))
		club.player_ids.append(str(best.id))
		best.club_id = str(club.id)
		best.squad_number = Transfers._free_number(world, club)
		best.contract_years = rng.range_i(2, 3)
		best.morale = mini(100, int(best.morale) + 8)
		if world.has_method("invalidate_strength"):
			world.invalidate_strength(str(club.id))
		deals += 1
		if int(club.reputation) >= 75 or int(best.overall) >= 72:
			lines.append("Free agent: %s signs for %s." % [best.full_name(), club.name])
	return lines
