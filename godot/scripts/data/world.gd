extends RefCounted
## The football world: countries, leagues, clubs and players.
## Real-world worlds (source == "real") use a compact save format: identity
## comes from res://data/world_real.json, attributes/state are stored as
## base64-packed columns and fixtures are regenerated deterministically.

const Rng = preload("res://scripts/core/rng.gd")
const LeagueData = preload("res://scripts/data/league.gd")
const ClubData = preload("res://scripts/data/club.gd")
const PlayerData = preload("res://scripts/data/player.gd")
const LeagueSim = preload("res://scripts/sim/league_sim.gd")

var version := 1
var seed_value := 0
var season := 2026
var source := "fictional"  # "fictional" or "real" (shipped real-world database)
var countries := []       # [{code, name}]
var league_order := []    # league ids in display order
var leagues := {}         # id -> LeagueData
var clubs := {}           # id -> ClubData
var players := {}         # id -> PlayerData
var strength_cache := {}  # club_id -> {attack, defense, midfield, overall} (rebuilt lazily)


func league(id: String):
	return leagues.get(id)


func club(id: String):
	return clubs.get(id)


func player(id: String):
	return players.get(id)


func next_player_id() -> String:
	var n: int = players.size() + 1
	while players.has("P%05d" % n):
		n += 1
	return "P%05d" % n


func invalidate_strength(club_id: String = "") -> void:
	if club_id == "":
		strength_cache.clear()
	else:
		strength_cache.erase(club_id)


func clubs_in_league(league_id: String) -> Array:
	var l = leagues.get(league_id)
	if l == null:
		return []
	var out: Array = []
	for cid in l.club_ids:
		if clubs.has(cid):
			out.append(clubs[cid])
	return out


func squad_of(club_id: String) -> Array:
	var c = clubs.get(club_id)
	if c == null:
		return []
	var out: Array = []
	for pid in c.player_ids:
		if players.has(pid):
			out.append(players[pid])
	return out


func top_scorers(league_id: String, limit: int = 10) -> Array:
	var l = leagues.get(league_id)
	if l == null:
		return []
	var list: Array = []
	for cid in l.club_ids:
		var c = clubs.get(cid)
		if c == null:
			continue
		for pid in c.player_ids:
			if players.has(pid):
				var p = players[pid]
				if int(p.season_stats.get("goals", 0)) > 0:
					list.append(p)
	list.sort_custom(func(a, b): return int(a.season_stats.get("goals", 0)) > int(b.season_stats.get("goals", 0)))
	return list.slice(0, limit)


func to_dict() -> Dictionary:
	if source == "real":
		return _to_real_dict()
	var ldict := {}
	for lid in leagues.keys():
		var l = leagues.get(lid)
		if l != null and l.has_method("to_dict"):
			ldict[str(lid)] = l.to_dict()
	var cdict := {}
	for cid in clubs.keys():
		var c = clubs.get(cid)
		if c != null and c.has_method("to_dict"):
			cdict[str(cid)] = c.to_dict()
	var pdict := {}
	for pid in players.keys():
		var p = players.get(pid)
		if p != null and p.has_method("to_dict"):
			pdict[str(pid)] = p.to_dict()
	var safe_countries: Array = countries.duplicate(true) if typeof(countries) == TYPE_ARRAY else []
	var safe_order: Array = league_order.duplicate() if typeof(league_order) == TYPE_ARRAY else []
	return {
		"version": version, "seed": seed_value, "season": season, "source": source, "countries": safe_countries,
		"league_order": safe_order, "leagues": ldict, "clubs": cdict, "players": pdict,
	}


