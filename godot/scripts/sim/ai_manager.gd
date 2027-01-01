extends RefCounted
## AI manager: formation/tactics selection, in-match adaptation, AI-to-AI
## transfer market activity, squad repair (youth intake) and weekly updates.
## All functions are deterministic when given a seeded Rng.

const Rng = preload("res://scripts/core/rng.gd")
const PlayerData = preload("res://scripts/data/player.gd")
const Transfers = preload("res://scripts/core/transfers.gd")
const Instructions = preload("res://scripts/core/instructions.gd")

const NEUTRAL := {"atk": 1.0, "def": 1.0, "chance": 1.0}

## Manager personalities: stable per-club tactical identities that bias tactic
## selection. Each value is a delta applied (clamped to 1..5) to the base
## tactics after reputation/squad factors. Personality makes different clubs
## play recognizably different football rather than converging to the same
## statistically-optimal shape.
const MANAGER_PERSONALITIES := {
	"possession":    {"mentality": 0, "pressing": 0, "tempo": 0, "width": 1, "passing_risk": 1},
	"counterattack": {"mentality": 0, "pressing": -1, "tempo": 1, "width": 0, "passing_risk": -1},
	"high_press":    {"mentality": 0, "pressing": 2, "tempo": 1, "width": 0, "passing_risk": 0},
	"low_block":     {"mentality": -1, "pressing": -1, "tempo": -1, "width": -1, "passing_risk": -1},
	"direct":        {"mentality": 0, "pressing": 0, "tempo": 1, "width": 1, "passing_risk": 1},
	"wing_play":     {"mentality": 0, "pressing": 0, "tempo": 0, "width": 2, "passing_risk": 0},
	"narrow":        {"mentality": 0, "pressing": 0, "tempo": 0, "width": -1, "passing_risk": 0},
	"pragmatic":     {"mentality": 0, "pressing": 0, "tempo": 0, "width": 0, "passing_risk": 0},
	"flexible":      {"mentality": 1, "pressing": 1, "tempo": 1, "width": 1, "passing_risk": 1},
}

const PERSONALITY_NAMES := [
	"possession", "counterattack", "high_press", "low_block",
	"direct", "wing_play", "narrow", "pragmatic", "flexible",
]

const PERSONALITY_LABELS := {
	"possession":    {"en": "Possession", "tr": "Kontrol"},
	"counterattack": {"en": "Counter-Attack", "tr": "Kontratakım"},
	"high_press":    {"en": "High Press", "tr": "Yüksek Baskı"},
	"low_block":     {"en": "Low Block", "tr": "Düşük Blok"},
	"direct":        {"en": "Direct", "tr": "Doğrudan"},
	"wing_play":     {"en": "Wing Play", "tr": "Kenar Oyunu"},
	"narrow":        {"en": "Narrow", "tr": "Dar"},
	"pragmatic":     {"en": "Pragmatic", "tr": "Pratik"},
	"flexible":      {"en": "Flexible", "tr": "Esnek"},
}

