extends RefCounted
## Casino & football betting mini-games.
## All state lives on the career (`career.casino_state`) so it persists in
## saves, uses the manager's personal bank (not the club budget), and keeps
## stakes bounded with a daily wagering limit. Every random decision takes an
## explicit RNG so outcomes are deterministic in tests.

const MIN_STAKE := 100
const MAX_STAKE := 10000
const DAILY_LIMIT := 25000
const HISTORY_LIMIT := 40
const BET_HISTORY_LIMIT := 60
const HOUSE_MARGIN := 0.08

const SLOT_SYMBOLS := ["cherry", "lemon", "bell", "star", "seven"]
const SLOT_WEIGHTS := [35.0, 28.0, 20.0, 12.0, 5.0]
const SLOT_TRIPLE_PAYOUT := {
	"cherry": 5.0,
	"lemon": 3.0,
	"bell": 12.0,
	"star": 25.0,
	"seven": 50.0,
}


static func ensure(career) -> Dictionary:
	## Returns the casino state dictionary, creating safe defaults if missing.
	if career == null:
		return {}
	var raw = career.get("casino_state")
	var state: Dictionary = raw if raw is Dictionary else {}
	if not (state.get("pending_bets") is Array):
		state["pending_bets"] = []
	if not (state.get("bet_history") is Array):
		state["bet_history"] = []
	if not (state.get("history") is Array):
		state["history"] = []
	if not (state.get("blackjack") is Dictionary):
		state["blackjack"] = {}
	state["limit_day"] = str(state.get("limit_day", ""))
	state["staked_today"] = maxi(0, int(state.get("staked_today", 0)))
	state["total_wagered"] = maxi(0, int(state.get("total_wagered", 0)))
	state["total_won"] = maxi(0, int(state.get("total_won", 0)))
	state["net"] = int(state.get("net", 0))
	state["next_bet_id"] = maxi(1, int(state.get("next_bet_id", 1)))
	state["next_round_id"] = maxi(1, int(state.get("next_round_id", 1)))
	career.set("casino_state", state)
	return state


static func _bank(career) -> int:
	if career == null or not (career.personal is Dictionary):
		return 0
	return maxi(0, int(career.personal.get("bank", 0)))


static func _set_bank(career, value: int) -> void:
	if career == null or not (career.personal is Dictionary):
		return
	career.personal["bank"] = maxi(0, int(value))


static func _day_key(career) -> String:
	if career == null:
		return ""
	return "%04d-%02d-%02d" % [int(career.date_year), int(career.date_month), int(career.date_day)]


static func _sync_day(state: Dictionary, day: String) -> void:
	if str(state.get("limit_day", "")) != day:
		state["limit_day"] = day
		state["staked_today"] = 0


static func limits(career) -> Dictionary:
	var state := ensure(career)
	var day := _day_key(career)
	_sync_day(state, day)
	var staked: int = int(state.get("staked_today", 0))
	return {
		"daily_limit": DAILY_LIMIT,
		"staked_today": staked,
		"remaining": maxi(0, DAILY_LIMIT - staked),
		"min_stake": MIN_STAKE,
		"max_stake": MAX_STAKE,
		"bank": _bank(career),
	}


static func _validate_stake(career, stake, state: Dictionary = {}) -> Dictionary:
	var amount: int = int(stake)
	if amount < MIN_STAKE:
		return {"ok": false, "reason": "Minimum stake is €%d." % MIN_STAKE}
	if amount > MAX_STAKE:
		return {"ok": false, "reason": "Maximum stake is €%d." % MAX_STAKE}
	if amount > _bank(career):
		return {"ok": false, "reason": "Not enough money in your personal bank."}
	var st: Dictionary = state if not state.is_empty() else ensure(career)
	var day := _day_key(career)
	_sync_day(st, day)
	if int(st.get("staked_today", 0)) + amount > DAILY_LIMIT:
		var remaining: int = maxi(0, DAILY_LIMIT - int(st.get("staked_today", 0)))
		return {"ok": false, "reason": "Daily casino limit reached (€%d remaining today)." % remaining}
	return {"ok": true, "reason": ""}


