extends RefCounted
## AI manager: formation/tactics selection, in-match adaptation, AI-to-AI
## transfer market activity, squad repair (youth intake) and weekly updates.
## All functions are deterministic when given a seeded Rng.

const Rng = preload("res://scripts/core/rng.gd")
const PlayerData = preload("res://scripts/data/player.gd")
const Transfers = preload("res://scripts/core/transfers.gd")
const Instructions = preload("res://scripts/core/instructions.gd")

const NEUTRAL := {"atk": 1.0, "def": 1.0, "chance": 1.0}

const FORMATION_NEEDS := {
	"4-3-3": {"DF": 4, "DM": 1, "MF": 2, "WIDE": 2, "FW": 1},
	"4-4-2": {"DF": 4, "DM": 0, "MF": 2, "WIDE": 2, "FW": 2},
	"4-2-3-1": {"DF": 4, "DM": 2, "MF": 1, "WIDE": 2, "FW": 1},
	"3-5-2": {"DF": 3, "DM": 1, "MF": 2, "WIDE": 2, "FW": 2},
}


static func _clamp_tac(v: int) -> int:
	return clampi(v, 1, 5)


static func choose_formation(world, club) -> String:
	## Picks the formation that gets the most quality on the pitch.
	## Keeps the current shape when alternatives are only marginally better,
	## so AI clubs show tactical identity instead of flipping every week.
	var best_f := "4-3-3"
	var best_score := -1.0
	var current_f: String = str(club.formation) if club.FORMATION_SLOTS.has(str(club.formation)) else "4-3-3"
	var current_score := -1.0
	for f in ["4-3-3", "4-4-2", "4-2-3-1", "3-5-2"]:
		var slots: Array = club.FORMATION_SLOTS[f]
		var used := {}
		var score := 0.0
		for slot in slots:
			var best_p = null
			var best_v := -1.0
			for pid in club.player_ids:
				if used.has(pid):
					continue
				var p = world.players.get(pid)
				if p == null or p.injury_days > 0:
					continue
				var fit: float = p.fit_for(slot)
				if slot == "GK" and p.position != "GK":
					fit *= 0.5
				var v: float = float(p.overall) * fit
				if v > best_v:
					best_v = v
					best_p = pid
			if best_p != null:
				used[best_p] = true
				score += best_v
		if f == current_f:
			current_score = score
		if score > best_score:
			best_score = score
			best_f = f
	# Small inertia: only switch when the new shape is clearly a better fit.
	if current_score >= 0.0 and best_f != current_f and best_score <= current_score * 1.03:
		return current_f
	return best_f