const PERSONALITY_DESC := {
	"possession":    {"en": "Keeps the ball, builds patiently through midfield.", "tr": "Topu korur, orta saha üzerinden sabırlı kurar."},
	"counterattack": {"en": "Defends deep and strikes quickly on transition.", "tr": "Derin defansa çekilir, geçişte hızlı vurur."},
	"high_press":    {"en": "Presses high up the pitch to win the ball back fast.", "tr": "Topu hızlı geri almak için yüksek baskı uygular."},
	"low_block":     {"en": "Sits deep in a compact block and limits space.", "tr": "Derin ve dar bir blok oluşturur, boş alanı sınırlar."},
	"direct":        {"en": "Plays vertical, forward passes and early crosses.", "tr": "Dikey, ileri doğru paslar ve erken ortalar."},
	"wing_play":     {"en": "Stretches play wide and delivers from the flanks.", "tr": "Oyunu genişletir, kanatlardan ortalar."},
	"narrow":        {"en": "Keeps play compact through the center.", "tr": "Oyunu merkezden dar tutar."},
	"pragmatic":     {"en": "Balanced, adapts to the opponent without dogma.", "tr": "Rakibe göre uyum sağlar, dogmatik değildir."},
	"flexible":      {"en": "Slightly more committed across all dimensions.", "tr": "Tüm boyutlarda biraz daha hareketlidir."},
}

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
	if world == null or club == null:
		return best_f
	var players: Dictionary = world.players if world.players is Dictionary else {}
	var club_slots: Dictionary = club.FORMATION_SLOTS if club.FORMATION_SLOTS is Dictionary else FORMATION_NEEDS
	var current_f: String = str(club.formation)
	if not club_slots.has(current_f):
		current_f = "4-3-3"
	var best_score := -1.0
	var current_score := -1.0
	var player_ids: Array = club.player_ids if club.player_ids is Array else []
	for f in ["4-3-3", "4-4-2", "4-2-3-1", "3-5-2"]:
		var slots: Array = club_slots.get(f, FORMATION_NEEDS.get(f, []))
		var used := {}
		var score := 0.0
		for slot in slots:
			var best_p = null
			var best_v := -1.0
			for pid in player_ids:
				if used.has(pid):
					continue
				var p = players.get(pid)
				if p == null or int(p.injury_days) > 0:
					continue
				var fit: float = p.fit_for(slot) if p.has_method("fit_for") else 0.5
				if slot == "GK" and str(p.position) != "GK":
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
	if club == null:
		return {
			"mentality": 3,
			"pressing": 3,
			"tempo": 3,
			"width": 3,
			"passing_risk": 3,
		}
	var league_id: String = str(club.league_id) if club.league_id != null else ""
	var opp_rep: float = float(opponent.reputation) if opponent != null else _league_avg_rep(world, league_id)
	var diff: float = float(club.reputation) - opp_rep + (2.0 if is_home else 0.0)
	var season_tag: String = str(world.season) if world != null else "0"
	var club_id: String = str(club.id)
	var seed_hash: int = absi(hash(club_id + "|" + season_tag))
	var jitter: int = (seed_hash % 3) - 1  # -1, 0, +1
	var style_bias: int = seed_hash % 5 # stable club personality (0..4)

	# Squad profile: athletic/technical teams can sustain a higher press/tempo.
	var athletic := 0.0
	var technical := 0.0
	var n := 0
	var players: Dictionary = world.players if world != null and world.players is Dictionary else {}
	var player_ids: Array = club.player_ids if club.player_ids is Array else []
	for pid in player_ids:
		var p = players.get(pid)
		if p == null or str(p.position) == "GK":
			continue
		if p.has_method("attr"):
			athletic += float(p.attr("stamina")) * 0.5 + float(p.attr("work_rate")) * 0.3 + float(p.attr("natural_fitness")) * 0.2
			technical += float(p.attr("passing")) * 0.4 + float(p.attr("first_touch")) * 0.3 + float(p.attr("composure")) * 0.3
		else:
			athletic += float(p.overall)
			technical += float(p.overall)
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

	# --- Club personality archetypes (stable per club + season) ---
	# style_bias 0 = deep-lying defensive block, 1 = possession, 2 = direct/counter,
	# 3 = high press, 4 = balanced attacking.
	if style_bias == 0:
		mentality = clampi(mentality - 1, 1, 5)
		pressing = clampi(pressing - 1, 1, 5)
		passing_risk = clampi(passing_risk - 1, 1, 5)
	elif style_bias == 1:
		passing_risk = clampi(passing_risk + 1, 1, 5)
		tempo = clampi(tempo, 1, 4)
		width = clampi(width + 1, 1, 5)
	elif style_bias == 2:
		passing_risk = clampi(passing_risk + 1, 1, 5)
		tempo = clampi(tempo + 1, 1, 5)
		mentality = clampi(mentality, 1, 4)
	elif style_bias == 3:
		pressing = clampi(pressing + 1, 1, 5)
		tempo = clampi(tempo + 1, 1, 5)
		mentality = clampi(mentality + 1, 1, 5)
	elif style_bias == 4:
		mentality = clampi(mentality + 1, 1, 5)
		passing_risk = clampi(passing_risk + 1, 1, 5)

	# Manager personality bias: clubs keep a recognizable tactical identity.
	var personality: String = manager_personality_for(club)
	var biased: Dictionary = apply_personality_bias({
		"mentality": mentality, "pressing": pressing,
		"tempo": tempo, "width": width, "passing_risk": passing_risk,
	}, personality)

	return {
		"mentality": _clamp_tac(biased.get("mentality", 3)),
		"pressing": _clamp_tac(biased.get("pressing", 3)),
		"tempo": _clamp_tac(biased.get("tempo", 3)),
		"width": _clamp_tac(biased.get("width", 3)),
		"passing_risk": _clamp_tac(biased.get("passing_risk", 3)),
	}


static func manager_personality_for(club) -> String:
	## Stable per-club manager personality derived from club id.
	## Clubs keep the same personality permanently, so repeated fixtures feel
	## consistent and different rivals play recognizably different football.
	if club == null:
		return "pragmatic"
	var club_id: String = str(club.id)
	var seed_hash: int = absi(hash(club_id))
	var idx: int = seed_hash % PERSONALITY_NAMES.size()
	if idx < 0:
		idx = -idx
	return PERSONALITY_NAMES[idx]


static func personality_label(key: String, lang: String = "en") -> String:
	## Human label for a personality key in the given language ("en" or "tr").
	var lab: Dictionary = PERSONALITY_LABELS.get(key, {})
	return str(lab.get(lang, lab.get("en", key)))


static func apply_personality_bias(tactics: Dictionary, personality: String) -> Dictionary:
	## Applies a manager personality bias delta to a tactics dict, clamped to
	## 1..5. Returns a NEW dict (never mutates the base).
	var bias: Dictionary = MANAGER_PERSONALITIES.get(personality, {})
	if bias.is_empty():
		return tactics.duplicate()
	var out: Dictionary = tactics.duplicate()
	for k in bias.keys():
		var cur: int = clampi(int(out.get(k, 3)), 1, 5)
		var delta: int = int(bias.get(k, 0))
		out[k] = _clamp_tac(cur + delta)
	return out