static func _commit_stake(state: Dictionary, amount: int) -> void:
	state["staked_today"] = int(state.get("staked_today", 0)) + amount
	state["total_wagered"] = int(state.get("total_wagered", 0)) + amount


static func _record_personal(career, amount: int, text: String) -> void:
	if career == null:
		return
	if not (career.personal_history is Array):
		career.personal_history = []
	career.personal_history.push_front({"date": str(career.date_string()), "amount": int(amount), "text": text})
	if career.personal_history.size() > 30:
		career.personal_history.resize(30)


static func _push_history(state: Dictionary, entry: Dictionary) -> void:
	var history: Array = state.get("history", [])
	history.push_front(entry)
	if history.size() > HISTORY_LIMIT:
		history.resize(HISTORY_LIMIT)
	state["history"] = history


## ------------------------------------------------------------------ Sports betting

static func match_probabilities(home, away) -> Dictionary:
	## Deterministic 1X2 model from club reputation plus a home advantage.
	if home == null or away == null:
		return {"home": 0.40, "draw": 0.28, "away": 0.32}
	var rh: float = float(int(home.reputation)) + 6.0
	var ra: float = float(int(away.reputation))
	var diff: float = rh - ra
	var pHome: float = 1.0 / (1.0 + pow(10.0, -diff / 28.0))
	var pDraw: float = clampf(0.28 - absf(diff) * 0.0018, 0.16, 0.30)
	var home_win: float = pHome * (1.0 - pDraw)
	var away_win: float = (1.0 - pHome) * (1.0 - pDraw)
	return {"home": home_win, "draw": pDraw, "away": away_win}


static func _price(prob: float) -> float:
	if prob <= 0.0001:
		return 250.0
	var raw: float = (1.0 - HOUSE_MARGIN) / prob
	return maxf(1.05, round(raw * 100.0) / 100.0)


static func match_odds(home, away) -> Dictionary:
	var probs := match_probabilities(home, away)
	return {
		"home": _price(float(probs["home"])),
		"draw": _price(float(probs["draw"])),
		"away": _price(float(probs["away"])),
		"probabilities": probs,
	}


static func next_bet_fixture(career) -> Dictionary:
	if career == null or career.world == null:
		return {}
	var nm = career.next_match()
	if not (nm is Dictionary) or nm.is_empty():
		return {}
	var home = nm.get("home")
	var away = nm.get("away")
	if home == null or away == null:
		return {}
	return {
		"kind": str(nm.get("kind", "league")),
		"round": int(nm.get("round", 0)),
		"home_id": str(home.id),
		"away_id": str(away.id),
		"home_name": str(home.name),
		"away_name": str(away.name),
		"odds": match_odds(home, away),
	}


static func place_match_bet(career, market: String, stake) -> Dictionary:
	if career == null:
		return {"ok": false, "reason": "No active career."}
	var state := ensure(career)
	var check: Dictionary = _validate_stake(career, stake, state)
	if not check["ok"]:
		return check
	var fixture: Dictionary = next_bet_fixture(career)
	if fixture.is_empty():
		return {"ok": false, "reason": "No upcoming fixture to bet on."}
	var pick: String = market.to_lower()
	var odds_map: Dictionary = fixture.get("odds", {})
	if not ["home", "draw", "away"].has(pick):
		return {"ok": false, "reason": "Choose a home win, draw or away win."}
	var amount: int = int(stake)
	var odds: float = float(odds_map.get(pick, 0.0))
	if odds <= 0.0:
		return {"ok": false, "reason": "Odds are unavailable for this market."}
	_set_bank(career, _bank(career) - amount)
	_commit_stake(state, amount)
	var bet_id: int = int(state.get("next_bet_id", 1))
	state["next_bet_id"] = bet_id + 1
	var bet := {
		"id": bet_id,
		"placed_date": str(career.date_string()),
		"kind": str(fixture["kind"]),
		"round": int(fixture["round"]),
		"home_id": str(fixture["home_id"]),
		"away_id": str(fixture["away_id"]),
		"home_name": str(fixture["home_name"]),
		"away_name": str(fixture["away_name"]),
		"market": pick,
		"stake": amount,
		"odds": odds,
		"potential": int(round(float(amount) * odds)),
		"status": "pending",
	}
	var pending: Array = state.get("pending_bets", [])
	pending.push_back(bet)
	state["pending_bets"] = pending
	var bet_history: Array = state.get("bet_history", [])
	bet_history.push_front(bet.duplicate(true))
	if bet_history.size() > BET_HISTORY_LIMIT:
		bet_history.resize(BET_HISTORY_LIMIT)
	state["bet_history"] = bet_history
	_record_personal(career, -amount, "Casino bet: %s on %s vs %s @ %.2f" % [pick, str(fixture["home_name"]), str(fixture["away_name"]), odds])
	return {"ok": true, "bet": bet, "odds": odds, "potential": int(bet["potential"]), "balance": _bank(career), "reason": ""}