static func choose_tactics(world, club, opponent = null, is_home: bool = false) -> Dictionary:
	## Pre-match instructions from reputation gap, squad profile and a stable
	## per-club personality seed.
	var opp_rep: float = float(opponent.reputation) if opponent != null else _league_avg_rep(world, club.league_id)
	var diff: float = float(club.reputation) - opp_rep + (2.0 if is_home else 0.0)
	var seed_hash: int = absi(hash(club.id + "|" + str(world.season)))
	var jitter: int = (seed_hash % 3) - 1  # -1, 0, +1
	var style_bias: int = seed_hash % 5 # stable club personality (0..4)

	# Squad profile: athletic/technical teams can sustain a higher press/tempo.
	var athletic := 0.0
	var technical := 0.0
	var n := 0
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p == null or str(p.position) == "GK":
			continue
		athletic += float(p.attr("stamina")) * 0.5 + float(p.attr("work_rate")) * 0.3 + float(p.attr("natural_fitness")) * 0.2
		technical += float(p.attr("passing")) * 0.4 + float(p.attr("first_touch")) * 0.3 + float(p.attr("composure")) * 0.3
		n += 1
	var ath_avg: float = athletic / maxf(1.0, float(n))
	var tech_avg: float = technical / maxf(1.0, float(n))

	var mentality := 3
	if diff >= 10.0:
		mentality = 5 if diff >= 18.0 else 4
	elif diff >= 4.0:
		mentality = 4
	elif diff <= -14.0:
		mentality = 1
	elif diff <= -5.0:
		mentality = 2

	var pressing := 3
	if diff >= 6.0:
		pressing = 4
	elif diff <= -12.0:
		pressing = 2
	if ath_avg >= 62.0 and pressing < 5:
		pressing += 1
	elif ath_avg <= 45.0 and pressing > 1:
		pressing -= 1
	if jitter > 0 and pressing < 5 and diff > -8.0:
		pressing += 1
	elif jitter < 0 and pressing > 1 and diff < 8.0:
		pressing -= 1

	var tempo := 3
	if diff >= 8.0:
		tempo = 4
	elif diff <= -10.0:
		tempo = 2
	if ath_avg >= 64.0 and tempo < 5 and mentality >= 3:
		tempo += 1
	elif ath_avg <= 44.0 and tempo > 1:
		tempo -= 1
	if style_bias == 0 and tempo > 1:
		tempo -= 1
	elif style_bias == 4 and tempo < 5:
		tempo += 1

	var passing_risk := 3
	if diff >= 12.0:
		passing_risk = 4
	elif diff <= -12.0:
		passing_risk = 2
	if tech_avg >= 62.0 and passing_risk < 5 and mentality >= 3:
		passing_risk += 1
	elif tech_avg <= 45.0 and passing_risk > 1:
		passing_risk -= 1
	if style_bias == 1 and passing_risk < 5:
		passing_risk += 1
	elif style_bias == 2 and passing_risk > 1:
		passing_risk -= 1

	var width := 3
	match club.formation:
		"4-4-2", "4-3-3":
			width = 4
		"3-5-2":
			width = 2
		_:
			width = 3
	if jitter < 0 and width < 5:
		width += 1
	elif jitter > 0 and width > 1 and club.formation == "3-5-2":
		width -= 1

	return {
		"mentality": _clamp_tac(mentality),
		"pressing": _clamp_tac(pressing),
		"tempo": _clamp_tac(tempo),
		"width": _clamp_tac(width),
		"passing_risk": _clamp_tac(passing_risk),
	}


static func _league_avg_rep(world, league_id: String) -> float:
	var key := "avgrep:" + league_id
	if world.strength_cache.has(key):
		return float(world.strength_cache[key])
	var l = world.leagues.get(league_id)
	if l == null or l.club_ids.is_empty():
		return 60.0
	var total := 0.0
	var n := 0
	for cid in l.club_ids:
		var c = world.clubs.get(cid)
		if c != null:
			total += float(c.reputation)
			n += 1
	var avg: float = total / maxf(1.0, float(n))
	world.strength_cache[key] = avg
	return avg


static func _instruction_for(slot: String, p, tactics: Dictionary) -> String:
	## One player's duty from his slot, the manager's team instructions and his
	## own profile. Every branch returns a catalogue instruction, so the AI's
	## choices flow through the same bounded factors as the user's.
	var mentality: int = clampi(int(tactics.get("mentality", 3)), 1, 5)
	var pressing: int = clampi(int(tactics.get("pressing", 3)), 1, 5)
	var tempo: int = clampi(int(tactics.get("tempo", 3)), 1, 5)
	var width: int = clampi(int(tactics.get("width", 3)), 1, 5)
	var risk: int = clampi(int(tactics.get("passing_risk", 3)), 1, 5)
	var fit_slot: String = slot
	if fit_slot == "":
		fit_slot = str(p.position)
	match fit_slot:
		"GK":
			# Keepers asked to play out from the back look for the short pass;
			# direct sides keep the balanced clearance.
			if mentality >= 3 and tempo >= 4 and risk >= 3:
				return "pass"
			return Instructions.DEFAULT
		"DC":
			if mentality <= 2:
				return "defend"
			if pressing >= 4:
				return "tight" if int(p.attr("anticipation")) >= 55 else "defend"
			if tempo <= 2 and risk <= 2:
				return "zonal"
			return Instructions.DEFAULT
		"DL", "DR":
			if mentality <= 2:
				return "defend"
			if width >= 4 or tempo >= 4:
				return "wide"
			if width <= 2:
				return "inside"
			if mentality >= 4:
				return "attack"
			return Instructions.DEFAULT
		"DM":
			if mentality <= 2:
				return "hold"
			if pressing >= 4:
				return "press"
			if mentality >= 4:
				return "hold"
			return Instructions.DEFAULT
		"MC":
			if mentality <= 2:
				return "hold"
			if pressing >= 4:
				return "press"
			if tempo <= 2 and risk <= 2:
				return "pass"
			if mentality >= 4 and tempo >= 4:
				return "attack"
			return Instructions.DEFAULT
		"ML", "MR":
			if mentality <= 2:
				return "defend"
			if width >= 4:
				return "wide"
			if width <= 2:
				return "inside"
			return "attack" if mentality >= 4 else Instructions.DEFAULT
		"AMC":
			if mentality >= 4 and tempo >= 4:
				return "shoot"
			if pressing >= 4:
				return "press"
			if tempo <= 2:
				return "pass"
			return "attack" if mentality >= 4 else Instructions.DEFAULT
		"AML", "AMR":
			if width >= 4:
				return "wide"
			if width <= 2:
				return "inside"
			if mentality >= 4 or tempo >= 4:
				return "shoot"
			return "attack" if mentality == 3 and pressing >= 4 else Instructions.DEFAULT
		"ST", "FW":
			if mentality <= 2:
				return "defend"
			if pressing >= 4 and mentality <= 3:
				return "press"
			if mentality >= 4 or tempo >= 4:
				return "shoot"
			if tempo <= 2 and risk <= 2:
				return "hold"
			return "attack" if mentality >= 3 else Instructions.DEFAULT
		_:
			return Instructions.DEFAULT


