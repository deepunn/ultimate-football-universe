extends RefCounted
## Inbox helpers: categorise career news, derive sender/priority metadata,
## flag action-required messages and run filtered searches. Pure functions
## so the phone UI and core tests share exactly the same classification.

const CATEGORIES := [
	{"id": "all", "label": "All"},
	{"id": "board", "label": "Board"},
	{"id": "transfers", "label": "Transfers"},
	{"id": "match", "label": "Matches"},
	{"id": "media", "label": "Media"},
	{"id": "staff", "label": "Staff"},
	{"id": "academy", "label": "Academy"},
	{"id": "club", "label": "Club"},
]

const SENDER_CATEGORY := {
	"Agent": "transfers",
	"Coaching staff": "staff",
	"Board": "board",
	"Media": "media",
	"Club": "club",
}

const CATEGORY_LABEL := {
	"board": "Board", "transfers": "Transfers", "match": "Matches",
	"media": "Media", "staff": "Staff", "academy": "Academy", "club": "Club",
}


static func classify(text: String) -> String:
	## Maps a news line to one inbox category (deterministic keyword rules).
	var t: String = str(text).strip_edges()
	var low: String = t.to_lower()
	if low.begins_with("boardroom") or low.contains("board confidence") or low.contains("chairman") or low.contains("board ") or low.contains("funding"):
		return "board"
	if low.begins_with("transfer") or low.begins_with("loan") or low.begins_with("free agent") or low.begins_with("contract") or low.begins_with("partner club") or low.contains("installment") or low.contains("release clause") or low.contains("signed from") or low.contains("sold to"):
		return "transfers"
	if low.begins_with("youth") or low.contains("academy") or low.contains("prospect") or low.contains("u19") or low.contains("scout"):
		return "academy"
	if low.begins_with("training") or low.contains("medical centre") or low.contains("physio") or low.contains("tactic") or low.contains("staff"):
		return "staff"
	if low.contains("press") or low.contains("media") or low.contains("rumour") or low.contains("supporter") or low.contains("fan "):
		return "media"
	if low.contains("match") or low.contains("season") or low.contains("champion") or low.contains("cup") or low.contains("continental") or low.contains("beat ") or low.contains("draw") or low.contains("defeat") or low.contains("promoted") or low.contains("relegated"):
		return "match"
	return "club"


static func sender_for(text: String) -> String:
	## Sender bucket used by the phone Messages app.
	var t: String = str(text)
	if t.begins_with("Transfer"):
		return "Agent"
	if t.contains("Training"):
		return "Coaching staff"
	if t.contains("Board") or t.contains("Season") or t.contains("Round"):
		return "Board"
	if t.contains("Matchday") or t.contains("Champion"):
		return "Media"
	return "Club"


static func priority_for(text: String) -> String:
	## "high", "normal" or "low" priority for a message.
	var low: String = str(text).to_lower()
	if low.contains("dismiss") or low.contains("relegated") or low.contains("board rejected") or low.contains("confidence") or (low.contains("season") and low.contains("begins")) or low.contains("axis") or low.contains("contract expiry"):
		return "high"
	if action_required(text):
		return "high"
	if low.begins_with("training") or low.begins_with("youth") or low.contains("recovered"):
		return "low"
	return "normal"


static func action_required(text: String) -> bool:
	## Heuristic: messages that ask the manager to respond or decide.
	var low: String = str(text).to_lower()
	for needle in ["request", "offer", "renew", "respond", "deadline", "approval", "approve", "confirm", "proposal", "call-up", "available for"]:
		if low.contains(str(needle)):
			return true
	return false


static func sender_category(sender: String) -> String:
	return str(SENDER_CATEGORY.get(str(sender), "club"))


static func filter_news(news: Array, category: String = "all", query: String = "") -> Array:
	## Returns indexes into `news` matching the category and search query.
	var out: Array = []
	if not (news is Array):
		return out
	var cat: String = str(category).strip_edges().to_lower()
	var q: String = str(query).strip_edges().to_lower()
	for i in range(news.size()):
		var item = news[i]
		var text := ""
		if item is Dictionary:
			text = str(item.get("text", ""))
		else:
			text = str(item)
		if cat != "" and cat != "all":
			var ic: String = classify(text)
			if cat == "match":
				if ic != "match":
					continue
			elif ic != cat:
				continue
		if q != "" and not text.to_lower().contains(q):
			continue
		out.append(i)
	return out


static func filter_threads(threads: Dictionary, category: String = "all", query: String = "") -> Dictionary:
	## Filters a sender -> messages dictionary by category and text query.
	var out: Dictionary = {}
	var cat: String = str(category).strip_edges().to_lower()
	var q: String = str(query).strip_edges().to_lower()
	var senders: Array = threads.keys()
	senders.sort()
	for sender in senders:
		var s: String = str(sender)
		if cat != "" and cat != "all" and sender_category(s) != cat:
			continue
		var msgs: Array = threads.get(sender, [])
		var kept: Array = []
		for m in msgs:
			if m is Dictionary:
				var text: String = str(m.get("text", ""))
				if q == "" or text.to_lower().contains(q):
					kept.append(m)
		if not kept.is_empty():
			out[s] = kept
	return out


static func summary(news: Array) -> Dictionary:
	## Counts per category plus totals used by tests and UI badges.
	var counts := {}
	for c in CATEGORIES:
		counts[str(c["id"])] = 0
	var high := 0
	var actions := 0
	if news is Array:
		for item in news:
			var text: String = str(item.get("text", "")) if item is Dictionary else str(item)
			var cat: String = classify(text)
			counts[cat] = int(counts.get(cat, 0)) + 1
			counts["all"] = int(counts.get("all", 0)) + 1
			if priority_for(text) == "high":
				high += 1
			if action_required(text):
				actions += 1
	return {"counts": counts, "total": int(counts.get("all", 0)), "high_priority": high, "action_required": actions}
