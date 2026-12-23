extends RefCounted
## Half-time team talks: deterministic second-half effects (tactics deltas and
## stamina modifiers applied to the positional simulation) plus post-match
## morale consequences for the players who featured.
##
## Tactics levers are the ones the positional engine actually reads:
##   mentality (attacking push), pressing (tackle success), passing_risk
##   (riskier forward passes). Stamina is the second-half freshness 0.5-1.0.

const ORDER := ["calm", "demand", "praise", "warn", "none"]

const TALKS := {
	"calm": {
		"label": "Stay calm, keep our shape",
		"hint": "A composed, cautious second half: safer passing and a deeper line, with fresh enough legs.",
	},
	"demand": {
		"label": "Demand more in the second half",
		"hint": "Push higher and take more risks on the ball, but tired legs. Morale rises with a result and drops after a defeat.",
	},
	"praise": {
		"label": "Praise the first-half effort",
		"hint": "Confidence and fresh legs, no tactical change. Always lifts morale.",
	},
	"warn": {
		"label": "Warn them about complacency",
		"hint": "When leading: protect the lead and save legs. When not leading: fires them forward, but the mood sours if it fails.",
	},
	"none": {
		"label": "Say nothing",
		"hint": "No changes to the second half and no morale effect.",
	},
}

const TACTIC_LABELS := {"mentality": "mentality", "pressing": "pressing", "passing_risk": "passing risk"}


static func options() -> Array:
	var out: Array = []
	for id in ORDER:
		out.append({"id": id, "label": str(TALKS[id]["label"]), "hint": str(TALKS[id]["hint"])})
	return out


static func label_of(talk_id: String) -> String:
	if not TALKS.has(talk_id):
		return str(TALKS["none"]["label"])
	return str(TALKS[talk_id]["label"])


static func effect(talk_id: String, leading: bool = false, diff: int = 0) -> Dictionary:
	## Resolves a talk into concrete second-half modifiers.
	## `leading` is whether the team is ahead at half time (diff > 0).
	var id: String = talk_id if TALKS.has(talk_id) else "none"
	var tactics := {}
	var stamina := 0.0
	var morale := 0
	var result_morale := {}
	var note := ""
	match id:
		"calm":
			tactics = {"mentality": -1, "passing_risk": -1}
			stamina = 0.03
			morale = 1
			note = "The team looks composed and keeps its shape."
		"demand":
			tactics = {"pressing": 1, "mentality": 1, "passing_risk": 1}
			stamina = -0.03
			result_morale = {"win": 2, "draw": 0, "loss": -2}
			note = "They come out fired up and push higher."
		"praise":
			stamina = 0.06
			morale = 2
			note = "The dressing room is lifted by the praise."
		"warn":
			if leading:
				tactics = {"mentality": -1, "passing_risk": -1}
				stamina = 0.03
				morale = 1
				note = "They stay focused on protecting the lead."
			else:
				tactics = {"pressing": 1, "mentality": 1}
				stamina = -0.04
				morale = -2
				note = "The warning fires them forward, but the mood is tense."
		_:
			id = "none"
			note = "No team talk."
	return {
		"id": id, "label": label_of(id), "tactics": tactics, "stamina": stamina,
		"morale": morale, "result_morale": result_morale, "note": note,
		"summary": summary(tactics, stamina, morale, result_morale),
	}


static func summary(tactics: Dictionary, stamina: float, morale: int, result_morale: Dictionary = {}) -> String:
	var parts: Array = []
	for k in tactics.keys():
		var v: int = int(tactics[k])
		if v != 0:
			parts.append("%s %+d" % [str(TACTIC_LABELS.get(k, k)), v])
	if is_equal_approx(stamina, 0.0):
		parts.append("stamina unchanged")
	else:
		parts.append("stamina %+d%%" % int(round(stamina * 100.0)))
	if morale != 0:
		parts.append("morale %+d" % morale)
	if not result_morale.is_empty():
		parts.append("result morale %+d win / %+d draw / %+d loss" % [int(result_morale.get("win", 0)), int(result_morale.get("draw", 0)), int(result_morale.get("loss", 0))])
	return "Second half: " + ", ".join(parts) + "."


static func post_match_morale(talk_id: String, leading: bool, goals_for: int, goals_against: int) -> int:
	## Total morale change for the talk after the final whistle. `leading` is
	## whether the team was ahead at half time (matters for "warn").
	var eff: Dictionary = effect(talk_id, leading, 0)
	var dm: int = int(eff.get("morale", 0))
	var rm: Dictionary = eff.get("result_morale", {})
	if not rm.is_empty():
		if goals_for > goals_against:
			dm += int(rm.get("win", 0))
		elif goals_for == goals_against:
			dm += int(rm.get("draw", 0))
		else:
			dm += int(rm.get("loss", 0))
	return dm
