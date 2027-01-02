extends RefCounted
## Stadium commercial operations: ticket pricing and demand, VIP/hospitality,
## club shop/merchandise, advertising hoardings, memberships and operating
## costs. The core gate revenue keeps the existing stadium facility multiplier
## (Boardroom.matchday_multiplier), so upgrading the stadium still raises
## matchday income by the documented 10% per level.

const Boardroom = preload("res://scripts/core/boardroom.gd")
const Fans = preload("res://scripts/core/fans.gd")

const MAX_LEVEL := 3
const MIN_TICKET_PRICE := 5
const MAX_TICKET_PRICE := 100
const BASE_TICKET_PRICE := 10
const UPGRADE_MULT := [1.0, 2.0, 3.5]
const UPGRADE_BOARD_CONFIDENCE := 40

const FACILITIES := {
	"vip": {
		"label": "VIP & Hospitality",
		"desc": "Hospitality boxes and premium seating raise home matchday revenue.",
		"state_key": "vip_level",
		"base_cost": 300000,
		"weekly_cost": 4000,
	},
	"shop": {
		"label": "Club Shop",
		"desc": "Merchandise sales add revenue on every home matchday.",
		"state_key": "shop_level",
		"base_cost": 180000,
		"weekly_cost": 2500,
	},
	"advertising": {
		"label": "Advertising Hoardings",
		"desc": "Stadium advertising deals grow with the club's reputation.",
		"state_key": "advertising_level",
		"base_cost": 220000,
		"weekly_cost": 1500,
	},
}


static func ensure(career) -> Dictionary:
	if career == null:
		return {}
	var raw = career.get("stadium_commercial")
	var state: Dictionary = raw if raw is Dictionary else {}
	if not state.has("ticket_price"):
		state["ticket_price"] = BASE_TICKET_PRICE
	state["ticket_price"] = clampi(int(state.get("ticket_price", BASE_TICKET_PRICE)), MIN_TICKET_PRICE, MAX_TICKET_PRICE)
	for key in FACILITIES.keys():
		var sk: String = str(FACILITIES[key]["state_key"])
		state[sk] = clampi(int(state.get(sk, 0)), 0, MAX_LEVEL)
	if not (state.get("history") is Array):
		state["history"] = []
	state["last_attendance"] = maxi(0, int(state.get("last_attendance", 0)))
	state["membership_enabled"] = bool(state.get("membership_enabled", false))
	career.set("stadium_commercial", state)
	return state


static func level(career, key: String) -> int:
	if not FACILITIES.has(key):
		return 0
	var state := ensure(career)
	return clampi(int(state.get(str(FACILITIES[key]["state_key"]), 0)), 0, MAX_LEVEL)


static func memberships_enabled(career) -> bool:
	if career == null:
		return false
	return bool(ensure(career).get("membership_enabled", false))


static func set_memberships_enabled(career, enabled: bool) -> Dictionary:
	## Membership income is opt-in so the baseline matchday formula stays
	## exact (capacity * 10 * stadium multiplier) until the club launches it.
	if career == null:
		return {"ok": false, "reason": "No active career."}
	var state := ensure(career)
	var flag: bool = bool(enabled)
	var old: bool = bool(state.get("membership_enabled", false))
	state["membership_enabled"] = flag
	if old != flag:
		state["history"].push_front({"date": str(career.date_string()), "event": "memberships", "enabled": flag})
		if state["history"].size() > 30:
			state["history"].resize(30)
	return {"ok": true, "enabled": flag, "reason": ""}


static func ticket_price(career) -> int:
	return clampi(int(ensure(career).get("ticket_price", BASE_TICKET_PRICE)), MIN_TICKET_PRICE, MAX_TICKET_PRICE)


static func set_ticket_price(career, price) -> Dictionary:
	if career == null:
		return {"ok": false, "reason": "No active career."}
	var p: int = int(price)
	if p < MIN_TICKET_PRICE or p > MAX_TICKET_PRICE:
		return {"ok": false, "reason": "Ticket price must be between €%d and €%d." % [MIN_TICKET_PRICE, MAX_TICKET_PRICE]}
	var state := ensure(career)
	var old: int = int(state.get("ticket_price", BASE_TICKET_PRICE))
	state["ticket_price"] = p
	if old != p:
		state["history"].push_front({"date": str(career.date_string()), "event": "ticket_price", "from": old, "to": p})
		if state["history"].size() > 30:
			state["history"].resize(30)
	return {"ok": true, "price": p, "previous": old, "reason": ""}


static func upgrade_cost(career, key: String) -> int:
	if not FACILITIES.has(key) or career == null:
		return 0
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return 0
	var lv: int = level(career, key)
	if lv >= MAX_LEVEL:
		return 0
	var def: Dictionary = FACILITIES[key]
	var rep_scale: float = clampf(float(int(club.reputation)) / 55.0, 0.6, 2.2)
	var raw: float = float(int(def["base_cost"])) * rep_scale * float(UPGRADE_MULT[clampi(lv, 0, UPGRADE_MULT.size() - 1)])
	return maxi(50000, int(round(raw / 50000.0)) * 50000)


