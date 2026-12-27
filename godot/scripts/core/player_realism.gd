extends RefCounted
## Player realism: match confidence, dressing-room leadership and teammate
## relationships. All state lives on PlayerData so it saves with the world.
## Confidence (0-100) carries between matches and nudges execution in the
## match engine; leadership (0-100) is the squad's captaincy/mentoring score;
## relationships is a sparse map pid -> -100..100 toward teammates.

const CONF_MIN := 20
const CONF_MAX := 90
const REL_NEUTRAL := 50
const REL_MIN := -80
const REL_MAX := 90


static func initial_confidence(p) -> int:
	## New players start with confidence derived from morale and form.
	if p == null:
		return 50
	return clampi(50 + int(round((float(p.morale) - 65.0) * 0.35 + (float(p.form) - 60.0) * 0.35)), 30, 82)


static func initial_leadership(p) -> int:
	if p == null:
		return 50
	return clampi(int(round(p.attr("leadership"))), 1, 99)


static func _sanitize_relationships(p) -> void:
	## Removes invalid/self/neutral relationship entries and clamps values.
	if p == null:
		return
	var raw = p.relationships
	if typeof(raw) != TYPE_DICTIONARY:
		p.relationships = {}
		return
	var clean := {}
	for k in raw.keys():
		var pid := str(k)
		if pid.is_empty() or pid == str(p.id):
			continue
		var val = raw[k]
		if typeof(val) != TYPE_INT and typeof(val) != TYPE_FLOAT:
			# Best-effort coercion for legacy/dirty data.
			if typeof(val) == TYPE_STRING and not str(val).is_valid_int():
				continue
			val = int(val)
		var v: int = clampi(int(val), REL_MIN, REL_MAX)
		if v == REL_NEUTRAL:
			continue
		clean[pid] = v
	p.relationships = clean


static func ensure(p) -> void:
	## Lazily initialises realism fields for old saves / players created
	## before the fields existed. Safe to call repeatedly.
	if p == null:
		return
	var lead := int(p.leadership)
	var derived_lead := clampi(initial_leadership(p), 1, 99)
	var lead_legacy_default := (lead == 50)
	if lead < 1 or lead > 99:
		p.leadership = derived_lead
	elif lead_legacy_default and derived_lead != 50:
		# Old saves defaulted leadership to 50; adopt the attribute-derived value.
		p.leadership = derived_lead

	var conf := int(p.confidence)
	if conf <= 0:
		p.confidence = initial_confidence(p)
	elif conf < CONF_MIN or conf > CONF_MAX:
		p.confidence = clampi(conf, CONF_MIN, CONF_MAX)
	_sanitize_relationships(p)


static func confidence_factor(p) -> float:
	## Execution multiplier from confidence: 1.0 at 50, 0.94 at 20, 1.06 at 90.
	if p == null:
		return 1.0
	return clampf(0.94 + float(clampi(int(p.confidence), 0, 100)) * 0.0012, 0.94, 1.06)


static func captain(world, club):
	## The dressing-room leader: highest leadership, then overall, then age.
	if world == null or club == null or club.player_ids == null:
		return null
	var best = null
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p == null:
			continue
		ensure(p)
		if best == null:
			best = p
			continue
		if int(p.leadership) > int(best.leadership):
			best = p
		elif int(p.leadership) == int(best.leadership):
			if int(p.overall) > int(best.overall) or (int(p.overall) == int(best.overall) and int(p.age) > int(best.age)):
				best = p
	return best


static func team_leadership(world, club) -> float:
	## Average leadership of the three strongest leaders in the squad.
	if world == null or club == null or club.player_ids == null:
		return 50.0
	var vals: Array = []
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p != null:
			ensure(p)
			vals.append(int(p.leadership))
	vals.sort()
	vals.reverse()
	var n: int = mini(3, vals.size())
	if n == 0:
		return 50.0
	var total := 0.0
	for i in range(n):
		total += float(vals[i])
	return total / float(n)


# ---------------------------------------------------------------- Relationships