static func instructions_for(world, lineup: Array, slots: Array, tactics: Dictionary) -> Dictionary:
	## Maps one XI to the formation's slots so a defender plays like a
	## defender and a winger like a winger. Reused for the pre-match plan and
	## for the half-time refresh when the AI changes shape or tactics.
	var out := {}
	for i in range(mini(lineup.size(), slots.size())):
		var pid: String = str(lineup[i])
		var p = world.players.get(pid)
		if p == null:
			continue
		var iid: String = _instruction_for(str(slots[i]), p, tactics)
		if iid != Instructions.DEFAULT:
			out[pid] = iid
	return out


static func choose_instructions(world, club, opponent = null, is_home: bool = false) -> Dictionary:
	## The AI manager's individual instruction plan. The starting XI is mapped
	## to the formation's slots; the rest of the available squad gets a
	## sensible duty by position so substitutes carry their own instruction.
	## Deterministic.
	var out := {}
	if club == null:
		return out
	var slots: Array = club.slot_list()
	var xi: Array = club.best_xi(world.players)
	var on_pitch := {}
	var tac: Dictionary = club.tactics
	for i in range(mini(xi.size(), slots.size())):
		var pid: String = str(xi[i])
		on_pitch[pid] = true
		var p = world.players.get(pid)
		if p == null:
			continue
		var iid: String = _instruction_for(str(slots[i]), p, tac)
		if iid != Instructions.DEFAULT:
			out[pid] = iid
	for pid in club.player_ids:
		if on_pitch.has(pid):
			continue
		var pb = world.players.get(pid)
		if pb == null or int(pb.injury_days) > 0:
			continue
		var iid_b: String = _instruction_for(str(pb.position), pb, tac)
		if iid_b != Instructions.DEFAULT:
			out[pid] = iid_b
	return out


static func prepare_club(world, club, opponent = null, is_home: bool = false) -> Dictionary:
	## AI manager sets formation, team instructions and individual duties before
	## a match. Returns the individual instruction plan for the match plan.
	club.formation = choose_formation(world, club)
	club.tactics = choose_tactics(world, club, opponent, is_home)
	return choose_instructions(world, club, opponent, is_home)


static func manager_quality(club) -> float:
	return clampf(0.62 + float(club.reputation) / 260.0, 0.65, 1.0)


