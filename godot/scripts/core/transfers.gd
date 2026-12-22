extends RefCounted
## Transfer market v1: instant transfers between clubs with asking price,
## budget, wage-budget and squad-size rules. Mutates the world in place.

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
