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
	return clampi(50 + int(round((float(p.morale) - 65.0) * 0.35 + (float(p.form) - 60.0) * 0.35)), 30, 82)


static func initial_leadership(p) -> int:
	return clampi(int(round(p.attr("leadership"))), 1, 99)


static func ensure(p) -> void:
	## Lazily initialises realism fields for old saves / players created
	## before the fields existed.
	if p == null:
		return
	if int(p.leadership) == 50:
		var l: int = initial_leadership(p)
		if absi(l - 50) >= 4:
			p.leadership = l
	if int(p.confidence) < CONF_MIN or int(p.confidence) > CONF_MAX:
		p.confidence = clampi(int(p.confidence), CONF_MIN, CONF_MAX) if int(p.confidence) > 0 else initial_confidence(p)


static func confidence_factor(p) -> float:
	## Execution multiplier from confidence: 1.0 at 50, 0.94 at 20, 1.06 at 90.
	if p == null:
		return 1.0
	return clampf(0.94 + float(clampi(int(p.confidence), 0, 100)) * 0.0012, 0.94, 1.06)


static func captain(world, club):
	## The dressing-room leader: highest leadership, then overall, then age.
	if world == null or club == null:
		return null
	var best = null
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p == null:
			continue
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
	if world == null or club == null:
		return 50.0
	var vals: Array = []
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p != null:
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
	var p = world.players.get(pid1) if world != null else null
	if p == null:
		return REL_NEUTRAL
	return clampi(int(p.relationships.get(pid2, REL_NEUTRAL)), -100, 100)


static func set_relationship(world, pid1: String, pid2: String, value: int) -> void:
	if pid1 == pid2:
		return
	var v: int = clampi(value, REL_MIN, REL_MAX)
	var p1 = world.players.get(pid1)
	var p2 = world.players.get(pid2)
	if p1 != null:
		if v == REL_NEUTRAL:
			p1.relationships.erase(pid2)
		else:
			p1.relationships[pid2] = v
	if p2 != null:
		if v == REL_NEUTRAL:
			p2.relationships.erase(pid1)
		else:
			p2.relationships[pid1] = v


static func adjust_relationship(world, pid1: String, pid2: String, delta: int) -> void:
	var cur: int = relationship(world, pid1, pid2)
	set_relationship(world, pid1, pid2, cur + delta)


static func squad_chemistry(world, club) -> float:
	## Average stored relationship inside the squad (neutral 50 when unknown).
	if world == null or club == null:
		return 50.0
	var total := 0.0
	var count := 0
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p == null:
			continue
		for other in p.relationships.keys():
			if club.player_ids.has(other) and str(other) > pid:
				total += float(clampi(int(p.relationships[other]), -100, 100))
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
	var ratings_raw = res.get("player_ratings", [])
	var ratings: Array = ratings_raw if ratings_raw is Array else []
	for entry in ratings:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var pid: String = str(entry.get("id", ""))
		var p = world.players.get(pid)
		if p == null:
			continue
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
		for pid in club_of.keys():
			if str(team_of.get(pid, "")) == team:
				team_pids.append(pid)
		if team_pids.size() < 2:
			continue
		var won: bool = (team == "home" and hg > ag) or (team == "away" and ag > hg)
		var lost: bool = (team == "home" and hg < ag) or (team == "away" and ag < hg)
		var drift: int = 0
		if won:
			drift = 2
		elif lost:
			drift = -1
		for i in range(team_pids.size()):
			for j in range(i + 1, team_pids.size()):
				var a: String = str(team_pids[i])
				var b: String = str(team_pids[j])
				var pa = world.players.get(a)
				var pb = world.players.get(b)
				if pa == null or pb == null:
					continue
				var cur: int = relationship(world, a, b)
				var nxt: int = cur
				if drift != 0:
					nxt += drift
				# Long-term teammates bond a little each week; bad-tempered losses
				# can sour relations, while repeated wins build trust.
				if cur == REL_NEUTRAL and won:
					nxt = REL_NEUTRAL + 1
				elif cur < REL_NEUTRAL and (won or not lost):
					nxt += 1
				elif cur > REL_NEUTRAL and won:
					nxt = mini(nxt + 1, REL_MAX)
				if lost and int(pa.attr("temperament")) < 40 and int(pb.attr("temperament")) < 40 and cur <= REL_NEUTRAL:
					nxt -= 2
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
	if club == null:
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