static func _league_avg_rep(world, league_id: String) -> float:
	if world == null:
		return 60.0
	var key := "avgrep:" + str(league_id)
	var cache = world.strength_cache if world.strength_cache is Dictionary else null
	if cache != null and cache.has(key):
		return float(cache[key])
	var leagues = world.leagues if world.leagues is Dictionary else {}
	var l = leagues.get(league_id)
	var club_ids: Array = l.club_ids if l != null and l.club_ids is Array else []
	if club_ids.is_empty():
		return 60.0
	var clubs = world.clubs if world.clubs is Dictionary else {}
	var total := 0.0
	var n := 0
	for cid in club_ids:
		var c = clubs.get(cid)
		if c != null:
			total += float(c.reputation)
			n += 1
	var avg: float = total / maxf(1.0, float(n))
	if cache != null:
		cache[key] = avg
	return avg


static func _instruction_for(slot: String, p, tactics: Dictionary) -> String:
	## One player's duty from his slot, the manager's team instructions and his
	## own profile. Every branch returns a catalogue instruction, so the AI's
	## choices flow through the same bounded factors as the user's.
	if p == null:
		return Instructions.DEFAULT
	var tac: Dictionary = tactics if tactics is Dictionary else {}
	var mentality: int = clampi(int(tac.get("mentality", 3)), 1, 5)
	var pressing: int = clampi(int(tac.get("pressing", 3)), 1, 5)
	var tempo: int = clampi(int(tac.get("tempo", 3)), 1, 5)
	var width: int = clampi(int(tac.get("width", 3)), 1, 5)
	var risk: int = clampi(int(tac.get("passing_risk", 3)), 1, 5)
	var fit_slot: String = str(slot)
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
				var anticipation: int = int(p.attr("anticipation")) if p.has_method("attr") else int(p.overall)
				return "tight" if anticipation >= 55 else "defend"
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


static func role_for(slot: String, position: String, tactics: Dictionary) -> String:
	## Maps a slot + team instructions to a tactical role for one player.
	## Roles tilt behaviour (shoot/pass/width/positioning/stamina) on top of
	## the individual instruction, so AI managers field recognisable shapes.
	var mentality := clampi(int(tactics.get("mentality", 3)), 1, 5)
	var pressing := clampi(int(tactics.get("pressing", 3)), 1, 5)
	var tempo := clampi(int(tactics.get("tempo", 3)), 1, 5)
	var width := clampi(int(tactics.get("width", 3)), 1, 5)
	var passing_risk := clampi(int(tactics.get("passing_risk", 3)), 1, 5)
	match slot:
		"GK":
			return "sweeper_keeper" if mentality >= 4 else "traditional_goalkeeper"
		"DC":
			if mentality <= 2:
				return "no_nonsense_defender"
			if passing_risk >= 4:
				return "ball_playing_defender"
			return "central_defender"
		"DL":
			if width >= 4 and mentality >= 4:
				return "wing_back"
			return "full_back"
		"DR":
			if width >= 4 and mentality >= 4:
				return "wing_back"
			return "full_back"
		"DM":
			if mentality <= 2:
				return "anchor"
			if pressing >= 4:
				return "ball_winning_midfielder"
			if passing_risk >= 4:
				return "deep_lying_playmaker"
			return "anchor"
		"MC":
			if passing_risk >= 4:
				return "deep_lying_playmaker"
			if mentality >= 4:
				return "advanced_playmaker"
			return "box_to_box"
		"ML":
			if width >= 4:
				return "winger"
			if mentality >= 4:
				return "inside_forward"
			return "winger"
		"MR":
			if width >= 4:
				return "winger"
			if mentality >= 4:
				return "inside_forward"
			return "winger"
		"AMC":
			if mentality >= 4:
				return "advanced_playmaker"
			return "inside_forward"
		"AML":
			if width >= 4:
				return "winger"
			return "inside_forward"
		"AMR":
			if width >= 4:
				return "winger"
			return "inside_forward"
		"ST":
			if mentality >= 4 and pressing >= 4:
				return "poacher"
			if mentality >= 4:
				return "advanced_forward"
			if mentality <= 2:
				return "target_forward"
			return "deep_lying_forward"
		_:
			return ""


static func instruction_for_role(role: String, tactics: Dictionary) -> String:
	## Default individual instruction for a role, fine-tuned by team tactics.
	## Returns Instructions.DEFAULT when the tactics-based picker should decide.
	var mentality := clampi(int(tactics.get("mentality", 3)), 1, 5)
	var pressing := clampi(int(tactics.get("pressing", 3)), 1, 5)
	var attack_roles := ["advanced_forward", "poacher", "inside_forward", "secondo_volante", "wing_back", "advanced_playmaker"]
	var press_roles := ["pressing_forward", "ball_winning_midfielder"]
	var pass_roles := ["deep_lying_playmaker", "wide_playmaker", "carrilero"]
	var defend_roles := ["deep_lying_forward", "target_forward", "anchor", "central_defender", "no_nonsense_defender", "libero", "full_back", "traditional_goalkeeper"]
	var neutral_roles := ["ball_playing_defender", "sweeper_keeper", "inverted_winger", "inverted_wing_back", "mezzala", "roaming_playmaker", "box_to_box"]
	if role in attack_roles:
		return "attack"
	if role in press_roles:
		return "press"
	if role in pass_roles:
		return "pass"
	if role in defend_roles:
		return "defend" if mentality <= 2 else "hold"
	if role in neutral_roles:
		return Instructions.DEFAULT
	return Instructions.DEFAULT