static func settle_match_bets(career, res: Dictionary) -> Array:
	## Resolves pending bets that match a completed fixture. Returns news lines.
	var lines: Array = []
	if career == null or res.is_empty():
		return lines
	var state := ensure(career)
	var pending: Array = state.get("pending_bets", [])
	if pending.is_empty():
		return lines
	var home_id: String = str(res.get("home_id", ""))
	var away_id: String = str(res.get("away_id", ""))
	var hg: int = int(res.get("home_goals", 0))
	var ag: int = int(res.get("away_goals", 0))
	var outcome := "draw"
	if hg > ag:
		outcome = "home"
	elif ag > hg:
		outcome = "away"
	var still_pending: Array = []
	for raw_bet in pending:
		if not (raw_bet is Dictionary):
			continue
		var bet: Dictionary = raw_bet
		if str(bet.get("home_id", "")) != home_id or str(bet.get("away_id", "")) != away_id:
			still_pending.push_back(bet)
			continue
		var won: bool = str(bet.get("market", "")) == outcome
		var stake: int = int(bet.get("stake", 0))
		var payout: int = 0
		if won:
			payout = int(round(float(stake) * float(bet.get("odds", 0.0))))
			_set_bank(career, _bank(career) + payout)
			_record_personal(career, payout, "Casino win: %s %s %d-%d @ %.2f" % [str(bet.get("market", "")), str(bet.get("home_name", "")), hg, ag, float(bet.get("odds", 0.0))])
		state["total_won"] = int(state.get("total_won", 0)) + payout
		state["net"] = int(state.get("net", 0)) + (payout - stake)
		var settled: Dictionary = bet.duplicate(true)
		settled["status"] = "won" if won else "lost"
		settled["settled_date"] = str(career.date_string())
		settled["payout"] = payout
		settled["net"] = payout - stake
		var history: Array = state.get("bet_history", [])
		for i in range(history.size()):
			if history[i] is Dictionary and int(history[i].get("id", -1)) == int(bet.get("id", -2)):
				history[i] = settled.duplicate(true)
				break
		state["bet_history"] = history
		if won:
			lines.append("Casino: bet won! %s %d-%d returned €%d." % [str(bet.get("home_name", "")), hg, ag, payout])
		else:
			lines.append("Casino: bet lost (%s %d-%d)." % [str(bet.get("home_name", "")), hg, ag])
	state["pending_bets"] = still_pending
	return lines


## ------------------------------------------------------------------ Slots

static func _slot_symbol(roll: float) -> String:
	var total := 0.0
	for w in SLOT_WEIGHTS:
		total += float(w)
	var target: float = clampf(roll, 0.0, 0.999999) * total
	var acc := 0.0
	for i in range(SLOT_SYMBOLS.size()):
		acc += float(SLOT_WEIGHTS[i])
		if target < acc:
			return str(SLOT_SYMBOLS[i])
	return str(SLOT_SYMBOLS[SLOT_SYMBOLS.size() - 1])


