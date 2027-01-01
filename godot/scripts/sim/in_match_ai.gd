extends RefCounted
## In-match AI management: pre-match fatigue plans, half-time substitutions,
## second-half substitutions and tactical / formation changes for AI managers.
## The user's assistant manager uses the same logic when "Assistant auto-subs"
## is enabled in the career (given["ai"] = false disables AI management for a
## side and applies only the explicit instructions).
##
## Every decision here is deterministic (no RNG) so a match replays identically
## from the same world state and seed.

const ClubData = preload("res://scripts/data/club.gd")
const AiManager = preload("res://scripts/sim/ai_manager.gd")

const ROLE_GROUP := {
	"GK": "GK", "DL": "DEF", "DC": "DEF", "DR": "DEF",
	"DM": "MID", "MC": "MID", "ML": "MID", "MR": "MID",
	"AMC": "ATT", "AML": "ATT", "AMR": "ATT", "ST": "ATT",
}
const MAX_SUBS := 5


static func pre_match(world, club, side: String, given: Dictionary) -> Dictionary:
	## Returns the starting XI, any first-half substitutions and the assistant's
	## pre-planned second-half fatigue substitutions.
	var lineup: Array = club.best_xi(world.players).duplicate()
	var subs1: Array = []
	var seen_sub1 := {}
	var used_out1 := {}
	var used_in1 := {}
	for s in _as_array(given.get("subs", [])):
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var minute := int(s.get("minute", 60))
		if minute >= 45:
			continue
		var out_id := str(s.get("out", ""))
		var in_id := str(s.get("in", ""))
		var key := out_id + ">" + in_id + "@" + str(minute)
		if out_id == "" or in_id == "" or out_id == in_id or seen_sub1.has(key):
			continue
		if not _club_has_player(club, out_id) or not _club_has_player(club, in_id):
			continue
		if not lineup.has(out_id) or lineup.has(in_id):
			continue
		if used_out1.has(out_id) or used_in1.has(in_id) or used_out1.has(in_id) or used_in1.has(out_id):
			continue
		seen_sub1[key] = true
		used_out1[out_id] = true
		used_in1[in_id] = true
		subs1.append({"minute": minute, "out": out_id, "in": in_id})
	var ai_managed: bool = bool(given.get("ai", true))
	var planned: Array = []
	if ai_managed:
		var bench: Array = _available_bench(world, club, lineup)
		var slots: Array = club.slot_list()
		var candidates: Array = []
		for i in range(1, mini(lineup.size(), 11)):
			var p = world.players.get(lineup[i])
			if p == null:
				continue
			if int(p.fitness) < 70:
				candidates.append([int(p.fitness), i, str(p.id)])
		candidates.sort_custom(func(a, b):
			if int(a[0]) != int(b[0]):
				return int(a[0]) < int(b[0])
			return int(a[1]) < int(b[1]))
		var planned_out := {}
		var planned_in := {}
		# Respect explicit first-half subs so we don't plan around a stale XI.
		for s in subs1:
			planned_out[str(s.get("out", ""))] = true
			planned_in[str(s.get("in", ""))] = true
		var planned_budget: int = maxi(0, MAX_SUBS - subs1.size())
		for entry in candidates:
			if planned.size() >= 2 or planned.size() >= planned_budget:
				break
			var idx: int = int(entry[1])
			var out_id := str(entry[2])
			if planned_out.has(out_id):
				continue
			var p = world.players.get(out_id)
			if p == null:
				continue
			var slot: String = str(slots[idx]) if idx < slots.size() else str(p.position)
			var rep = _best_for_slots(bench, [slot, str(p.position)], planned_in.keys())
			if rep == null:
				continue
			if int(rep.overall) + 8 < int(p.overall):
				continue
			# Very tired players come off earlier; otherwise around the hour mark.
			var minute: int = 56 + idx % 7
			if int(p.fitness) < 60:
				minute = 52 + idx % 5
			elif int(p.fitness) >= 68:
				minute = 60 + idx % 7
			minute = clampi(minute, 46, 90)
			planned.append({"minute": minute, "out": out_id, "in": str(rep.id)})
			planned_out[out_id] = true
			planned_in[str(rep.id)] = true
	return {"lineup": lineup, "subs": subs1, "planned": planned}


