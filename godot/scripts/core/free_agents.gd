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


static func _is_in_any_club_roster(world, pid: String) -> bool:
	if world == null or typeof(world.clubs) != TYPE_DICTIONARY:
		return false
	for cid in world.clubs.keys():
		var club = world.clubs[cid]
		if club != null and typeof(club.player_ids) == TYPE_ARRAY and club.player_ids.has(pid):
			return true
	return false


static func _clean(world, career) -> void:
	## Drops stale pool entries (signed, deleted, missing, academy, or
	## rostered-but-desynced players). Keeps order, dedupes, and normalizes ids.
	if career == null:
		return
	_ensure_ids(career)
	var kept: Array = []
	var seen := {}
	var youth_ids = career.youth_ids if typeof(career.youth_ids) == TYPE_ARRAY else []
	for raw in career.free_agent_ids:
		var pid := str(raw).strip_edges()
		if pid == "" or pid == "<null>" or seen.has(pid):
			continue
		var p = world.players.get(pid) if world != null and typeof(world.players) == TYPE_DICTIONARY else null
		if p == null:
			continue
		if str(p.club_id) != "":
			continue
		if youth_ids.has(pid) or youth_ids.has(raw):
			continue
		# Defensive: a player listed in a club squad is not a free agent even if
		# club_id was desynced by older/corrupt save data.
		if _is_in_any_club_roster(world, pid):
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
	## ids that were added to the pool (adopted or generated).
	_clean(world, career)
	var added: Array = []
	if world == null or career == null or typeof(world.players) != TYPE_DICTIONARY:
		return added
	var wanted := clampi(int(target), 0, MAX_POOL)
	var youth_ids = career.youth_ids if typeof(career.youth_ids) == TYPE_ARRAY else []
	# Deterministic adoption order for stable saves/runs.
	var player_keys: Array = world.players.keys()
	player_keys.sort_custom(func(a, b): return str(a) < str(b))
	for raw_pid in player_keys:
		if career.free_agent_ids.size() >= wanted:
			break
		var pid := str(raw_pid)
		if pid == "" or career.free_agent_ids.has(pid):
			continue
		if youth_ids.has(pid) or youth_ids.has(raw_pid):
			continue
		var p = world.players.get(raw_pid)
		if p == null or str(p.club_id) != "":
			continue
		if _is_in_any_club_roster(world, pid):
			continue
		career.free_agent_ids.append(pid)
		added.append(pid)
	while career.free_agent_ids.size() < wanted and career.free_agent_ids.size() < MAX_POOL:
		if rng == null:
			break
		var p = _generate(world, rng, career)
		if p == null:
			break
		var pid := str(p.id)
		if pid == "" or world.players.has(pid) or career.free_agent_ids.has(pid):
			continue
		world.players[pid] = p
		career.free_agent_ids.append(pid)
		added.append(pid)
	return added


