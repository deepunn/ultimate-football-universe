extends RefCounted
## Loans: a player joins the user's club until the end of the season with no
## transfer fee. The borrowing club covers the player's full wage while on
## loan (consistent with the normal wage-budget rules) and the parent club
## keeps the registration. Loan state lives on the Career (`career.loans`,
## player id -> {parent_club_id, season, wage}) so older saves load with an
## empty default. The player is moved between the two squads like a transfer,
## so he can be selected, trained and played normally.

const Transfers = preload("res://scripts/core/transfers.gd")

const MAX_LOANS := 5


static func is_on_loan(career, player_id: String) -> bool:
	return career.loans.has(player_id)


static func parent_of(career, player_id: String) -> String:
	var entry: Dictionary = career.loans.get(player_id, {})
	return str(entry.get("parent_club_id", ""))


static func can_loan(world, career, player_id: String) -> Dictionary:
	## Validates a loan: window, squad/wage rules, parent-club willingness.
	var base := {"ok": false, "reason": "", "wage": 0, "parent": null}
	var club = career.current_club()
	var p = world.players.get(player_id)
	if p == null:
		base["reason"] = "Player not found."
		return base
	if p.club_id == club.id:
		base["reason"] = "Already at your club."
		return base
	var parent = world.clubs.get(p.club_id)
	if parent == null:
		base["reason"] = "Free agents cannot be loaned."
		return base
	if career.loans.has(player_id):
		base["reason"] = "Already on loan."
		return base
	if not Transfers.window_open(int(career.date_month)):
		base["reason"] = "The loan window is closed (opens in January and July-August)."
		return base
	if career.loans.size() >= MAX_LOANS:
		base["reason"] = "Maximum of %d loans per season reached." % MAX_LOANS
		return base
	if club.player_ids.size() >= Transfers.MAX_SQUAD:
		base["reason"] = "Squad limit reached (%d players)." % Transfers.MAX_SQUAD
		return base
	if parent.player_ids.size() <= Transfers.MIN_SQUAD:
		base["reason"] = "%s cannot loan out: squad too small." % parent.name
		return base
	var wage: int = int(p.wage)
	base["wage"] = wage
	base["parent"] = parent
	if Transfers.wage_bill(world, club) + wage > int(club.wage_budget):
		base["reason"] = "Wage budget exceeded (need %s/wk)." % Transfers._short_money(wage)
		return base
	# The parent club keeps the players in its strongest XI unless it has a
	# deep squad to cover the departure.
	if parent.player_ids.size() < 24 and parent.best_xi(world.players).has(player_id):
		base["reason"] = "%s consider him a key player and will not loan him out." % parent.name
		return base
	# Unsettled players are less likely to be loaned out; very unhappy players may still be allowed.
	# (No randomness: this is a deterministic realism guard based on morale.)
	if int(p.morale) < 25 and parent.player_ids.size() < 26:
		base["reason"] = "%s will not sanction a loan while the player is unsettled." % parent.name
		return base
	base["ok"] = true
	return base


static func take(world, career, player_id: String) -> Dictionary:
	## Completes a loan: moves the player into the user squad and records the
	## parent club. Returns {ok, player, parent, wage, reason}.
	var check: Dictionary = can_loan(world, career, player_id)
	if not check["ok"]:
		return check
	var club = career.current_club()
	var p = world.players[player_id]
	var parent = world.clubs[p.club_id]
	parent.player_ids.erase(player_id)
	club.player_ids.append(player_id)
	p.club_id = club.id
	p.squad_number = Transfers._free_number(world, club)
	p.morale = mini(100, int(p.morale) + 5)
	# A player on loan should not remain on the transfer market list.
	p.transfer_listed = false
	p.transfer_listed_price = 0
	career.loans[player_id] = {"parent_club_id": parent.id, "season": int(world.season), "wage": int(p.wage)}
	world.invalidate_strength(club.id)
	world.invalidate_strength(parent.id)
	return {"ok": true, "player": p, "parent": parent, "wage": int(p.wage), "reason": ""}


static func return_all(world, career) -> Array:
	## Ends every loan (season rollover): loanees go back to their parent club.
	## Returns news lines. A player whose parent no longer exists becomes a
	## free agent instead of leaking out of the world.
	var lines: Array = []
	var loan_ids: Array = career.loans.keys()
	loan_ids.sort() # deterministic
	for pid in loan_ids:
		var entry: Dictionary = career.loans[pid]
		var p = world.players.get(pid)
		if p == null:
			continue
		var current = world.clubs.get(p.club_id)
		if current != null:
			current.player_ids.erase(pid)
			world.invalidate_strength(current.id)
		var parent = world.clubs.get(str(entry.get("parent_club_id", "")))
		if parent != null:
			if parent.player_ids.size() >= Transfers.MAX_SQUAD and not parent.player_ids.has(pid):
				# Defensive fallback: do not overflow the parent squad.
				p.club_id = ""
				p.squad_number = 0
				if not career.free_agent_ids.has(pid):
					career.free_agent_ids.append(pid)
				lines.append("Loan ended: %s could not return to %s (squad full) and became a free agent." % [p.full_name(), parent.name])
			else:
				p.club_id = parent.id
				if not parent.player_ids.has(pid):
					parent.player_ids.append(pid)
				p.squad_number = Transfers._free_number(world, parent)
				world.invalidate_strength(parent.id)
				lines.append("Loan ended: %s returns to %s." % [p.full_name(), parent.name])
		else:
			p.club_id = ""
			p.squad_number = 0
			if not career.free_agent_ids.has(pid):
				career.free_agent_ids.append(pid)
			lines.append("Loan ended: %s is now a free agent." % p.full_name())
	career.loans.clear()
	return lines