static func halftime(world, club, side: String, goals_for: int, goals_against: int, lineup: Array, given: Dictionary, subs_used: int, planned: Array = []) -> Dictionary:
	## Plans the second half for one side: lineup changes (half-time subs),
	## formation and tactics, in-half substitutions and second-half stamina.
	var ai_managed: bool = bool(given.get("ai", true))
	var lineup2: Array = lineup.duplicate()
	var ht_subs: Array = []
	var subs2: Array = []
	var used_out := {}
	var used_in := {}
	# Players already sent off are unavailable and must not be chosen by any
	# explicit or automatic substitution.
	for sid in _as_array(given.get("sent_off", [])):
		var off_id := str(sid)
		if off_id != "":
			used_out[off_id] = true
	var used_count: int = maxi(0, int(subs_used))
	var formation: String = str(given.get("formation2", club.formation))
	if not ClubData.FORMATION_SLOTS.has(formation):
		formation = club.formation
	var tactics: Dictionary = club.tactics.duplicate()
	var tactics2 = given.get("tactics2", null)
	if typeof(tactics2) == TYPE_DICTIONARY:
		for k in tactics2.keys():
			tactics[k] = clampi(int(tactics2[k]), 1, 5)
	var diff: int = goals_for - goals_against
	var slots: Array = ClubData.FORMATION_SLOTS.get(formation, club.slot_list())

	# --- explicit user instructions first
	for s in _as_array(given.get("ht_subs", [])):
		if used_count >= MAX_SUBS:
			break
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var out_id: String = str(s.get("out", ""))
		var in_id: String = str(s.get("in", ""))
		if out_id == "" or in_id == "" or out_id == in_id:
			continue
		var idx: int = lineup2.find(out_id)
		if idx < 0 or not world.players.has(in_id) or used_out.has(out_id) or used_in.has(in_id) or used_out.has(in_id) or used_in.has(out_id):
			continue
		if lineup2.has(in_id) or not _club_has_player(club, in_id):
			continue
		var np = world.players[in_id]
		if np == null or int(np.injury_days) > 0:
			continue
		if idx == 0 and str(np.position) != "GK":
			continue
		lineup2[idx] = in_id
		used_out[out_id] = true
		used_in[in_id] = true
		ht_subs.append({"out": out_id, "in": in_id})
		used_count += 1
	for s in _as_array(given.get("subs", [])):
		if used_count + subs2.size() >= MAX_SUBS:
			break
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var minute: int = int(s.get("minute", 65))
		if minute < 45:
			continue
		minute = clampi(minute, 46, 90)
		var o_id: String = str(s.get("out", ""))
		var i_id: String = str(s.get("in", ""))
		if o_id == "" or i_id == "" or o_id == i_id:
			continue
		if not lineup2.has(o_id) or lineup2.has(i_id) or used_out.has(o_id) or used_in.has(i_id) or used_out.has(i_id) or used_in.has(o_id):
			continue
		if not world.players.has(i_id) or not _club_has_player(club, i_id):
			continue
		var np2 = world.players[i_id]
		if np2 == null or int(np2.injury_days) > 0:
			continue
		var out_idx: int = lineup2.find(o_id)
		if out_idx == 0 and str(np2.position) != "GK":
			continue
		subs2.append({"minute": minute, "out": o_id, "in": i_id})
		lineup2[out_idx] = i_id
		used_out[o_id] = true
		used_in[i_id] = true

	# --- AI management
	if ai_managed:
		# Injured players cannot play the second half: replace them first.
		for iid in _as_array(given.get("injured", [])):
			if used_count + subs2.size() >= MAX_SUBS:
				break
			var inj_id: String = str(iid)
			if inj_id == "":
				continue
			var idx_inj: int = lineup2.find(inj_id)
			if idx_inj < 0 or used_out.has(inj_id):
				continue
			var slot: String = str(slots[idx_inj]) if idx_inj < slots.size() else ""
			var repl = null
			if idx_inj == 0:
				# Goalkeeper must be replaced by a goalkeeper when possible.
				# Do not fall back to a non-GK: an outfield player in goal is invalid.
				repl = _best_for_slots(_available_bench(world, club, lineup2), ["GK"], used_in.keys())
				if repl == null:
					continue
			else:
				var want: Array = [slot] if slot != "" else []
				var out_p = world.players.get(inj_id)
				if out_p != null and not want.has(str(out_p.position)):
					want.append(str(out_p.position))
				repl = _best_for_slots(_available_bench(world, club, lineup2), want, used_in.keys())
				if repl == null:
					repl = _best_for_slots(_available_bench(world, club, lineup2), ["DC", "DL", "DR", "DM", "MC", "ML", "MR", "AMC", "AML", "AMR", "ST"], used_in.keys())
			if repl == null:
				continue
			var repl_id := str(repl.id)
			if repl_id == "" or used_in.has(repl_id) or used_out.has(repl_id) or lineup2.has(repl_id) or not _club_has_player(club, repl_id):
				continue
			lineup2[idx_inj] = repl_id
			used_out[inj_id] = true
			used_in[repl_id] = true
			ht_subs.append({"out": inj_id, "in": repl_id})
			used_count += 1
		# Tired starters from the pre-match plan come off for fresh legs.
		for s in _as_array(planned):
			if used_count + subs2.size() >= MAX_SUBS:
				break
			if typeof(s) != TYPE_DICTIONARY:
				continue
			var out_id2: String = str(s.get("out", ""))
			var in_id2: String = str(s.get("in", ""))
			if out_id2 == "" or in_id2 == "" or out_id2 == in_id2:
				continue
			var idx2: int = lineup2.find(out_id2)
			if idx2 <= 0 or used_out.has(out_id2) or used_in.has(in_id2) or used_out.has(in_id2) or used_in.has(out_id2) or lineup2.has(in_id2):
				continue
			if not world.players.has(in_id2) or not _club_has_player(club, in_id2):
				continue
			var in_p2 = world.players[in_id2]
			if in_p2 == null or int(in_p2.injury_days) > 0:
				continue
			var minute2 := clampi(int(s.get("minute", 60)), 46, 90)
			subs2.append({"minute": minute2, "out": out_id2, "in": in_id2})
			lineup2[idx2] = in_id2
			used_out[out_id2] = true
			used_in[in_id2] = true
		if diff <= -1:
			# Chasing the game: more attacking mentality and tempo.
			tactics["mentality"] = clampi(int(tactics.get("mentality", 3)) + (2 if diff <= -2 else 1), 1, 5)
			tactics["tempo"] = clampi(int(tactics.get("tempo", 3)) + 1, 1, 5)
			tactics["pressing"] = clampi(int(tactics.get("pressing", 3)) + (1 if diff <= -2 else 0), 1, 5)
			tactics["passing_risk"] = clampi(int(tactics.get("passing_risk", 3)) + 1, 1, 5)
			if formation == "4-3-3" or formation == "4-2-3-1":
				formation = "4-4-2"
			elif formation == "4-4-2":
				formation = "3-5-2"
			slots = ClubData.FORMATION_SLOTS.get(formation, club.slot_list())
			# Bring on an attacker for the weakest defender/midfielder.
			var best_att = _best_for_slots(_available_bench(world, club, lineup2), ["ST", "AMC", "AML", "AMR"], used_in.keys())
			if best_att != null and used_count + subs2.size() < MAX_SUBS:
				var weak_idx: int = _weakest_index(world, lineup2, slots, ["DEF", "MID"], used_out)
				if weak_idx > 0:
					var weak = world.players[lineup2[weak_idx]]
					if weak != null and int(best_att.overall) + 4 >= int(weak.overall):
						var o_id3: String = str(lineup2[weak_idx])
						var i_id3: String = str(best_att.id)
						if o_id3 != "" and i_id3 != "" and o_id3 != i_id3 and not used_out.has(o_id3) and not used_in.has(o_id3) and not used_in.has(i_id3) and not used_out.has(i_id3) and not lineup2.has(i_id3) and _club_has_player(club, i_id3):
							if used_count < MAX_SUBS and ht_subs.size() < 2 and used_count + subs2.size() < MAX_SUBS:
								# Half-time attacking switch when chasing feels natural.
								lineup2[weak_idx] = i_id3
								used_out[o_id3] = true
								used_in[i_id3] = true
								ht_subs.append({"out": o_id3, "in": i_id3})
								used_count += 1
							elif used_count + subs2.size() < MAX_SUBS:
								subs2.append({"minute": (58 if diff <= -2 else 62), "out": o_id3, "in": i_id3})
								lineup2[weak_idx] = i_id3
								used_out[o_id3] = true
								used_in[i_id3] = true
		elif diff >= 1:
			# Protecting a lead: slightly more conservative and fresh legs late.
			tactics["mentality"] = clampi(int(tactics.get("mentality", 3)) - (2 if diff >= 2 else 1), 1, 5)
			tactics["tempo"] = clampi(int(tactics.get("tempo", 3)) - 1, 1, 5)
			tactics["passing_risk"] = clampi(int(tactics.get("passing_risk", 3)) - 1, 1, 5)
			if diff >= 2:
				tactics["pressing"] = clampi(int(tactics.get("pressing", 3)) - 1, 1, 5)
			if used_count + subs2.size() < MAX_SUBS:
				var best_def = _best_for_slots(_available_bench(world, club, lineup2), ["DC", "DL", "DR", "DM", "MC"], used_in.keys())
				var weak_att: int = _weakest_index(world, lineup2, slots, ["ATT"], used_out)
				if best_def != null and weak_att > 0:
					var weak2 = world.players[lineup2[weak_att]]
					if weak2 != null:
						# Hold a narrow lead with a like-for-like quality defender;
						# only shut up shop harder when clearly ahead.
						var threshold: int = 8 if diff == 1 else 4
						if int(best_def.overall) + threshold >= int(weak2.overall):
							var o_id4: String = str(lineup2[weak_att])
							var i_id4: String = str(best_def.id)
							if o_id4 != "" and i_id4 != "" and o_id4 != i_id4 and not used_out.has(o_id4) and not used_in.has(o_id4) and not used_in.has(i_id4) and not used_out.has(i_id4) and not lineup2.has(i_id4) and _club_has_player(club, i_id4):
								subs2.append({"minute": (74 if diff == 1 else 68), "out": o_id4, "in": i_id4})
								lineup2[weak_att] = i_id4
								used_out[o_id4] = true
								used_in[i_id4] = true
		else:
			# Level: freshen up the weakest outfielder if the bench offers a real
			# upgrade or the starter is fading.
			if used_count + subs2.size() < MAX_SUBS:
				var weak_mid: int = _weakest_index(world, lineup2, slots, ["DEF", "MID", "ATT"], used_out)
				if weak_mid > 0:
					var weak3 = world.players.get(lineup2[weak_mid])
					if weak3 != null:
						var weak_slot: String = str(slots[weak_mid]) if weak_mid < slots.size() else str(weak3.position)
						var want_slots: Array = [weak_slot, str(weak3.position)]
						var grp: String = str(ROLE_GROUP.get(weak_slot, "MID"))
						if grp == "DEF":
							want_slots.append_array(["DC", "DL", "DR", "DM"])
						elif grp == "ATT":
							want_slots.append_array(["ST", "AMC", "AML", "AMR"])
						else:
							want_slots.append_array(["MC", "DM", "ML", "MR", "AMC"])
						var best_rep = _best_for_slots(_available_bench(world, club, lineup2), want_slots, used_in.keys())
						if best_rep != null:
							var weak_fit: int = int(weak3.fitness) if weak3 != null else 100
							if int(best_rep.overall) >= int(weak3.overall) + 2 or (weak_fit < 78 and int(best_rep.overall) + 2 >= int(weak3.overall)):
								var o_id5: String = str(lineup2[weak_mid])
								var i_id5: String = str(best_rep.id)
								if o_id5 != "" and i_id5 != "" and o_id5 != i_id5 and not used_out.has(o_id5) and not used_in.has(o_id5) and not used_in.has(i_id5) and not used_out.has(i_id5) and not lineup2.has(i_id5) and _club_has_player(club, i_id5):
									subs2.append({"minute": 66, "out": o_id5, "in": i_id5})
									lineup2[weak_mid] = i_id5
									used_out[o_id5] = true
									used_in[i_id5] = true

	# A red card forces pragmatism: protect shape rather than overcommitting.
	if ai_managed:
		var reds := 0
		for sid in _as_array(given.get("sent_off", [])):
			if str(sid) != "":
				reds += 1
		if reds > 0:
			tactics["pressing"] = clampi(int(tactics.get("pressing", 3)) - 1, 1, 5)
			tactics["width"] = clampi(int(tactics.get("width", 3)) - 1, 1, 5)
			if diff < 0:
				tactics["mentality"] = clampi(int(tactics.get("mentality", 3)) - 1, 1, 5)
				# Keep structure: avoid overly aggressive shapes when down a man.
				if formation in ["3-5-2", "4-4-2"] and diff <= -2:
					formation = "4-3-3"
					slots = ClubData.FORMATION_SLOTS.get(formation, club.slot_list())
			elif diff > 0:
				tactics["tempo"] = clampi(int(tactics.get("tempo", 3)) - 1, 1, 5)
				tactics["passing_risk"] = clampi(int(tactics.get("passing_risk", 3)) - 1, 1, 5)
			else:
				tactics["passing_risk"] = clampi(int(tactics.get("passing_risk", 3)) - 1, 1, 5)

	# Freshness for the second half: players who already played 45 minutes
	# start tired (by role); substitutes start fresh. Goalkeepers are exempt
	# from the AI outfield substitution logic, so they keep a high rating base.
	var stamina := {}
	for pid in lineup2:
		if lineup.has(pid):
			var pos := "MID"
			if world.players.has(pid):
				pos = str(world.players[pid].position)
			var factor := 0.80
			if pos == "GK":
				factor = 0.90
			elif ROLE_GROUP.get(pos, "MID") == "DEF":
				factor = 0.84
			elif ROLE_GROUP.get(pos, "MID") == "ATT":
				factor = 0.77
			stamina[pid] = factor
		else:
			stamina[pid] = 1.0
	# Any in-half substitute still needs an entry so the engine does not fall
	# back to the first-half condition formula.
	for s in subs2:
		var in_id3 := str(s.get("in", ""))
		if in_id3 != "" and not stamina.has(in_id3):
			stamina[in_id3] = 1.0
	# When the AI manager has his own instruction plan, a half-time change of
	# formation or tactics redraws the duties for the new shape and lineup.
	var updated_instructions := {}
	var given_instr = given.get("instructions", {})
	if ai_managed and bool(given.get("ai_plan", false)) and typeof(given_instr) == TYPE_DICTIONARY and not given_instr.is_empty():
		# Map the XI to its formation slots, then give the rest of the
		# available squad a duty by natural position so in-half substitutes
		# still carry their own instruction.
		var map_lineup: Array = lineup2.duplicate()
		var map_slots: Array = slots.duplicate()
		for pid in club.player_ids:
			if map_lineup.has(pid) or not world.players.has(pid):
				continue
			var bp = world.players[pid]
			if bp == null or int(bp.injury_days) > 0 or used_out.has(str(pid)):
				continue
			map_lineup.append(str(pid))
			map_slots.append(str(bp.position))
		updated_instructions = AiManager.instructions_for(world, map_lineup, map_slots, tactics)
	return {"lineup": lineup2, "formation": formation, "tactics": tactics, "ht_subs": ht_subs,
		"subs": subs2, "stamina": stamina, "instructions": updated_instructions}


