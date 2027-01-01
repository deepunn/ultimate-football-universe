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
const BORROW_MIN_CONFIDENCE := 50
const STADIUM_EXPANSION_MIN_CONFIDENCE := 60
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
	if club == null or not FACILITIES.has(key) or current_level >= MAX_LEVEL:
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
	var club = career.current_club()
	if club == null:
		return {"ok": false, "reason": "No active club."}
	var lv: int = level(career, key)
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
	if club == null:
		return {"transfer": 250000, "wage": 5000}
	var transfer: int = maxi(250000, int(float(club.budget) * 0.20))
	transfer = int(round(float(transfer) / 50000.0)) * 50000
	var wage: int = maxi(5000, int(float(club.wage_budget) * 0.10))
	wage = int(round(float(wage) / 1000.0)) * 1000
	return {"transfer": transfer, "wage": wage}


static func can_request_funds(career) -> Dictionary:
	if career.season_over():
		return {"ok": false, "wait": 99, "reason": "The season is complete."}
	var league = career.current_league()
	if league == null:
		return {"ok": false, "wait": 99, "reason": "No active league."}
	var round_idx: int = int(league.round_index)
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
		return {"ok": false, "granted": 0, "reason": str(check["reason"]), "wait": int(check.get("wait", 0))}
	var club = career.current_club()
	if club == null:
		return {"ok": false, "granted": 0, "reason": "No active club."}
	var league = career.current_league()
	if league == null:
		return {"ok": false, "granted": 0, "reason": "No active league."}
	var round_idx: int = int(league.round_index)
	var amounts: Dictionary = request_amounts(career)
	var ask: int = maxi(0, int(amounts.get(kind, 0)))
	var conf: int = clampi(int(club.board_confidence), 0, 100)
	var granted := 0
	var note := ""
	if conf >= FUND_APPROVAL_CONFIDENCE:
		granted = ask
		club.board_confidence = maxi(0, conf - 2)
		note = "The board approved the full request but expects responsible use of the funds."
	elif conf >= PARTIAL_APPROVAL_CONFIDENCE:
		var half: float = float(ask) * 0.5
		if kind == "transfer":
			granted = int(round(half / 50000.0)) * 50000
		else:
			granted = int(round(half / 1000.0)) * 1000
		if granted <= 0:
			granted = mini(ask, 50000 if kind == "transfer" else 1000)
		granted = mini(granted, ask)
		club.board_confidence = maxi(0, conf - 1)
		note = "The board approved a reduced package and asked for clearer justification."
	else:
		club.board_confidence = maxi(0, conf - 2)
		note = "The board rejected the request, citing low confidence in the current plan."
	career.board_request_round = round_idx
	if granted > 0:
		if kind == "transfer":
			club.budget = int(club.budget) + granted
		else:
			club.wage_budget = int(club.wage_budget) + granted
	var label := "transfer budget" if kind == "transfer" else "weekly wage budget"
	var text := ""
	if granted > 0:
		text = "Boardroom: approved %s for the %s. %s" % [_short_money(granted), label, note]
	else:
		text = "Boardroom: declined the %s request. %s" % [label, note]
	_record(career, {"date": career.date_string(), "text": text, "kind": "funds", "request": kind, "granted": granted, "confidence": int(club.board_confidence)})
	career.add_news(text)
	return {"ok": granted > 0, "granted": granted, "text": text, "reason": "" if granted > 0 else note, "kind": kind, "wait": 0}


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
	if career == null or world == null:
		return lines
	var club = career.current_club()
	if club == null:
		return lines
	var days: int = maxi(1, medical_recovery_days(career))
	var bonus: int = level(career, "medical")
	for pid in club.player_ids:
		var p = world.players.get(pid)
		if p == null:
			continue
		if int(p.injury_days) > 0:
			p.injury_days = maxi(0, int(p.injury_days) - days)
			if int(p.injury_days) == 0:
				lines.append("Boardroom: Medical Centre reports %s has recovered and is available for selection." % p.short_name())
		elif bonus > 0 and int(p.fitness) < 100:
			p.fitness = mini(100, int(p.fitness) + bonus)
	return lines


