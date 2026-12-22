extends RefCounted
## Player model: technical, mental, physical and goalkeeper attributes,
## personality, development, contract and season stats.

const POSITIONS := ["GK", "DC", "DL", "DR", "DM", "MC", "ML", "MR", "AMC", "AML", "AMR", "ST"]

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
var foot := "Right"
var club_id := ""
var squad_number := 0
var attrs := {}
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


func full_name() -> String:
	return first_name + " " + last_name


func short_name() -> String:
	if last_name.is_empty():
		return first_name
	return first_name.substr(0, 1) + ". " + last_name


func attr(key: String) -> float:
	return float(attrs.get(key, 50))


func pos_weights() -> Dictionary:
	return POSITION_WEIGHTS.get(position, POSITION_WEIGHTS["MC"])


func compute_overall() -> int:
	var w: Dictionary = pos_weights()
	var total := 0.0
	for key in w.keys():
		total += attr(key) * float(w[key])
	return clampi(int(round(total)), 1, 99)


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
		"position": position, "foot": foot, "club_id": club_id, "squad_number": squad_number,
		"attrs": attrs.duplicate(), "overall": overall, "potential": potential, "morale": morale,
		"form": form, "fitness": fitness, "injury_days": injury_days, "contract_years": contract_years,
		"wage": wage, "value": value, "personality": personality.duplicate(),
		"season_stats": season_stats.duplicate(), "career_stats": career_stats.duplicate(),
	}


static func from_dict(d: Dictionary):
	var p = load("res://scripts/data/player.gd").new()
	p.id = str(d.get("id", ""))
	p.first_name = str(d.get("first_name", ""))
	p.last_name = str(d.get("last_name", ""))
	p.age = int(d.get("age", 20))
	p.country = str(d.get("country", ""))
	p.position = str(d.get("position", "MC"))
	p.foot = str(d.get("foot", "Right"))
	p.club_id = str(d.get("club_id", ""))
	p.squad_number = int(d.get("squad_number", 0))
	p.attrs = d.get("attrs", {}).duplicate()
	p.overall = int(d.get("overall", 50))
	p.potential = int(d.get("potential", 60))
	p.morale = int(d.get("morale", 70))
	p.form = int(d.get("form", 60))
	p.fitness = int(d.get("fitness", 100))
	p.injury_days = int(d.get("injury_days", 0))
	p.contract_years = int(d.get("contract_years", 3))
	p.wage = int(d.get("wage", 1000))
	p.value = int(d.get("value", 100000))
	p.personality = d.get("personality", {}).duplicate()
	p.season_stats = d.get("season_stats", {"apps": 0, "goals": 0, "assists": 0}).duplicate()
	p.career_stats = d.get("career_stats", {"apps": 0, "goals": 0, "assists": 0}).duplicate()
	return p
