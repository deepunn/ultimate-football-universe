extends RefCounted
## Loans: a player joins the user's club until the end of the season with no
## transfer fee. The borrowing club covers the player's full wage while on
## loan (consistent with the normal wage-budget rules) and the parent club
## keeps the registration. Loan state lives on the Career (`career.loans`,
## player id -> {parent_club_id, season, wage}) so older saves load with an
## empty default. The player is moved between the two squads like a transfer,
## so he can be selected, trained and played normally.

const Transfers = preload("res://scripts/core/transfers.gd")
const PartnerClubs = preload("res://scripts/core/partner_clubs.gd")

const MAX_LOANS := 5


static func _sid(value) -> String:
	## Normalize IDs from saves/calls defensively (null/int/String -> String).
	if value == null:
		return ""
	var s := str(value)
	if s == "<null>":
		return ""
	return s


static func is_on_loan(career, player_id: String) -> bool:
	var pid := _sid(player_id)
	return pid != "" and career != null and career.loans is Dictionary and career.loans.has(pid)


static func parent_of(career, player_id: String) -> String:
	var pid := _sid(player_id)
	if pid == "" or career == null or not (career.loans is Dictionary):
		return ""
	var entry = career.loans.get(pid, {})
	if not (entry is Dictionary):
		return ""
	return _sid(entry.get("parent_club_id", ""))


static func _has_outstanding_installments(player) -> bool:
	## An active installment plan means the current owning club pays at rollover.
	## Loaning such a player would wrongly charge the borrowing club.
	if player == null:
		return false
	var total: int = int(player.fee_installments)
	var paid: int = int(player.installments_paid)
	var amount: int = int(player.installment_amount)
	return total > 1 and paid < total and amount > 0


static func _clear_stale_installment_plan(player) -> void:
	## Clears only non-payable residue (fully paid / zero-amount leftovers).
	## Never wipe an active plan here: that would erase a real debt.
	if player == null:
		return
	if not _has_outstanding_installments(player):
		# Keep historical counts if they are meaningful but clear payable state.
		if int(player.installment_amount) != 0 or str(player.installment_payee_id) != "" or int(player.installment_due_month) != 0:
			player.installment_amount = 0
			player.installment_due_month = 0
			player.installment_payee_id = ""
		# Normalize impossible counter states defensively.
		if int(player.fee_installments) < 1:
			player.fee_installments = 1
		if int(player.installments_paid) < 0:
			player.installments_paid = 0
		if int(player.installments_paid) > int(player.fee_installments):
			player.installments_paid = int(player.fee_installments)


static func _loans_dict(career) -> Dictionary:
	if career == null or not (career.loans is Dictionary):
		return {}
	return career.loans