static func adaptation_multipliers(score_diff: int, minute: int, quality: float) -> Dictionary:
	## In-match intelligence: trailing AI sides push forward late, leading AI
	## sides protect the result. quality scales how strongly they react.
	var atk := 1.0
	var dfn := 1.0
	var chance := 1.0
	if minute >= 55 and score_diff < 0:
		var urgency: float = clampf(float(minute - 50) / 40.0 + 0.35, 0.0, 1.15) * quality
		atk += 0.14 * urgency
		dfn -= 0.05 * urgency
		chance += 0.10 * urgency
	elif minute >= 65 and score_diff > 0:
		var protect: float = clampf(float(minute - 60) / 30.0, 0.0, 1.0) * quality
		dfn += 0.12 * protect
		atk -= 0.03 * protect
		chance -= 0.08 * protect
	return {"atk": atk, "def": dfn, "chance": chance}


static func weekly_tactics(world, rng, user_club_id: String = "") -> void:
	## Refresh AI formations/tactics for every league (cheap heuristic).
	for lid in world.league_order:
		var l = world.leagues[lid]
		for cid in l.club_ids:
			if cid == user_club_id:
				continue
			var c = world.clubs.get(cid)
			if c == null:
				continue
			c.formation = choose_formation(world, c)
			c.tactics = choose_tactics(world, c, null, false)


static func adapt_tactics_in_match(tactics: Dictionary, score_diff: int, minute: int,
		man_diff: int, squad_fit: float, quality: float, is_home: bool, club_rep: float) -> Dictionary:
	## The AI manager adjusts team instructions live during the match based on
	## the score, time remaining, man advantage/disadvantage and squad fatigue.
	## Returns a NEW tactics dict (the base is never mutated). Quality scales
	## how strongly a good manager reacts; weak managers change little.
	var out: Dictionary = tactics.duplicate()
	var m: int = clampi(int(out.get("mentality", 3)), 1, 5)
	var pr: int = clampi(int(out.get("pressing", 3)), 1, 5)
	var te: int = clampi(int(out.get("tempo", 3)), 1, 5)
	var ri: int = clampi(int(out.get("passing_risk", 3)), 1, 5)
	var wi: int = clampi(int(out.get("width", 3)), 1, 5)
	var q: float = clampf(quality, 0.5, 1.0)

	# --- Trailing: push forward ---
	if score_diff <= -2 and minute >= 55:
		var ur: float = clampf(float(minute - 50) / 40.0, 0.0, 1.0) * q
		m = clampi(m + int(round(1.5 * ur)), 1, 5)
		te = clampi(te + int(round(1.0 * ur)), 1, 5)
		pr = clampi(pr + int(round(0.5 * ur)), 1, 5)
		ri = clampi(ri + int(round(0.5 * ur)), 1, 5)
	elif score_diff == -1 and minute >= 60:
		var ur: float = clampf(float(minute - 55) / 35.0, 0.0, 1.0) * q
		m = clampi(m + int(round(1.0 * ur)), 1, 5)
		te = clampi(te + int(round(0.5 * ur)), 1, 5)

	# --- Leading: protect the result ---
	elif score_diff >= 2 and minute >= 65:
		var prt: float = clampf(float(minute - 60) / 30.0, 0.0, 1.0) * q
		m = clampi(m - int(round(1.2 * prt)), 1, 5)
		pr = clampi(pr - int(round(0.8 * prt)), 1, 5)
		te = clampi(te - int(round(0.5 * prt)), 1, 5)
		ri = clampi(ri - int(round(0.5 * prt)), 1, 5)
	elif score_diff == 1 and minute >= 75:
		var prt: float = clampf(float(minute - 70) / 20.0, 0.0, 1.0) * q
		m = clampi(m - int(round(0.8 * prt)), 1, 5)
		pr = clampi(pr - int(round(0.5 * prt)), 1, 5)

	# --- Man down: sit deeper, press less ---
	if man_diff < 0:
		m = clampi(m - 1, 1, 5)
		pr = clampi(pr - 1, 1, 5)
		te = clampi(te - 1, 1, 5)

	# --- Squad exhausted: keep it simple ---
	if squad_fit < 0.55:
		pr = clampi(pr - 1, 1, 5)
		te = clampi(te - 1, 1, 5)
		ri = clampi(ri - 1, 1, 5)

	# --- Underdog away: narrow and compact ---
	if not is_home and score_diff == 0 and minute < 60 and club_rep < 60.0:
		wi = clampi(wi - 1, 1, 5)
		pr = clampi(pr - 1, 1, 5)

	out["mentality"] = m
	out["pressing"] = pr
	out["tempo"] = te
	out["passing_risk"] = ri
	out["width"] = wi
	return out


