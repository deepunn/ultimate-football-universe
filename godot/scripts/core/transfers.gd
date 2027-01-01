extends RefCounted
## Transfer market v1: instant transfers between clubs with asking price,
## budget, wage-budget and squad-size rules. Mutates the world in place.

const Rng = preload("res://scripts/core/rng.gd")
const WINDOW_MONTHS := [1, 7, 8]
const COUNTER_RATIO := 0.93
const LOWBALL_RATIO := 0.80
const MIN_SQUAD := 16
const MAX_SQUAD := 30
const MAX_AI_SQUAD := 28


static func wage_bill(world, club) -> int:
	if world == null or club == null:
		return 0
	var total := 0
	for pid in club.player_ids:
		if world.players.has(pid):
			total += int(world.players[pid].wage)
	return total


static func asking_price(world, player) -> int:
	## Fee an AI club demands for the player.
	## Prices scale with squad importance, contract length, age/potential premium,
	## club reputation and market desirability, so top clubs don't sell stars cheaply.
	if player == null:
		return 0
	var base: float = float(player.value)
	var club = world.clubs.get(player.club_id) if world != null else null
	var club_rep: float = float(club.reputation) if club != null else 60.0
	var mult: float = 1.15  # baseline seller margin
	# Squad importance: key players cost more.
	if club != null and world != null and club.player_ids is Array:
		var better: int = 0
		var total: int = 0
		for pid in club.player_ids:
			var p2 = world.players.get(pid)
			if p2 == null or str(p2.position) == "GK":
				continue
			total += 1
			if int(p2.overall) > int(player.overall):
				better += 1
		var role_weight: float = 1.0
		match str(player.position):
			"ST", "AMC", "GK":
				role_weight = 1.10
			"DC", "DM", "MC":
				role_weight = 1.05
		mult *= role_weight
		if total > 0 and float(better) / float(total) < 0.25:
			mult += 0.20  # top-tier at this club
		elif total > 0 and float(better) / float(total) < 0.50:
			mult += 0.10
	# Contract: long deals protect the club; expiring contracts are cheaper.
	var cy: int = int(player.contract_years)
	if cy >= 4:
		mult += 0.15
	elif cy >= 2:
		mult += 0.05
	elif cy <= 1:
		mult -= 0.10
	# Age / potential: prime-age and high-potential players command a premium.
	var age: int = int(player.age)
	var pot: int = int(player.potential)
	if age >= 22 and age <= 27:
		mult += 0.10
	elif age >= 28 and age <= 31:
		mult -= 0.05
	elif age > 31:
		mult -= 0.15
	if pot - int(player.overall) >= 8:
		mult += 0.12
	elif pot - int(player.overall) >= 4:
		mult += 0.05
	# Club reputation premium: bigger clubs ask more.
	if club_rep >= 80.0:
		mult += 0.12
	elif club_rep >= 65.0:
		mult += 0.05
	elif club_rep <= 45.0:
		mult -= 0.08
	# Morale/form: happy in-form players are harder to prise away.
	if int(player.morale) >= 75:
		mult += 0.04
	mult = clampf(mult, 0.55, 2.20)
	return int(maxf(1.0, base * mult) / 1000.0) * 1000


static func sell_fee(player) -> int:
	## Fee your club receives when selling the player.
	return int(float(player.value) * 0.85 / 1000.0) * 1000


static func can_buy(world, buyer, player, career_or_loans = null) -> Dictionary:
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	if world == null or buyer == null:
		return {"ok": false, "reason": "Club not found."}
	var loan_reason: String = _loan_block_reason(str(player.id), career_or_loans, player)
	if loan_reason != "":
		return {"ok": false, "reason": loan_reason}
	if str(player.club_id) == str(buyer.id):
		return {"ok": false, "reason": "Already at your club."}
	if str(player.club_id) == "":
		return {"ok": false, "reason": "Free agent: sign from the free-agent list (wage only)."}
	if buyer.player_ids.size() >= MAX_SQUAD:
		return {"ok": false, "reason": "Squad limit reached (%d players)." % MAX_SQUAD}
	var seller = world.clubs.get(player.club_id)
	if seller == null:
		return {"ok": false, "reason": "Selling club not found."}
	if seller.player_ids.size() <= MIN_SQUAD:
		return {"ok": false, "reason": "%s cannot sell: squad too small." % seller.name}
	var fee: int = asking_price(world, player)
	if fee > buyer.budget:
		return {"ok": false, "reason": "Not enough transfer budget (need %s more)." % _short_money(fee - buyer.budget)}
	if wage_bill(world, buyer) + int(player.wage) > buyer.wage_budget:
		return {"ok": false, "reason": "Wage budget exceeded."}
	return {"ok": true, "fee": fee, "reason": ""}


