extends RefCounted
## Player model: technical, mental, physical and goalkeeper attributes,
## personality, development, contract and season stats.

const POSITIONS := ["GK", "DC", "DL", "DR", "DM", "MC", "ML", "MR", "AMC", "AML", "AMR", "ST"]
const ATTR_KEYS := ["passing", "shooting", "dribbling", "crossing", "finishing", "tackling", "marking", "heading", "ball_control", "first_touch", "technique",
	"decisions", "vision", "composure", "leadership", "concentration", "anticipation", "teamwork", "determination", "professionalism", "pressure", "consistency",
	"pace", "acceleration", "strength", "stamina", "agility", "balance", "jumping", "natural_fitness",
	"reflexes", "handling", "one_on_ones", "aerial_reach", "kicking"]
const ATTR_INDEX := {"passing": 0, "shooting": 1, "dribbling": 2, "crossing": 3, "finishing": 4, "tackling": 5, "marking": 6, "heading": 7, "ball_control": 8, "first_touch": 9, "technique": 10,
	"decisions": 11, "vision": 12, "composure": 13, "leadership": 14, "concentration": 15, "anticipation": 16, "teamwork": 17, "determination": 18, "professionalism": 19, "pressure": 20, "consistency": 21,
	"pace": 22, "acceleration": 23, "strength": 24, "stamina": 25, "agility": 26, "balance": 27, "jumping": 28, "natural_fitness": 29,
	"reflexes": 30, "handling": 31, "one_on_ones": 32, "aerial_reach": 33, "kicking": 34}
const GK_KEYS := ["reflexes", "handling", "one_on_ones", "aerial_reach", "kicking"]

const ATTR_GROUPS := {
	"technical": ["passing", "shooting", "dribbling", "crossing", "finishing", "tackling", "marking", "heading", "ball_control", "first_touch", "technique"],
	"mental": ["decisions", "vision", "composure", "leadership", "concentration", "anticipation", "teamwork", "determination", "professionalism", "pressure", "consistency"],
	"physical": ["pace", "acceleration", "strength", "stamina", "agility", "balance", "jumping", "natural_fitness"],
	"goalkeeping": ["reflexes", "handling", "one_on_ones", "aerial_reach", "kicking"],
}

## Attribute weights used to compute the overall rating for each position.
const POSITION_WEIGHTS := {
	"GK": {"reflexes": 0.30, "handling": 0.25, "one_on_ones": 0.15, "aerial_reach": 0.15, "kicking": 0.05, "concentration": 0.05, "composure": 0.05},
	"DC": {"marking": 0.25, "tackling": 0.25, "heading": 0.15, "concentration": 0.12, "strength": 0.10, "anticipation": 0.08, "composure": 0.05},
	"DL": {"tackling": 0.20, "marking": 0.15, "pace": 0.15, "crossing": 0.15, "stamina": 0.12, "anticipation": 0.10, "concentration": 0.08, "dribbling": 0.05},
	"DR": {"tackling": 0.20, "marking": 0.15, "pace": 0.15, "crossing": 0.15, "stamina": 0.12, "anticipation": 0.10, "concentration": 0.08, "dribbling": 0.05},
	"DM": {"tackling": 0.22, "anticipation": 0.18, "passing": 0.15, "concentration": 0.12, "stamina": 0.12, "strength": 0.10, "decisions": 0.11},
	"MC": {"passing": 0.25, "vision": 0.15, "technique": 0.12, "decisions": 0.12, "stamina": 0.10, "ball_control": 0.10, "teamwork": 0.08, "composure": 0.08},
	"ML": {"dribbling": 0.20, "pace": 0.18, "crossing": 0.16, "stamina": 0.12, "technique": 0.12, "passing": 0.12, "agility": 0.10},
	"MR": {"dribbling": 0.20, "pace": 0.18, "crossing": 0.16, "stamina": 0.12, "technique": 0.12, "passing": 0.12, "agility": 0.10},
	"AMC": {"vision": 0.20, "passing": 0.18, "technique": 0.15, "dribbling": 0.12, "first_touch": 0.10, "shooting": 0.10, "decisions": 0.08, "composure": 0.07},
	"AML": {"dribbling": 0.22, "pace": 0.18, "acceleration": 0.12, "crossing": 0.12, "technique": 0.10, "finishing": 0.10, "agility": 0.08, "ball_control": 0.08},
	"AMR": {"dribbling": 0.22, "pace": 0.18, "acceleration": 0.12, "crossing": 0.12, "technique": 0.10, "finishing": 0.10, "agility": 0.08, "ball_control": 0.08},
	"ST": {"finishing": 0.30, "shooting": 0.15, "composure": 0.12, "first_touch": 0.10, "heading": 0.10, "pace": 0.08, "anticipation": 0.08, "strength": 0.07},
}

