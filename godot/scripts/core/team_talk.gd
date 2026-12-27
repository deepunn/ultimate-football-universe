extends RefCounted
## Half-time team talks: deterministic second-half effects (tactics deltas and
## stamina modifiers applied to the positional simulation) plus post-match
## morale consequences for the players who featured.
##
## Tactics levers are the ones the positional engine actually reads:
##   mentality (attacking push), pressing (tackle success), passing_risk
##   (riskier forward passes). Stamina is the second-half freshness 0.5-1.0.

const ORDER := ["calm", "demand", "praise", "warn", "none"]

const TALKS := {
	"calm": {
		"label": "Stay calm, keep our shape",
		"label_tr": "Sakin olun, şeklimizi koruyun",
		"hint": "A composed, cautious second half: safer passing and a deeper line, with fresh enough legs.",
		"hint_tr": "Sakin ve temkinli bir ikinci yarı: daha güvenli paslar, daha derin bir savunma hattı ve taze bacaklar.",
	},
	"demand": {
		"label": "Demand more in the second half",
		"label_tr": "İkinci yarıda daha fazlasını isteyin",
		"hint": "Push higher and take more risks on the ball, but tired legs. Morale rises with a result and drops after a defeat.",
		"hint_tr": "Daha yükseğe çıkın ve top kaybı riskini göze alın; ancak bacaklar yorulur. Sonuçla moral yükselir, yenilgide düşer.",
	},
	"praise": {
		"label": "Praise the first-half effort",
		"label_tr": "İlk yarıdaki çabayı övün",
		"hint": "Confidence and fresh legs, no tactical change. Always lifts morale.",
		"hint_tr": "Özgüven ve taze bacaklar, taktik değişikliği yok. Morali her zaman yükseltir.",
	},
	"warn": {
		"label": "Warn them about complacency",
		"label_tr": "Rehavete karşı uyarın",
		"hint": "When leading: protect the lead and save legs. When not leading: fires them forward, but leaves the mood tense.",
		"hint_tr": "Öndeyken: skoru koruyun ve enerji tasarrufu yapın. Gerideyken: takımı ileri sürükler, ancak ortamı gerginleştirir.",
	},
	"none": {
		"label": "Say nothing",
		"label_tr": "Hiçbir şey söylemeyin",
		"hint": "No changes to the second half and no morale effect.",
		"hint_tr": "İkinci yarıya etkisi ve moral değişimi yok.",
	},
}

const NOTES_TR := {
	"calm": "Takım sakin görünüyor ve şeklini koruyor.",
	"demand": "Sahaya ateşli çıkıyorlar ve daha yükseğe basıyorlar.",
	"praise": "Övgü soyunma odasının moralini yükseltti.",
	"warn_lead": "Liderliği korumaya odaklanmış durumdalar.",
	"warn_chase": "Uyarı onları ileri itiyor ama atmosfer gergin.",
	"none": "Takım konuşması yapılmadı.",
}

const TACTIC_LABELS := {"mentality": "mentality", "pressing": "pressing", "passing_risk": "passing risk"}


static func _normalize_id(talk_id) -> String:
	var id: String = str(talk_id).strip_edges().to_lower() if talk_id != null else "none"
	return id if TALKS.has(id) else "none"


static func options(lang: String = "en") -> Array:
	var out: Array = []
	var tr: bool = lang == "tr"
	for id in ORDER:
		var entry: Dictionary = TALKS.get(id, TALKS["none"])
		out.append({
			"id": id,
			"label": str(entry.get("label_tr" if tr else "label", id)),
			"hint": str(entry.get("hint_tr" if tr else "hint", "")),
		})
	return out


static func label_of(talk_id: String, lang: String = "en") -> String:
	var id: String = _normalize_id(talk_id)
	var entry: Dictionary = TALKS.get(id, TALKS["none"])
	return str(entry.get("label_tr" if lang == "tr" else "label", id))