static func buy_player(world, buyer, player_id: String, career_or_loans = null) -> Dictionary:
	if world == null or buyer == null:
		return {"ok": false, "reason": "Club not found."}
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	var check: Dictionary = can_buy(world, buyer, player, career_or_loans)
	if not check["ok"]:
		return check
	var fee: int = int(check["fee"])
	var seller = world.clubs.get(player.club_id)
	if seller != null:
		seller.player_ids.erase(player_id)
		seller.budget += fee
		world.invalidate_strength(seller.id)
	buyer.budget -= fee
	player.club_id = buyer.id
	player.squad_number = _free_number(world, buyer)
	player.morale = mini(100, int(player.morale) + 8)
	_clear_listing(player)
	_clear_installment_plan(player, world, seller)
	buyer.player_ids.append(player_id)
	world.invalidate_strength(buyer.id)
	return {"ok": true, "fee": fee, "player": player, "reason": ""}


static func can_sell(world, club, player_id: String, career_or_loans = null) -> Dictionary:
	if club == null:
		return {"ok": false, "reason": "Club not found."}
	if world == null:
		return {"ok": false, "reason": "World not found."}
	var player = world.players.get(player_id)
	if player == null or str(player.club_id) != str(club.id):
		return {"ok": false, "reason": "Player is not in your squad."}
	var loan_reason: String = _loan_block_reason(player_id, career_or_loans, player)
	if loan_reason != "":
		return {"ok": false, "reason": loan_reason}
	if club.player_ids.size() <= MIN_SQUAD:
		return {"ok": false, "reason": "You must keep at least %d players." % MIN_SQUAD}
	var fee: int = sell_fee(player)
	var buyer = _find_buyer(world, club, player, fee)
	if buyer == null:
		return {"ok": false, "reason": "No club can afford this player right now."}
	return {"ok": true, "fee": fee, "buyer": buyer, "reason": ""}


static func sell_player(world, club, player_id: String, career_or_loans = null) -> Dictionary:
	var check: Dictionary = can_sell(world, club, player_id, career_or_loans)
	if not check["ok"]:
		return check
	var player = world.players.get(player_id) if world != null else null
	if player == null or club == null:
		return {"ok": false, "reason": "Player not found."}
	var buyer = check.get("buyer", null)
	var fee: int = int(check.get("fee", 0))
	if buyer == null:
		return {"ok": false, "reason": "Buyer not found."}
	# Re-validate buyer constraints at execution time (state may have changed).
	if buyer.player_ids.size() >= MAX_AI_SQUAD:
		return {"ok": false, "reason": "Buyer squad limit reached."}
	if int(buyer.budget) < fee:
		return {"ok": false, "reason": "Buyer cannot afford this player right now."}
	if wage_bill(world, buyer) + int(player.wage) > int(buyer.wage_budget):
		return {"ok": false, "reason": "Buyer wage budget exceeded."}
	buyer.budget -= fee
	club.budget += fee
	player.club_id = buyer.id
	player.squad_number = _free_number(world, buyer)
	player.morale = maxi(30, int(player.morale) - 5)
	_clear_listing(player)
	_clear_installment_plan(player, world, club)
	club.player_ids.erase(player_id)
	buyer.player_ids.append(player_id)
	world.invalidate_strength(club.id)
	world.invalidate_strength(buyer.id)
	return {"ok": true, "fee": fee, "buyer": buyer, "player": player, "reason": ""}


static func _find_buyer(world, seller_club, player, fee: int):
	if world == null or seller_club == null or player == null:
		return null
	var best = null
	var best_key := -1
	var ids: Array = world.clubs.keys()
	ids.sort() # deterministic tie-break
	for cid in ids:
		if cid == seller_club.id:
			continue
		var c = world.clubs[cid]
		if c.player_ids.size() >= MAX_AI_SQUAD:
			continue
		if int(c.budget) < fee:
			continue
		if wage_bill(world, c) + int(player.wage) > int(c.wage_budget):
			continue
		# Prefer clubs with room and budget; tie-break by id order for determinism.
		var score: int = int(c.budget)
		if best == null or score > best_key:
			best = c
			best_key = score
	return best


static func _free_number(world, club) -> int:
	if world == null or club == null:
		return 1
	var used := {}
	for pid in club.player_ids:
		if world.players.has(pid):
			used[int(world.players[pid].squad_number)] = true
	for n in range(1, 100):
		if not used.has(n):
			return n
	return 99


static func _short_money(v: int) -> String:
	if v >= 1_000_000:
		return "€%.1fM" % (float(v) / 1_000_000.0)
	if v >= 1_000:
		return "€%.0fK" % (float(v) / 1_000.0)
	return "€%d" % v


static func _clear_listing(player) -> void:
	if player == null:
		return
	player.transfer_listed = false
	player.transfer_listed_price = 0


static func _clear_installment_plan(player, world = null, selling_club = null) -> void:
	## If a player transfers with an active installment plan, the selling club
	## pays off the remaining balance to the original payee before the transfer.
	if player == null:
		return
	if world != null and selling_club != null:
		var remaining: int = int(player.fee_installments) - int(player.installments_paid)
		if remaining > 0 and str(player.installment_payee_id) != "":
			var due: int = int(player.installment_amount) * remaining
			var payee = world.clubs.get(str(player.installment_payee_id))
			if payee != null and int(selling_club.budget) >= due:
				selling_club.budget -= due
				payee.budget += due
				world.invalidate_strength(selling_club.id)
				world.invalidate_strength(payee.id)
	player.fee_installments = 0
	player.installments_paid = 0
	player.installment_amount = 0
	player.installment_due_month = 0
	player.installment_payee_id = ""