static func instructions_for(world, lineup: Array, slots: Array, tactics: Dictionary) -> Dictionary:
	## Maps one XI to the formation's slots so a defender plays like a
	## defender and a winger like a winger. Reused for the pre-match plan and
	## for the half-time refresh when the AI changes shape or tactics.
	var out := {}
	if world == null or lineup == null or slots == null:
		return out
	var players: Dictionary = world.players if world.players is Dictionary else {}
	var tac: Dictionary = tactics if tactics is Dictionary else {}
	for i in range(mini(lineup.size(), slots.size())):
		var pid: String = str(lineup[i])
		if pid == "":
			continue
		var p = players.get(pid)
		if p == null:
			continue
		var iid: String = _instruction_for(str(slots[i]), p, tac)
		if iid != Instructions.DEFAULT:
			out[pid] = iid
	return out


static func choose_instructions(world, club, opponent = null, is_home: bool = false) -> Dictionary:
	## The AI manager's individual instruction plan. The starting XI is mapped
	## to the formation's slots; the rest of the available squad gets a
	## sensible duty by position so substitutes carry their own instruction.
	## Deterministic.
	var out := {}
	if world == null or club == null:
		return out
	var players: Dictionary = world.players if world.players is Dictionary else {}
	var slots: Array = club.slot_list() if club.has_method("slot_list") else []
	if not (slots is Array):
		slots = []
	var xi: Array = club.best_xi(players) if club.has_method("best_xi") else []
	if not (xi is Array):
		xi = []
	var on_pitch := {}
	var tac_raw = club.tactics if club.tactics != null else {}
	var tac: Dictionary = tac_raw if tac_raw is Dictionary else {}
	for i in range(mini(xi.size(), slots.size())):
		var pid: String = str(xi[i])
		if pid == "":
			continue
		on_pitch[pid] = true
		var p = players.get(pid)
		if p == null:
			continue
		var role_id: String = role_for(str(slots[i]), str(p.position), tac)
		p.role = role_id
		var iid: String = instruction_for_role(role_id, tac)
		if iid == Instructions.DEFAULT:
			iid = _instruction_for(str(slots[i]), p, tac)
		if iid != Instructions.DEFAULT:
			out[pid] = iid
	var player_ids: Array = club.player_ids if club.player_ids is Array else []
	for pid in player_ids:
		var sid: String = str(pid)
		if sid == "" or on_pitch.has(sid):
			continue
		var pb = players.get(sid)
		if pb == null or int(pb.injury_days) > 0:
			continue
		var role_id_b: String = role_for(str(pb.position), str(pb.position), tac)
		pb.role = role_id_b
		var iid_b: String = instruction_for_role(role_id_b, tac)
		if iid_b == Instructions.DEFAULT:
			iid_b = _instruction_for(str(pb.position), pb, tac)
		if iid_b != Instructions.DEFAULT:
			out[sid] = iid_b
	return out


static func prepare_club(world, club, opponent = null, is_home: bool = false) -> Dictionary:
	## AI manager sets formation, team instructions and individual duties before
	## a match. Returns the individual instruction plan for the match plan.
	if world == null or club == null:
		return {}
	club.formation = choose_formation(world, club)
	club.tactics = choose_tactics(world, club, opponent, is_home)
	return choose_instructions(world, club, opponent, is_home)