static func spin_slots(career, rng, stake) -> Dictionary:
	if career == null or rng == null:
		return {"ok": false, "reason": "Casino unavailable."}
	var state := ensure(career)
	var check: Dictionary = _validate_stake(career, stake, state)
	if not check["ok"]:
		return check
	var amount: int = int(stake)
	_set_bank(career, _bank(career) - amount)
	_commit_stake(state, amount)
	var reels: Array = []
	for _i in range(3):
		reels.append(_slot_symbol(rng.range_f(0.0, 1.0)))
	var payout := 0
	if reels[0] == reels[1] and reels[1] == reels[2]:
		payout = int(round(float(amount) * float(SLOT_TRIPLE_PAYOUT.get(str(reels[0]), 3.0))))
	elif reels.count("cherry") == 2:
		payout = amount * 2
	elif reels[0] == reels[1] or reels[1] == reels[2] or reels[0] == reels[2]:
		payout = amount
	var net: int = payout - amount
	if payout > 0:
		_set_bank(career, _bank(career) + payout)
		_record_personal(career, payout, "Slots win: %s" % " | ".join(reels))
	else:
		_record_personal(career, -amount, "Slots bet: %s" % " | ".join(reels))
	state["total_won"] = int(state.get("total_won", 0)) + payout
	state["net"] = int(state.get("net", 0)) + net
	var round_id: int = int(state.get("next_round_id", 1))
	state["next_round_id"] = round_id + 1
	var detail := "Slots: %s (%s)" % [" | ".join(reels), "won €%d" % payout if payout > 0 else "lost"]
	_push_history(state, {"id": round_id, "game": "slots", "date": str(career.date_string()), "stake": amount, "payout": payout, "net": net, "detail": detail, "reels": reels.duplicate()})
	return {"ok": true, "reels": reels, "stake": amount, "payout": payout, "net": net, "balance": _bank(career), "detail": detail, "reason": ""}


## ------------------------------------------------------------------ Blackjack

static func _new_deck(rng) -> Array:
	var deck: Array = []
	for _suit in range(4):
		for rank in [11, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10]:
			deck.append(int(rank))
	rng.shuffle(deck)
	return deck


static func _draw(deck: Array) -> int:
	if deck.is_empty():
		return 2
	return int(deck.pop_back())


static func _hand_value(cards: Array) -> int:
	var total := 0
	var aces := 0
	for raw in cards:
		var v: int = int(raw)
		if v == 11:
			aces += 1
		total += v
	while total > 21 and aces > 0:
		total -= 10
		aces -= 1
	return total


static func _is_natural(cards: Array) -> bool:
	return cards.size() == 2 and _hand_value(cards) == 21


static func _finish_blackjack(career, state: Dictionary, status: String, payout: int) -> Dictionary:
	var hand: Dictionary = state.get("blackjack", {})
	var stake: int = int(hand.get("bet", 0))
	var player: Array = hand.get("player", [])
	var dealer: Array = hand.get("dealer", [])
	var net: int = payout - stake
	if payout > 0:
		_set_bank(career, _bank(career) + payout)
		_record_personal(career, payout, "Blackjack %s: %s" % [status, str(payout)])
	state["total_won"] = int(state.get("total_won", 0)) + payout
	state["net"] = int(state.get("net", 0)) + net
	var round_id: int = int(state.get("next_round_id", 1))
	state["next_round_id"] = round_id + 1
	var detail := "Blackjack %s: %d vs %d" % [status, _hand_value(player), _hand_value(dealer)]
	_push_history(state, {"id": round_id, "game": "blackjack", "date": str(career.date_string()), "stake": stake, "payout": payout, "net": net, "detail": detail, "player": player.duplicate(), "dealer": dealer.duplicate()})
	state["blackjack"] = {}
	return {"ok": true, "status": status, "player": player, "dealer": dealer, "player_total": _hand_value(player), "dealer_total": _hand_value(dealer), "bet": stake, "payout": payout, "net": net, "balance": _bank(career), "detail": detail, "reason": ""}


