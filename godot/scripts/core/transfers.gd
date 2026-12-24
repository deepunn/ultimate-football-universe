extends RefCounted
## Transfer market v1: instant transfers between clubs with asking price,
## budget, wage-budget and squad-size rules. Mutates the world in place.

const WINDOW_MONTHS := [1, 7, 8]
const COUNTER_RATIO := 0.93
const LOWBALL_RATIO := 0.80
const MIN_SQUAD := 16
const MAX_SQUAD := 30
const MAX_AI_SQUAD := 28


static func wage_bill(world, club) -> int:
	var total := 0
	for pid in club.player_ids:
		if world.players.has(pid):
			total += int(world.players[pid].wage)
	return total


static func asking_price(world, player) -> int:
	## Fee an AI club demands for the player.
	var mult := 1.25
	if int(player.potential) - int(player.overall) >= 8:
		mult += 0.15
	if int(player.age) <= 23:
		mult += 0.10
	var club = world.clubs.get(player.club_id)
	if club != null:
		var better := 0
		for pid in club.player_ids:
			if world.players.has(pid) and int(world.players[pid].overall) > int(player.overall):
				better += 1
		if better < 3:
			mult += 0.25
	return int(float(player.value) * mult / 1000.0) * 1000


static func sell_fee(player) -> int:
	## Fee your club receives when selling the player.
	return int(float(player.value) * 0.85 / 1000.0) * 1000


static func can_buy(world, buyer, player) -> Dictionary:
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	if player.club_id == buyer.id:
		return {"ok": false, "reason": "Already at your club."}
	if str(player.club_id) == "":
		return {"ok": false, "reason": "Free agent: sign from the free-agent list (wage only)."}
	if buyer.player_ids.size() >= MAX_SQUAD:
		return {"ok": false, "reason": "Squad limit reached (%d players)." % MAX_SQUAD}
	var seller = world.clubs.get(player.club_id)
	if seller != null and seller.player_ids.size() <= MIN_SQUAD:
		return {"ok": false, "reason": "%s cannot sell: squad too small." % seller.name}
	var fee: int = asking_price(world, player)
	if fee > buyer.budget:
		return {"ok": false, "reason": "Not enough transfer budget (need %s more)." % _short_money(fee - buyer.budget)}
	if wage_bill(world, buyer) + int(player.wage) > buyer.wage_budget:
		return {"ok": false, "reason": "Wage budget exceeded."}
	return {"ok": true, "fee": fee, "reason": ""}


static func buy_player(world, buyer, player_id: String) -> Dictionary:
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	var check: Dictionary = can_buy(world, buyer, player)
	if not check["ok"]:
		return check
	var fee: int = int(check["fee"])
	var seller = world.clubs.get(player.club_id)
	if seller != null:
		seller.player_ids.erase(player_id)
		seller.budget += fee
	buyer.budget -= fee
	player.club_id = buyer.id
	player.squad_number = _free_number(world, buyer)
	player.morale = mini(100, int(player.morale) + 8)
	buyer.player_ids.append(player_id)
	return {"ok": true, "fee": fee, "player": player, "reason": ""}


static func can_sell(world, club, player_id: String) -> Dictionary:
	var player = world.players.get(player_id)
	if player == null or player.club_id != club.id:
		return {"ok": false, "reason": "Player is not in your squad."}
	if club.player_ids.size() <= MIN_SQUAD:
		return {"ok": false, "reason": "You must keep at least %d players." % MIN_SQUAD}
	var fee: int = sell_fee(player)
	var buyer = _find_buyer(world, club, fee)
	if buyer == null:
		return {"ok": false, "reason": "No club can afford this player right now."}
	return {"ok": true, "fee": fee, "buyer": buyer, "reason": ""}


static func sell_player(world, club, player_id: String) -> Dictionary:
	var check: Dictionary = can_sell(world, club, player_id)
	if not check["ok"]:
		return check
	var player = world.players[player_id]
	var buyer = check["buyer"]
	var fee: int = int(check["fee"])
	buyer.budget -= fee
	club.budget += fee
	player.club_id = buyer.id
	player.squad_number = _free_number(world, buyer)
	player.morale = maxi(30, int(player.morale) - 5)
	club.player_ids.erase(player_id)
	buyer.player_ids.append(player_id)
	return {"ok": true, "fee": fee, "buyer": buyer, "player": player, "reason": ""}