static func manager_quality(club) -> float:
	if club == null:
		return 0.65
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
	if world == null:
		return
	var league_order: Array = world.league_order if world.league_order is Array else []
	var leagues: Dictionary = world.leagues if world.leagues is Dictionary else {}
	var clubs: Dictionary = world.clubs if world.clubs is Dictionary else {}
	for lid in league_order:
		var l = leagues.get(lid)
		if l == null:
			continue
		var club_ids: Array = l.club_ids if l.club_ids is Array else []
		for cid in club_ids:
			if str(cid) == user_club_id:
				continue
			var c = clubs.get(cid)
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
	var base: Dictionary = tactics if tactics is Dictionary else {}
	var out: Dictionary = base.duplicate()
	var m: int = clampi(int(out.get("mentality", 3)), 1, 5)
	var pr: int = clampi(int(out.get("pressing", 3)), 1, 5)
	var te: int = clampi(int(out.get("tempo", 3)), 1, 5)
	var ri: int = clampi(int(out.get("passing_risk", 3)), 1, 5)
	var wi: int = clampi(int(out.get("width", 3)), 1, 5)
	var q: float = clampf(quality, 0.5, 1.0)

	# --- Trailing: push forward aggressively as time runs out ---
	if score_diff <= -2 and minute >= 55:
		var ur: float = clampf(float(minute - 50) / 40.0, 0.0, 1.0) * q
		m = clampi(m + int(round(1.5 * ur)), 1, 5)
		te = clampi(te + int(round(1.0 * ur)), 1, 5)
		pr = clampi(pr + int(round(0.5 * ur)), 1, 5)
		ri = clampi(ri + int(round(0.5 * ur)), 1, 5)
		wi = clampi(wi + int(round(0.5 * ur)), 1, 5)  # stretch the defence wide
	elif score_diff == -1 and minute >= 60:
		var ur: float = clampf(float(minute - 55) / 35.0, 0.0, 1.0) * q
		m = clampi(m + int(round(1.0 * ur)), 1, 5)
		te = clampi(te + int(round(0.5 * ur)), 1, 5)
		pr = clampi(pr + int(round(0.5 * ur)), 1, 5)
		ri = clampi(ri + int(round(0.25 * ur)), 1, 5)

	# --- Leading: protect the result ---
	elif score_diff >= 2 and minute >= 65:
		var prt: float = clampf(float(minute - 60) / 30.0, 0.0, 1.0) * q
		m = clampi(m - int(round(1.2 * prt)), 1, 5)
		pr = clampi(pr - int(round(0.8 * prt)), 1, 5)
		te = clampi(te - int(round(0.5 * prt)), 1, 5)
		ri = clampi(ri - int(round(0.5 * prt)), 1, 5)
		wi = clampi(wi - int(round(0.5 * prt)), 1, 5)  # compact block
	elif score_diff == 1 and minute >= 75:
		var prt: float = clampf(float(minute - 70) / 20.0, 0.0, 1.0) * q
		m = clampi(m - int(round(0.8 * prt)), 1, 5)
		pr = clampi(pr - int(round(0.5 * prt)), 1, 5)
		te = clampi(te - int(round(0.3 * prt)), 1, 5)
		ri = clampi(ri - int(round(0.4 * prt)), 1, 5)
		wi = clampi(wi - int(round(0.3 * prt)), 1, 5)

	# --- Man down: sit deeper, press less, narrower ---
	if man_diff < 0:
		m = clampi(m - 1, 1, 5)
		pr = clampi(pr - 1, 1, 5)
		te = clampi(te - 1, 1, 5)
		wi = clampi(wi - 1, 1, 5)

	# --- Squad exhausted: keep it simple, shorter passes ---
	if squad_fit < 0.55:
		pr = clampi(pr - 1, 1, 5)
		te = clampi(te - 1, 1, 5)
		ri = clampi(ri - 1, 1, 5)
		wi = clampi(wi - 1, 1, 5)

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
	if world == null:
		return 60.0
	var clubs = world.clubs if world.clubs is Dictionary else {}
	var c = clubs.get(club_id)
	return float(c.reputation) if c != null else 60.0


# ------------------------------------------------------------------ AI transfer market

static func _group_of(pos: String) -> String:
	match str(pos):
		"GK":
			return "GK"
		"DC", "DL", "DR":
			return "DEF"
		"DM", "MC", "ML", "MR":
			return "MID"
		_:
			return "ATT"


static func _group_needs(world, club) -> Array:
	## Position groups ranked from weakest to strongest (by count and quality).
	var groups: Array = ["GK", "DEF", "MID", "ATT"]
	if world == null or club == null:
		return groups
	var counts := {"GK": 0, "DEF": 0, "MID": 0, "ATT": 0}
	var quality := {"GK": 0.0, "DEF": 0.0, "MID": 0.0, "ATT": 0.0}
	var players: Dictionary = world.players if world.players is Dictionary else {}
	var player_ids: Array = club.player_ids if club.player_ids is Array else []
	for pid in player_ids:
		var p = players.get(pid)
		if p == null:
			continue
		var g := _group_of(str(p.position))
		counts[g] += 1
		quality[g] += float(p.overall)
	for g in groups:
		if int(counts[g]) > 0:
			quality[g] = float(quality[g]) / float(counts[g])
	# Ideal minimum counts: GK 2, DEF 6, MID 6, ATT 4
	var need := {}
	var rep: float = float(club.reputation)
	for g in groups:
		var ideal: int = {"GK": 2, "DEF": 6, "MID": 6, "ATT": 4}[g]
		var c: int = int(counts[g])
		need[g] = float(ideal - c) * 4.0 + (rep * 0.55 - float(quality[g])) * 0.6 + float(c) * 0.15
	groups.sort_custom(func(a, b):
		var na: float = float(need.get(a, 0.0))
		var nb: float = float(need.get(b, 0.0))
		if is_equal_approx(na, nb):
			return str(a) < str(b)
		return na > nb)
	return groups


static func _ai_fee(world, player, seller) -> int:
	## Slightly simpler/faster asking price for AI-to-AI deals.
	if player == null:
		return 0
	var mult := 1.15
	if int(player.potential) - int(player.overall) >= 8:
		mult += 0.12
	if int(player.age) <= 23:
		mult += 0.10
	if seller != null and float(seller.reputation) >= float(player.overall):
		mult += 0.15
	return int(float(player.value) * mult / 1000.0) * 1000