static func from_dict(d: Dictionary):
	if d == null or typeof(d) != TYPE_DICTIONARY:
		d = {}
	if int(d.get("version", 1)) == 2 and str(d.get("source", "")) == "real":
		return _from_real_dict(d)
	var w = load("res://scripts/data/world.gd").new()
	w.version = int(d.get("version", 1))
	w.seed_value = int(d.get("seed", 0))
	w.season = int(d.get("season", 2026))
	w.source = str(d.get("source", "fictional"))
	var raw_countries = d.get("countries", [])
	w.countries = raw_countries.duplicate(true) if typeof(raw_countries) == TYPE_ARRAY else []
	var raw_order = d.get("league_order", [])
	w.league_order = []
	if typeof(raw_order) == TYPE_ARRAY:
		for lid in raw_order:
			var s := str(lid)
			if s.is_empty() or w.league_order.has(s):
				continue
			w.league_order.append(s)
	var raw_leagues = d.get("leagues", {})
	if typeof(raw_leagues) == TYPE_DICTIONARY:
		for lid in raw_leagues.keys():
			var lid_s := str(lid)
			if lid_s.is_empty():
				continue
			var ld = raw_leagues[lid]
			if typeof(ld) != TYPE_DICTIONARY:
				continue
			var league_obj = LeagueData.from_dict(ld)
			if league_obj == null:
				continue
			w.leagues[lid_s] = league_obj
	var raw_clubs = d.get("clubs", {})
	if typeof(raw_clubs) == TYPE_DICTIONARY:
		for cid in raw_clubs.keys():
			var cd = raw_clubs[cid]
			if typeof(cd) == TYPE_DICTIONARY:
				w.clubs[str(cid)] = ClubData.from_dict(cd)
	var raw_players = d.get("players", {})
	if typeof(raw_players) == TYPE_DICTIONARY:
		for pid in raw_players.keys():
			var pd = raw_players[pid]
			if typeof(pd) == TYPE_DICTIONARY:
				w.players[str(pid)] = PlayerData.from_dict(pd)
	# Clamp round progress against fixture data (guards corrupt/mismatched saves).
	for lid in w.leagues.keys():
		var l = w.leagues[lid]
		if l == null:
			continue
		var fixtures = l.fixtures if typeof(l.fixtures) == TYPE_ARRAY else []
		if typeof(l.fixtures) != TYPE_ARRAY:
			l.fixtures = fixtures
		if int(l.round_index) < 0:
			l.round_index = 0
		elif int(l.round_index) > fixtures.size():
			l.round_index = fixtures.size()
	# Drop dangling/duplicate league ids (keeps partial/corrupt saves from leaving ghost references).
	var valid_order: Array = []
	for lid in w.league_order:
		var lid_s := str(lid)
		if lid_s.is_empty() or not w.leagues.has(lid_s) or valid_order.has(lid_s):
			continue
		valid_order.append(lid_s)
	w.league_order = valid_order
	return w


# ------------------------------------------------------------------ compact real-world save