static func relationship(world, pid1: String, pid2: String) -> int:
	if world == null or pid1 == pid2:
		return REL_NEUTRAL
	var p = world.players.get(pid1)
	if p == null:
		# Fallback for one-sided legacy data.
		var p2 = world.players.get(pid2)
		if p2 == null or typeof(p2.relationships) != TYPE_DICTIONARY:
			return REL_NEUTRAL
		return clampi(int(p2.relationships.get(pid1, REL_NEUTRAL)), REL_MIN, REL_MAX)
	if typeof(p.relationships) == TYPE_DICTIONARY and p.relationships.has(pid2):
		return clampi(int(p.relationships.get(pid2, REL_NEUTRAL)), REL_MIN, REL_MAX)
	# Fallback for one-sided legacy data.
	var p2 = world.players.get(pid2)
	if p2 != null and typeof(p2.relationships) == TYPE_DICTIONARY and p2.relationships.has(pid1):
		return clampi(int(p2.relationships.get(pid1, REL_NEUTRAL)), REL_MIN, REL_MAX)
	return REL_NEUTRAL


static func set_relationship(world, pid1: String, pid2: String, value: int) -> void:
	if world == null or pid1.is_empty() or pid2.is_empty() or pid1 == pid2:
		return
	var v: int = clampi(value, REL_MIN, REL_MAX)
	var p1 = world.players.get(pid1)
	var p2 = world.players.get(pid2)
	if p1 != null:
		if typeof(p1.relationships) != TYPE_DICTIONARY:
			p1.relationships = {}
		if v == REL_NEUTRAL:
			p1.relationships.erase(pid2)
		else:
			p1.relationships[pid2] = v
	if p2 != null:
		if typeof(p2.relationships) != TYPE_DICTIONARY:
			p2.relationships = {}
		if v == REL_NEUTRAL:
			p2.relationships.erase(pid1)
		else:
			p2.relationships[pid1] = v


static func adjust_relationship(world, pid1: String, pid2: String, delta: int) -> void:
	var cur: int = relationship(world, pid1, pid2)
	set_relationship(world, pid1, pid2, cur + delta)


static func squad_chemistry(world, club) -> float:
		## Average only explicitly stored relationships (non-neutral). Missing
		## links don't dominate the chemistry so a few stored edges don't skew it.
		if world == null or club == null or club.player_ids == null:
			return 50.0
		var pids: Array = club.player_ids
		var total := 0.0
		var count := 0
		var seen_pair := {}
		for i in range(pids.size()):
			var pid: String = str(pids[i])
			if pid.is_empty() or world.players.get(pid) == null:
				continue
			for j in range(i + 1, pids.size()):
				var other: String = str(pids[j])
				if other.is_empty() or other == pid or world.players.get(other) == null:
					continue
				var key := pid + "|" + other if pid < other else other + "|" + pid
				if seen_pair.has(key):
					continue
				seen_pair[key] = true
				var rel: int = relationship(world, pid, other)
				# Only count explicitly stored relationships (non-neutral).
				var p_rel: Dictionary = world.players.get(pid).relationships if world.players.get(pid) != null else {}
				if typeof(p_rel) == TYPE_DICTIONARY and p_rel.has(other) and rel != 50:
					total += float(rel)
					count += 1
		if count == 0:
			return 50.0
		return total / float(count)


# ---------------------------------------------------------------- Match updates