static func _pick_seller_player(world, buyer, group: String, max_fee: int, rng, user_club_id: String):
	## Samples clubs and returns {player, seller, fee} or {}.
	if world == null or buyer == null or rng == null:
		return {}
	var clubs: Dictionary = world.clubs if world.clubs is Dictionary else {}
	var players: Dictionary = world.players if world.players is Dictionary else {}
	var club_ids: Array = clubs.keys()
	club_ids.sort() # deterministic sampling order
	if club_ids.is_empty():
		return {}
	var best = null
	var _best_fee := 0
	for _try in range(26):
		var sid: String = str(club_ids[rng.range_i(0, club_ids.size() - 1)])
		if sid == str(buyer.id) or sid == user_club_id:
			continue
		var seller = clubs.get(sid)
		if seller == null:
			continue
		var seller_ids: Array = seller.player_ids if seller.player_ids is Array else []
		if seller_ids.size() <= 18:
			continue
		var seller_needs: Array = _group_needs(world, seller)
		if not seller_needs.is_empty() and str(seller_needs[0]) == group and seller_ids.size() < 24:
			continue
		var cands: Array = []
		for pid in seller_ids:
			var p = players.get(pid)
			if p == null:
				continue
			if _group_of(str(p.position)) != group:
				continue
			if int(p.age) >= 34:
				continue
			var fee := _ai_fee(world, p, seller)
			if fee <= 0 or fee > max_fee:
				continue
			# Avoid draining small sellers unless the fee is modest.
			if fee > int(seller.budget) / 3 + 1_500_000 and fee > 12_000_000:
				continue
			cands.append([p, fee])
		if cands.is_empty():
			continue
		var pick: Array = cands[rng.range_i(0, cands.size() - 1)]
		# Prefer players close to the buyer's level but affordable.
		var target_ovr: float = float(buyer.reputation) * 0.82
		var best_local: Array = pick
		var best_diff: float = absf(float(pick[0].overall) - target_ovr)
		for c in cands:
			var cand_player = c[0]
			if cand_player == null:
				continue
			var d: float = absf(float(cand_player.overall) - target_ovr) + float(c[1]) / 120_000_000.0
			var best_player = best_local[0] if best_local.size() > 0 else null
			var best_id: String = str(best_player.id) if best_player != null else ""
			if d < best_diff or (is_equal_approx(d, best_diff) and best_player != null and str(cand_player.id) < best_id):
				best_diff = d
				best_local = c
		if best_local.is_empty() or best_local[0] == null:
			continue
		best = {"player": best_local[0], "seller": seller, "fee": int(best_local[1])}
		_best_fee = int(best_local[1])
		break
	if best == null:
		return {}
	return best


static func ai_transfer(world, buyer, seller, player, fee: int) -> bool:
	## Executes an AI-to-AI move with budget and squad-size checks.
	if world == null or buyer == null or seller == null or player == null:
		return false
	var buyer_id: String = str(buyer.id)
	var seller_id: String = str(seller.id)
	var player_id: String = str(player.id)
	if buyer_id == "" or seller_id == "" or player_id == "":
		return false
	if buyer_id == seller_id:
		return false
	# Ownership/squad integrity checks prevent corrupt cross-club moves.
	if str(player.club_id) != seller_id:
		return false
	var buyer_ids: Array = buyer.player_ids if buyer.player_ids is Array else []
	var seller_ids: Array = seller.player_ids if seller.player_ids is Array else []
	if not seller_ids.has(player_id):
		return false
	if buyer_ids.has(player_id):
		return false
	if buyer_ids.size() >= Transfers.MAX_AI_SQUAD:
		return false
	if seller_ids.size() <= Transfers.MIN_SQUAD + 1:
		return false
	# AI clubs do not sell players under long-term contracts.
	if int(player.contract_years) >= 5:
		return false
	var safe_fee: int = maxi(0, int(fee))
	if int(buyer.budget) < safe_fee:
		return false
	# Keep AI wage structure sane: avoid moves the buyer clearly cannot afford.
	var buyer_bill: int = Transfers.wage_bill(world, buyer)
	var buyer_income: int = maxi(1, int(buyer.wage_budget))
	if buyer_bill + int(player.wage) > int(float(buyer_income) * 1.15):
		return false
	buyer.budget = int(buyer.budget) - safe_fee
	seller.budget = int(seller.budget) + safe_fee
	seller_ids.erase(player_id)
	buyer_ids.append(player_id)
	player.club_id = buyer_id
	player.squad_number = Transfers._free_number(world, buyer)
	player.morale = clampi(int(player.morale) + 6, 1, 100)
	player.contract_years = maxi(int(player.contract_years), 3)
	# Clear stale market/installment state so post-transfer accounting stays safe.
	Transfers._clear_listing(player)
	Transfers._clear_installment_plan(player)
	if world.has_method("invalidate_strength"):
		world.invalidate_strength(buyer_id)
		world.invalidate_strength(seller_id)
	return true