const POS_COMPAT := {
	"GK": ["GK"],
	"DC": ["DC", "DM"],
	"DL": ["DL", "DC", "AML"],
	"DR": ["DR", "DC", "AMR"],
	"DM": ["DM", "MC", "DC"],
	"MC": ["MC", "DM", "AMC"],
	"ML": ["ML", "AML", "DL", "MC"],
	"MR": ["MR", "AMR", "DR", "MC"],
	"AMC": ["AMC", "MC", "AML", "AMR", "ST"],
	"AML": ["AML", "AMR", "ST", "AMC", "DL"],
	"AMR": ["AMR", "AML", "ST", "AMC", "DR"],
	"ST": ["ST", "AML", "AMR", "AMC"],
}

var id := ""
var first_name := ""
var last_name := ""
var age := 20
var country := ""
var position := "MC"
var role := ""    # tactical role ("" = position default; e.g. "advanced_forward", "ball_winning_midfielder", "sweeper_keeper")
var foot := "Right"
var club_id := ""
var squad_number := 0
var attrs := PackedByteArray()   # 35 compact attribute values (0..99), indexed by ATTR_KEYS
var overall := 50
var potential := 60
var morale := 70
var form := 60
var fitness := 100
var injury_days := 0
var contract_years := 3
var wage := 1000
var value := 100000
var personality := {"ambition": 50, "loyalty": 50, "temperament": 50, "professionalism": 50}
var season_stats := {"apps": 0, "goals": 0, "assists": 0}
var career_stats := {"apps": 0, "goals": 0, "assists": 0}
# Transfer market realism fields
var release_clause := 0          # fee that triggers automatic transfer (0 = none)
var agent_fee_percent := 5       # agent commission % of transfer fee
var transfer_listed := false     # player is on the transfer list
var transfer_listed_price := 0   # asking price when listed
var contract_extension_fee := 0  # one-off fee paid when extending contract
# Bonus and installment fields
var signing_bonus := 0           # one-off fee paid to player on signing
var loyalty_bonus := 0           # one-off fee paid for contract loyalty
var appearance_bonus := 0        # fee per appearance (season)
var goal_bonus := 0              # fee per goal (season)
# Installment payment tracking (club owes selling club over time)
var fee_installments := 1        # number of installments (1 = paid upfront)
var installments_paid := 0       # how many installments have been paid
var installment_amount := 0      # amount per installment
var installment_due_month := 0   # month when next installment is due
var installment_payee_id := ""   # club that receives the remaining installments
# Player realism: confidence and pressure state carried between matches
var confidence := 50             # 0-100 match confidence (affects shooting/passing)
var leadership := 50             # 0-100 dressing-room influence (captaincy, mentoring)
var relationships := {}          # pid -> -100..100 dressing-room relationship score


func full_name() -> String:
	if last_name.is_empty():
		return first_name
	return first_name + " " + last_name


func short_name() -> String:
	if last_name.is_empty():
		return first_name
	return first_name.substr(0, 1) + ". " + last_name


func attr(key: String) -> float:
	var idx: int = ATTR_INDEX.get(key, -1)
	if idx < 0 or idx >= attrs.size():
		return 50.0
	return float(attrs[idx])


func set_attr(key: String, value: int) -> void:
	var idx: int = ATTR_INDEX.get(key, -1)
	if idx < 0:
		return
	if attrs.size() < ATTR_KEYS.size():
		var old_size := attrs.size()
		attrs.resize(ATTR_KEYS.size())
		for i in range(old_size, attrs.size()):
			attrs[i] = 50
	attrs[idx] = clampi(value, 1, 99)


func recompute_value() -> void:
	## Market value (EUR) and weekly wage derived from overall, age and potential.
	var age_factor := 1.0
	if age <= 23:
		age_factor = 1.25
	elif age <= 28:
		age_factor = 1.0
	elif age <= 31:
		age_factor = 0.7
	elif age <= 34:
		age_factor = 0.4
	else:
		age_factor = 0.2
	var pot_factor := 1.0 + float(potential - overall) * 0.015
	var raw_value := pow(float(overall), 3.0) * 24.0 * age_factor * pot_factor
	value = int(raw_value / 5000.0) * 5000
	wage = max(500, int(value * 0.002 / 100.0) * 100)


func attrs_dict() -> Dictionary:
	var out := {}
	for i in range(ATTR_KEYS.size()):
		out[ATTR_KEYS[i]] = int(attrs[i]) if i < attrs.size() else 50
	return out


