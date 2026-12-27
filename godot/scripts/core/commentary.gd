extends RefCounted
## Deterministic match commentary. Turns engine events into varied broadcast
## lines shared by the 2D and 3D match views. The pick is a stable hash of the
## event, so the same match always reads the same way while repeated event
## types (saves, corners, cards...) get different phrasings.

const KINDS := ["goal", "save", "miss", "yellow", "red", "offside", "corner", "freekick", "penalty", "injury", "sub", "half"]


static func _is_tr() -> bool:
	return str(TranslationServer.get_locale()).to_lower().begins_with("tr")


static func _pick(options: Array, pick: int) -> String:
	if options.is_empty():
		return ""
	return str(options[pick % options.size()])


static func _who(pname: String, team_name: String, tr: bool) -> String:
	if pname != "":
		return pname
	return team_name if team_name != "" else ("Bir oyuncu" if tr else "A player")


static func line(ev: Dictionary, world, home_name: String = "Home", away_name: String = "Away", home_goals: int = 0, away_goals: int = 0) -> String:
	## A commentary line for one engine event. Falls back to the event text.
	var etype: String = str(ev.get("type", ""))
	var minute: int = int(ev.get("minute", 0))
	var team: String = str(ev.get("team", "home"))
	var team_name: String = home_name if team == "home" else away_name
	var opp_name: String = away_name if team == "home" else home_name
	var pname := ""
	if world != null:
		var p = world.players.get(str(ev.get("player", "")))
		if p != null:
			pname = p.short_name()
	var tr: bool = _is_tr()
	var who: String = _who(pname, team_name, tr)
	var pick: int = absi(hash("%s|%s|%d|%s|%d|%d" % [etype, str(ev.get("player", "")), minute, str(ev.get("text", "")), home_goals, away_goals]))
	match etype:
		"goal":
			var score := "%d-%d" % [home_goals, away_goals]
			var goals: Array = []
			if tr:
				goals = [
					"GOOOL! %s topu ağlara gönderiyor! %s (%d')" % [who, score, minute],
					"GOOOL! %s, %s adına farkı yazdırıyor: %s (%d')" % [who, team_name, score, minute],
					"GOOOL! %s affetmiyor, skor %s! (%d')" % [who, score, minute],
					"GOOOL! %s vuruşuyla fileleri havalandırıyor! %s (%d')" % [who, score, minute],
					"GOOOL! %s takımını öne taşıyan golü atıyor: %s (%d')" % [who, score, minute],
					"GOOOL! %s soğukkanlı bir vuruşla ağları buluyor! %s (%d')" % [who, score, minute],
				]
			else:
				goals = [
					"GOAL! %s finds the net. %s (%d')" % [who, score, minute],
					"GOAL! %s scores for %s, and it's %s. (%d')" % [who, team_name, score, minute],
					"GOAL! %s finishes it clinically. %s (%d')" % [who, score, minute],
					"GOAL! %s puts it away for %s. %s (%d')" % [who, team_name, score, minute],
					"GOAL! %s makes no mistake. The score is now %s. (%d')" % [who, score, minute],
					"GOAL! %s tucks it home with real composure. %s (%d')" % [who, score, minute],
				]
			return _pick(goals, pick)
		"save":
			var saves: Array = []
			if tr:
				saves = [
					"%d' Harika kurtarış! %s gole izin vermiyor." % [minute, who],
					"%d' %s kritik bir pozisyonda devleşiyor." % [minute, who],
					"%d' %s son anda müdahale ediyor, tehlike geçiyor." % [minute, who],
					"%d' %s güçlü vuruşu çıkarmayı başarıyor." % [minute, who],
					"%d' Müthiş refleks! %s topu uzaklaştırıyor." % [minute, who],
				]
			else:
				saves = [
					"%d' Big save by %s to keep it out." % [minute, who],
					"%d' %s reacts brilliantly and denies the chance." % [minute, who],
					"%d' %s gets down well to make the stop." % [minute, who],
					"%d' Denied by %s, a crucial intervention." % [minute, who],
					"%d' What a save from %s, that was heading in." % [minute, who],
				]
			return _pick(saves, pick)
		"miss":
			var misses: Array = []
			if tr:
				misses = [
					"%d' %s için net fırsat, ama isabet yok." % [minute, who],
					"%d' %s vuruşunu çerçeveye gönderemiyor." % [minute, who],
					"%d' %s bu pozisyonda topu dışarı yolluyor." % [minute, who],
					"%d' %s vuruşunda isabet yok." % [minute, who],
					"%d' %s vuruşu az farkla dışarıda kalıyor." % [minute, who],
				]
			else:
				misses = [
					"%d' %s goes for goal, but it misses the target." % [minute, who],
					"%d' A real chance for %s, dragged just wide." % [minute, who],
					"%d' %s can't keep the effort on target." % [minute, who],
					"%d' Off target from %s after a promising move." % [minute, who],
					"%d' %s lets fly, but it drifts wide." % [minute, who],
				]
			return _pick(misses, pick)
		"yellow":
			var yellows: Array = []
			if tr:
				yellows = [
					"%d' %s sarı kart görüyor." % [minute, who],
					"%d' Hakem %s için sarı kartı çıkarıyor." % [minute, who],
					"%d' %s bu faulün ardından sarı kartla cezalandırılıyor." % [minute, who],
					"%d' Sert müdahale: %s sarı kartla uyarılıyor." % [minute, who],
				]
			else:
				yellows = [
					"%d' Yellow card shown to %s." % [minute, who],
					"%d' %s is booked by the referee." % [minute, who],
					"%d' A caution for %s after that challenge." % [minute, who],
					"%d' %s goes into the book for a late foul." % [minute, who],
				]
			return _pick(yellows, pick)
		"red":
			var reds: Array = []
			if tr:
				reds = [
					"%d' KIRMIZI KART! %s oyun dışı kalıyor." % [minute, who],
					"%d' %s kırmızı kart görüyor, %s 10 kişi kalıyor." % [minute, who, team_name],
					"%d' Hakem %s için kırmızı kartı gösteriyor!" % [minute, who],
					"%d' %s atılıyor, maçın dengesi değişiyor." % [minute, who],
				]
			else:
				reds = [
					"%d' RED CARD! %s is sent off." % [minute, who],
					"%d' %s is shown a straight red. %s are down to ten." % [minute, who, team_name],
					"%d' Dismissal for %s, a huge moment in this match." % [minute, who],
					"%d' %s sees red and has to leave the pitch." % [minute, who],
				]
			return _pick(reds, pick)
		"offside":
			var offs: Array = []
			if tr:
				offs = [
					"%d' Ofsayt kararı. Hücum yarıda kalıyor." % minute,
					"%d' Yan hakem bayrağını kaldırıyor: ofsayt." % minute,
					"%d' %s atağında ofsayt bayrağı çıkıyor." % [minute, team_name],
					"%d' Pozisyon ofsayt nedeniyle geçersiz sayılıyor." % minute,
					"%d' Erken koşu var, ofsayt düdüğü çalıyor." % minute,
				]
			else:
				offs = [
					"%d' Offside. The attack breaks down." % minute,
					"%d' The flag goes up for offside." % minute,
					"%d' %s are caught offside as the move develops." % [minute, team_name],
					"%d' Offside called, and play is brought back." % minute,
					"%d' Too early with the run, and it's offside." % minute,
				]
			return _pick(offs, pick)
		"corner":
			var corners: Array = []
			if tr:
				corners = [
					"%d' %s için korner kazandı." % [minute, team_name],
					"%d' Top son çizgiden çıktı, korner: %s." % [minute, team_name],
					"%d' %s korneri kullanacak." % [minute, who],
					"%d' %s savunması topu korneye gönderiyor." % [minute, opp_name],
				]
			else:
				corners = [
					"%d' Corner for %s." % [minute, team_name],
					"%d' %s will take the corner." % [minute, who],
					"%d' Deflected behind for a %s corner." % [minute, team_name],
					"%d' %s force a corner kick." % [minute, team_name],
					"%d' %s win a corner after sustained pressure." % [minute, team_name],
				]
			return _pick(corners, pick)
		"freekick":
			var fks: Array = []
			if tr:
				fks = [
					"%d' %s için tehlikeli bir serbest vuruş." % [minute, team_name],
					"%d' Faul sonrası topun başına %s geçiyor." % [minute, who],
					"%d' %s lehine serbest vuruş verildi." % [minute, team_name],
					"%d' %s serbest vuruşu kullanacak." % [minute, who],
					"%d' Bu pozisyonda %s için iyi bir duran top fırsatı." % [minute, team_name],
				]
			else:
				fks = [
					"%d' Free kick awarded to %s." % [minute, team_name],
					"%d' %s stands over the free kick." % [minute, who],
					"%d' A free kick in a promising area for %s." % [minute, team_name],
					"%d' %s will take the set piece." % [minute, who],
					"%d' A handy free kick for %s in a dangerous spot." % [minute, team_name],
				]
			return _pick(fks, pick)
		"penalty":
			var pens: Array = []
			if tr:
				pens = [
					"%d' PENALTI! %s beyaz noktayı gösterecek." % [minute, who],
					"%d' Penaltı kararı! %s için büyük fırsat." % [minute, team_name],
					"%d' PENALTI! %s topun başına geliyor." % [minute, who],
					"%d' Hakem penaltı noktasını gösteriyor, %s atışı kullanacak." % [minute, who],
					"%d' PENALTI! %s bu golden dönen fırsatı değerlendirmek isteyecek." % [minute, who],
				]
			else:
				pens = [
					"%d' PENALTY! %s steps up to the spot." % [minute, who],
					"%d' Penalty awarded to %s. A massive chance." % [minute, team_name],
					"%d' PENALTY! %s has the opportunity from twelve yards." % [minute, who],
					"%d' Spot kick for %s, and %s will take it." % [minute, team_name, who],
					"%d' PENALTY! A golden chance here for %s." % [minute, team_name],
				]
			return _pick(pens, pick)
		"injury":
			var inj: Array = []
			if tr:
				inj = [
					"%d' %s sakatlanıyor, oyun durdu." % [minute, who],
					"%d' %s yerde kaldı, sağlık ekibi sahada." % [minute, who],
					"%d' %s devam edemeyecek gibi görünüyor." % [minute, who],
					"%d' %s için endişe verici bir an, müdahale gerekiyor." % [minute, who],
					"%d' Sert temas sonrası %s tedavi için kenara alınıyor." % [minute, who],
				]
			else:
				inj = [
					"%d' %s is down injured and needs treatment." % [minute, who],
					"%d' Concern for %s as play stops for an injury." % [minute, who],
					"%d' %s looks unable to continue after that knock." % [minute, who],
					"%d' Injury break here, with %s receiving attention." % [minute, who],
					"%d' %s takes a knock and the physios are called on." % [minute, who],
				]
			return _pick(inj, pick)
		"sub":
			var sub_text: String = str(ev.get("text", "")).strip_edges()
			if sub_text == "" or sub_text.to_lower() == "substitution":
				var subs: Array = []
				if tr:
					subs = [
						"%d' %s oyuncu değişikliğine gidiyor." % [minute, team_name],
						"%d' %s teknik ekibinden hamle: oyuncu değişikliği." % [minute, team_name],
					]
				else:
					subs = [
						"%d' Substitution for %s." % [minute, team_name],
						"%d' %s make a change." % [minute, team_name],
					]
				return _pick(subs, pick)
			if tr:
				var named_subs: Array = [
					"%d' Oyuncu değişikliği: %s." % [minute, sub_text],
					"%d' %s takımında değişiklik: %s." % [minute, team_name, sub_text],
				]
				return _pick(named_subs, pick)
			var named_subs_en: Array = [
				"%d' Substitution: %s." % [minute, sub_text],
				"%d' Change for %s: %s." % [minute, team_name, sub_text],
			]
			return _pick(named_subs_en, pick)
		"half":
			var halves: Array = []
			if tr:
				halves = [
					"İlk yarı sona erdi.",
					"İlk devrenin son düdüğü geldi.",
				]
			else:
				halves = [
					"Half-time.",
					"That's the end of the first half.",
				]
			return _pick(halves, pick)
		_:
			var fallback: String = str(ev.get("text", "")).strip_edges()
			if fallback == "":
				if tr:
					return "%d' Oyun sürüyor." % minute
				return "%d' Play goes on." % minute
			return "%d' %s" % [minute, fallback]