static func run_transfer_window(world, rng, user_club_id: String, max_deals: int, season_tag: String = "", force: bool = false, month: int = -1) -> Array:
	## Simulates an AI transfer window (preseason or weekly). Returns news lines.
	## By default respects transfer-window months; pass force=true for explicit
	## preseason/off-window setup calls.
	var news: Array = []
	if world == null or rng == null:
		return news
	if not force:
		var month_val: int = int(month)
		if month_val < 1 and world != null and world.has_method("get"):
			var wm = world.get("month")
			if wm == null:
				wm = world.get("date_month")
			if typeof(wm) == TYPE_INT or typeof(wm) == TYPE_FLOAT:
				month_val = int(wm)
		if month_val >= 1:
			if not Transfers.window_open(month_val):
				return news
		elif max_deals < 5:
			# No calendar month available: preserve legacy preseason bulk calls,
			# but block small periodic mid-season calls outside an explicit window.
			return news
	var target_deals: int = maxi(0, int(max_deals))
	if target_deals == 0:
		# Still allow bidding wars for already-listed/release-clause players.
		pass
	var clubs: Dictionary = world.clubs if world.clubs is Dictionary else {}
	var club_ids: Array = clubs.keys()
	club_ids.sort() # deterministic buyer sampling
	if club_ids.is_empty():
		return news
	var deals := 0
	var attempts := 0
	var max_attempts: int = target_deals * 14 + 20
	while deals < target_deals and attempts < max_attempts:
		attempts += 1
		var buyer = clubs.get(str(club_ids[rng.range_i(0, club_ids.size() - 1)]))
		if buyer == null:
			continue
		if str(buyer.id) == user_club_id:
			continue
		var buyer_ids: Array = buyer.player_ids if buyer.player_ids is Array else []
		if buyer_ids.size() >= 27:
			continue
		if int(buyer.budget) < 1_500_000:
			continue
		var groups: Array = _group_needs(world, buyer)
		var group: String = str(groups[0]) if not groups.is_empty() else "MID"
		var max_fee: int = mini(int(buyer.budget), int(float(buyer.budget) * 0.45) + 1_000_000)
		if max_fee <= 0:
			continue
		var deal: Dictionary = _pick_seller_player(world, buyer, group, max_fee, rng, user_club_id)
		if deal.is_empty():
			continue
		var player = deal.get("player")
		var seller = deal.get("seller")
		var fee: int = int(deal.get("fee", 0))
		if player == null or seller == null:
			continue
		if not ai_transfer(world, buyer, seller, player, fee):
			continue
		deals += 1
		if fee >= 6_000_000 or float(buyer.reputation) >= 78.0 or float(seller.reputation) >= 78.0:
			news.append("Transfer: %s joins %s from %s for %s." % [player.full_name(), buyer.name, seller.name, Transfers._short_money(fee)])
	# AI bidding war: clubs compete for listed players and release-clause players.
	var players: Dictionary = world.players if world.players is Dictionary else {}
	var player_ids: Array = players.keys()
	player_ids.sort() # deterministic bidding-war scan (RNG consumption)
	for pid in player_ids:
		var p = players.get(pid)
		if p == null:
			continue
		var listed: bool = bool(p.transfer_listed)
		var clause_active: bool = Transfers.release_clause_active(p)
		if not listed and not clause_active:
			continue
		var war_news: Array = ai_bidding_war(world, rng, str(p.id), user_club_id)
		if not war_news.is_empty():
			news.append_array(war_news)
	return news


static func ensure_squad_valid(world, rng, user_club_id: String = "") -> Array:
	## Fills AI squads that are short (or missing a goalkeeper) with academy
	## players. Returns news lines for notable call-ups.
	var news: Array = []
	if world == null or rng == null:
		return news
	var clubs: Dictionary = world.clubs if world.clubs is Dictionary else {}
	var players: Dictionary = world.players if world.players is Dictionary else {}
	var club_ids: Array = clubs.keys()
	club_ids.sort() # deterministic repair order (RNG consumption)
	for cid in club_ids:
		var club_id: String = str(cid)
		if club_id == user_club_id:
			continue
		var club = clubs.get(club_id)
		if club == null:
			continue
		var squad_ids: Array = club.player_ids if club.player_ids is Array else []
		var has_gk := false
		for pid in squad_ids:
			var p = players.get(pid)
			if p != null and str(p.position) == "GK":
				has_gk = true
				break
		if squad_ids.size() >= Transfers.MIN_SQUAD + 1 and has_gk:
			continue
		if not has_gk:
			_add_academy_player(world, club, "GK", rng)
			squad_ids = club.player_ids if club.player_ids is Array else squad_ids
		var guard := 0
		while squad_ids.size() < Transfers.MIN_SQUAD + 2 and guard < 40:
			guard += 1
			var pos: String = ["DC", "DL", "DR", "MC", "DM", "AML", "AMR", "ST"][rng.range_i(0, 7)]
			var created = _add_academy_player(world, club, pos, rng)
			if created == null:
				break
			squad_ids = club.player_ids if club.player_ids is Array else squad_ids
		if world.has_method("invalidate_strength"):
			world.invalidate_strength(club_id)
	return news