static func can_loan(world, career, player_id: String) -> Dictionary:
	## Validates a loan: window, squad/wage rules, parent-club willingness.
	var base := {"ok": false, "reason": "", "wage": 0, "parent": null}
	if world == null or career == null:
		base["reason"] = "Loan data is unavailable."
		return base
	if not (world.players is Dictionary) or not (world.clubs is Dictionary):
		base["reason"] = "Loan data is unavailable."
		return base
	if not Transfers.window_open(int(career.date_month)):
		base["reason"] = "The transfer window is closed."
		return base
	var loans: Dictionary = _loans_dict(career)
	var club = career.current_club()
	if club == null:
		base["reason"] = "No active club."
		return base
	var club_id := _sid(club.id)
	if club_id == "":
		base["reason"] = "No active club."
		return base
	var pid := _sid(player_id)
	if pid == "":
		base["reason"] = "Player not found."
		return base
	var p = world.players.get(pid)
	if p == null:
		base["reason"] = "Player not found."
		return base
	var player_club_id := _sid(p.club_id)
	if player_club_id == club_id:
		base["reason"] = "%s is already at your club." % p.full_name()
		return base
	var parent = world.clubs.get(player_club_id)
	if parent == null:
		base["reason"] = "Free agents cannot be loaned in."
		return base
	if not (parent.player_ids is Array) or not parent.player_ids.has(pid):
		base["reason"] = "%s is not available for loan." % p.full_name()
		return base
	if loans.has(pid):
		base["reason"] = "%s is already on loan." % p.full_name()
		return base
	# Defensive consistency: a player already in our squad cannot be loaned in again.
	if club.player_ids is Array and club.player_ids.has(pid):
		base["reason"] = "%s is already in your squad." % p.full_name()
		return base
	if _has_outstanding_installments(p):
		base["reason"] = "%s cannot be loaned in while an outstanding transfer installment plan is active." % p.full_name()
		return base
	if loans.size() >= MAX_LOANS:
		base["reason"] = "Loan limit reached (%d per season)." % MAX_LOANS
		return base
	if not (club.player_ids is Array):
		base["reason"] = "Squad data is unavailable."
		return base
	if not (parent.player_ids is Array):
		base["reason"] = "%s squad data is unavailable." % str(parent.name)
		return base
	var club_squad_size: int = club.player_ids.size()
	var parent_squad_size: int = parent.player_ids.size()
	if club_squad_size >= Transfers.MAX_SQUAD:
		base["reason"] = "Squad limit reached (%d players)." % Transfers.MAX_SQUAD
		return base
	if parent_squad_size <= Transfers.MIN_SQUAD:
		base["reason"] = "%s cannot loan %s out: their squad is already at the minimum." % [parent.name, p.full_name()]
		return base
	var wage: int = maxi(0, int(p.wage))
	base["wage"] = wage
	base["parent"] = parent
	if Transfers.wage_bill(world, club) + wage > int(club.wage_budget):
		base["reason"] = "Wage budget exceeded (need %s/wk for %s)." % [Transfers._short_money(wage), p.full_name()]
		return base
	# The parent club keeps players in its strongest XI unless it has enough
	# depth or an active partner-club agreement grants loan priority.
	var partner_priority: bool = PartnerClubs.loan_priority(career, str(parent.id))
	if not partner_priority and parent_squad_size < 24 and parent.best_xi(world.players).has(pid):
		base["reason"] = "%s see %s as a key player and will not loan him out." % [parent.name, p.full_name()]
		return base
	# Players who are settled and playing regularly are harder to prise away on loan.
	if not partner_priority and int(p.morale) >= 70 and parent_squad_size < 26 and parent.best_xi(world.players).has(pid):
		base["reason"] = "%s is settled at %s and not available for loan right now." % [p.full_name(), parent.name]
		return base
	base["ok"] = true
	return base


static func take(world, career, player_id: String) -> Dictionary:
	## Completes a loan: moves the player into the user squad and records the
	## parent club. Returns {ok, player, parent, wage, reason}.
	var pid := _sid(player_id)
	var check: Dictionary = can_loan(world, career, pid)
	if not check["ok"]:
		return check
	var club = career.current_club()
	if world == null or career == null or not (world.players is Dictionary) or not (world.clubs is Dictionary) or club == null:
		return {"ok": false, "reason": "Loan could not be completed.", "wage": 0, "parent": null}
	var p = world.players.get(pid)
	if p == null:
		return {"ok": false, "reason": "Loan could not be completed.", "wage": 0, "parent": null}
	var parent = world.clubs.get(_sid(p.club_id))
	if parent == null:
		return {"ok": false, "reason": "Loan could not be completed.", "wage": 0, "parent": null}
	# Prevent conflicting squad state if data changed mid-check.
	if not (parent.player_ids is Array) or not parent.player_ids.has(pid):
		return {"ok": false, "reason": "%s is no longer available for loan." % p.full_name(), "wage": 0, "parent": null}
	if (club.player_ids is Array and club.player_ids.has(pid)) or (career.loans is Dictionary and career.loans.has(pid)):
		return {"ok": false, "reason": "%s is already in your squad." % p.full_name(), "wage": 0, "parent": null}
	# Clear only stale/non-payable installment residue. Active plans are blocked in can_loan().
	_clear_stale_installment_plan(p)
	parent.player_ids.erase(pid)
	if not (club.player_ids is Array):
		club.player_ids = []
	if not club.player_ids.has(pid):
		club.player_ids.append(pid)
	p.club_id = _sid(club.id)
	p.squad_number = Transfers._free_number(world, club)
	p.morale = mini(100, maxi(0, int(p.morale)) + 5)
	# A player on loan should not remain on the transfer market list.
	p.transfer_listed = false
	p.transfer_listed_price = 0
	# Clear stale squad-management state from any previous spell at this club.
	if career.player_promises is Dictionary:
		career.player_promises.erase(pid)
	if career.transfer_requests is Dictionary:
		career.transfer_requests.erase(pid)
	if career.free_agent_ids is Array:
		career.free_agent_ids.erase(pid)
	if not (career.loans is Dictionary):
		career.loans = {}
	career.loans[pid] = {"parent_club_id": _sid(parent.id), "season": int(world.season), "wage": maxi(0, int(p.wage))}
	world.invalidate_strength(club.id)
	world.invalidate_strength(parent.id)
	career.add_news("Loan: %s joins %s on loan from %s for the season." % [p.full_name(), club.name, parent.name])
	return {"ok": true, "player": p, "parent": parent, "wage": maxi(0, int(p.wage)), "reason": ""}


