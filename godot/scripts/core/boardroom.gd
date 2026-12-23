extends RefCounted
## Boardroom: funding requests, club facility upgrades and the effects those
## facilities have on training, youth development, medical recovery and
## matchday income. All state lives on the career (facilities,
## board_request_round, board_history) so it persists in every save format.

const FACILITY_ORDER := ["training", "youth", "medical", "stadium"]
const MAX_LEVEL := 3
const FUND_COOLDOWN := 3
const FUND_APPROVAL_CONFIDENCE := 55
const PARTIAL_APPROVAL_CONFIDENCE := 40
const UPGRADE_APPROVAL_CONFIDENCE := 40
const LEVEL_MULT := [1.0, 1.9, 3.2]

const FACILITIES := {
	"training": {"label": "Training Ground", "desc": "Weekly training development +12% per level.", "weight": 1.0},
	"youth": {"label": "Youth Academy", "desc": "Prospect development each week +15% per level.", "weight": 0.9},
	"medical": {"label": "Medical Centre", "desc": "Injured players recover 2 extra days per week per level.", "weight": 0.8},
	"stadium": {"label": "Stadium", "desc": "Matchday income +10% per level.", "weight": 1.4},
}


static func level(career, key: String) -> int:
	if not FACILITIES.has(key):
		return 0
	return clampi(int(career.facilities.get(key, 0)), 0, MAX_LEVEL)


static func upgrade_cost(club, key: String, current_level: int) -> int:
	if not FACILITIES.has(key) or current_level >= MAX_LEVEL:
		return 0
	var def: Dictionary = FACILITIES[key]
	var base: float = 600000.0 + float(int(club.reputation) * int(club.reputation)) * 200.0
	var raw: float = base * float(def["weight"]) * float(LEVEL_MULT[clampi(current_level, 0, LEVEL_MULT.size() - 1)])
	return int(round(raw / 50000.0)) * 50000


static func can_upgrade(career, key: String) -> Dictionary:
	if not FACILITIES.has(key):
		return {"ok": false, "reason": "Unknown facility."}
	if career.season_over():
		return {"ok": false, "reason": "The season is complete."}
	var lv: int = level(career, key)
	var club = career.current_club()
	var cost: int = upgrade_cost(club, key, lv)
	if lv >= MAX_LEVEL:
		return {"ok": false, "cost": 0, "level": lv, "reason": "%s is already at maximum level." % str(FACILITIES[key]["label"])}
	if int(club.board_confidence) < UPGRADE_APPROVAL_CONFIDENCE:
		return {"ok": false, "cost": cost, "level": lv, "reason": "The board will not approve investment while confidence is below %d%%." % UPGRADE_APPROVAL_CONFIDENCE}
	if int(club.budget) < cost:
		return {"ok": false, "cost": cost, "level": lv, "reason": "Not enough transfer budget (need %s more)." % _short_money(cost - int(club.budget))}
	return {"ok": true, "cost": cost, "level": lv, "reason": ""}


static func upgrade_facility(career, key: String) -> Dictionary:
	var check: Dictionary = can_upgrade(career, key)
	if not check["ok"]:
		return check
	var club = career.current_club()
	var cost: int = int(check["cost"])
	var lv: int = level(career, key)
	club.budget = int(club.budget) - cost
	career.facilities[key] = lv + 1
	club.fan_confidence = mini(100, int(club.fan_confidence) + 1)
	var text := "Boardroom: %s upgraded to level %d for %s." % [str(FACILITIES[key]["label"]), lv + 1, _short_money(cost)]
	_record(career, {"date": career.date_string(), "text": text, "kind": "facility", "facility": key, "level": lv + 1, "cost": cost})
	career.add_news(text)
	return {"ok": true, "cost": cost, "level": lv + 1, "text": text, "reason": ""}


static func request_amounts(career) -> Dictionary:
	var club = career.current_club()
	var transfer: int = maxi(250000, int(float(club.budget) * 0.20))
	transfer = int(round(float(transfer) / 50000.0)) * 50000
	var wage: int = maxi(5000, int(float(club.wage_budget) * 0.10))
	wage = int(round(float(wage) / 1000.0)) * 1000
	return {"transfer": transfer, "wage": wage}