func pos_weights() -> Dictionary:
	return POSITION_WEIGHTS.get(position, POSITION_WEIGHTS["MC"])


func compute_overall() -> int:
	var w: Dictionary = pos_weights()
	var total := 0.0
	for key in w.keys():
		total += attr(key) * float(w[key])
	return clampi(int(round(total)), 1, 99)


func recompute_overall() -> void:
	overall = clampi(compute_overall(), 1, 99)
	potential = clampi(potential, overall, 99)


func recompute_potential() -> void:
	potential = clampi(potential, overall, 99)


func role_score() -> float:
	## Position-specific strength used by the match engine.
	var group := "MID"
	if position == "GK":
		group = "GK"
	elif position in ["DC", "DL", "DR"]:
		group = "DEF"
	elif position in ["ST", "AML", "AMR"]:
		group = "ATT"
	match group:
		"GK":
			return (attr("reflexes") + attr("handling") + attr("one_on_ones") + attr("aerial_reach") + attr("composure")) / 5.0
		"DEF":
			return (attr("tackling") + attr("marking") + attr("concentration") + attr("strength") + attr("heading") + attr("anticipation")) / 6.0
		"ATT":
			return (attr("finishing") + attr("shooting") + attr("dribbling") + attr("pace") + attr("first_touch") + attr("composure")) / 6.0
		_:
			return (attr("passing") + attr("vision") + attr("technique") + attr("decisions") + attr("stamina") + attr("ball_control")) / 6.0


func fit_for(slot: String) -> float:
	if slot == position:
		return 1.0
	var compat: Array = POS_COMPAT.get(slot, [])
	var idx := compat.find(position)
	if idx == 0:
		return 0.94
	if idx == 1:
		return 0.88
	if idx == 2:
		return 0.80
	return 0.62


func to_dict() -> Dictionary:
	return {
		"id": id, "first_name": first_name, "last_name": last_name, "age": age, "country": country,
		"position": position, "role": role, "foot": foot, "club_id": club_id, "squad_number": squad_number,
		"attrs": attrs_dict(), "overall": overall, "potential": potential, "morale": morale,
		"form": form, "fitness": fitness, "injury_days": injury_days, "contract_years": contract_years,
		"wage": wage, "value": value, "personality": personality.duplicate(),
		"season_stats": season_stats.duplicate(), "career_stats": career_stats.duplicate(),
		"release_clause": release_clause, "agent_fee_percent": agent_fee_percent,
		"transfer_listed": transfer_listed, "transfer_listed_price": transfer_listed_price,
		"contract_extension_fee": contract_extension_fee,
		"signing_bonus": signing_bonus, "loyalty_bonus": loyalty_bonus,
		"appearance_bonus": appearance_bonus, "goal_bonus": goal_bonus,
		"fee_installments": fee_installments, "installments_paid": installments_paid,
		"installment_amount": installment_amount, "installment_due_month": installment_due_month,
		"installment_payee_id": installment_payee_id,
		"confidence": confidence, "leadership": leadership,
		"relationships": relationships.duplicate(),
	}