static func _is_player_on_loan(player_id: String, career_or_loans = null, player = null) -> bool:
	## Detects active loan status from optional career/loans context.
	## Accepts: Career-like object with `.loans` dict, a loans dict, or a
	## wrapper dict containing `loans`. Also honours an explicit player flag
	## when present for forward-compatibility.
	if player != null and typeof(player) == TYPE_OBJECT:
		# Defensive: respect explicit loan markers if a future/player model adds them.
		var on_loan_flag = player.get("on_loan")
		var is_on_loan_flag = player.get("is_on_loan")
		if on_loan_flag == true or is_on_loan_flag == true:
			return true
		var loan_flag = player.get("loan_parent_id")
		if typeof(loan_flag) == TYPE_STRING and str(loan_flag) != "":
			return true
	if player_id == "" or career_or_loans == null:
		return false
	if typeof(career_or_loans) == TYPE_DICTIONARY:
		# Direct loans map: { player_id: {parent_club_id, ...}, ... }
		if career_or_loans.has(player_id):
			var v = career_or_loans[player_id]
			if typeof(v) == TYPE_DICTIONARY:
				return true
			# A plain marker value still counts as loaned.
			if v != null and not (typeof(v) == TYPE_BOOL and v == false):
				return true
		var inner = career_or_loans.get("loans", null)
		if typeof(inner) == TYPE_DICTIONARY:
			return inner.has(player_id)
		return false
	if typeof(career_or_loans) == TYPE_OBJECT:
		var loans_val = null
		if "loans" in career_or_loans:
			loans_val = career_or_loans.loans
		elif career_or_loans.has_method("get"):
			# Fallback for object-like cases; guarded by has_method.
			loans_val = career_or_loans.get("loans")
		if typeof(loans_val) == TYPE_DICTIONARY:
			return loans_val.has(player_id)
	return false


static func _loan_block_reason(player_id: String, career_or_loans = null, player = null) -> String:
	if _is_player_on_loan(player_id, career_or_loans, player):
		return "Player is currently on loan and cannot be transferred."
	return ""


# ---------------------------------------------------------------- windows & negotiation

static func window_open(month: int) -> bool:
	## Transfer windows: January (winter) and July-August (summer).
	return month in WINDOW_MONTHS


static func wage_demand(player, buyer_club = null) -> int:
	## Weekly wage the player asks for to join a new club.
	var demand: float = float(player.wage) * 1.12 + float(player.overall) * 12.0
	if buyer_club != null and int(buyer_club.reputation) >= 70:
		demand *= 0.92
	return int(ceil(demand / 100.0)) * 100


static func evaluate_bid(world, buyer, player, fee: int, wage_offer: int, career_or_loans = null) -> Dictionary:
	## AI seller and player response to a bid:
	## accepted / counter (counter_fee) / rejected (reason).
	var base := {"status": "rejected", "reason": "", "fee": 0, "counter_fee": 0, "wage_demand": 0}
	if player == null:
		base["reason"] = "Player not found."
		return base
	if world == null or buyer == null:
		base["reason"] = "Club not found."
		return base
	var loan_reason: String = _loan_block_reason(str(player.id), career_or_loans, player)
	if loan_reason != "":
		base["reason"] = loan_reason
		return base
	if str(player.club_id) == str(buyer.id):
		base["reason"] = "Already at your club."
		return base
	if str(player.club_id) == "":
		base["reason"] = "Free agent: sign from the free-agent list (wage only)."
		return base
	if buyer.player_ids.size() >= MAX_SQUAD:
		base["reason"] = "Squad limit reached (%d players)." % MAX_SQUAD
		return base
	var seller = world.clubs.get(player.club_id)
	if seller == null:
		base["reason"] = "Selling club not found."
		return base
	if seller.player_ids.size() <= MIN_SQUAD:
		base["reason"] = "%s cannot sell: squad too small." % seller.name
		return base
	var asking: int = asking_price(world, player)
	var demand: int = wage_demand(player, buyer)
	base["wage_demand"] = demand
	base["fee"] = asking
	if fee > int(buyer.budget):
		base["reason"] = "Not enough transfer budget (need %s more)." % _short_money(fee - int(buyer.budget))
		return base
	if wage_bill(world, buyer) + wage_offer > int(buyer.wage_budget):
		base["reason"] = "Wage budget exceeded."
		return base
	if wage_offer < demand:
		base["reason"] = "Player demands %s per week." % _short_money(demand)
		return base
	if fee >= asking:
		base["status"] = "accepted"
		base["fee"] = asking
		return base
	# Wage gap: if the buyer already meets/exceeds the player's demand, the
	# seller is slightly more willing to negotiate (the player wants out).
	var wage_gap_ok: bool = wage_offer >= demand
	var counter_floor: float = LOWBALL_RATIO
	if wage_gap_ok:
		counter_floor = maxf(counter_floor, 0.86)
	# Asking is the seller's anchor; never counter above it.
	var threshold: int = mini(asking, int(ceil(float(asking) * COUNTER_RATIO / 1000.0)) * 1000)
	if fee >= threshold:
		base["status"] = "accepted"
		base["fee"] = fee
		return base
	if fee >= int(float(asking) * counter_floor):
		var counter: int = maxi(threshold, int(fee * 1.06) + 1000)
		if counter > asking:
			counter = asking
		# A counter is a real offer, not a token bump.
		if counter <= fee:
			counter = fee + 1000
		if counter > asking:
			counter = asking
		base["status"] = "counter"
		base["counter_fee"] = counter
		base["reason"] = "%s reject the bid but will accept %s." % [seller.name if seller != null else "The club", _short_money(counter)]
		return base
	base["reason"] = "Bid too low: %s value the player at %s." % [seller.name if seller != null else "The club", _short_money(asking)]
	return base