static func _find_buyer(world, seller_club, fee: int):
	var best = null
	for cid in world.clubs.keys():
		if cid == seller_club.id:
			continue
		var c = world.clubs[cid]
		if c.player_ids.size() >= MAX_AI_SQUAD:
			continue
		if int(c.budget) < fee:
			continue
		if best == null or int(c.budget) > int(best.budget):
			best = c
	return best


static func _free_number(world, club) -> int:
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


static func evaluate_bid(world, buyer, player, fee: int, wage_offer: int) -> Dictionary:
	## AI seller and player response to a bid:
	## accepted / counter (counter_fee) / rejected (reason).
	var base := {"status": "rejected", "reason": "", "fee": 0, "counter_fee": 0, "wage_demand": 0}
	if player == null:
		base["reason"] = "Player not found."
		return base
	if player.club_id == buyer.id:
		base["reason"] = "Already at your club."
		return base
	if str(player.club_id) == "":
		base["reason"] = "Free agent: sign from the free-agent list (wage only)."
		return base
	if buyer.player_ids.size() >= MAX_SQUAD:
		base["reason"] = "Squad limit reached (%d players)." % MAX_SQUAD
		return base
	var seller = world.clubs.get(player.club_id)
	if seller != null and seller.player_ids.size() <= MIN_SQUAD:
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
	var threshold: int = mini(asking, int(ceil(float(asking) * COUNTER_RATIO / 1000.0)) * 1000)
	if fee >= threshold:
		base["status"] = "accepted"
		base["fee"] = fee
		return base
	if fee >= int(float(asking) * LOWBALL_RATIO):
		var counter: int = maxi(threshold, fee + 1000)
		if counter > asking:
			counter = asking
		base["status"] = "counter"
		base["counter_fee"] = counter
		base["reason"] = "%s reject the bid but will accept %s." % [seller.name if seller != null else "The club", _short_money(counter)]
		return base
	base["reason"] = "Bid too low: %s value the player at %s." % [seller.name if seller != null else "The club", _short_money(asking)]
	return base


static func submit_bid(world, buyer, player_id: String, fee: int, wage_offer: int) -> Dictionary:
	## Evaluates a bid and completes the transfer when accepted.
	var player = world.players.get(player_id)
	var verdict: Dictionary = evaluate_bid(world, buyer, player, fee, wage_offer)
	if verdict["status"] != "accepted":
		return verdict
	var paid: int = int(verdict["fee"])
	var seller = world.clubs.get(player.club_id)
	if seller != null:
		seller.player_ids.erase(player_id)
		seller.budget += paid
	buyer.budget -= paid
	player.club_id = buyer.id
	player.squad_number = _free_number(world, buyer)
	player.wage = wage_offer
	player.contract_years = maxi(2, int(player.contract_years))
	player.morale = mini(100, int(player.morale) + 8)
	buyer.player_ids.append(player_id)
	return {"status": "accepted", "ok": true, "fee": paid, "wage": wage_offer, "wage_demand": verdict["wage_demand"], "player": player, "reason": ""}


# ---------------------------------------------------------------- Release clauses

static func release_clause_active(player) -> bool:
	## True when the player has a release clause that can be triggered.
	return player != null and int(player.release_clause) > 0 and str(player.club_id) != ""


