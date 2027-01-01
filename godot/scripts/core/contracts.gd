extends RefCounted
## Contract realism helpers: deterministic wage/length demands and renewal checks.
## Pure logic (no world mutation) so callers can use it safely in UI or rules.

const MIN_WAGE := 100
const MAX_YEARS := 5


static func max_contract_years(player) -> int:
	## Age-aware hard cap for contract length (realism guard).
	## Keeps the global MAX_YEARS as an absolute ceiling.
	if player == null:
		return 2
	var age: int = maxi(14, int(player.age))
	var cap: int = MAX_YEARS
	if age >= 35:
		cap = 1
	elif age >= 32:
		cap = 2
	elif age >= 30:
		cap = 3
	elif age >= 28:
		cap = 4
	return clampi(cap, 1, MAX_YEARS)


static func _value_wage_floor(player) -> int:
	## Minimum weekly wage implied by market value (realism floor).
	if player == null:
		return MIN_WAGE
	var p_value: int = maxi(0, int(player.value))
	# Mirrors player.recompute_value() baseline (~0.2% of value weekly), rounded to 100.
	var floor_wage: int = int(ceil(float(p_value) * 0.002 / 100.0)) * 100
	return maxi(MIN_WAGE, floor_wage)


static func desired_wage(player, club = null) -> int:
	## Weekly wage a player expects for a renewal/new contract.
	if player == null:
		return MIN_WAGE
	var age: int = maxi(14, int(player.age))
	var overall: int = clampi(int(player.overall), 1, 99)
	var potential: int = clampi(int(player.potential), overall, 99)
	var current_wage: int = maxi(0, int(player.wage))
	var morale: int = clampi(int(player.morale), 0, 100)

	# Base demand: anchored to current wage plus quality premium.
	var demand: float = float(maxi(MIN_WAGE, current_wage)) * 1.08 + float(overall) * 12.0

	# Young upside premium: prospects expect pay to reflect growth runway.
	var potential_gap: int = potential - overall
	if age <= 21 and potential_gap >= 8:
		demand *= 1.14
	elif age <= 23 and potential_gap >= 5:
		demand *= 1.09

	# Peak-age leverage (prime years command a modest premium).
	if age >= 24 and age <= 29 and overall >= 72:
		demand *= 1.05

	# Age decline: veterans accept softer terms, especially when not elite.
	if age >= 34:
		demand *= 0.82
	elif age >= 32:
		demand *= 0.90
	elif age >= 30:
		demand *= 0.96

	# Club reputation can offset wage demands slightly; small clubs pay a premium.
	if club != null:
		var rep: int = clampi(int(club.reputation), 0, 100)
		if rep >= 75:
			demand *= 0.93
		elif rep >= 60:
			demand *= 0.97
		elif rep <= 35:
			demand *= 1.04

	# Unhappy players push for a raise to stay.
	if morale < 30:
		demand *= 1.08
	elif morale < 45:
		demand *= 1.03

	# Value-based floor: wages should track market value (realism guard).
	var floor_by_value: int = _value_wage_floor(player)
	var floor_by_current: int = int(float(current_wage) * 0.90)
	var wanted: int = int(ceil(maxf(demand, float(MIN_WAGE)) / 100.0)) * 100
	wanted = maxi(wanted, floor_by_current)
	return maxi(wanted, floor_by_value)


static func desired_years(player) -> int:
	## Contract length the player is likely to accept.
	if player == null:
		return 2
	var age: int = maxi(14, int(player.age))
	var ambition := 50
	var loyalty := 50
	var personality = player.personality
	if typeof(personality) == TYPE_DICTIONARY:
		ambition = clampi(int(personality.get("ambition", 50)), 1, 99)
		loyalty = clampi(int(personality.get("loyalty", 50)), 1, 99)

	var wanted := 2
	if age <= 21:
		wanted = 4
	elif age <= 25:
		wanted = 4 if loyalty >= 60 else 3
	elif age <= 29:
		wanted = 3
	elif age <= 32:
		wanted = 2
	else:
		wanted = 1

	# Ambitious players prefer shorter deals to keep options open (unless very young).
	if age >= 26 and ambition >= 75 and loyalty <= 45 and wanted > 2:
		wanted -= 1
	# Loyal veterans may accept a short extension when the age cap allows it.
	if age >= 33 and loyalty >= 70:
		wanted = maxi(wanted, 2)

	var cap := max_contract_years(player)
	return clampi(wanted, 1, cap)


static func suggested_offer(player, club = null) -> Dictionary:
	## Canonical renewal/new-contract suggestion used by UI/rules for consistency.
	var wanted_wage: int = desired_wage(player, club)
	var wanted_years: int = desired_years(player)
	var age_cap: int = max_contract_years(player)
	var min_years: int = clampi(wanted_years - 1, 1, age_cap)
	return {
		"wanted_wage": wanted_wage,
		"wanted_years": wanted_years,
		"max_years": age_cap,
		"min_years": min_years,
	}