static func submit_bid(world, buyer, player_id: String, fee: int, wage_offer: int, career_or_loans = null) -> Dictionary:
	## Evaluates a bid and completes the transfer when accepted.
	if world == null or buyer == null:
		return {"status": "rejected", "ok": false, "reason": "Club not found.", "fee": 0, "counter_fee": 0, "wage_demand": 0}
	var player = world.players.get(player_id)
	var verdict: Dictionary = evaluate_bid(world, buyer, player, fee, wage_offer, career_or_loans)
	if verdict["status"] != "accepted":
		return verdict
	var paid: int = int(verdict["fee"])
	var seller = world.clubs.get(player.club_id)
	if seller != null:
		seller.player_ids.erase(player_id)
		seller.budget += paid
		world.invalidate_strength(seller.id)
	buyer.budget -= paid
	player.club_id = buyer.id
	player.squad_number = _free_number(world, buyer)
	player.wage = wage_offer
	player.contract_years = maxi(2, int(player.contract_years))
	player.morale = mini(100, int(player.morale) + 8)
	_clear_listing(player)
	_clear_installment_plan(player, world, seller)
	buyer.player_ids.append(player_id)
	world.invalidate_strength(buyer.id)
	return {"status": "accepted", "ok": true, "fee": paid, "wage": wage_offer, "wage_demand": verdict["wage_demand"], "player": player, "reason": ""}


# ---------------------------------------------------------------- Release clauses

static func release_clause_active(player) -> bool:
	## True when the player has a release clause that can be triggered.
	return player != null and int(player.release_clause) > 0 and str(player.club_id) != ""


static func trigger_release_clause(world, buyer, player_id: String, career_or_loans = null) -> Dictionary:
	## Trigger a player's release clause: any club meeting the clause fee can
	## sign the player immediately (the selling club cannot block it).
	if world == null or buyer == null:
		return {"ok": false, "reason": "Club not found."}
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	var loan_reason: String = _loan_block_reason(player_id, career_or_loans, player)
	if loan_reason != "":
		return {"ok": false, "reason": loan_reason}
	if not release_clause_active(player):
		return {"ok": false, "reason": "No release clause on this player."}
	if str(player.club_id) == str(buyer.id):
		return {"ok": false, "reason": "Already at your club."}
	if buyer.player_ids.size() >= MAX_SQUAD:
		return {"ok": false, "reason": "Squad limit reached (%d players)." % MAX_SQUAD}
	var clause: int = int(player.release_clause)
	var agent_fee: int = agent_fee_on_transfer(clause, player)
	var total_upfront: int = clause + agent_fee
	if total_upfront > buyer.budget:
		return {"ok": false, "reason": "Not enough transfer budget for release clause (need %s)." % _short_money(total_upfront - buyer.budget)}
	var demand: int = wage_demand(player, buyer)
	if wage_bill(world, buyer) + demand > buyer.wage_budget:
		return {"ok": false, "reason": "Wage budget exceeded."}
	var seller = world.clubs.get(player.club_id)
	if seller == null:
		return {"ok": false, "reason": "Selling club not found."}
	# Selling club must be able to operate after losing the player.
	if seller.player_ids.size() <= MIN_SQUAD:
		return {"ok": false, "reason": "%s cannot sell: squad too small." % seller.name}
	seller.player_ids.erase(player_id)
	seller.budget += clause
	world.invalidate_strength(seller.id)
	buyer.budget -= total_upfront
	player.club_id = buyer.id
	player.squad_number = _free_number(world, buyer)
	player.wage = demand
	player.contract_years = maxi(2, int(player.contract_years))
	player.morale = mini(100, int(player.morale) + 5)
	_clear_listing(player)
	_clear_installment_plan(player)
	buyer.player_ids.append(player_id)
	world.invalidate_strength(buyer.id)
	return {"ok": true, "fee": clause, "agent_fee": agent_fee, "wage": demand, "player": player, "reason": "Release clause triggered."}


# ---------------------------------------------------------------- Agent fees

static func agent_fee_on_transfer(fee: int, player) -> int:
	## Agent commission on a transfer fee, based on the player's agent_fee_percent.
	if player == null:
		return 0
	return int(round(float(fee) * float(player.agent_fee_percent) / 100.0))


# ---------------------------------------------------------------- Contract extension