static func return_all(world, career) -> Array:
	## Ends every loan (season rollover): loanees go back to their parent club.
	## Returns news lines. A player whose parent no longer exists becomes a
	## free agent instead of leaking out of the world.
	var lines: Array = []
	if career == null or world == null or not (career.loans is Dictionary):
		return lines
	if not (world.players is Dictionary) or not (world.clubs is Dictionary):
		# Can't safely resolve loan records; keep them for a later safe retry.
		return lines
	var loan_ids: Array = career.loans.keys()
	loan_ids.sort() # deterministic
	for pid in loan_ids:
		var player_id := _sid(pid)
		if player_id == "":
			continue
		var entry_raw = career.loans.get(pid, {})
		var entry: Dictionary = entry_raw if entry_raw is Dictionary else {}
		var p = world.players.get(player_id)
		if p == null:
			# Stale loan record with no player object; drop it on clear below.
			lines.append("Loan ended: a missing player record (%s) was removed from loan tracking." % player_id)
			continue
		var current = world.clubs.get(_sid(p.club_id))
		var parent_id := _sid(entry.get("parent_club_id", ""))
		var parent = world.clubs.get(parent_id) if parent_id != "" else null
		# Remove from the current club only when it is a real, different club.
		if current != null and (parent == null or _sid(current.id) != _sid(parent.id)):
			if current.player_ids is Array and current.player_ids.has(player_id):
				current.player_ids.erase(player_id)
			world.invalidate_strength(current.id)
		# Defensive: if state was inconsistent, also remove from the user's club when it's not the parent.
		var user_club = career.current_club()
		if user_club != null and (parent == null or _sid(user_club.id) != _sid(parent.id)):
			if user_club.player_ids is Array and user_club.player_ids.has(player_id) and (current == null or _sid(user_club.id) != _sid(current.id)):
				user_club.player_ids.erase(player_id)
				world.invalidate_strength(user_club.id)
		# The player is leaving the user's squad context; clear stale squad-management state.
		if career.player_promises is Dictionary:
			career.player_promises.erase(player_id)
		if career.transfer_requests is Dictionary:
			career.transfer_requests.erase(player_id)
		# A loanee should not stay marked as transfer-listed in stale state.
		p.transfer_listed = false
		p.transfer_listed_price = 0
		if parent != null:
			if not (parent.player_ids is Array):
				parent.player_ids = []
			var parent_has_player: bool = parent.player_ids.has(player_id)
			# Always return the loanee to the parent club at season rollover.
			# A parent squad being full is not a reason to strand a player as
			# a free agent: the player was already registered there before the loan.
			if current != null and _sid(current.id) == _sid(parent.id):
				# Ensure no duplicate entries; keep one.
				while parent.player_ids.count(player_id) > 1:
					parent.player_ids.erase(player_id)
			if not parent.player_ids.has(player_id):
				parent.player_ids.append(player_id)
			p.club_id = _sid(parent.id)
			p.squad_number = Transfers._free_number(world, parent)
			p.morale = clampi(int(p.morale), 0, 100)
			# Ensure the player is not immediately released by contract expiry
			# later in the same rollover (advance_season decrements contract_years,
			# then process_contract_expiry releases players with 0 years left).
			# Keep the existing term, but guarantee at least 2 years remaining.
			# advance_season() decrements contract_years by 1 during rollover,
			# and process_contract_expiry() releases players at 0 years. Setting
			# to at least 2 ensures the returned loanee survives both steps.
			p.contract_years = maxi(2, int(p.contract_years))
			# Defensive: a returning loanee should not remain transfer-listed.
			if p.transfer_listed or int(p.transfer_listed_price) != 0:
				p.transfer_listed = false
				p.transfer_listed_price = 0
			world.invalidate_strength(parent.id)
			lines.append("Loan ended: %s returns to %s." % [p.full_name(), parent.name])
		else:
			p.club_id = ""
			p.squad_number = 0
			if not (career.free_agent_ids is Array):
				career.free_agent_ids = []
			if not career.free_agent_ids.has(player_id):
				career.free_agent_ids.append(player_id)
			lines.append("Loan ended: %s's parent club was not found; he is now a free agent." % p.full_name())
	career.loans.clear()
	return lines