static func can_request_funds(career) -> Dictionary:
	if career.season_over():
		return {"ok": false, "wait": 99, "reason": "The season is complete."}
	var round_idx: int = int(career.current_league().round_index)
	var last: int = int(career.board_request_round)
	if last >= 0 and round_idx - last < FUND_COOLDOWN:
		var wait: int = FUND_COOLDOWN - (round_idx - last)
		return {"ok": false, "wait": wait, "reason": "The board will review new funding requests in %d round(s)." % wait}
	return {"ok": true, "wait": 0, "reason": ""}


static func request_funds(career, kind: String) -> Dictionary:
	if kind != "transfer" and kind != "wage":
		return {"ok": false, "granted": 0, "reason": "Unknown request."}
	var check: Dictionary = can_request_funds(career)
	if not check["ok"]:
		return {"ok": false, "granted": 0, "reason": str(check["reason"])}
	var club = career.current_club()
	var round_idx: int = int(career.current_league().round_index)
	var amounts: Dictionary = request_amounts(career)
	var ask: int = int(amounts[kind])
	var conf: int = int(club.board_confidence)
	var granted := 0
	var note := ""
	if conf >= FUND_APPROVAL_CONFIDENCE:
		granted = ask
		club.board_confidence = maxi(0, conf - 2)
		note = "The board approved the request in full."
	elif conf >= PARTIAL_APPROVAL_CONFIDENCE:
		var half: float = float(ask) * 0.5
		granted = int(round(half / 1000.0)) * 1000
		if kind == "transfer":
			granted = int(round(half / 50000.0)) * 50000
		club.board_confidence = maxi(0, conf - 1)
		note = "The board approved half of the request."
	else:
		club.board_confidence = maxi(0, conf - 2)
		note = "The board rejected the request and questioned your spending plans."
	career.board_request_round = round_idx
	if granted > 0:
		if kind == "transfer":
			club.budget = int(club.budget) + granted
		else:
			club.wage_budget = int(club.wage_budget) + granted
	var label := "transfer budget" if kind == "transfer" else "wage budget"
	var text := ""
	if granted > 0:
		text = "Boardroom: %s added to the %s. %s" % [_short_money(granted), label, note]
	else:
		text = "Boardroom: request for more %s rejected. %s" % [label, note]
	_record(career, {"date": career.date_string(), "text": text, "kind": "funds", "request": kind, "granted": granted})
	career.add_news(text)
	return {"ok": granted > 0, "granted": granted, "text": text, "reason": "" if granted > 0 else note, "kind": kind, "wait": int(check["wait"])}


static func _record(career, entry: Dictionary) -> void:
	career.board_history.push_front(entry)
	if career.board_history.size() > 20:
		career.board_history.resize(20)


static func training_multiplier(career) -> float:
	return 1.0 + 0.12 * float(level(career, "training"))


static func youth_multiplier(career) -> float:
	return 1.0 + 0.15 * float(level(career, "youth"))


static func medical_recovery_days(career) -> int:
	return 2 + 2 * level(career, "medical")


static func matchday_multiplier(career) -> float:
	return 1.0 + 0.10 * float(level(career, "stadium"))


static func medical_weekly(world, career) -> Array:
	## Weekly medical update for the user's squad: injured players recover
	## faster with a better Medical Centre and fit players get a small boost.
	var lines: Array = []
	var days: int = medical_recovery_days(career)
	var bonus: int = level(career, "medical")
	for pid in career.current_club().player_ids:
		var p = world.players.get(pid)
		if p == null:
			continue
		if int(p.injury_days) > 0:
			p.injury_days = maxi(0, int(p.injury_days) - days)
			if int(p.injury_days) == 0:
				lines.append("Medical: %s has recovered and is available again." % p.short_name())
		elif bonus > 0:
			p.fitness = mini(100, int(p.fitness) + bonus)
	return lines


static func _short_money(v: int) -> String:
	var a: int = absi(v)
	if a >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if a >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v