static func extend_contract(world, player_id: String, years: int, wage_offer: int) -> Dictionary:
	## Extend a player's contract by `years` at the offered wage.
	## Charges a one-off extension fee.
	if world == null:
		return {"ok": false, "reason": "World not found."}
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	var club = world.clubs.get(player.club_id)
	if club == null:
		return {"ok": false, "reason": "Player not at a club."}
	if years < 1 or years > 5:
		return {"ok": false, "reason": "Contract extension must be 1-5 years."}
	if wage_offer < 0:
		return {"ok": false, "reason": "Wage offer must be non-negative."}
	var min_wage: int = maxi(100, int(player.wage))
	if wage_offer < min_wage:
		return {"ok": false, "reason": "Wage offer is below the player's current wage (%s/wk)." % _short_money(min_wage)}
	var fee: int = int(round(float(player.value) * 0.05 / 5000.0)) * 5000
	if fee < 50000:
		fee = 50000
	if int(club.budget) < fee:
		return {"ok": false, "reason": "Not enough budget for extension fee (%s)." % _short_money(fee)}
	var bill_without: int = wage_bill(world, club) - int(player.wage)
	if bill_without + wage_offer > int(club.wage_budget):
		return {"ok": false, "reason": "Wage budget exceeded."}
	club.budget -= fee
	player.contract_years = int(player.contract_years) + years
	player.wage = wage_offer
	player.contract_extension_fee = fee
	player.morale = mini(100, int(player.morale) + 3)
	return {"ok": true, "fee": fee, "years": years, "wage": wage_offer, "total_years": int(player.contract_years), "player": player, "reason": "Contract extended."}


# ---------------------------------------------------------------- Transfer listing

static func list_for_transfer(world, player_id: String, price: int, career_or_loans = null, club = null) -> Dictionary:
	## List a player for transfer with an asking price.
	## Backward-compatible: old calls pass (world, player_id, price[, career_or_loans]).
	## When `club` is provided, ownership is enforced against that club.
	## Also accepts a club-like object as the 4th arg for convenience.
	if world == null:
		return {"ok": false, "reason": "World not found."}
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	# Backward/ergonomic flexibility: allow (world, player_id, price, club)
	var acting_club = club
	var loan_ctx = career_or_loans
	if acting_club == null and career_or_loans != null and typeof(career_or_loans) == TYPE_OBJECT:
		var obj = career_or_loans
		var has_player_ids := false
		var has_loans := false
		for prop in obj.get_property_list():
			var pn: String = str(prop.get("name", ""))
			if pn == "player_ids":
				has_player_ids = true
			elif pn == "loans":
				has_loans = true
		if has_player_ids and not has_loans:
			acting_club = career_or_loans
			loan_ctx = null
	var loan_reason: String = _loan_block_reason(player_id, loan_ctx, player)
	if loan_reason != "":
		return {"ok": false, "reason": loan_reason}
	var owner_club = world.clubs.get(player.club_id)
	if owner_club == null:
		return {"ok": false, "reason": "Player is not at a club."}
	if acting_club != null:
		# Strict ownership context when caller provides the acting club.
		if str(player.club_id) != str(acting_club.id):
			return {"ok": false, "reason": "Player is not in your squad."}
	else:
		# Legacy/backward-compatible call: keep basic sanity check.
		if str(player.club_id) == "":
			return {"ok": false, "reason": "Player is not in your squad."}
	if price <= 0:
		return {"ok": false, "reason": "Asking price must be positive."}
	if int(player.transfer_listed):
		return {"ok": false, "reason": "Player is already listed for transfer."}
	player.transfer_listed = true
	player.transfer_listed_price = price
	return {"ok": true, "price": price, "player": player, "reason": "Player listed for transfer."}


static func unlist_transfer(world, player_id: String, career_or_loans = null, club = null) -> Dictionary:
	## Remove a player from the transfer list.
	## Backward-compatible: old calls pass (world, player_id).
	## When `club` is provided, ownership is enforced against that club.
	## Also accepts a club-like object as the 3rd arg for convenience.
	if world == null:
		return {"ok": false, "reason": "World not found."}
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	# Backward/ergonomic flexibility: allow (world, player_id, club)
	var acting_club = club
	var loan_ctx = career_or_loans
	if acting_club == null and career_or_loans != null and typeof(career_or_loans) == TYPE_OBJECT:
		var obj = career_or_loans
		var has_player_ids := false
		var has_loans := false
		for prop in obj.get_property_list():
			var pn: String = str(prop.get("name", ""))
			if pn == "player_ids":
				has_player_ids = true
			elif pn == "loans":
				has_loans = true
		if has_player_ids and not has_loans:
			acting_club = career_or_loans
			loan_ctx = null
	var loan_reason: String = _loan_block_reason(player_id, loan_ctx, player)
	if loan_reason != "":
		return {"ok": false, "reason": loan_reason}
	var owner_club = world.clubs.get(player.club_id)
	if owner_club == null:
		return {"ok": false, "reason": "Player is not at a club."}
	if acting_club != null:
		if str(player.club_id) != str(acting_club.id):
			return {"ok": false, "reason": "Player is not in your squad."}
	if not int(player.transfer_listed):
		return {"ok": false, "reason": "Player is not listed for transfer."}
	player.transfer_listed = false
	player.transfer_listed_price = 0
	return {"ok": true, "player": player, "reason": "Player removed from transfer list."}


# ---------------------------------------------------------------- Loan-to-buy