func _to_real_dict() -> Dictionary:
	var WG = load("res://scripts/data/world_generator.gd")
	var src: Dictionary = WG.real_source()
	WG._ensure_real_index()
	var base_season := int(src.get("season", 2026))
	var base_count: int = WG.real_player_count()
	var club_order: Array = clubs.keys()
	var club_index := {}
	for ci in range(club_order.size()):
		club_index[club_order[ci]] = ci
	var n: int = players.size()
	# Player ids are not guaranteed to be contiguous: academy releases erase
	# players and new players get higher ids. Encode the real slot count with
	# a presence bitmap so the packed columns never shift.
	var max_id: int = n
	for pid in players.keys():
		var ps := str(pid)
		if ps.begins_with("P"):
			max_id = maxi(max_id, int(ps.substr(1)))
	var present := PackedByteArray()
	present.resize((max_id + 7) >> 3)
	var attr_bytes := PackedByteArray()
	var ovr_bytes := PackedByteArray()
	var pot_bytes := PackedByteArray()
	var con_bytes := PackedByteArray()
	var mor_bytes := PackedByteArray()
	var form_bytes := PackedByteArray()
	var fit_bytes := PackedByteArray()
	var inj_bytes := PackedByteArray()
	var club_bytes := PackedByteArray()
	club_bytes.resize(n * 2)
	var num_bytes := PackedByteArray()
	num_bytes.resize(n * 2)
	var conf_bytes := PackedByteArray()
	var lead_bytes := PackedByteArray()
	var rel_map := {}
	var stats := {}
	var player_fields := {}
	var extra_stats := {}
	var extra: Array = []
	var k := 0
	for i in range(max_id):
		var pid := "P%05d" % (i + 1)
		var p = players.get(pid)
		if p == null:
			continue
		present[i >> 3] |= 1 << (i & 7)
		if p.attrs.size() < PlayerData.ATTR_KEYS.size():
			p.attrs.resize(PlayerData.ATTR_KEYS.size())
			p.attrs.fill(50)
		attr_bytes.append_array(p.attrs)
		ovr_bytes.append(clampi(p.overall, 1, 255))
		pot_bytes.append(clampi(p.potential, 1, 255))
		con_bytes.append(clampi(p.contract_years, 0, 255))
		mor_bytes.append(clampi(p.morale, 0, 255))
		form_bytes.append(clampi(p.form, 0, 255))
		fit_bytes.append(clampi(p.fitness, 0, 255))
		inj_bytes.append(clampi(p.injury_days, 0, 255))
		conf_bytes.append(clampi(int(p.confidence), 0, 255))
		lead_bytes.append(clampi(int(p.leadership), 0, 255))
		var rels = p.relationships
		if typeof(rels) == TYPE_DICTIONARY and not (rels as Dictionary).is_empty():
			rel_map[pid] = (rels as Dictionary).duplicate()
		var ci: int = club_index.get(p.club_id, 65535)
		club_bytes.encode_u16(k * 2, ci)
		num_bytes.encode_u16(k * 2, clampi(p.squad_number, 0, 65535))
		var s: Dictionary = p.season_stats if typeof(p.season_stats) == TYPE_DICTIONARY else {}
		var cs: Dictionary = p.career_stats if typeof(p.career_stats) == TYPE_DICTIONARY else {}
		var sa := int(s.get("apps", 0))
		var sg := int(s.get("goals", 0))
		var sas := int(s.get("assists", 0))
		var ca := int(cs.get("apps", 0))
		var cg := int(cs.get("goals", 0))
		var cas := int(cs.get("assists", 0))
		if sa != 0 or sg != 0 or sas != 0 or ca != 0 or cg != 0 or cas != 0:
			stats[pid] = [sa, sg, sas, ca, cg, cas]
		# Dynamic fields outside the packed columns: negotiated wages/values
		# (only when they differ from the derived default), contract/market
		# fields and extra season-stat keys (international duty, relations).
		var orig_wage: int = int(p.wage)
		var orig_value: int = int(p.value)
		p.recompute_value()
		var derived_wage: int = int(p.wage)
		var derived_value: int = int(p.value)
		p.wage = orig_wage
		p.value = orig_value
		var pfields := {}
		if orig_wage != derived_wage:
			pfields["wage"] = orig_wage
		if orig_value != derived_value:
			pfields["value"] = orig_value
		if int(p.release_clause) != 0:
			pfields["release_clause"] = int(p.release_clause)
		if int(p.agent_fee_percent) != 5:
			pfields["agent_fee_percent"] = int(p.agent_fee_percent)
		if bool(p.transfer_listed):
			pfields["transfer_listed"] = true
		if int(p.transfer_listed_price) != 0:
			pfields["transfer_listed_price"] = int(p.transfer_listed_price)
		if int(p.contract_extension_fee) != 0:
			pfields["contract_extension_fee"] = int(p.contract_extension_fee)
		if int(p.signing_bonus) != 0:
			pfields["signing_bonus"] = int(p.signing_bonus)
		if int(p.loyalty_bonus) != 0:
			pfields["loyalty_bonus"] = int(p.loyalty_bonus)
		if int(p.appearance_bonus) != 0:
			pfields["appearance_bonus"] = int(p.appearance_bonus)
		if int(p.goal_bonus) != 0:
			pfields["goal_bonus"] = int(p.goal_bonus)
		if int(p.fee_installments) != 1:
			pfields["fee_installments"] = int(p.fee_installments)
		if int(p.installments_paid) != 0:
			pfields["installments_paid"] = int(p.installments_paid)
		if int(p.installment_amount) != 0:
			pfields["installment_amount"] = int(p.installment_amount)
		if int(p.installment_due_month) != 0:
			pfields["installment_due_month"] = int(p.installment_due_month)
		if str(p.installment_payee_id) != "":
			pfields["installment_payee_id"] = str(p.installment_payee_id)
		if not pfields.is_empty():
			player_fields[pid] = pfields
		var xstats := {}
		if typeof(p.season_stats) == TYPE_DICTIONARY:
			for sk in p.season_stats.keys():
				var skey: String = str(sk)
				if skey == "apps" or skey == "goals" or skey == "assists":
					continue
				xstats[skey] = p.season_stats[sk]
		if not xstats.is_empty():
			extra_stats[pid] = xstats
		if i + 1 > base_count:
			extra.append([i + 1, p.first_name, p.last_name, p.country, p.position, int(p.age) - (season - base_season)])
		k += 1
	var clubs_out: Array = []
	for cid in club_order:
		var c = clubs.get(cid)
		if c == null:
			# Keep club_order/clubs_out alignment; emit safe defaults (no fabricated identity).
			clubs_out.append([0, 0, 65, 65, "4-3-3", 3, 3, 3, 3, 3, 5000])
			continue
		var t: Dictionary = c.tactics if typeof(c.tactics) == TYPE_DICTIONARY else {}
		clubs_out.append([int(c.budget), int(c.wage_budget), clampi(int(c.board_confidence), 0, 100), clampi(int(c.fan_confidence), 0, 100), str(c.formation),
			clampi(int(t.get("mentality", 3)), 1, 5), clampi(int(t.get("pressing", 3)), 1, 5), clampi(int(t.get("tempo", 3)), 1, 5),
			clampi(int(t.get("width", 3)), 1, 5), clampi(int(t.get("passing_risk", 3)), 1, 5), maxi(1000, int(c.stadium_capacity))])
	var leagues_out := {}
	for lid in league_order:
		var l = leagues.get(lid)
		if l == null:
			continue
		var tf: Array = []
		var l_club_ids = l.club_ids if typeof(l.club_ids) == TYPE_ARRAY else []
		for cid in l_club_ids:
			var raw_row = l.table.get(cid, {}) if typeof(l.table) == TYPE_DICTIONARY else {}
			var row: Dictionary = raw_row if typeof(raw_row) == TYPE_DICTIONARY else {}
			tf.append(int(row.get("played", 0)))
			tf.append(int(row.get("won", 0)))
			tf.append(int(row.get("drawn", 0)))
			tf.append(int(row.get("lost", 0)))
			tf.append(int(row.get("gf", 0)))
			tf.append(int(row.get("ga", 0)))
			tf.append(int(row.get("pts", 0)))
		var safe_club_ids: Array = []
		for cid in l_club_ids:
			safe_club_ids.append(str(cid))
		leagues_out[str(lid)] = [maxi(0, int(l.round_index)), int(l.season), safe_club_ids, tf]
	return {
		"version": 2, "source": "real", "seed": seed_value, "season": season, "player_count": n,
		"player_slots": max_id, "present": Marshalls.raw_to_base64(present),
		"countries": countries.duplicate(true), "league_order": league_order.duplicate(),
		"club_order": club_order, "clubs": clubs_out, "leagues": leagues_out,
		"cols": {
			"attrs": Marshalls.raw_to_base64(attr_bytes), "overall": Marshalls.raw_to_base64(ovr_bytes),
			"potential": Marshalls.raw_to_base64(pot_bytes), "contract": Marshalls.raw_to_base64(con_bytes),
			"morale": Marshalls.raw_to_base64(mor_bytes), "form": Marshalls.raw_to_base64(form_bytes),
			"fitness": Marshalls.raw_to_base64(fit_bytes), "injury": Marshalls.raw_to_base64(inj_bytes),
			"club": Marshalls.raw_to_base64(club_bytes), "number": Marshalls.raw_to_base64(num_bytes),
			"confidence": Marshalls.raw_to_base64(conf_bytes), "leadership": Marshalls.raw_to_base64(lead_bytes),
		},
		"extra": extra, "stats": stats, "relationships": rel_map,
		"player_fields": player_fields, "extra_stats": extra_stats,
	}