static func _short_money(v: int) -> String:
	var a: int = absi(v)
	if a >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if a >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v


## ------------------------------------------------------------------ Debt system

static func debt_level(career) -> Dictionary:
	## Current debt state for the user's club.
	if career == null:
		return {"debt": 0, "interest_rate": 0.015, "weekly_interest": 0, "sustainable": true, "max_debt": 0, "headroom": 0}
	var club = career.current_club()
	if club == null:
		return {"debt": 0, "interest_rate": 0.015, "weekly_interest": 0, "sustainable": true, "max_debt": 0, "headroom": 0}
	var debt: int = maxi(0, int(career.club_debt.get(club.id, 0)))
	var interest_rate: float = 0.015 # 1.5% per week on outstanding debt
	var weekly_interest: int = int(round(float(debt) * interest_rate))
	var max_debt: int = maxi(0, int(club.reputation) * 250000)
	return {
		"debt": debt,
		"interest_rate": interest_rate,
		"weekly_interest": weekly_interest,
		"max_debt": max_debt,
		"headroom": maxi(0, max_debt - debt),
		"sustainable": debt <= max_debt,
	}


static func borrow_money(career, amount: int) -> Dictionary:
	## Borrow money from the board/bank. Board confidence must be sufficient.
	## Debt cannot exceed the club's sustainability limit.
	if career.season_over():
		return {"ok": false, "granted": 0, "reason": "The season is complete."}
	amount = maxi(0, int(amount))
	if amount <= 0:
		return {"ok": false, "granted": 0, "reason": "Enter a positive amount to borrow."}
	var club = career.current_club()
	if club == null:
		return {"ok": false, "granted": 0, "reason": "No active club."}
	var d: Dictionary = debt_level(career)
	var debt: int = int(d.get("debt", 0))
	var headroom: int = int(d.get("headroom", 0))
	var interest_rate: float = float(d.get("interest_rate", 0.015))
	if headroom <= 0:
		return {"ok": false, "granted": 0, "reason": "The club has reached its debt limit. Repay existing debt before borrowing more."}
	if int(club.board_confidence) < BORROW_MIN_CONFIDENCE:
		return {"ok": false, "granted": 0, "reason": "The board will not approve borrowing while confidence is below %d%%." % BORROW_MIN_CONFIDENCE}
	var requested: int = mini(amount, headroom)
	var rounded: int = int(floor(float(requested) / 50000.0)) * 50000
	if rounded <= 0:
		# Allow borrowing the remaining headroom when it is below a 50k step.
		rounded = int(floor(float(requested) / 1000.0)) * 1000
	if rounded <= 0:
		return {"ok": false, "granted": 0, "reason": "Minimum borrowing amount is €1K."}
	amount = mini(rounded, headroom)
	club.budget = int(club.budget) + amount
	var new_debt: int = debt + amount
	career.club_debt[club.id] = new_debt
	club.board_confidence = maxi(0, int(club.board_confidence) - 1)
	var weekly_interest: int = int(round(float(new_debt) * interest_rate))
	var text := "Boardroom: approved a %s loan. Outstanding debt is now %s (weekly service %s)." % [_short_money(amount), _short_money(new_debt), _short_money(weekly_interest)]
	_record(career, {"date": career.date_string(), "text": text, "kind": "debt", "action": "borrow", "amount": amount, "debt": new_debt})
	career.add_news(text)
	return {"ok": true, "granted": amount, "text": text, "reason": "", "debt": new_debt}