static func _generate(world, rng, career = null) -> PlayerData:
	## Creates an unattached adult player. Attributes are synthetic (like the
	## academy), so the shipped real-world database is never modified.
	if world == null or rng == null:
		return null
	var p = PlayerData.new()
	var pid := ""
	if world.has_method("next_player_id"):
		# Ensure uniqueness even with malformed/corrupt id counters.
		for _i in range(8):
			pid = str(world.next_player_id()).strip_edges()
			if pid != "" and (typeof(world.players) != TYPE_DICTIONARY or not world.players.has(pid)):
				if career == null or typeof(career.free_agent_ids) != TYPE_ARRAY or not career.free_agent_ids.has(pid):
					break
			pid = ""
	if pid == "":
		for _j in range(16):
			var cand := "FA_%d_%d" % [int(world.season) if "season" in world else 0, rng.range_i(100000, 999999)]
			if typeof(world.players) != TYPE_DICTIONARY or not world.players.has(cand):
				pid = cand
				break
	if pid == "":
		pid = "FA_%d" % rng.range_i(100000, 999999)
	p.id = pid
	p.first_name = FIRST_NAMES[rng.range_i(0, FIRST_NAMES.size() - 1)]
	p.last_name = LAST_NAMES[rng.range_i(0, LAST_NAMES.size() - 1)]
	if typeof(world.countries) != TYPE_ARRAY or world.countries.is_empty():
		p.country = "Türkiye"
	else:
		var entry = world.countries[rng.range_i(0, world.countries.size() - 1)]
		if typeof(entry) == TYPE_DICTIONARY:
			p.country = str(entry.get("name", entry.get("code", "Türkiye")))
		else:
			p.country = str(entry).strip_edges() if str(entry).strip_edges() != "" else "Türkiye"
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
	# Keep older free agents slightly less "upside-y" on average.
	if int(p.age) >= 30:
		target -= rng.range_f(0.0, 4.0)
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
	var upside_cap: int = 88
	if int(p.age) >= 31:
		upside_cap = maxi(int(p.overall), 80)
	var upside: int = int(rng.range_i(0, 12))
	if int(p.age) >= 29:
		upside = int(rng.range_i(0, 6))
	p.potential = clampi(p.overall + upside, p.overall, upside_cap)
	p.recompute_value()
	# Free agents are unattached; contract starts when they are signed.
	p.contract_years = 0
	p.morale = rng.range_i(45, 72)
	p.form = rng.range_i(40, 68)
	p.fitness = clampi(rng.range_i(85, 100), 1, 100)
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
	_clean(world, career)
	if typeof(world.clubs) != TYPE_DICTIONARY:
		return released
	var club_ids: Array = world.clubs.keys()
	club_ids.sort_custom(func(a, b): return str(a) < str(b))
	for raw_cid in club_ids:
		var cid := str(raw_cid)
		var club = world.clubs.get(raw_cid)
		if club == null or typeof(club.player_ids) != TYPE_ARRAY:
			continue
		var avg: float = _club_avg_overall(world, club)
		var changed := false
		# Copy+sort for deterministic release/renew decisions under caps.
		var roster: Array = club.player_ids.duplicate()
		roster.sort_custom(func(a, b): return str(a) < str(b))
		for raw_pid in roster:
			var pid := str(raw_pid)
			var p = null
			if typeof(world.players) == TYPE_DICTIONARY:
				p = world.players.get(raw_pid)
				if p == null and pid != str(raw_pid):
					p = world.players.get(pid)
			if p == null:
				# Roster references a missing player; drop the stale id.
				if club.player_ids.has(raw_pid):
					club.player_ids.erase(raw_pid)
					changed = true
				elif pid != str(raw_pid) and club.player_ids.has(pid):
					club.player_ids.erase(pid)
					changed = true
				continue
			if int(p.contract_years) > 0:
				continue
			# Keep squad legal / avoid draining clubs when pool or release cap is full.
			if released.size() >= EXPIRY_CAP or career.free_agent_ids.size() >= MAX_POOL:
				p.contract_years = 1
				continue
			if cid == str(career.club_id) or club.player_ids.size() <= Transfers.MIN_SQUAD + 1:
				p.contract_years = 1
				continue
			# Realism: young or above-average players are more likely to be renewed.
			if int(p.age) <= 27 or int(p.overall) >= int(avg + 3.0):
				p.contract_years = 1
				continue
			# Extra safety: never release the last viable players or invalid ids.
			if pid == "":
				p.contract_years = 1
				continue
			if not club.player_ids.has(raw_pid) and not club.player_ids.has(pid):
				continue
			if club.player_ids.has(raw_pid):
				club.player_ids.erase(raw_pid)
			else:
				club.player_ids.erase(pid)
			p.club_id = ""
			p.squad_number = 0
			p.contract_years = 0
			# Free agents should not remain on the transfer market list.
			p.transfer_listed = false
			p.transfer_listed_price = 0
			p.morale = clampi(int(p.morale) - 4, 1, 100)
			if not career.free_agent_ids.has(pid):
				career.free_agent_ids.append(pid)
			released.append(pid)
			changed = true
		if changed and world.has_method("invalidate_strength"):
			world.invalidate_strength(cid)
	return released


static func can_sign(world, career, player_id: String) -> Dictionary:
	## Free agents need no transfer window: wage and squad rules only.
	var pid := str(player_id).strip_edges()
	var base := {"ok": false, "reason": "", "wage": 0, "fee": 0, "player_id": pid}
	if world == null or career == null:
		base["reason"] = "No career loaded."
		return base
	if pid == "":
		base["reason"] = "Player not found."
		return base
	_clean(world, career)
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
	if _is_in_any_club_roster(world, pid):
		base["reason"] = "Player is already in a club squad."
		return base
	if typeof(club.player_ids) != TYPE_ARRAY:
		base["reason"] = "Club squad data is invalid."
		return base
	if club.player_ids.has(pid):
		base["reason"] = "Player is already in your squad."
		return base
	if club.player_ids.size() >= Transfers.MAX_SQUAD:
		base["reason"] = "Squad limit reached (%d players)." % Transfers.MAX_SQUAD
		return base
	var wage := maxi(0, int(p.wage))
	base["wage"] = wage
	var bill: int = int(Transfers.wage_bill(world, club))
	var wage_budget := int(club.wage_budget) if club.wage_budget != null else 0
	if bill + wage > wage_budget:
		base["reason"] = "Wage budget exceeded (need %s/wk)." % Transfers._short_money(maxi(0, bill + wage - wage_budget))
		return base
	base["ok"] = true
	base["player_name"] = p.full_name() if p.has_method("full_name") else str(p.id)
	return base