static func _from_real_dict(d: Dictionary):
	if d == null or typeof(d) != TYPE_DICTIONARY:
		d = {}
	var WG = load("res://scripts/data/world_generator.gd")
	var src: Dictionary = WG.real_source() if typeof(WG.real_source()) == TYPE_DICTIONARY else {}
	WG._ensure_real_index()
	var w = load("res://scripts/data/world.gd").new()
	w.version = 2
	w.seed_value = int(d.get("seed", 0))
	w.season = int(d.get("season", 2026))
	w.source = "real"
	var raw_countries = d.get("countries", [])
	w.countries = raw_countries.duplicate(true) if typeof(raw_countries) == TYPE_ARRAY else []
	var raw_order = d.get("league_order", [])
	w.league_order = []
	if typeof(raw_order) == TYPE_ARRAY:
		for lid in raw_order:
			var s := str(lid)
			if s.is_empty() or w.league_order.has(s):
				continue
			w.league_order.append(s)
	var base_season := int(src.get("season", 2026))
	var age_shift: int = w.season - base_season
	var base_count: int = maxi(0, int(WG.real_player_count()))
	var raw_club_order = d.get("club_order", [])
	var club_order: Array = raw_club_order if typeof(raw_club_order) == TYPE_ARRAY else []
	# Index static definitions from the shipped database.
	var club_defs := {}
	var league_defs := {}
	var src_leagues = src.get("leagues", [])
	if typeof(src_leagues) == TYPE_ARRAY:
		for ldef in src_leagues:
			if typeof(ldef) != TYPE_DICTIONARY:
				continue
			var lid_s := str(ldef.get("id", ""))
			if lid_s.is_empty():
				continue
			league_defs[lid_s] = ldef
			var cdefs = ldef.get("clubs", [])
			if typeof(cdefs) != TYPE_ARRAY:
				continue
			for cdef in cdefs:
				if typeof(cdef) != TYPE_DICTIONARY:
					continue
				var cid_s := str(cdef.get("id", ""))
				if not cid_s.is_empty():
					club_defs[cid_s] = [cdef, ldef]
	# Rebuild clubs from static identity + saved dynamic state.
	var raw_cstate = d.get("clubs", [])
	var cstate: Array = raw_cstate if typeof(raw_cstate) == TYPE_ARRAY else []
	for ci in range(club_order.size()):
		var cid: String = str(club_order[ci])
		if cid.is_empty() or not club_defs.has(cid):
			if not cid.is_empty():
				push_warning("World._from_real_dict: missing club definition for %s, skipping." % cid)
			continue
		var defs: Array = club_defs[cid]
		var cdef: Dictionary = defs[0] if typeof(defs[0]) == TYPE_DICTIONARY else {}
		var ldef: Dictionary = defs[1] if typeof(defs[1]) == TYPE_DICTIONARY else {}
		var club = ClubData.new()
		club.id = cid
		club.name = str(cdef.get("name", cid))
		club.short_name = str(cdef.get("short", ""))
		if club.short_name.is_empty():
			club.short_name = WG._short_name(club.name)
		club.city = str(cdef.get("city", ""))
		club.country = str(ldef.get("country", ""))
		club.league_id = str(ldef.get("id", ""))
		club.reputation = int(cdef.get("reputation", 50))
		club.stadium_name = str(cdef.get("stadium", ""))
		club.stadium_capacity = maxi(1000, int(cdef.get("capacity", 5000)))
		var raw_colors = cdef.get("colors", [])
		var colors: Array = raw_colors if typeof(raw_colors) == TYPE_ARRAY else []
		if colors.size() > 0:
			club.primary_color = str(colors[0])
		if colors.size() > 1:
			club.secondary_color = str(colors[1])
		var st: Array = cstate[ci] if ci < cstate.size() and typeof(cstate[ci]) == TYPE_ARRAY else []
		club.budget = int(st[0]) if st.size() > 0 else maxi(2_000_000, int(pow(float(club.reputation), 2.2) * 4000.0))
		club.wage_budget = int(st[1]) if st.size() > 1 else int(club.budget * 0.02)
		club.board_confidence = clampi(int(st[2]), 0, 100) if st.size() > 2 else 65
		club.fan_confidence = clampi(int(st[3]), 0, 100) if st.size() > 3 else 65
		var f := str(st[4]) if st.size() > 4 else "4-3-3"
		club.formation = f if ClubData.FORMATION_SLOTS.has(f) else "4-3-3"
		club.tactics = {
			"mentality": clampi(int(st[5]), 1, 5) if st.size() > 5 else 3,
			"pressing": clampi(int(st[6]), 1, 5) if st.size() > 6 else 3,
			"tempo": clampi(int(st[7]), 1, 5) if st.size() > 7 else 3,
			"width": clampi(int(st[8]), 1, 5) if st.size() > 8 else 3,
			"passing_risk": clampi(int(st[9]), 1, 5) if st.size() > 9 else 3,
		}
		if st.size() > 10:
			club.stadium_capacity = maxi(1000, int(st[10]))
		w.clubs[cid] = club
	# Rebuild leagues and regenerate fixtures deterministically.
	var raw_league_state = d.get("leagues", {})
	var league_state: Dictionary = raw_league_state if typeof(raw_league_state) == TYPE_DICTIONARY else {}
	for lid in w.league_order:
		var lid_s := str(lid)
		if lid_s.is_empty():
			continue
		if not league_defs.has(lid_s):
			push_warning("World._from_real_dict: missing league definition for %s, skipping." % lid_s)
			continue
		var ldef_raw = league_defs[lid_s]
		if typeof(ldef_raw) != TYPE_DICTIONARY:
			push_warning("World._from_real_dict: invalid league definition for %s, skipping." % lid_s)
			continue
		var ldef: Dictionary = ldef_raw
		var league = LeagueData.new()
		league.id = lid_s
		league.name = str(ldef.get("name", lid_s))
		league.country = str(ldef.get("country", ""))
		league.country_code = str(ldef.get("country_code", ""))
		league.tier = int(ldef.get("tier", 1))
		league.strength = int(ldef.get("strength", 70))
		var raw_ls = league_state.get(lid_s, [])
		var ls: Array = raw_ls if typeof(raw_ls) == TYPE_ARRAY else []
		league.round_index = maxi(0, int(ls[0])) if ls.size() > 0 else 0
		league.season = int(ls[1]) if ls.size() > 1 else w.season
		league.club_ids = []
		if ls.size() > 2 and typeof(ls[2]) == TYPE_ARRAY:
			for cid in ls[2]:
				var cid_s := str(cid)
				if cid_s.is_empty() or not w.clubs.has(cid_s) or league.club_ids.has(cid_s):
					continue
				league.club_ids.append(cid_s)
		# Fallback: if saved club list is missing/corrupt, rebuild from club definitions.
		if league.club_ids.is_empty():
			var def_clubs = ldef.get("clubs", [])
			if typeof(def_clubs) == TYPE_ARRAY:
				for cdef in def_clubs:
					if typeof(cdef) != TYPE_DICTIONARY:
						continue
					var cid_s := str(cdef.get("id", ""))
					if cid_s.is_empty() or not w.clubs.has(cid_s) or league.club_ids.has(cid_s):
						continue
					league.club_ids.append(cid_s)
		# Defensive: fixtures rebuild must only see valid, unique club ids.
		var valid_club_ids: Array = []
		for cid in league.club_ids:
			var cid_s := str(cid)
			if cid_s.is_empty() or not w.clubs.has(cid_s) or valid_club_ids.has(cid_s):
				continue
			valid_club_ids.append(cid_s)
		league.club_ids = valid_club_ids
		league.init_table()
		var raw_tf = ls[3] if ls.size() > 3 else []
		var tf: Array = raw_tf if typeof(raw_tf) == TYPE_ARRAY else []
		for i in range(league.club_ids.size()):
			var cid: String = league.club_ids[i]
			var b := i * 7
			if b + 6 < tf.size():
				league.table[cid] = {
					"played": maxi(0, int(tf[b])),
					"won": maxi(0, int(tf[b + 1])),
					"drawn": maxi(0, int(tf[b + 2])),
					"lost": maxi(0, int(tf[b + 3])),
					"gf": maxi(0, int(tf[b + 4])),
					"ga": maxi(0, int(tf[b + 5])),
					"pts": maxi(0, int(tf[b + 6])),
				}
		league.fixtures = LeagueSim.build_fixtures(league.club_ids, Rng.new(LeagueSim.fixture_seed(w.seed_value, league.season, lid)))
		if typeof(league.fixtures) != TYPE_ARRAY:
			league.fixtures = []
		if league.round_index > league.fixtures.size():
			league.round_index = league.fixtures.size()
		w.leagues[lid] = league
	# Decode player columns.
	var raw_cols = d.get("cols", {})
	var cols: Dictionary = raw_cols if typeof(raw_cols) == TYPE_DICTIONARY else {}
	var attr_bytes: PackedByteArray = Marshalls.base64_to_raw(str(cols.get("attrs", "")))
	var ovr_bytes: PackedByteArray = Marshalls.base64_to_raw(str(cols.get("overall", "")))
	var pot_bytes: PackedByteArray = Marshalls.base64_to_raw(str(cols.get("potential", "")))
	var con_bytes: PackedByteArray = Marshalls.base64_to_raw(str(cols.get("contract", "")))
	var mor_bytes: PackedByteArray = Marshalls.base64_to_raw(str(cols.get("morale", "")))
	var form_bytes: PackedByteArray = Marshalls.base64_to_raw(str(cols.get("form", "")))
	var fit_bytes: PackedByteArray = Marshalls.base64_to_raw(str(cols.get("fitness", "")))
	var inj_bytes: PackedByteArray = Marshalls.base64_to_raw(str(cols.get("injury", "")))
	var club_bytes: PackedByteArray = Marshalls.base64_to_raw(str(cols.get("club", "")))
	var num_bytes: PackedByteArray = Marshalls.base64_to_raw(str(cols.get("number", "")))
	# Optional player-realism columns (absent in saves made before v1.1).
	var conf_bytes: PackedByteArray = Marshalls.base64_to_raw(str(cols.get("confidence", "")))
	var lead_bytes: PackedByteArray = Marshalls.base64_to_raw(str(cols.get("leadership", "")))
	var raw_rel = d.get("relationships", {})
	var rel_map: Dictionary = raw_rel if typeof(raw_rel) == TYPE_DICTIONARY else {}
	var raw_pf = d.get("player_fields", {})
	var player_fields: Dictionary = raw_pf if typeof(raw_pf) == TYPE_DICTIONARY else {}
	var raw_xs = d.get("extra_stats", {})
	var extra_stats: Dictionary = raw_xs if typeof(raw_xs) == TYPE_DICTIONARY else {}
	var n: int = maxi(0, int(d.get("player_count", 0)))
	# New saves carry the real slot count plus a presence bitmap; old saves
	# assume contiguous ids P00001..P0000n (all present).
	var slots: int = maxi(0, int(d.get("player_slots", n)))
	var has_presence: bool = d.has("present")
	var present := PackedByteArray()
	if has_presence:
		present = Marshalls.base64_to_raw(str(d.get("present", "")))
	var extra_map := {}
	var raw_extra = d.get("extra", [])
	if typeof(raw_extra) == TYPE_ARRAY:
		for e in raw_extra:
			if typeof(e) == TYPE_ARRAY and e.size() > 0:
				extra_map[int(e[0])] = e
	var raw_stats = d.get("stats", {})
	var stats_map: Dictionary = raw_stats if typeof(raw_stats) == TYPE_DICTIONARY else {}
	var astride: int = PlayerData.ATTR_KEYS.size()
	var raw_real_players = WG._real_players
	var real_players: Array = raw_real_players if typeof(raw_real_players) == TYPE_ARRAY else []
	var k := 0
	for i in range(slots):
		if has_presence and ((i >> 3) >= present.size() or (present[i >> 3] & (1 << (i & 7))) == 0):
			continue
		var idx: int = i + 1
		var p = PlayerData.new()
		p.id = "P%05d" % idx
		if idx <= base_count:
			if i < real_players.size() and typeof(real_players[i]) == TYPE_ARRAY:
				var e: Array = real_players[i]
				p.first_name = str(e[0]) if e.size() > 0 else "Player"
				p.last_name = str(e[1]) if e.size() > 1 else str(idx)
				p.country = str(e[2]) if e.size() > 2 else ""
				p.position = str(e[3]) if e.size() > 3 else "MC"
				p.age = maxi(14, (int(e[5]) if e.size() > 5 else 24) + age_shift)
			else:
				# Mismatched/corrupt source-vs-save: keep a safe placeholder rather than crashing.
				p.first_name = "Player"
				p.last_name = str(idx)
				p.country = ""
				p.position = "MC"
				p.age = maxi(14, 24 + age_shift)
		else:
			var raw_e = extra_map.get(idx, [idx, "Free", "Agent", "", "MC", 24])
			var e: Array = raw_e if typeof(raw_e) == TYPE_ARRAY else [idx, "Free", "Agent", "", "MC", 24]
			p.first_name = str(e[1]) if e.size() > 1 else "Free"
			p.last_name = str(e[2]) if e.size() > 2 else "Agent"
			p.country = str(e[3]) if e.size() > 3 else ""
			p.position = str(e[4]) if e.size() > 4 else "MC"
			p.age = maxi(14, (int(e[5]) if e.size() > 5 else 24) + age_shift)
		var off: int = k * astride
		if off + astride <= attr_bytes.size():
			p.attrs = attr_bytes.slice(off, off + astride)
			for ai in range(p.attrs.size()):
				p.attrs[ai] = clampi(int(p.attrs[ai]), 1, 99)
		else:
			p.attrs.resize(astride)
			p.attrs.fill(50)
		p.overall = clampi(int(ovr_bytes[k]), 1, 99) if k < ovr_bytes.size() else 50
		p.potential = clampi(int(pot_bytes[k]), p.overall, 99) if k < pot_bytes.size() else maxi(p.overall, 50)
		p.contract_years = maxi(0, int(con_bytes[k])) if k < con_bytes.size() else 3
		p.morale = clampi(int(mor_bytes[k]), 0, 100) if k < mor_bytes.size() else 70
		p.form = clampi(int(form_bytes[k]), 0, 100) if k < form_bytes.size() else 60
		p.fitness = clampi(int(fit_bytes[k]), 0, 100) if k < fit_bytes.size() else 100
		p.injury_days = maxi(0, int(inj_bytes[k])) if k < inj_bytes.size() else 0
		# Realism fields: stored in new saves, derived from attrs/morale/form
		# for saves written before the columns existed (old-save safe).
		if k < conf_bytes.size():
			p.confidence = clampi(int(conf_bytes[k]), 0, 100)
		else:
			p.confidence = clampi(50 + int(round((float(p.morale) - 65.0) * 0.35 + (float(p.form) - 60.0) * 0.35)), 30, 82)
		if k < lead_bytes.size():
			p.leadership = clampi(int(lead_bytes[k]), 1, 99)
		else:
			p.leadership = clampi(int(round(p.attr("leadership"))), 1, 99)
		if rel_map.has(p.id) and typeof(rel_map[p.id]) == TYPE_DICTIONARY:
			p.relationships = (rel_map[p.id] as Dictionary).duplicate()
		p.recompute_value()
		# Restore negotiated wages/values and contract/market fields carried by
		# newer saves; older saves keep the derived defaults above.
		var pf = player_fields.get(p.id)
		if pf is Dictionary:
			if pf.has("wage"):
				p.wage = int(pf["wage"])
			if pf.has("value"):
				p.value = int(pf["value"])
			if pf.has("release_clause"):
				p.release_clause = int(pf["release_clause"])
			if pf.has("agent_fee_percent"):
				p.agent_fee_percent = int(pf["agent_fee_percent"])
			if pf.has("transfer_listed"):
				p.transfer_listed = bool(pf["transfer_listed"])
			if pf.has("transfer_listed_price"):
				p.transfer_listed_price = int(pf["transfer_listed_price"])
			if pf.has("contract_extension_fee"):
				p.contract_extension_fee = int(pf["contract_extension_fee"])
			if pf.has("signing_bonus"):
				p.signing_bonus = int(pf["signing_bonus"])
			if pf.has("loyalty_bonus"):
				p.loyalty_bonus = int(pf["loyalty_bonus"])
			if pf.has("appearance_bonus"):
				p.appearance_bonus = int(pf["appearance_bonus"])
			if pf.has("goal_bonus"):
				p.goal_bonus = int(pf["goal_bonus"])
			if pf.has("fee_installments"):
				p.fee_installments = int(pf["fee_installments"])
			if pf.has("installments_paid"):
				p.installments_paid = int(pf["installments_paid"])
			if pf.has("installment_amount"):
				p.installment_amount = int(pf["installment_amount"])
			if pf.has("installment_due_month"):
				p.installment_due_month = int(pf["installment_due_month"])
			if pf.has("installment_payee_id"):
				p.installment_payee_id = str(pf["installment_payee_id"])
		# Personality/foot are deterministic identity traits in real-world mode
		# (not stored in compact columns); derive from stable seed+slot id.
		var tr = WG._traits(w.seed_value, idx)
		if typeof(tr) == TYPE_DICTIONARY:
			var tr_foot = tr.get("foot", null)
			if typeof(tr_foot) == TYPE_STRING and not str(tr_foot).is_empty():
				p.foot = str(tr_foot)
			var tr_pers = tr.get("personality", null)
			if typeof(tr_pers) == TYPE_DICTIONARY:
				var pers: Dictionary = (tr_pers as Dictionary).duplicate()
				for pk in p.personality.keys():
					if pers.has(pk):
						pers[pk] = clampi(int(pers[pk]), 1, 99)
					else:
						pers[pk] = p.personality[pk]
				p.personality = pers
		var ci: int = club_bytes.decode_u16(k * 2) if k * 2 + 1 < club_bytes.size() else 65535
		p.club_id = str(club_order[ci]) if ci < club_order.size() and club_order[ci] != null else ""
		p.squad_number = num_bytes.decode_u16(k * 2) if k * 2 + 1 < num_bytes.size() else 0
		var st = stats_map.get(p.id)
		if typeof(st) == TYPE_ARRAY and (st as Array).size() >= 6:
			p.season_stats = {"apps": int(st[0]), "goals": int(st[1]), "assists": int(st[2])}
			p.career_stats = {"apps": int(st[3]), "goals": int(st[4]), "assists": int(st[5])}
		elif typeof(st) == TYPE_ARRAY and (st as Array).size() >= 3:
			# Partial/corrupt stats row: preserve what is present, keep defaults for the rest.
			p.season_stats = {"apps": int(st[0]), "goals": int(st[1]), "assists": int(st[2])}
		var xs = extra_stats.get(p.id)
		if xs is Dictionary:
			for xk in xs.keys():
				var xkey := str(xk)
				if not xkey.is_empty():
					p.season_stats[xkey] = xs[xk]
		w.players[p.id] = p
		k += 1
	# Drop league ids that could not be reconstructed or are duplicated.
	var valid_order: Array = []
	for lid in w.league_order:
		var lid_s := str(lid)
		if lid_s.is_empty() or not w.leagues.has(lid_s) or valid_order.has(lid_s):
			continue
		valid_order.append(lid_s)
	w.league_order = valid_order
	# Rebuild club squad lists in player-index order.
	for pid in w.players.keys():
		var p = w.players.get(pid)
		if p == null:
			continue
		var cid := str(p.club_id)
		var c = w.clubs.get(cid)
		if c != null and typeof(c.player_ids) == TYPE_ARRAY:
			c.player_ids.append(str(pid))
	return w