static func renewal_summary(player, club = null) -> String:
	## Human-readable suggestion text (consistent with acceptance rules).
	if player == null:
		return "No player."
	var offer := suggested_offer(player, club)
	return "Suggest %dy @ %s/wk (min %dy, max %dy)." % [
		int(offer.get("wanted_years", 1)),
		_money(int(offer.get("wanted_wage", MIN_WAGE))),
		int(offer.get("min_years", 1)),
		int(offer.get("max_years", 1)),
	]


static func renewal_offer_is_acceptable(player, years: int, wage_offer: int, club = null) -> Dictionary:
	## Deterministic acceptance check for a renewal offer.
	var result := {
		"ok": false,
		"reason": "",
		"wanted_wage": 0,
		"wanted_years": 0,
		"max_years": 0,
		"min_years": 0,
		"suggestion": "",
	}
	if player == null:
		result["reason"] = "Player not found."
		return result

	var offer := suggested_offer(player, club)
	var wanted_wage: int = maxi(MIN_WAGE, int(offer.get("wanted_wage", MIN_WAGE)))
	var wanted_years: int = clampi(int(offer.get("wanted_years", 1)), 1, MAX_YEARS)
	var age_cap: int = clampi(int(offer.get("max_years", max_contract_years(player))), 1, MAX_YEARS)
	var min_years: int = clampi(int(offer.get("min_years", 1)), 1, age_cap)
	var safe_years: int = int(years)
	var safe_wage_offer: int = int(wage_offer)

	result["wanted_wage"] = wanted_wage
	result["wanted_years"] = wanted_years
	result["max_years"] = age_cap
	result["min_years"] = min_years
	result["suggestion"] = renewal_summary(player, club)

	if safe_years < 1 or safe_years > MAX_YEARS:
		result["reason"] = "Contract length must be 1-%d years." % MAX_YEARS
		return result
	if safe_years > age_cap:
		result["reason"] = "At age %d, max contract length is %d year(s)." % [maxi(14, int(player.age)), age_cap]
		return result
	if safe_wage_offer < 0:
		result["reason"] = "Wage offer must be non-negative."
		return result
	# Players expect some term security, but allow one year of flexibility.
	if safe_years < min_years:
		result["reason"] = "Player wants at least %d year(s)." % min_years
		return result
	if safe_wage_offer < wanted_wage:
		result["reason"] = "Player wants at least %s/wk." % _money(wanted_wage)
		return result

	result["ok"] = true
	result["reason"] = ""
	return result


static func expiry_risk(player) -> String:
	## Risk label for contract expiry planning (age/morale/ambition aware).
	if player == null:
		return "none"
	var years: int = maxi(0, int(player.contract_years))
	if years <= 0:
		return "expired"
	if years == 1:
		return "high"

	var age: int = maxi(14, int(player.age))
	var morale: int = clampi(int(player.morale), 0, 100)
	var ambition := 50
	var loyalty := 50
	var personality = player.personality
	if typeof(personality) == TYPE_DICTIONARY:
		ambition = clampi(int(personality.get("ambition", 50)), 1, 99)
		loyalty = clampi(int(personality.get("loyalty", 50)), 1, 99)

	# Pressure score: how urgent renewal is beyond raw years remaining.
	var pressure := 0
	if age >= 30:
		pressure += 1
	if age >= 32:
		pressure += 1
	if ambition >= 72 and loyalty <= 40:
		pressure += 1
	if morale < 35:
		pressure += 1
	# High-overall players with 2 years left are a practical retention risk.
	var overall: int = clampi(int(player.overall), 1, 99)
	if overall >= 78 and years == 2:
		pressure += 1

	if years == 2:
		if pressure >= 2:
			return "high"
		return "medium"

	# 3+ years left: normally low, but volatile situations deserve a nudge.
	if years == 3 and pressure >= 3 and age >= 29:
		return "medium"
	return "low"


static func should_auto_renew(player, club) -> bool:
	## Conservative auto-renew heuristic for AI/season rollover.
	## No randomness; based on age, quality, contract state, and loyalty signals.
	if player == null or club == null:
		return false
	if int(player.contract_years) > 0:
		return false
	var age: int = maxi(14, int(player.age))
	var overall: int = clampi(int(player.overall), 1, 99)
	var potential: int = clampi(int(player.potential), overall, 99)
	var morale: int = clampi(int(player.morale), 0, 100)
	var loyalty := 50
	var ambition := 50
	var personality = player.personality
	if typeof(personality) == TYPE_DICTIONARY:
		loyalty = clampi(int(personality.get("loyalty", 50)), 1, 99)
		ambition = clampi(int(personality.get("ambition", 50)), 1, 99)

	# Players clearly on the way out.
	if age >= 35 and overall < 70:
		return false
	if age >= 33 and overall < 64:
		return false

	# Unhappy + disloyal players are unlikely to accept a quiet rollover.
	if morale < 25 and loyalty < 40 and ambition >= 60:
		return false

	if overall >= 62:
		return true
	if age <= 23 and potential >= overall + 4:
		return true
	# Loyal squad players can be retained as depth.
	if age <= 30 and overall >= 58 and loyalty >= 65:
		return true
	return false


static func _money(v: int) -> String:
	if v >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if v >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v