static func _club_rep(world, club_id: String) -> float:
	var c = world.clubs.get(club_id)
	return float(c.reputation) if c != null else 60.0


# ------------------------------------------------------------------ AI transfer market

static func _group_of(pos: String) -> String:
	if pos == "GK":
		return "GK"
	if pos in ["DC", "DL", "DR"]:
		return "DEF"
	if pos in ["DM", "MC", "ML", "MR"]:
		return "MID"
	return "ATT"


static func _group_needs(world, club) -> Array:
	## Position groups ranked from weakest to strongest (by count and quality).
	var counts := {"GK": 0, "DEF": 0, "MID": 0, "ATT": 0}
	var quality := {"GK": 0.0, "DEF": 0.0, "MID": 0.0, "ATT": 0.0}
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p == null:
			continue
		var g := _group_of(p.position)
		counts[g] += 1
		quality[g] += float(p.overall)
	for g in ["GK", "DEF", "MID", "ATT"]:
		if counts[g] > 0:
			quality[g] /= float(counts[g])
	# Ideal minimum counts: GK 2, DEF 6, MID 6, ATT 4
	var need := {}
	for g in ["GK", "DEF", "MID", "ATT"]:
		var ideal: int = {"GK": 2, "DEF": 6, "MID": 6, "ATT": 4}[g]
		need[g] = float(ideal - counts[g]) * 4.0 + (float(club.reputation) * 0.55 - quality[g]) * 0.6 + counts[g] * 0.15
	var groups: Array = ["GK", "DEF", "MID", "ATT"]
	groups.sort_custom(func(a, b): return float(need[a]) > float(need[b]))
	return groups


static func _ai_fee(world, player, seller) -> int:
	## Slightly simpler/faster asking price for AI-to-AI deals.
	var mult := 1.15
	if int(player.potential) - int(player.overall) >= 8:
		mult += 0.12
	if int(player.age) <= 23:
		mult += 0.10
	if seller != null and seller.reputation >= int(player.overall):
		mult += 0.15
	return int(float(player.value) * mult / 1000.0) * 1000


static func _pick_seller_player(world, buyer, group: String, max_fee: int, rng, user_club_id: String):
	## Samples clubs and returns {player, seller, fee} or {}.
	var club_ids: Array = world.clubs.keys()
	var best = null
	var best_fee := 0
	for _try in range(26):
		var sid: String = club_ids[rng.range_i(0, club_ids.size() - 1)]
		if sid == buyer.id or sid == user_club_id:
			continue
		var seller = world.clubs[sid]
		if seller.player_ids.size() <= 18:
			continue
		if _group_needs(world, seller).find(group) == 0 and seller.player_ids.size() < 24:
			continue
		var cands: Array = []
		for pid in seller.player_ids:
			var p = world.players[pid]
			if _group_of(p.position) != group:
				continue
			if p.age >= 34:
				continue
			var fee := _ai_fee(world, p, seller)
			if fee > max_fee or fee > seller.budget / 3 + 1_500_000 and fee > 12_000_000:
				continue
			cands.append([p, fee])
		if cands.is_empty():
			continue
		var pick: Array = cands[rng.range_i(0, cands.size() - 1)]
		# Prefer players close to the buyer's level but affordable.
		var target_ovr: float = float(buyer.reputation) * 0.82
		var best_local = pick
		var best_diff: float = absf(float(pick[0].overall) - target_ovr)
		for c in cands:
			var d: float = absf(float(c[0].overall) - target_ovr) + float(c[1]) / 120_000_000.0
			if d < best_diff:
				best_diff = d
				best_local = c
		best = {"player": best_local[0], "seller": seller, "fee": int(best_local[1])}
		best_fee = int(best_local[1])
		break
	if best == null:
		return {}
	return best