static func trigger_release_clause(world, buyer, player_id: String) -> Dictionary:
	## Trigger a player's release clause: any club meeting the clause fee can
	## sign the player immediately (the selling club cannot block it).
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	if not release_clause_active(player):
		return {"ok": false, "reason": "No release clause on this player."}
	if player.club_id == buyer.id:
		return {"ok": false, "reason": "Already at your club."}
	if buyer.player_ids.size() >= MAX_SQUAD:
		return {"ok": false, "reason": "Squad limit reached (%d players)." % MAX_SQUAD}
	var clause: int = int(player.release_clause)
	if clause > buyer.budget:
		return {"ok": false, "reason": "Not enough transfer budget for release clause (need %s)." % _short_money(clause - buyer.budget)}
	var demand: int = wage_demand(player, buyer)
	if wage_bill(world, buyer) + demand > buyer.wage_budget:
		return {"ok": false, "reason": "Wage budget exceeded."}
	var seller = world.clubs.get(player.club_id)
	if seller != null:
		seller.player_ids.erase(player_id)
		seller.budget += clause
	buyer.budget -= clause
	player.club_id = buyer.id
	player.squad_number = _free_number(world, buyer)
	player.wage = demand
	player.contract_years = maxi(2, int(player.contract_years))
	player.morale = mini(100, int(player.morale) + 5)
	buyer.player_ids.append(player_id)
	# Agent commission on release-clause transfers
	var agent_fee: int = int(round(float(clause) * float(player.agent_fee_percent) / 100.0))
	var agent_fee_paid: int = mini(agent_fee, buyer.budget)
	buyer.budget -= agent_fee_paid
	return {"ok": true, "fee": clause, "agent_fee": agent_fee_paid, "wage": demand, "player": player, "reason": "Release clause triggered."}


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
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	var club = world.clubs.get(player.club_id)
	if club == null:
		return {"ok": false, "reason": "Player not at a club."}
	if years < 1 or years > 5:
		return {"ok": false, "reason": "Contract extension must be 1-5 years."}
	var fee: int = int(round(float(player.value) * 0.05 / 5000.0)) * 5000
	if fee < 50000:
		fee = 50000
	if int(club.budget) < fee:
		return {"ok": false, "reason": "Not enough budget for extension fee (%s)." % _short_money(fee)}
	if wage_offer > int(club.wage_budget) - wage_bill(world, club):
		return {"ok": false, "reason": "Wage budget exceeded."}
	club.budget -= fee
	player.contract_years = int(player.contract_years) + years
	player.wage = wage_offer
	player.contract_extension_fee = fee
	player.morale = mini(100, int(player.morale) + 3)
	return {"ok": true, "fee": fee, "years": years, "wage": wage_offer, "total_years": int(player.contract_years), "player": player, "reason": "Contract extended."}


# ---------------------------------------------------------------- Transfer listing

static func list_for_transfer(world, player_id: String, price: int) -> Dictionary:
	## List a player for transfer with an asking price.
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	var club = world.clubs.get(player.club_id)
	if club == null or str(player.club_id) != str(club.id):
		return {"ok": false, "reason": "Player is not in your squad."}
	if int(player.transfer_listed):
		return {"ok": false, "reason": "Player is already listed for transfer."}
	player.transfer_listed = true
	player.transfer_listed_price = price
	return {"ok": true, "price": price, "player": player, "reason": "Player listed for transfer."}


static func unlist_transfer(world, player_id: String) -> Dictionary:
	## Remove a player from the transfer list.
	var player = world.players.get(player_id)
	if player == null:
		return {"ok": false, "reason": "Player not found."}
	if not int(player.transfer_listed):
		return {"ok": false, "reason": "Player is not listed for transfer."}
	player.transfer_listed = false
	player.transfer_listed_price = 0
	return {"ok": true, "player": player, "reason": "Player removed from transfer list."}


# ---------------------------------------------------------------- Loan-to-buy

static func club_budget(club) -> int:
	return int(club.budget) if club != null else 0


static func apply_release_clauses(world) -> Array:
	## Check all players with release clauses during a transfer window.
	## AI clubs may trigger clauses on players they want; returns news lines.
	var lines: Array = []
	for pid in world.players.keys():
		var p = world.players[pid]
		if p == null or not release_clause_active(p):
			continue
		var club = world.clubs.get(p.club_id)
		if club == null:
			continue
		# AI clubs trigger clauses on players they can afford and want
		var clause: int = int(p.release_clause)
		if int(club.budget) >= clause and club.player_ids.size() < MAX_AI_SQUAD:
			var demand: int = wage_demand(p, club)
			if wage_bill(world, club) + demand <= club.wage_budget:
				var result: Dictionary = trigger_release_clause(world, club, p.id)
				if result["ok"]:
					lines.append("%s triggered %s's release clause for %s." % [club.id, p.short_name(), _short_money(clause)])
	return lines