static func repay_debt(career, amount: int) -> Dictionary:
	## Repay debt from the transfer budget.
	if career.season_over():
		return {"ok": false, "repaid": 0, "reason": "The season is complete."}
	amount = maxi(0, int(amount))
	if amount <= 0:
		return {"ok": false, "repaid": 0, "reason": "Enter a positive amount to repay."}
	var club = career.current_club()
	if club == null:
		return {"ok": false, "repaid": 0, "reason": "No active club."}
	var d: Dictionary = debt_level(career)
	var debt: int = int(d.get("debt", 0))
	if debt <= 0:
		return {"ok": false, "repaid": 0, "reason": "There is no outstanding debt to repay."}
	amount = mini(amount, debt)
	if int(club.budget) < amount:
		return {"ok": false, "repaid": 0, "reason": "Not enough transfer budget to repay %s." % _short_money(amount)}
	club.budget = int(club.budget) - amount
	var remaining: int = debt - amount
	if remaining <= 0:
		career.club_debt.erase(club.id)
		remaining = 0
	else:
		career.club_debt[club.id] = remaining
	if remaining == 0:
		club.board_confidence = mini(100, int(club.board_confidence) + 1)
	var balance_text := "Outstanding balance cleared." if remaining == 0 else "Outstanding balance: %s." % _short_money(remaining)
	var text := "Boardroom: repaid %s of club debt. %s" % [_short_money(amount), balance_text]
	_record(career, {"date": career.date_string(), "text": text, "kind": "debt", "action": "repay", "amount": amount, "debt": remaining})
	career.add_news(text)
	return {"ok": true, "repaid": amount, "text": text, "reason": "", "debt": remaining}


static func apply_debt_interest(career) -> Array:
	## Weekly debt review. Interest is already charged through the club ledger;
	## this check only reports pressure when debt becomes unsustainable and does
	## not mutate budget or debt to avoid double-counting (it may adjust board
	## confidence as a pressure signal).
	## Note: intended to be called by the career weekly tick if this pressure
	## signal is desired; it remains safe to call (no-op when no debt/club).
	var lines: Array = []
	if career == null:
		return lines
	var club = career.current_club()
	if club == null:
		return lines
	var info: Dictionary = debt_level(career)
	var debt: int = int(info.get("debt", 0))
	if debt <= 0:
		return lines
	var max_safe: int = int(info.get("max_debt", 0))
	var weekly_interest: int = int(info.get("weekly_interest", 0))
	if not bool(info.get("sustainable", true)):
		club.board_confidence = maxi(0, int(club.board_confidence) - 1)
		var text := "Boardroom: concern is rising as debt reached %s, above the sustainable %s level." % [_short_money(debt), _short_money(max_safe)]
		_record(career, {"date": career.date_string(), "text": text, "kind": "debt", "action": "warning", "amount": debt})
		lines.append(text)
	elif weekly_interest > 0 and int(club.budget) < weekly_interest:
		lines.append("Boardroom: weekly debt service is %s and cash is tight." % _short_money(weekly_interest))
	return lines


## ------------------------------------------------------------------ Sponsorship system

static func sponsorships(career) -> Array:
	## List of active sponsorship deals for the user's club.
	if career == null:
		return []
	var club = career.current_club()
	if club == null:
		return []
	var raw = career.club_sponsorships.get(club.id, [])
	if not (raw is Array):
		return []
	var cleaned: Array = []
	for item in raw:
		if not (item is Dictionary):
			continue
		var deal: Dictionary = (item as Dictionary).duplicate()
		var weeks: int = maxi(0, int(deal.get("weeks_left", 0)))
		var weekly: int = maxi(0, int(deal.get("weekly", 0)))
		if weeks <= 0 or weekly <= 0:
			continue
		deal["weeks_left"] = weeks
		deal["weekly"] = weekly
		deal["tier"] = clampi(int(deal.get("tier", 1)), 1, 5)
		deal["tier_label"] = str(deal.get("tier_label", _sponsorship_tier_label(int(deal["tier"]))))
		cleaned.append(deal)
	return cleaned