static func ai_transfer(world, buyer, seller, player, fee: int) -> bool:
	## Executes an AI-to-AI move with budget and squad-size checks.
	if buyer == null or seller == null or player == null:
		return false
	if buyer.id == seller.id or buyer.id == player.club_id:
		return false
	if buyer.player_ids.size() >= Transfers.MAX_AI_SQUAD:
		return false
	if seller.player_ids.size() <= Transfers.MIN_SQUAD + 1:
		return false
	if fee > buyer.budget or fee < 0:
		return false
	buyer.budget -= fee
	seller.budget += fee
	seller.player_ids.erase(player.id)
	player.club_id = buyer.id
	player.squad_number = Transfers._free_number(world, buyer)
	player.morale = mini(100, int(player.morale) + 6)
	player.contract_years = maxi(player.contract_years, 3)
	buyer.player_ids.append(player.id)
	world.invalidate_strength(buyer.id)
	world.invalidate_strength(seller.id)
	return true


static func run_transfer_window(world, rng, user_club_id: String, max_deals: int, season_tag: String = "") -> Array:
	## Simulates an AI transfer window (preseason or weekly). Returns news lines.
	var news: Array = []
	var deals := 0
	var attempts := 0
	var club_ids: Array = world.clubs.keys()
	var max_attempts: int = max_deals * 14 + 20
	while deals < max_deals and attempts < max_attempts:
		attempts += 1
		var buyer = world.clubs[club_ids[rng.range_i(0, club_ids.size() - 1)]]
		if buyer.id == user_club_id:
			continue
		if buyer.player_ids.size() >= 27:
			continue
		if buyer.budget < 1_500_000:
			continue
		var groups: Array = _group_needs(world, buyer)
		var group: String = groups[0]
		var max_fee: int = mini(buyer.budget, int(float(buyer.budget) * 0.45) + 1_000_000)
		var deal: Dictionary = _pick_seller_player(world, buyer, group, max_fee, rng, user_club_id)
		if deal.is_empty():
			continue
		var player = deal["player"]
		var seller = deal["seller"]
		var fee: int = int(deal["fee"])
		if not ai_transfer(world, buyer, seller, player, fee):
			continue
		deals += 1
		if fee >= 6_000_000 or buyer.reputation >= 78 or seller.reputation >= 78:
			news.append("Transfer: %s joins %s from %s for %s." % [player.full_name(), buyer.name, seller.name, Transfers._short_money(fee)])
	# AI bidding war: clubs compete for listed players and release-clause players.
	for pid in world.players.keys():
		var p = world.players[pid]
		if p == null or not p.transfer_listed and not Transfers.release_clause_active(p):
			continue
		var war_news: Array = ai_bidding_war(world, rng, p.id, user_club_id)
		news.append_array(war_news)
	return news


static func ensure_squad_valid(world, rng, user_club_id: String = "") -> Array:
	## Fills AI squads that are short (or missing a goalkeeper) with academy
	## players. Returns news lines for notable call-ups.
	var news: Array = []
	for cid in world.clubs.keys():
		if cid == user_club_id:
			continue
		var club = world.clubs[cid]
		var has_gk := false
		for pid in club.player_ids:
			var p = world.players.get(pid)
			if p != null and p.position == "GK":
				has_gk = true
				break
		if club.player_ids.size() >= Transfers.MIN_SQUAD + 1 and has_gk:
			continue
		if not has_gk:
			_add_academy_player(world, club, "GK", rng)
		while club.player_ids.size() < Transfers.MIN_SQUAD + 2:
			var pos: String = ["DC", "DL", "DR", "MC", "DM", "AML", "AMR", "ST"][rng.range_i(0, 7)]
			_add_academy_player(world, club, pos, rng)
		world.invalidate_strength(cid)
	return news