static func _available_bench(world, club, on_pitch: Array) -> Array:
	var out: Array = []
	for pid in club.player_ids:
		var pid_s := str(pid)
		if pid_s == "" or on_pitch.has(pid_s) or not world.players.has(pid_s):
			continue
		var p = world.players[pid_s]
		if p == null or int(p.injury_days) > 0:
			continue
		out.append(p)
	out.sort_custom(func(a, b):
		if int(a.overall) != int(b.overall):
			return int(a.overall) > int(b.overall)
		return str(a.id) < str(b.id))
	return out


static func _best_for_slots(bench: Array, slots: Array, exclude: Array):
	var best = null
	var best_score := -1.0
	for p in bench:
		if p == null:
			continue
		var pid := str(p.id)
		if pid == "" or exclude.has(pid):
			continue
		for slot in slots:
			var fit := float(p.fit_for(slot))
			if fit <= 0.0:
				continue
			var sc: float = float(p.overall) * fit
			if sc > best_score:
				best_score = sc
				best = p
	return best


static func _weakest_index(world, lineup: Array, slots: Array, groups: Array, used_out: Dictionary) -> int:
	var weak := -1
	var weak_score := 1e9
	for i in range(1, mini(lineup.size(), 11)):
		var pid: String = str(lineup[i])
		if pid == "" or used_out.has(pid) or not world.players.has(pid):
			continue
		var p = world.players[pid]
		if p == null:
			continue
		var slot: String = str(slots[i]) if i < slots.size() else str(p.position)
		var grp: String = str(ROLE_GROUP.get(slot, "MID"))
		if not groups.has(grp):
			continue
		var score: float = float(p.overall) * float(p.fit_for(slot))
		if score < weak_score:
			weak_score = score
			weak = i
	return weak


static func _club_has_player(club, player_id: String) -> bool:
	if player_id == "":
		return false
	# Club rosters are authoritative for substitution eligibility.
	return club.player_ids.has(player_id)


static func _as_array(value) -> Array:
	if typeof(value) == TYPE_ARRAY:
		return value
	return []