static func sponsorship_slots(career) -> int:
	## Maximum concurrent sponsorships based on stadium capacity and reputation.
	if career == null:
		return 0
	var club = career.current_club()
	if club == null:
		return 0
	var base: int = 1 + int(int(club.reputation) / 30)
	var cap_bonus: int = int(int(club.stadium_capacity) / 10000)
	return clampi(base + cap_bonus, 1, 6)


static func _sponsorship_tier_label(tier: int) -> String:
	match tier:
		1: return "Local"
		2: return "Regional"
		3: return "National"
		4: return "Continental"
		5: return "Global"
	return "Commercial"


static func negotiate_sponsorship(career, tier: int) -> Dictionary:
	## Negotiate a new sponsorship deal. Tier 1=local, 2=regional, 3=national, 4=continental, 5=global.
	## Higher tiers pay more but require stronger board confidence and last fewer weeks.
	if career == null:
		return {"ok": false, "granted": 0, "reason": "No active career."}
	var club = career.current_club()
	if club == null:
		return {"ok": false, "granted": 0, "reason": "No active club."}
	if career.season_over():
		return {"ok": false, "granted": 0, "reason": "The season is complete."}
	tier = clampi(int(tier), 1, 5)
	var existing_raw = career.club_sponsorships.get(club.id, [])
	var existing: Array = []
	if existing_raw is Array:
		for item in existing_raw:
			if not (item is Dictionary):
				continue
			var d: Dictionary = (item as Dictionary).duplicate()
			var weeks_left: int = maxi(0, int(d.get("weeks_left", 0)))
			var weekly_val: int = maxi(0, int(d.get("weekly", 0)))
			if weeks_left <= 0 or weekly_val <= 0:
				continue
			d["weeks_left"] = weeks_left
			d["weekly"] = weekly_val
			d["tier"] = clampi(int(d.get("tier", 1)), 1, 5)
			d["tier_label"] = str(d.get("tier_label", _sponsorship_tier_label(int(d["tier"]))))
			existing.append(d)
	var slots: int = sponsorship_slots(career)
	if existing.size() >= slots:
		return {"ok": false, "granted": 0, "reason": "All sponsorship slots are filled (%d/%d). Wait for a deal to expire." % [existing.size(), slots]}
	var min_conf: int = 40 + tier * 10
	if int(club.board_confidence) < min_conf:
		return {"ok": false, "granted": 0, "reason": "The board needs at least %d%% confidence for a %s sponsorship." % [min_conf, _sponsorship_tier_label(tier).to_lower()]}

	# Base weekly payment scales with tier and reputation.
	var rep: float = float(int(club.reputation))
	var base_weekly: float = 0.0
	var duration: int = 0
	match tier:
		1:
			base_weekly = rep * 40.0
			duration = 12
		2:
			base_weekly = rep * 80.0
			duration = 10
		3:
			base_weekly = rep * 150.0
			duration = 8
		4:
			base_weekly = rep * 280.0
			duration = 6
		5:
			base_weekly = rep * 500.0
			duration = 4

	var weekly: int = maxi(5000, int(round(base_weekly / 5000.0)) * 5000)
	var deal: Dictionary = {
		"tier": tier,
		"weekly": weekly,
		"weeks_left": duration,
		"started": career.date_string(),
		"tier_label": _sponsorship_tier_label(tier),
	}
	existing.push_back(deal)
	career.club_sponsorships[club.id] = existing
	club.board_confidence = maxi(0, int(club.board_confidence) - 1)
	var text := "Boardroom: secured a %s sponsorship worth %s per week for %d weeks." % [deal["tier_label"].to_lower(), _short_money(weekly), duration]
	_record(career, {"date": career.date_string(), "text": text, "kind": "sponsorship", "tier": tier, "weekly": weekly, "weeks_left": duration})
	career.add_news(text)
	return {"ok": true, "granted": weekly, "text": text, "tier": tier, "weeks_left": duration, "reason": ""}