static func _add_academy_player(world, club, pos: String, rng) -> PlayerData:
	var p = PlayerData.new()
	p.id = world.next_player_id()
	var first_pool: Array = ["Luca", "Mateo", "Noah", "Elias", "Emre", "Can", "Liam", "Oscar", "Hugo", "Adam", "Leo", "Marco", "Ivan", "Diego", "Yusuf", "Kaan"]
	var last_pool: Array = ["Silva", "Costa", "Yılmaz", "Demir", "Rossi", "Müller", "García", "Martin", "Dubois", "Bakker", "Novak", "Horvat", "King", "Walker", "Cruz", "Sato"]
	p.first_name = first_pool[rng.range_i(0, first_pool.size() - 1)]
	p.last_name = last_pool[rng.range_i(0, last_pool.size() - 1)]
	p.country = club.country
	p.position = pos
	p.age = rng.range_i(17, 20)
	p.club_id = club.id
	p.foot = "Left" if rng.chance(0.22) else "Right"
	p.squad_number = Transfers._free_number(world, club)
	p.personality = {"ambition": rng.range_i(40, 85), "loyalty": rng.range_i(45, 85), "temperament": rng.range_i(35, 75), "professionalism": rng.range_i(40, 85)}
	var target: float = clampf(22.0 + 0.58 * float(club.reputation) - 9.0 + rng.range_f(-4.0, 4.0), 28.0, 80.0)
	p.attrs.resize(PlayerData.ATTR_KEYS.size())
	for i in range(PlayerData.ATTR_KEYS.size()):
		var key: String = PlayerData.ATTR_KEYS[i]
		var v: float = target + rng.range_f(-7.0, 7.0)
		if key in PlayerData.GK_KEYS and pos != "GK":
			v = target - 45.0 + rng.range_f(-6.0, 6.0)
		elif key in PlayerData.GK_KEYS:
			v = target - 4.0 + rng.range_f(-5.0, 5.0)
		p.attrs[i] = clampi(int(round(v)), 5, 99)
	p.overall = p.compute_overall()
	p.potential = clampi(p.overall + rng.range_i(10, 22), p.overall, 90)
	p.recompute_value()
	p.contract_years = 3
	p.morale = 75
	p.form = 60
	p.fitness = 100
	world.players[p.id] = p
	club.player_ids.append(p.id)
	return p


# ---------------------------------------------------------------- AI market competition

static func ai_bidding_war(world, rng, player_id: String, user_club_id: String = "") -> Array:
	## Multiple AI clubs compete for a player on the transfer list or with a
	## release clause. Returns news lines about the bidding war.
	var lines: Array = []
	var player = world.players.get(player_id)
	if player == null:
		return lines
	var club = world.clubs.get(player.club_id)
	if club == null:
		return lines
	if not player.transfer_listed and not Transfers.release_clause_active(player):
		return lines
	var asking: int = Transfers.asking_price(world, player)
	var interested: Array = []
	for cid in world.clubs.keys():
		if cid == player.club_id or cid == user_club_id:
			continue
		var c = world.clubs[cid]
		if c == null or int(c.player_ids.size()) >= Transfers.MAX_AI_SQUAD:
			continue
		if int(c.budget) < asking * 0.5:
			continue
		# Club interest based on squad need.
		var group = _group_of(player.position)
		var needs = _group_needs(world, c)
		var want: float = 1.0
		if needs.find(group) == 0:
			want = 2.0  # urgent need
		elif needs.find(group) == 1:
			want = 1.25
		# Random element: some clubs are more aggressive.
		var roll: float = rng.randf()
		if roll < 0.25 * want:
			interested.append(c)
	interested.sort_custom(func(a, b): return int(b.budget) > int(a.budget))
	if interested.size() < 2:
		return lines  # No war needs fewer than 2 bidders.
	# The highest-budget club wins at a price above asking.
	var winner = interested[0]
	var winning_fee: int = int(float(asking) * (1.0 + 0.10 * float(interested.size() - 1)))
	winning_fee = int(winning_fee / 1000.0) * 1000
	if int(winner.budget) < winning_fee:
		return lines
	# Execute the transfer.
	var result = ai_transfer(world, winner, club, player, winning_fee)
	if result:
		var agent_fee: int = Transfers.agent_fee_on_transfer(winning_fee, player)
		winner.budget -= agent_fee
		lines.append("%s won the bidding war for %s, paying %s to %s." % [winner.id, player.short_name(), Transfers._short_money(winning_fee), club.id])
		lines.append("%s beat %d other clubs in the auction." % [winner.id, interested.size() - 1])
	return lines