static func _add_academy_player(world, club, pos: String, rng) -> PlayerData:
	if world == null or club == null or rng == null:
		return null
	if not world.has_method("next_player_id"):
		return null
	var p = PlayerData.new()
	p.id = str(world.next_player_id())
	var first_pool: Array = ["Luca", "Mateo", "Noah", "Elias", "Emre", "Can", "Liam", "Oscar", "Hugo", "Adam", "Leo", "Marco", "Ivan", "Diego", "Yusuf", "Kaan"]
	var last_pool: Array = ["Silva", "Costa", "Yılmaz", "Demir", "Rossi", "Müller", "García", "Martin", "Dubois", "Bakker", "Novak", "Horvat", "King", "Walker", "Cruz", "Sato"]
	p.first_name = first_pool[rng.range_i(0, first_pool.size() - 1)]
	p.last_name = last_pool[rng.range_i(0, last_pool.size() - 1)]
	p.country = str(club.country)
	p.position = str(pos)
	p.age = rng.range_i(17, 20)
	p.club_id = str(club.id)
	p.foot = "Left" if rng.chance(0.22) else "Right"
	p.squad_number = Transfers._free_number(world, club)
	p.personality = {"ambition": rng.range_i(40, 85), "loyalty": rng.range_i(45, 85), "temperament": rng.range_i(35, 75), "professionalism": rng.range_i(40, 85)}
	var target: float = clampf(22.0 + 0.58 * float(club.reputation) - 9.0 + rng.range_f(-4.0, 4.0), 28.0, 80.0)
	p.attrs.resize(PlayerData.ATTR_KEYS.size())
	for i in range(PlayerData.ATTR_KEYS.size()):
		var key: String = PlayerData.ATTR_KEYS[i]
		var v: float = target + rng.range_f(-7.0, 7.0)
		if key in PlayerData.GK_KEYS and str(pos) != "GK":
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
	if not (world.players is Dictionary):
		world.players = {}
	world.players[p.id] = p
	if not (club.player_ids is Array):
		club.player_ids = []
	club.player_ids.append(p.id)
	return p


# ---------------------------------------------------------------- AI market competition

static func ai_bidding_war(world, rng, player_id: String, user_club_id: String = "") -> Array:
	## Multiple AI clubs compete for a player on the transfer list or with a
	## release clause. Returns news lines about the bidding war.
	var lines: Array = []
	if world == null or rng == null:
		return lines
	var players: Dictionary = world.players if world.players is Dictionary else {}
	var clubs: Dictionary = world.clubs if world.clubs is Dictionary else {}
	var player = players.get(str(player_id))
	if player == null:
		return lines
	var seller_id: String = str(player.club_id)
	if seller_id == "" or seller_id == user_club_id:
		return lines
	var seller = clubs.get(seller_id)
	if seller == null:
		return lines
	var seller_ids: Array = seller.player_ids if seller.player_ids is Array else []
	if not seller_ids.has(str(player.id)):
		return lines
	var listed: bool = bool(player.transfer_listed)
	var clause_active: bool = Transfers.release_clause_active(player)
	if not listed and not clause_active:
		return lines
	var asking: int = maxi(0, int(Transfers.asking_price(world, player)))
	if asking <= 0:
		return lines
	var interested: Array = []
	var club_ids: Array = clubs.keys()
	club_ids.sort() # deterministic RNG consumption order
	for cid in club_ids:
		var bidder_id: String = str(cid)
		if bidder_id == seller_id or bidder_id == user_club_id:
			continue
		var c = clubs.get(bidder_id)
		if c == null:
			continue
		var bidder_ids: Array = c.player_ids if c.player_ids is Array else []
		if bidder_ids.size() > Transfers.MAX_AI_SQUAD:
			continue
		if int(c.budget) < int(float(asking) * 0.5):
			continue
		# Club interest based on squad need.
		var group = _group_of(str(player.position))
		var needs = _group_needs(world, c)
		var want: float = 1.0
		if not needs.is_empty() and str(needs[0]) == group:
			want = 2.0  # urgent need
		elif needs.size() > 1 and str(needs[1]) == group:
			want = 1.25
		# Random element: some clubs are more aggressive.
		var roll: float = rng.range_f(0.0, 1.0)
		if roll < 0.10 * want:
			interested.append(c)
	if interested.size() < 2:
		return lines  # No war needs fewer than 2 bidders.
	interested.sort_custom(func(a, b):
		var ba: int = int(a.budget)
		var bb: int = int(b.budget)
		if ba == bb:
			return str(a.id) < str(b.id)
		return bb < ba)
	# The highest-budget club wins at a price above asking.
	var winner = interested[0]
	if winner == null:
		return lines
	var winning_fee: int = int(float(asking) * (1.0 + 0.10 * float(interested.size() - 1)))
	winning_fee = maxi(asking, int(winning_fee / 1000.0) * 1000)
	var agent_fee: int = maxi(0, int(Transfers.agent_fee_on_transfer(winning_fee, player)))
	# Transfer-window safety: require budget room for both transfer fee and agent fee.
	if int(winner.budget) < winning_fee + agent_fee:
		return lines
	# Execute the transfer.
	var result = ai_transfer(world, winner, seller, player, winning_fee)
	if result:
		winner.budget = int(winner.budget) - agent_fee
		lines.append("%s won the bidding war for %s, paying %s to %s." % [str(winner.id), player.short_name(), Transfers._short_money(winning_fee), str(seller.id)])
		lines.append("%s beat %d other clubs in the auction." % [str(winner.id), interested.size() - 1])
	return lines