static func club_budget(club) -> int:
	return int(club.budget) if club != null else 0


static func apply_release_clauses(world, career_or_loans = null) -> Array:
	## Check all players with release clauses during a transfer window.
	## AI clubs may trigger clauses on players they want; returns news lines.
	var lines: Array = []
	if world == null:
		return lines
	var pids: Array = world.players.keys()
	pids.sort() # deterministic
	var buyers_used := {}
	for pid in pids:
		var p = world.players.get(pid)
		if p == null or not release_clause_active(p):
			continue
		if _is_player_on_loan(str(pid), career_or_loans, p):
			continue
		var seller = world.clubs.get(p.club_id)
		if seller == null:
			continue
		if seller.player_ids.size() <= MIN_SQUAD:
			continue
		var clause: int = int(p.release_clause)
		# Only realistic triggers: clause must not be wildly above market value.
		if clause > int(float(p.value) * 1.5):
			continue
		var buyer = _find_clause_buyer(world, seller, p, clause, buyers_used)
		if buyer == null:
			continue
		var result: Dictionary = trigger_release_clause(world, buyer, str(p.id), career_or_loans)
		if result["ok"]:
			buyers_used[buyer.id] = true
			lines.append("%s triggered %s's release clause for %s." % [buyer.name, p.short_name(), _short_money(clause)])
	return lines


static func _find_clause_buyer(world, seller, player, clause: int, buyers_used: Dictionary):
	if world == null or seller == null or player == null:
		return null
	var agent_fee: int = agent_fee_on_transfer(clause, player)
	var total_upfront: int = clause + agent_fee
	var demand: int = wage_demand(player, null)
	var best = null
	var best_score := -1
	var ids: Array = world.clubs.keys()
	ids.sort() # deterministic
	for cid in ids:
		if cid == seller.id or buyers_used.has(cid):
			continue
		var c = world.clubs[cid]
		if c.player_ids.size() >= MAX_AI_SQUAD:
			continue
		if int(c.budget) < total_upfront:
			continue
		var wd: int = wage_demand(player, c)
		if wage_bill(world, c) + wd > int(c.wage_budget):
			continue
		# Simple need/fit heuristic: buyer must be comparable or stronger, or clearly rich.
		var rep_gap: int = int(c.reputation) - int(seller.reputation)
		var value_room: int = int(c.budget) - total_upfront
		var score: int = rep_gap * 1000 + value_room / 1000
		# Require some plausibility: buyer not much weaker than seller unless player is cheap for them.
		if rep_gap < -15 and total_upfront > int(c.budget) / 3:
			continue
		# Avoid hoarding: prefer clubs that actually need a player.
		if c.player_ids.size() >= MAX_SQUAD - 2:
			score -= 50000
		if score > best_score:
			best = c
			best_score = score
	return best


# ---------------------------------------------------------------- Bonuses

static func bid_with_bonuses(fee: int, signing_bonus: int, loyalty_bonus: int,
		appearance_bonus: int, goal_bonus: int) -> Dictionary:
	## Builds a complete bid package: fee + bonuses. Returns a dict the seller
	## and player can evaluate.
	return {
		"fee": fee, "signing_bonus": signing_bonus, "loyalty_bonus": loyalty_bonus,
		"appearance_bonus": appearance_bonus, "goal_bonus": goal_bonus,
		"total_upfront": fee + signing_bonus,
	}


static func evaluate_bid_with_bonuses(world, buyer, player, bid: Dictionary,
		wage_offer: int, career_or_loans = null) -> Dictionary:
	## Evaluates a bid that may include bonuses. The player cares about the
	## signing bonus and wage; the seller cares about the fee. A signing bonus
	## can bridge the gap when the wage offer is below the player's demand
	## (half a season's wage gap, paid upfront). Returns the same shape as
	## evaluate_bid() plus bonus fields.
	var fee: int = int(bid.get("fee", 0))
	var sb: int = int(bid.get("signing_bonus", 0))
	var lb: int = int(bid.get("loyalty_bonus", 0))
	var base := evaluate_bid(world, buyer, player, fee, wage_offer, career_or_loans)
	base["signing_bonus"] = sb
	base["loyalty_bonus"] = lb
	base["appearance_bonus"] = int(bid.get("appearance_bonus", 0))
	base["goal_bonus"] = int(bid.get("goal_bonus", 0))
	if player == null:
		return base
	var demand: int = int(base.get("wage_demand", 0))
	# A signing bonus can compensate for a wage offer below the player's demand.
	if base["status"] == "rejected" and demand > wage_offer:
		var at_demand: Dictionary = evaluate_bid(world, buyer, player, fee, demand, career_or_loans)
		if at_demand["status"] == "accepted" or at_demand["status"] == "counter":
			var needed: int = int(float(demand - wage_offer) * 52.0 * 0.5)
			if sb > 0 and sb >= needed:
				base = at_demand
				base["signing_bonus"] = sb
				base["loyalty_bonus"] = lb
				base["appearance_bonus"] = int(bid.get("appearance_bonus", 0))
				base["goal_bonus"] = int(bid.get("goal_bonus", 0))
				base["reason"] = ""
				base["bonus_bridged_gap"] = true
			elif sb > 0:
				base["status"] = "counter"
				base["counter_fee"] = int(at_demand.get("fee", fee))
				base["counter_signing_bonus"] = needed
				base["reason"] = "Player wants a signing bonus of %s." % _short_money(needed)
			else:
				base["reason"] = "Player demands a signing bonus or higher wage."
	# The club must afford the upfront cost (full fee, or first installment) plus signing bonus and agent fee.
	if (base["status"] == "accepted" or base["status"] == "counter") and player != null:
		var accepted_fee: int = int(base.get("fee", fee))
		var af: int = agent_fee_on_transfer(accepted_fee, player)
		var inst: int = int(bid.get("fee_installments", 1))
		var upfront_fee: int = accepted_fee
		if inst > 1 and accepted_fee > 5_000_000:
			upfront_fee = int(ceil(float(accepted_fee) / float(inst) / 1_000.0)) * 1000
		var total_fee: int = upfront_fee + sb + af
		if total_fee > int(buyer.budget):
			base["status"] = "rejected"
			base["reason"] = "Not enough transfer budget (need %s more)." % _short_money(total_fee - int(buyer.budget))
	return base