static func effect(talk_id: String, leading: bool = false, _diff: int = 0) -> Dictionary:
	## Resolves a talk into concrete second-half modifiers.
	## `leading` is whether the team is ahead at half time.
	## `_diff` is accepted for call-site compatibility and currently unused.
	var id: String = _normalize_id(talk_id)
	var tactics := {}
	var stamina := 0.0
	var morale := 0
	var result_morale := {}
	var note := ""
	match id:
		"calm":
			tactics = {"mentality": -1, "passing_risk": -1}
			stamina = 0.03
			morale = 1
			note = "The team looks composed and keeps its shape."
		"demand":
			tactics = {"pressing": 1, "mentality": 1, "passing_risk": 1}
			stamina = -0.03
			result_morale = {"win": 2, "draw": 0, "loss": -2}
			note = "They come out fired up and push higher."
		"praise":
			stamina = 0.06
			morale = 2
			note = "The dressing room is lifted by the praise."
		"warn":
			if leading:
				tactics = {"mentality": -1, "passing_risk": -1}
				stamina = 0.03
				morale = 1
				note = "They stay focused on protecting the lead."
			else:
				tactics = {"pressing": 1, "mentality": 1}
				stamina = -0.04
				morale = -2
				note = "The warning fires them forward, but the mood is tense."
		_:
			note = "No team talk."
	var note_key: String = "warn_lead" if id == "warn" and leading else ("warn_chase" if id == "warn" else id)
	var note_tr: String = str(NOTES_TR.get(note_key, note))
	return {
		"id": id,
		"label": label_of(id),
		"label_tr": label_of(id, "tr"),
		"tactics": tactics,
		"stamina": stamina,
		"morale": morale,
		"result_morale": result_morale,
		"note": note,
		"note_tr": note_tr,
		"summary": summary(tactics, stamina, morale, result_morale),
		"summary_tr": summary(tactics, stamina, morale, result_morale, "tr"),
	}


static func summary(tactics: Dictionary, stamina: float, morale: int, result_morale: Dictionary = {}, lang: String = "en") -> String:
	var parts: Array = []
	var tr: bool = lang == "tr"
	var lab: Dictionary = {"mentality": "zihniyet", "pressing": "pres", "passing_risk": "pas riski"} if tr else TACTIC_LABELS
	var safe_tactics: Dictionary = tactics if tactics is Dictionary else {}
	# Canonical order keeps output deterministic regardless of dictionary insertion order.
	for k in ["mentality", "pressing", "passing_risk"]:
		if not safe_tactics.has(k):
			continue
		var v: int = int(safe_tactics[k])
		if v != 0:
			parts.append("%s %+d" % [str(lab.get(k, k)), v])
	for k in safe_tactics.keys():
		var key: String = str(k)
		if key == "mentality" or key == "pressing" or key == "passing_risk":
			continue
		var v2: int = int(safe_tactics[k])
		if v2 != 0:
			parts.append("%s %+d" % [str(lab.get(key, key)), v2])
	var stamina_value: float = float(stamina)
	var stamina_changed: bool = not is_equal_approx(stamina_value, 0.0)
	var morale_value: int = int(morale)
	var safe_result_morale: Dictionary = result_morale if result_morale is Dictionary else {}
	var has_result_morale: bool = not safe_result_morale.is_empty()

	if parts.is_empty() and not stamina_changed and morale_value == 0 and not has_result_morale:
		return "İkinci yarı: değişiklik yok." if tr else "Second half: no changes."

	if stamina_changed:
		parts.append(("enerji %+d%%" if tr else "stamina %+d%%") % int(round(stamina_value * 100.0)))
	if morale_value != 0:
		parts.append(("moral %+d" if tr else "morale %+d") % morale_value)
	if has_result_morale:
		if tr:
			parts.append("sonuç morali %+d galibiyet / %+d beraberlik / %+d yenilgi" % [int(safe_result_morale.get("win", 0)), int(safe_result_morale.get("draw", 0)), int(safe_result_morale.get("loss", 0))])
		else:
			parts.append("result morale %+d win / %+d draw / %+d loss" % [int(safe_result_morale.get("win", 0)), int(safe_result_morale.get("draw", 0)), int(safe_result_morale.get("loss", 0))])
	return ("İkinci yarı: " if tr else "Second half: ") + ", ".join(parts) + "."


static func post_match_morale(talk_id: String, leading: bool, goals_for: int, goals_against: int) -> int:
	## Total morale change for the talk after the final whistle. `leading` is
	## whether the team was ahead at half time (matters for "warn").
	var eff: Dictionary = effect(talk_id, leading, 0)
	var dm: int = int(eff.get("morale", 0))
	var rm: Dictionary = eff.get("result_morale", {})
	if not rm.is_empty():
		if goals_for > goals_against:
			dm += int(rm.get("win", 0))
		elif goals_for == goals_against:
			dm += int(rm.get("draw", 0))
		else:
			dm += int(rm.get("loss", 0))
	return dm