static func sign(world, career, player_id: String) -> Dictionary:
	## Signs a free agent for the user's club: wage only, no transfer fee.
	var pid := str(player_id).strip_edges()
	var check: Dictionary = can_sign(world, career, pid)
	if not check["ok"]:
		return check
	var club = career.current_club() if career != null and career.has_method("current_club") else null
	if club == null or world == null or typeof(world.players) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "No active club.", "player_id": pid, "wage": int(check.get("wage", 0)), "fee": 0}
	var p = world.players.get(pid)
	if p == null:
		return {"ok": false, "reason": "Player not found.", "player_id": pid, "wage": int(check.get("wage", 0)), "fee": 0}
	if typeof(club.player_ids) != TYPE_ARRAY:
		return {"ok": false, "reason": "Club squad data is invalid.", "player_id": pid, "wage": int(check.get("wage", 0)), "fee": 0}
	_ensure_ids(career)
	career.free_agent_ids.erase(pid)
	# Defensive cleanup for legacy duplicate/non-normalized entries.
	career.free_agent_ids.erase(player_id)
	if not club.player_ids.has(pid):
		club.player_ids.append(pid)
	p.club_id = str(club.id)
	p.squad_number = Transfers._free_number(world, club)
	p.contract_years = 2 if int(p.age) >= 32 else 3
	# A signed free agent should not carry stale transfer listing state.
	p.transfer_listed = false
	p.transfer_listed_price = 0
	p.morale = clampi(int(p.morale) + 10, 1, 100)
	p.fitness = clampi(int(p.fitness), 1, 100)
	if world.has_method("invalidate_strength"):
		world.invalidate_strength(str(club.id))
	return {"ok": true, "player": p, "wage": maxi(0, int(p.wage)), "fee": 0, "reason": "", "player_id": pid, "player_name": p.full_name() if p.has_method("full_name") else str(p.id)}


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
	if club_ids.is_empty():
		return lines
	var deals := 0
	var attempts := 0
	var max_attempts := maxi(1, int(max_deals)) * 24
	while deals < int(max_deals) and attempts < max_attempts and not career.free_agent_ids.is_empty():
		attempts += 1
		var raw_cid = club_ids[rng.range_i(0, club_ids.size() - 1)]
		var club = world.clubs.get(raw_cid)
		if club == null or typeof(club.player_ids) != TYPE_ARRAY:
			continue
		var cid := str(club.id)
		if cid == "" or cid == str(user_club_id):
			continue
		# Soft squad cap for AI; leave room for normal transfer flow.
		if club.player_ids.size() >= Transfers.MAX_AI_SQUAD:
			continue
		if club.player_ids.size() >= Transfers.MAX_SQUAD:
			continue
		# Small realism guard: clubs with no apparent wage budget shouldn't sign.
		var wage_budget := int(club.wage_budget) if club.wage_budget != null else 0
		if wage_budget <= 0:
			continue
		var bill: int = int(Transfers.wage_bill(world, club))
		if bill >= wage_budget:
			continue
		var best = null
		var best_score := -999999.0
		for raw_pid in career.free_agent_ids:
			var fpid := str(raw_pid).strip_edges()
			if fpid == "":
				continue
			var fp = world.players.get(fpid) if typeof(world.players) == TYPE_DICTIONARY else null
			if fp == null or str(fp.club_id) != "":
				continue
			if _is_in_any_club_roster(world, fpid):
				continue
			var wage := maxi(0, int(fp.wage))
			if bill + wage > wage_budget:
				continue
			# Realism: free agents usually sign where they are not wildly out of level.
			var rep := int(club.reputation) if club.reputation != null else 50
			if int(fp.overall) < rep - 30:
				continue
			# Lightweight fit score: quality + need + affordability.
			var need_bonus := 0.0
			if club.player_ids.size() < Transfers.MIN_SQUAD + 2:
				need_bonus += 8.0
			elif club.player_ids.size() < 20:
				need_bonus += 3.0
			var age_penalty := 0.0
			if int(fp.age) >= 32:
				age_penalty = float(int(fp.age) - 31) * 1.5
			var wage_pressure := float(wage) / maxf(1.0, float(wage_budget - bill))
			var score := float(fp.overall) + need_bonus - age_penalty - (wage_pressure * 10.0)
			if best == null or score > best_score:
				best = fp
				best_score = score
		if best == null:
			continue
		var best_pid := str(best.id)
		if best_pid == "" or club.player_ids.has(best_pid):
			# Stale/invalid candidate; drop from pool and keep searching.
			if best_pid != "":
				career.free_agent_ids.erase(best_pid)
			continue
		career.free_agent_ids.erase(best_pid)
		career.free_agent_ids.erase(best.id)
		club.player_ids.append(best_pid)
		best.club_id = cid
		best.squad_number = Transfers._free_number(world, club)
		best.contract_years = 1 if int(best.age) >= 33 else rng.range_i(2, 3)
		# A signed free agent should not carry stale transfer listing state.
		best.transfer_listed = false
		best.transfer_listed_price = 0
		best.morale = clampi(int(best.morale) + 8, 1, 100)
		if world.has_method("invalidate_strength"):
			world.invalidate_strength(cid)
		deals += 1
		if int(club.reputation) >= 75 or int(best.overall) >= 72:
			var club_name: String = str(club.name) if club.name != null else cid
			var player_name: String = str(best.full_name()) if best.has_method("full_name") else str(best_pid)
			lines.append("Free agent: %s signs for %s." % [player_name, club_name])
	# Final cleanup in case stale ids were encountered.
	_clean(world, career)
	return lines