static func blackjack_start(career, rng, stake) -> Dictionary:
	if career == null or rng == null:
		return {"ok": false, "reason": "Casino unavailable."}
	var state := ensure(career)
	if not (state.get("blackjack", {}) as Dictionary).is_empty():
		return {"ok": false, "reason": "Finish the current blackjack hand first."}
	var check: Dictionary = _validate_stake(career, stake, state)
	if not check["ok"]:
		return check
	var amount: int = int(stake)
	_set_bank(career, _bank(career) - amount)
	_commit_stake(state, amount)
	var deck: Array = _new_deck(rng)
	var player: Array = [_draw(deck), _draw(deck)]
	var dealer: Array = [_draw(deck), _draw(deck)]
	var hand := {
		"bet": amount,
		"player": player,
		"dealer": dealer,
		"deck": deck,
		"doubled": false,
		"status": "player_turn",
	}
	state["blackjack"] = hand
	var player_nat: bool = _is_natural(player)
	var dealer_nat: bool = _is_natural(dealer)
	if player_nat or dealer_nat:
		if player_nat and dealer_nat:
			return _finish_blackjack(career, state, "push", amount)
		if player_nat:
			return _finish_blackjack(career, state, "blackjack", amount + int(floor(float(amount) * 1.5)))
		return _finish_blackjack(career, state, "lost", 0)
	return {"ok": true, "status": "player_turn", "player": player, "dealer": dealer, "player_total": _hand_value(player), "dealer_total": _hand_value(dealer), "bet": amount, "payout": 0, "net": 0, "balance": _bank(career), "detail": "Blackjack hand dealt", "reason": ""}


static func blackjack_action(career, action: String) -> Dictionary:
	if career == null:
		return {"ok": false, "reason": "Casino unavailable."}
	var state := ensure(career)
	var hand: Dictionary = state.get("blackjack", {})
	if hand.is_empty():
		return {"ok": false, "reason": "No active blackjack hand."}
	var act: String = action.to_lower()
	var player: Array = hand.get("player", [])
	var dealer: Array = hand.get("dealer", [])
	var deck: Array = hand.get("deck", [])
	var stake: int = int(hand.get("bet", 0))
	if act == "hit":
		player.append(_draw(deck))
		hand["player"] = player
		if _hand_value(player) > 21:
			return _finish_blackjack(career, state, "lost", 0)
		return {"ok": true, "status": "player_turn", "player": player, "dealer": dealer, "player_total": _hand_value(player), "dealer_total": _hand_value(dealer), "bet": stake, "payout": 0, "net": 0, "balance": _bank(career), "detail": "Card drawn", "reason": ""}
	if act == "double":
		if bool(hand.get("doubled", false)):
			return {"ok": false, "reason": "This hand has already been doubled."}
		if _bank(career) < stake:
			return {"ok": false, "reason": "Not enough money to double down."}
		var extra_check: Dictionary = _validate_stake(career, stake, state)
		if not extra_check["ok"]:
			return extra_check
		_set_bank(career, _bank(career) - stake)
		_commit_stake(state, stake)
		stake *= 2
		hand["bet"] = stake
		hand["doubled"] = true
		player.append(_draw(deck))
		hand["player"] = player
		if _hand_value(player) > 21:
			return _finish_blackjack(career, state, "lost", 0)
	elif act != "stand":
		return {"ok": false, "reason": "Unknown blackjack action."}
	# Stand / double: the dealer draws to 17.
	while _hand_value(dealer) < 17:
		dealer.append(_draw(deck))
	hand["dealer"] = dealer
	var pv: int = _hand_value(player)
	var dv: int = _hand_value(dealer)
	if dv > 21 or pv > dv:
		return _finish_blackjack(career, state, "won", stake * 2)
	if pv == dv:
		return _finish_blackjack(career, state, "push", stake)
	return _finish_blackjack(career, state, "lost", 0)


static func active_blackjack(career) -> Dictionary:
	if career == null:
		return {}
	return (ensure(career).get("blackjack", {}) as Dictionary).duplicate(true)


static func clear_pending_bets(career) -> void:
	if career == null:
		return
	var state := ensure(career)
	state["pending_bets"] = []
	state["blackjack"] = {}