static func submit_bid_with_bonuses(world, buyer, player_id: String, bid: Dictionary,
		wage_offer: int, career_or_loans = null) -> Dictionary:
	## Completes a transfer with bonuses and optional installments.
	if world == null or buyer == null:
		return {"ok": false, "reason": "Club not found."}
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	var verdict: Dictionary = evaluate_bid_with_bonuses(world, buyer, player, bid, wage_offer, career_or_loans)
	if verdict["status"] != "accepted":
		return verdict
	var fee: int = int(verdict["fee"])
	var sb: int = int(verdict["signing_bonus"])
	var lb: int = int(verdict["loyalty_bonus"])
	var af: int = agent_fee_on_transfer(fee, player)
	var total_cost: int = fee + sb + af
	var seller = world.clubs.get(player.club_id)
	var inst: int = int(bid.get("fee_installments", 1))
	var use_installments := inst > 1 and fee > 5_000_000
	var per_inst: int = fee
	if use_installments:
		per_inst = int(ceil(float(fee) / float(inst) / 1_000.0)) * 1000
	var upfront: int = (per_inst + sb + af) if use_installments else total_cost
	if upfront > int(buyer.budget):
		return {"ok": false, "reason": "Not enough transfer budget (need %s more)." % _short_money(upfront - int(buyer.budget))}
	if wage_bill(world, buyer) + wage_offer > int(buyer.wage_budget):
		return {"ok": false, "reason": "Wage budget exceeded."}
	# Installments: split the fee over multiple windows if requested.
	if use_installments:
		# Pay first installment now plus signing bonus and agent fee.
		buyer.budget -= upfront
		if seller != null:
			seller.player_ids.erase(player_id)
			seller.budget += per_inst
			world.invalidate_strength(seller.id)
		player.club_id = buyer.id
		player.fee_installments = inst
		player.installments_paid = 1
		player.installment_amount = per_inst
		player.installment_due_month = _current_month(world) + 1
		if player.installment_due_month > 12:
			player.installment_due_month -= 12
		player.installment_payee_id = seller.id if seller != null else ""
	else:
		buyer.budget -= total_cost
		if seller != null:
			seller.player_ids.erase(player_id)
			seller.budget += fee
			world.invalidate_strength(seller.id)
		player.club_id = buyer.id
		_clear_installment_plan(player, world, seller)
	player.squad_number = _free_number(world, buyer)
	player.wage = wage_offer
	player.contract_years = maxi(2, int(player.contract_years))
	player.signing_bonus = sb
	player.loyalty_bonus = lb
	player.appearance_bonus = int(bid.get("appearance_bonus", 0))
	player.goal_bonus = int(bid.get("goal_bonus", 0))
	player.morale = mini(100, int(player.morale) + 8)
	_clear_listing(player)
	buyer.player_ids.append(player_id)
	world.invalidate_strength(buyer.id)
	return {
		"status": "accepted", "ok": true, "fee": fee, "signing_bonus": sb,
		"loyalty_bonus": lb, "agent_fee": af, "wage": wage_offer, "wage_demand": verdict["wage_demand"],
		"player": player, "reason": "", "installments": player.fee_installments,
	}


static func _current_month(_world) -> int:
	## The world model has no calendar month; seasons roll over into the
	## January window, so the first installment is due next January (month 2).
	return 1