static func post_match_update(world, res: Dictionary) -> void:
	## Applies confidence changes from match ratings and result, and updates
	## dressing-room relationships for the two squads. Deterministic.
	if world == null or res.is_empty():
		return
	var hg: int = int(res.get("home_goals", 0))
	var ag: int = int(res.get("away_goals", 0))
	var team_of := {}
	var club_of := {}
	var seen := {}
	var ratings_raw = res.get("player_ratings", [])
	var ratings: Array = ratings_raw if ratings_raw is Array else []
	for entry in ratings:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var pid: String = str(entry.get("id", ""))
		if pid.is_empty() or seen.has(pid):
			continue
		var p = world.players.get(pid)
		if p == null:
			continue
		seen[pid] = true
		ensure(p)
		var r: float = float(entry.get("rating", 6.0))
		var team: String = str(entry.get("team", ""))
		team_of[pid] = team
		club_of[pid] = str(p.club_id)
		var did_win: bool = (team == "home" and hg > ag) or (team == "away" and ag > hg)
		var did_lose: bool = (team == "home" and hg < ag) or (team == "away" and ag < hg)
		var delta: int = clampi(int(round((r - 6.5) * 3.0)), -12, 12)
		if did_win:
			delta += 2
		elif did_lose:
			delta -= 1
		# Strong leaders shake off bad days and stay level.
		if delta < 0 and int(p.leadership) >= 70:
			delta = int(round(float(delta) * 0.6))
		elif delta > 0 and int(p.leadership) >= 70:
			delta += 1
		# A big individual game (brace / MOTM) lifts confidence further.
		if int(entry.get("goals", 0)) >= 2:
			delta += 3
		elif int(entry.get("goals", 0)) == 1:
			delta += 1
		if str(res.get("motm", "")) == pid:
			delta += 3
		p.confidence = clampi(int(p.confidence) + delta, CONF_MIN, CONF_MAX)
	# Relationships among the players who shared the pitch for each club.
	for team in ["home", "away"]:
		var team_pids: Array = []
		var seen_team := {}
		for pid in club_of.keys():
			var spid := str(pid)
			if str(team_of.get(spid, "")) == team and not seen_team.has(spid):
				seen_team[spid] = true
				team_pids.append(spid)
		if team_pids.size() < 2:
			continue
		var won: bool = (team == "home" and hg > ag) or (team == "away" and ag > hg)
		var lost: bool = (team == "home" and hg < ag) or (team == "away" and ag < hg)
		for i in range(team_pids.size()):
			for j in range(i + 1, team_pids.size()):
				var a: String = str(team_pids[i])
				var b: String = str(team_pids[j])
				if a == b:
					continue
				var pa = world.players.get(a)
				var pb = world.players.get(b)
				if pa == null or pb == null:
					continue
				var cur: int = relationship(world, a, b)
				var nxt: int = cur
				if won:
					nxt += 2
					if cur < REL_NEUTRAL:
						nxt += 1  # repair strained relationships after a win
					elif cur > REL_NEUTRAL:
						nxt = mini(nxt + 1, REL_MAX)  # strengthen good bonds
					# neutral: base win drift only (+2), no extra swing
				elif lost:
					nxt -= 1
					# Bad-tempered losses can sour already fragile relations.
					if int(pa.attr("temperament")) < 40 and int(pb.attr("temperament")) < 40 and cur <= REL_NEUTRAL:
						nxt -= 2
				else:
					# Draw: no neutral/positive drift; slowly repair bad relationships.
					if cur < REL_NEUTRAL:
						nxt += 1
				nxt = clampi(nxt, REL_MIN, REL_MAX)
				if nxt != cur:
					set_relationship(world, a, b, nxt)


static func weekly(world, career, rng) -> Array:
	## Weekly dressing-room dynamics for the user's club: leadership
	## mentoring of youngsters, chemistry/morale drift and recovery.
	var lines: Array = []
	if world == null or career == null or rng == null:
		return lines
	var club = career.current_club()
	if club == null or club.player_ids == null:
		return lines
	# Confidence drifts gently toward the middle; leaders stabilise quicker.
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p == null:
			continue
		ensure(p)
		var target: int = 50 + (int(p.morale) - 60) / 4
		target = clampi(target, CONF_MIN, CONF_MAX)
		if int(p.confidence) < target:
			p.confidence = mini(target, int(p.confidence) + 2)
		elif int(p.confidence) > target:
			p.confidence = maxi(target, int(p.confidence) - 2)
	# Mentorship: each veteran leader takes a youngster under his wing.
	var leader = captain(world, club)
	if leader != null and int(leader.leadership) >= 55:
		var protege = null
		for pid in club.player_ids:
			if pid == leader.id:
				continue
			var y = world.players.get(pid)
			if y == null or int(y.age) > 22:
				continue
			if relationship(world, leader.id, str(pid)) < 55 or protege == null:
				protege = y
		if protege != null and rng.chance(0.35):
			adjust_relationship(world, leader.id, protege.id, 3)
			protege.confidence = clampi(int(protege.confidence) + 2, CONF_MIN, CONF_MAX)
			if rng.chance(0.25):
				lines.append("%s has taken %s under his wing in training." % [leader.short_name(), protege.short_name()])
	# Chemistry: a happy dressing room lifts morale; a toxic one drags it down.
	var chem: float = squad_chemistry(world, club)
	if chem < 38.0:
		for pid in club.player_ids:
			var p2 = world.players.get(pid)
			if p2 != null:
				p2.morale = maxi(0, int(p2.morale) - 1)
		if rng != null and rng.chance(0.3):
			lines.append("Dressing room tension is affecting morale (chemistry %.0f)." % chem)
	elif chem > 70.0 and rng.chance(0.2):
		for pid in club.player_ids:
			var p3 = world.players.get(pid)
			if p3 != null:
				p3.morale = mini(100, int(p3.morale) + 1)
	return lines