static func sponsorship_income_total(career) -> int:
	## Weekly income from active sponsorship deals (read-only; does not advance weeks).
	if career == null:
		return 0
	var club = career.current_club()
	if club == null:
		return 0
	var raw = career.club_sponsorships.get(club.id, [])
	if not (raw is Array):
		return 0
	var total: int = 0
	for item in raw:
		if not (item is Dictionary):
			continue
		var deal: Dictionary = item
		var weeks: int = maxi(0, int(deal.get("weeks_left", 0)))
		var weekly: int = maxi(0, int(deal.get("weekly", 0)))
		if weeks <= 0 or weekly <= 0:
			continue
		total += weekly
	return total


static func apply_sponsorship_income(career) -> int:
	## Advance active deals by one week and return the income that is due.
	## The caller credits the club budget through the weekly ledger; this
	## function does not touch the budget itself (crediting here would double
	## count the deal in the ledger).
	if career == null:
		return 0
	var club = career.current_club()
	if club == null:
		return 0
	var raw = career.club_sponsorships.get(club.id, [])
	if not (raw is Array):
		career.club_sponsorships[club.id] = []
		return 0
	var total: int = 0
	var still_active: Array = []
	for item in raw:
		if not (item is Dictionary):
			continue
		var deal: Dictionary = (item as Dictionary).duplicate()
		var weeks: int = maxi(0, int(deal.get("weeks_left", 0)))
		var weekly: int = maxi(0, int(deal.get("weekly", 0)))
		if weeks <= 0 or weekly <= 0:
			continue
		weeks -= 1
		deal["weeks_left"] = weeks
		deal["weekly"] = weekly
		deal["tier"] = clampi(int(deal.get("tier", 1)), 1, 5)
		deal["tier_label"] = str(deal.get("tier_label", _sponsorship_tier_label(int(deal["tier"]))))
		total += weekly
		if weeks > 0:
			still_active.push_back(deal)
	career.club_sponsorships[club.id] = still_active
	return total


## ------------------------------------------------------------------ Stadium expansion

static func stadium_expansion_weeks(seats: int) -> int:
	## Construction time: 4 weeks per started 5000 seats (minimum 4 weeks).
	return maxi(4, int(ceil(float(maxi(1, seats)) / 5000.0)) * 4)


static func stadium_expand(career, seats: int) -> Dictionary:
	## Order a stadium expansion of `seats`. The cost is paid now and the new
	## seats open when construction finishes (see advance_stadium_projects).
	if career.season_over():
		return {"ok": false, "added": 0, "reason": "The season is complete."}
	seats = maxi(0, int(seats))
	if seats <= 0:
		return {"ok": false, "added": 0, "reason": "Enter a positive number of seats."}
	seats = mini(seats, 50000)
	var club = career.current_club()
	if club == null:
		return {"ok": false, "added": 0, "reason": "No active club."}
	if int(club.board_confidence) < STADIUM_EXPANSION_MIN_CONFIDENCE:
		return {"ok": false, "added": 0, "reason": "The board needs at least %d%% confidence to approve stadium expansion." % STADIUM_EXPANSION_MIN_CONFIDENCE}
	if not (career.stadium_projects is Array):
		career.stadium_projects = []
	var pending: int = stadium_projects_seats(career)
	if pending > 0:
		return {"ok": false, "added": 0, "reason": "A stadium expansion is already under construction (%d seats remaining to deliver)." % pending}
	var current_cap: int = maxi(0, int(club.stadium_capacity))
	var cost_per_seat: float = 1500.0 + float(int(club.reputation)) * 10.0
	var cost: int = int(round(float(seats) * cost_per_seat / 50000.0)) * 50000
	if cost <= 0:
		cost = 50000
	if int(club.budget) < cost:
		return {"ok": false, "added": 0, "reason": "Not enough transfer budget (need %s more)." % _short_money(cost - int(club.budget))}
	var weeks: int = stadium_expansion_weeks(seats)
	club.budget = int(club.budget) - cost
	club.board_confidence = maxi(0, int(club.board_confidence) - 1)
	career.stadium_projects.push_back({"seats": seats, "weeks_left": weeks, "ordered": career.date_string(), "cost": cost})
	var text := "Boardroom: approved a %d-seat stadium expansion for %s. Construction will complete in %d weeks (current capacity %d)." % [seats, _short_money(cost), weeks, current_cap]
	_record(career, {"date": career.date_string(), "text": text, "kind": "stadium", "seats": seats, "cost": cost, "weeks": weeks})
	career.add_news(text)
	return {"ok": true, "added": 0, "ordered": seats, "cost": cost, "weeks": weeks, "text": text, "reason": ""}