static func process_installments(world) -> Array:
	## At each season rollover, clubs pay the next outstanding transfer
	## installment to the original selling club. Returns news lines.
	var lines: Array = []
	if world == null:
		return lines
	var pids: Array = world.players.keys()
	pids.sort() # deterministic
	for pid in pids:
		var p = world.players.get(pid)
		if p == null or int(p.fee_installments) <= 1:
			continue
		if int(p.installments_paid) >= int(p.fee_installments):
			# Fully paid: keep counts for history, clear payable state.
			p.installment_amount = 0
			p.installment_payee_id = ""
			continue
		var club = world.clubs.get(p.club_id)
		if club == null:
			continue
		var due: int = int(p.installment_amount)
		if due <= 0:
			# No payable amount left; nothing to do.
			p.installment_amount = 0
			p.installment_payee_id = ""
			continue
		if int(club.budget) >= due:
			club.budget -= due
			var payee = world.clubs.get(str(p.installment_payee_id))
			if payee != null and payee.id != club.id:
				payee.budget += due
			p.installments_paid += 1
			p.installment_due_month = int(p.installment_due_month) + 6
			if p.installment_due_month > 12:
				p.installment_due_month -= 12
			lines.append("%s paid installment %d/%d for %s (%s)." % [club.id, p.installments_paid, p.fee_installments, p.short_name(), _short_money(due)])
			if int(p.installments_paid) >= int(p.fee_installments):
				# Fully paid: keep counts for history, clear payable state.
				p.installment_amount = 0
				p.installment_payee_id = ""
		else:
			lines.append("%s defaulted on installment for %s." % [club.id, p.short_name()])
	return lines


# ---------------------------------------------------------------- Player exchanges

static func propose_exchange(world, buyer, seller, buyer_player_id: String,
		seller_player_id: String, fee_topup: int, career_or_loans = null) -> Dictionary:
	## Proposes a swap deal: buyer gives buyer_player (+fee) to seller for
	## seller_player. Both clubs must agree. Wage budgets must accommodate.
	if world == null or buyer == null or seller == null:
		return {"ok": false, "reason": "Club not found."}
	var bp = world.players.get(buyer_player_id)
	var sp = world.players.get(seller_player_id)
	if bp == null or sp == null:
		return {"ok": false, "reason": "Player not found."}
	var loan_reason_out: String = _loan_block_reason(buyer_player_id, career_or_loans, bp)
	if loan_reason_out != "":
		return {"ok": false, "reason": "Your player cannot be exchanged: currently on loan."}
	var loan_reason_in: String = _loan_block_reason(seller_player_id, career_or_loans, sp)
	if loan_reason_in != "":
		return {"ok": false, "reason": "Target player cannot be exchanged: currently on loan."}
	if str(buyer.id) == str(seller.id):
		return {"ok": false, "reason": "Clubs must be different."}
	if str(bp.club_id) != str(buyer.id):
		return {"ok": false, "reason": "You do not own that player."}
	if str(sp.club_id) != str(seller.id):
		return {"ok": false, "reason": "That player is not at the selling club."}
	if buyer_player_id == seller_player_id:
		return {"ok": false, "reason": "Players must be different."}
	if fee_topup < 0:
		return {"ok": false, "reason": "Top-up fee cannot be negative."}
	# 1-for-1 swap keeps squad sizes unchanged, so MAX_SQUAD does not block it.
	# Wage check: both clubs must afford the incoming wage.
	var bp_wage: int = int(bp.wage)
	var sp_wage: int = int(sp.wage)
	if wage_bill(world, buyer) - bp_wage + sp_wage > buyer.wage_budget:
		return {"ok": false, "reason": "Wage budget exceeded after swap."}
	if wage_bill(world, seller) - sp_wage + bp_wage > seller.wage_budget:
		return {"ok": false, "reason": "Seller wage budget exceeded after swap."}
	# Fee topup: the richer club pays the difference in value.
	var bp_val: int = int(bp.value)
	var sp_val: int = int(sp.value)
	var diff: int = sp_val - bp_val + fee_topup
	if diff > 0 and int(buyer.budget) < diff:
		return {"ok": false, "reason": "Not enough budget for topup (%s)." % _short_money(diff)}
	# Agent fees on both players (each club pays for the player it gives up).
	var af_out: int = agent_fee_on_transfer(max(bp_val, 1), bp) # buyer gives bp
	var af_in: int = agent_fee_on_transfer(max(sp_val, 1), sp) # seller gives sp
	var buyer_total: int = (diff if diff > 0 else 0) + af_out
	if int(buyer.budget) < buyer_total:
		return {"ok": false, "reason": "Not enough budget for topup and agent fees (%s)." % _short_money(buyer_total - int(buyer.budget))}
	if int(seller.budget) < af_in:
		return {"ok": false, "reason": "Seller cannot afford agent fees."}
	# Execute swap.
	buyer.player_ids.erase(buyer_player_id)
	seller.player_ids.erase(seller_player_id)
	buyer.player_ids.append(seller_player_id)
	seller.player_ids.append(buyer_player_id)
	sp.club_id = buyer.id
	bp.club_id = seller.id
	sp.squad_number = _free_number(world, buyer)
	bp.squad_number = _free_number(world, seller)
	if diff > 0:
		buyer.budget -= diff
		seller.budget += diff
	buyer.budget -= af_out
	seller.budget -= af_in
	_clear_listing(sp)
	_clear_listing(bp)
	_clear_installment_plan(sp, world, seller)
	_clear_installment_plan(bp, world, buyer)
	sp.morale = mini(100, int(sp.morale) + 5)
	bp.morale = mini(100, int(bp.morale) + 5)
	world.invalidate_strength(buyer.id)
	world.invalidate_strength(seller.id)
	return {
		"ok": true, "status": "accepted", "fee": diff, "agent_fee": af_in + af_out,
		"player_in": sp, "player_out": bp, "reason": "Exchange completed.",
	}