static func from_dict(d: Dictionary):
	if typeof(d) != TYPE_DICTIONARY:
		d = {}
	var p = load("res://scripts/data/player.gd").new()
	p.id = str(d.get("id", ""))
	p.first_name = str(d.get("first_name", ""))
	p.last_name = str(d.get("last_name", ""))
	p.age = maxi(14, int(d.get("age", 20)))
	p.country = str(d.get("country", ""))
	var pos := str(d.get("position", "MC"))
	p.position = pos if POSITION_WEIGHTS.has(pos) else "MC"
	p.role = str(d.get("role", ""))
	p.foot = str(d.get("foot", "Right"))
	if p.foot != "Left" and p.foot != "Right":
		p.foot = "Right"
	p.club_id = str(d.get("club_id", ""))
	p.squad_number = maxi(0, int(d.get("squad_number", 0)))
	var raw_attrs = d.get("attrs", {})
	p.attrs.resize(ATTR_KEYS.size())
	p.attrs.fill(50)
	if typeof(raw_attrs) == TYPE_DICTIONARY:
		for i in range(ATTR_KEYS.size()):
			if raw_attrs.has(ATTR_KEYS[i]):
				p.attrs[i] = clampi(int(raw_attrs[ATTR_KEYS[i]]), 1, 99)
	elif typeof(raw_attrs) == TYPE_ARRAY:
		for i in range(mini(ATTR_KEYS.size(), raw_attrs.size())):
			p.attrs[i] = clampi(int(raw_attrs[i]), 1, 99)
	elif typeof(raw_attrs) == TYPE_PACKED_BYTE_ARRAY:
		for i in range(mini(ATTR_KEYS.size(), raw_attrs.size())):
			p.attrs[i] = clampi(int(raw_attrs[i]), 1, 99)
	elif typeof(raw_attrs) == TYPE_PACKED_INT32_ARRAY or typeof(raw_attrs) == TYPE_PACKED_INT64_ARRAY:
		for i in range(mini(ATTR_KEYS.size(), raw_attrs.size())):
			p.attrs[i] = clampi(int(raw_attrs[i]), 1, 99)
	# Attrs length safety: always keep exactly ATTR_KEYS.size() entries.
	if p.attrs.size() != ATTR_KEYS.size():
		var old: Array = p.attrs.duplicate()
		p.attrs.resize(ATTR_KEYS.size())
		for i in range(ATTR_KEYS.size()):
			p.attrs[i] = clampi(int(old[i]), 1, 99) if i < old.size() else 50
	p.overall = clampi(int(d.get("overall", 50)), 1, 99)
	p.potential = clampi(int(d.get("potential", 60)), p.overall, 99)
	p.morale = clampi(int(d.get("morale", 70)), 0, 100)
	p.form = clampi(int(d.get("form", 60)), 0, 100)
	p.fitness = clampi(int(d.get("fitness", 100)), 0, 100)
	p.injury_days = maxi(0, int(d.get("injury_days", 0)))
	p.contract_years = maxi(0, int(d.get("contract_years", 3)))
	p.wage = maxi(0, int(d.get("wage", 1000)))
	p.value = maxi(0, int(d.get("value", 100000)))
	var raw_personality = d.get("personality", {})
	p.personality = {"ambition": 50, "loyalty": 50, "temperament": 50, "professionalism": 50}
	if typeof(raw_personality) == TYPE_DICTIONARY:
		for k in p.personality.keys():
			if raw_personality.has(k):
				p.personality[k] = clampi(int(raw_personality[k]), 1, 99)
	var raw_season = d.get("season_stats", {})
	p.season_stats = {"apps": 0, "goals": 0, "assists": 0}
	if typeof(raw_season) == TYPE_DICTIONARY:
		for k in p.season_stats.keys():
			p.season_stats[k] = maxi(0, int(raw_season.get(k, p.season_stats[k])))
		for k in raw_season.keys():
			var key := str(k)
			if not p.season_stats.has(key):
				p.season_stats[key] = raw_season[k]
	var raw_career = d.get("career_stats", {})
	p.career_stats = {"apps": 0, "goals": 0, "assists": 0}
	if typeof(raw_career) == TYPE_DICTIONARY:
		for k in p.career_stats.keys():
			p.career_stats[k] = maxi(0, int(raw_career.get(k, p.career_stats[k])))
		for k in raw_career.keys():
			var key := str(k)
			if not p.career_stats.has(key):
				p.career_stats[key] = raw_career[k]
	p.release_clause = maxi(0, int(d.get("release_clause", 0)))
	p.agent_fee_percent = clampi(int(d.get("agent_fee_percent", 5)), 0, 100)
	p.transfer_listed = bool(d.get("transfer_listed", false))
	p.transfer_listed_price = maxi(0, int(d.get("transfer_listed_price", 0)))
	p.contract_extension_fee = maxi(0, int(d.get("contract_extension_fee", 0)))
	p.signing_bonus = maxi(0, int(d.get("signing_bonus", 0)))
	p.loyalty_bonus = maxi(0, int(d.get("loyalty_bonus", 0)))
	p.appearance_bonus = maxi(0, int(d.get("appearance_bonus", 0)))
	p.goal_bonus = maxi(0, int(d.get("goal_bonus", 0)))
	p.fee_installments = maxi(1, int(d.get("fee_installments", 1)))
	p.installments_paid = clampi(int(d.get("installments_paid", 0)), 0, p.fee_installments)
	p.installment_amount = maxi(0, int(d.get("installment_amount", 0)))
	p.installment_due_month = maxi(0, int(d.get("installment_due_month", 0)))
	p.installment_payee_id = str(d.get("installment_payee_id", ""))
	p.confidence = clampi(int(d.get("confidence", 50)), 0, 100)
	p.leadership = clampi(int(d.get("leadership", 50)), 1, 99)
	var raw_rel = d.get("relationships", {})
	p.relationships = {}
	if typeof(raw_rel) == TYPE_DICTIONARY:
		for k in raw_rel.keys():
			var key := str(k)
			if key.is_empty():
				continue
			p.relationships[key] = clampi(int(raw_rel[k]), -100, 100)
	return p