static func advance_stadium_projects(career) -> Array:
	## Advance stadium construction by one week. Finished projects add their
	## seats to the club's stadium. Returns news lines for finished projects.
	var lines: Array = []
	if not (career.stadium_projects is Array) or career.stadium_projects.is_empty():
		return lines
	var club = career.current_club()
	if club == null:
		return lines
	var still_building: Array = []
	for proj in career.stadium_projects:
		if not (proj is Dictionary):
			continue
		var seats: int = maxi(0, int(proj.get("seats", 0)))
		if seats <= 0:
			continue
		var weeks: int = int(proj.get("weeks_left", 0)) - 1
		if weeks <= 0:
			club.stadium_capacity = maxi(0, int(club.stadium_capacity)) + seats
			club.fan_confidence = mini(100, int(club.fan_confidence) + 1)
			var text := "Boardroom: stadium expansion completed. Capacity increased by %d seats to %d." % [seats, int(club.stadium_capacity)]
			_record(career, {"date": career.date_string(), "text": text, "kind": "stadium_complete", "seats": seats, "capacity": int(club.stadium_capacity)})
			career.add_news(text)
			lines.append(text)
		else:
			var clean: Dictionary = (proj as Dictionary).duplicate()
			clean["weeks_left"] = weeks
			clean["seats"] = seats
			still_building.push_back(clean)
	career.stadium_projects = still_building
	return lines


static func stadium_projects_seats(career) -> int:
	## Seats currently under construction.
	var total: int = 0
	if career.stadium_projects is Array:
		for proj in career.stadium_projects:
			if proj is Dictionary and int(proj.get("weeks_left", 0)) > 0:
				total += maxi(0, int(proj.get("seats", 0)))
	return total


## ------------------------------------------------------------------ Enhanced broadcasting

static func broadcasting_income(career) -> int:
	## Weekly broadcast revenue based on league tier and club reputation.
	var club = career.current_club()
	var league = career.current_league()
	if club == null or league == null:
		return 0
	var tier: int = int(league.tier)
	var rep: float = float(maxi(0, int(club.reputation)))
	# Base per tier (higher tier = more TV money).
	var base: float = 0.0
	match tier:
		1: base = rep * 90.0
		2: base = rep * 55.0
		3: base = rep * 35.0
		4: base = rep * 22.0
		_: base = rep * 15.0
	# Performance bonus: top half of table gets extra.
	var table: Array = career.league_table()
	var total: int = maxi(1, table.size())
	var user_pos: int = total + 1
	for row in table:
		if row is Dictionary and str(row.get("club_id", "")) == str(club.id):
			user_pos = int(row.get("pos", user_pos))
			break
	var perf_bonus: float = 0.0
	if total > 0 and user_pos >= 1 and user_pos <= int(ceil(float(total) / 2.0)):
		perf_bonus = rep * 20.0
	return maxi(0, int(round((base + perf_bonus) / 5000.0)) * 5000)