static func can_upgrade(career, key: String) -> Dictionary:
	if career == null or not FACILITIES.has(key):
		return {"ok": false, "reason": "Unknown commercial facility.", "cost": 0, "level": 0}
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return {"ok": false, "reason": "No active club.", "cost": 0, "level": 0}
	var lv: int = level(career, key)
	var cost: int = upgrade_cost(career, key)
	if lv >= MAX_LEVEL:
		return {"ok": false, "reason": "%s is already at maximum level." % str(FACILITIES[key]["label"]), "cost": cost, "level": lv}
	if int(club.board_confidence) < UPGRADE_BOARD_CONFIDENCE:
		return {"ok": false, "reason": "The board will not approve investment while confidence is below %d%%." % UPGRADE_BOARD_CONFIDENCE, "cost": cost, "level": lv}
	if int(club.budget) < cost:
		return {"ok": false, "reason": "Not enough transfer budget (need %s more)." % _short_money(cost - int(club.budget)), "cost": cost, "level": lv}
	return {"ok": true, "reason": "", "cost": cost, "level": lv}


static func upgrade_facility(career, key: String) -> Dictionary:
	var check: Dictionary = can_upgrade(career, key)
	if not bool(check["ok"]):
		return check
	var club = career.current_club()
	var cost: int = int(check["cost"])
	var lv: int = int(check["level"])
	var state := ensure(career)
	club.budget = int(club.budget) - cost
	state[str(FACILITIES[key]["state_key"])] = lv + 1
	club.fan_confidence = mini(100, int(club.fan_confidence) + 1)
	state["history"].push_front({"date": str(career.date_string()), "event": "upgrade", "key": key, "level": lv + 1, "cost": cost})
	if state["history"].size() > 30:
		state["history"].resize(30)
	var text := "Commercial: %s upgraded to level %d for %s." % [str(FACILITIES[key]["label"]), lv + 1, _short_money(cost)]
	career.add_news(text)
	return {"ok": true, "cost": cost, "level": lv + 1, "text": text, "reason": ""}


static func attendance_factor(career) -> float:
	## Matchday demand: 1.0 at the baseline €10 ticket when fan confidence is
	## at least 50; lower when prices rise or supporter trust falls.
	if career == null:
		return 1.0
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return 1.0
	var price: int = ticket_price(career)
	var fan_conf: int = clampi(int(club.fan_confidence), 0, 100)
	var fan_mod: float = clampf(float(fan_conf - 50) / 200.0, -0.25, 0.15)
	var price_penalty: float = maxf(0.0, float(price - BASE_TICKET_PRICE)) * 0.03
	var price_bonus: float = maxf(0.0, float(BASE_TICKET_PRICE - price)) * 0.008
	return clampf(1.0 + fan_mod - price_penalty + price_bonus, 0.25, 1.0)


static func attendance(career) -> int:
	if career == null:
		return 0
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return 0
	var cap: int = maxi(0, int(club.stadium_capacity))
	return clampi(int(round(float(cap) * attendance_factor(career))), 0, cap)


static func operating_costs(career) -> int:
	if career == null:
		return 0
	var total := 0
	for key in FACILITIES.keys():
		total += level(career, key) * int(FACILITIES[key].get("weekly_cost", 0))
	return total


static func matchday_breakdown(career) -> Dictionary:
	## Full home matchday revenue. `total` is what career._weekly_finances
	## puts into the ledger as matchday income.
	if career == null:
		return {"gate": 0, "vip": 0, "shop": 0, "advertising": 0, "membership": 0, "total": 0, "attendance": 0, "capacity": 0}
	var club = career.current_club() if career.has_method("current_club") else null
	if club == null:
		return {"gate": 0, "vip": 0, "shop": 0, "advertising": 0, "membership": 0, "total": 0, "attendance": 0, "capacity": 0}
	var state := ensure(career)
	var cap: int = maxi(0, int(club.stadium_capacity))
	var factor: float = attendance_factor(career)
	var att: int = clampi(int(round(float(cap) * factor)), 0, cap)
	var price: int = ticket_price(career)
	var mult: float = Boardroom.matchday_multiplier(career)
	# Preserve the original base gate formula exactly at the default €10 price
	# with full demand: capacity * 10 * stadium multiplier.
	var gate: int = int(float(att) * float(price) * mult)
	var vip: int = int(round(float(att) * float(level(career, "vip")) * 2.5 * mult))
	var shop: int = int(round(float(att) * float(level(career, "shop")) * 1.2))
	var advertising: int = int(round(float(int(club.reputation)) * float(level(career, "advertising")) * 250.0))
	var fan_state: Dictionary = Fans.ensure(career)
	var members: int = maxi(0, int(fan_state.get("members", 0)))
	var membership_price: int = maxi(1, int(fan_state.get("membership_price", 25)))
	var membership := 0
	if bool(state.get("membership_enabled", false)):
		membership = int(round(float(members) * float(membership_price) / 52.0))
	var total: int = maxi(0, gate + vip + shop + advertising + membership)
	state["last_attendance"] = att
	return {
		"gate": gate, "vip": vip, "shop": shop, "advertising": advertising,
		"membership": membership, "total": total, "attendance": att,
		"capacity": cap, "occupancy": factor, "ticket_price": price,
	}


static func _short_money(v: int) -> String:
	var a: int = absi(v)
	if a >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if a >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v
