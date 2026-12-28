extends RefCounted
## Deterministic match commentary. Turns engine events into varied broadcast
## lines shared by the 2D and 3D match views. The pick is a stable hash of the
## event, so the same match always reads the same way while repeated event
## types (saves, corners, cards...) get different phrasings.
## Lines adapt to score state (opener, equaliser, lead...), assists, penalties,
## substitutions, derby/big-match context and optional event weather data.

const KINDS := ["goal", "save", "miss", "yellow", "red", "offside", "corner", "freekick", "penalty", "injury", "sub", "half"]

const DERBY_PAIRS := [
	["Galatasaray", "Fenerbahçe"],
	["Galatasaray", "Fenerbahce"],
	["Galatasaray", "Beşiktaş"],
	["Galatasaray", "Besiktas"],
	["Fenerbahçe", "Beşiktaş"],
	["Fenerbahce", "Besiktas"],
	["Beşiktaş", "Trabzonspor"],
	["Besiktas", "Trabzonspor"],
	["Fenerbahçe", "Trabzonspor"],
	["Fenerbahce", "Trabzonspor"],
	["Galatasaray", "Trabzonspor"],
	["Arsenal", "Tottenham Hotspur"],
	["Manchester United", "Manchester City"],
	["Liverpool", "Manchester United"],
	["FC Barcelona", "Real Madrid"],
	["FC Barcelona", "Espanyol"],
	["Bayern München", "Borussia Dortmund"],
	["Bayern Munchen", "Borussia Dortmund"],
	["Juventus", "Inter Milan"],
	["AC Milan", "Inter Milan"],
	["Paris Saint-Germain", "Olympique de Marseille"],
	["Celtic", "Rangers"],
	["Boca Juniors", "River Plate"],
	["Al Hilal", "Al Nassr"],
]


static func _is_tr() -> bool:
	return str(TranslationServer.get_locale()).to_lower().begins_with("tr")


static func _pick(options: Array, pick: int) -> String:
	if options.is_empty():
		return ""
	return str(options[posmod(pick, options.size())])


static func _who(pname: String, team_name: String, tr: bool) -> String:
	if pname != "":
		return pname
	return team_name if team_name != "" else ("Bir oyuncu" if tr else "A player")


static func _norm_name(s: String) -> String:
	return str(s).strip_edges().to_lower()


static func _field(obj, key: String, default = null):
	if obj == null:
		return default
	if typeof(obj) == TYPE_DICTIONARY:
		return obj.get(key, default)
	if obj is Object:
		var v = obj.get(key)
		return default if v == null else v
	return default


static func _pname(world, pid: String) -> String:
	if world == null or pid == "":
		return ""
	var players = _field(world, "players", {})
	if not (players is Dictionary):
		return ""
	var p = players.get(pid)
	if p != null and p.has_method("short_name"):
		return str(p.short_name())
	return ""


static func _is_derby(home_name: String, away_name: String) -> bool:
	var h := _norm_name(home_name)
	var a := _norm_name(away_name)
	if h == "" or a == "" or h == a:
		return false
	for pair in DERBY_PAIRS:
		var p0 := _norm_name(str(pair[0]))
		var p1 := _norm_name(str(pair[1]))
		if (h == p0 and a == p1) or (h == p1 and a == p0):
			return true
	return false


static func _club_reputation(world, club_name: String) -> int:
	if world == null:
		return -1
	var target := _norm_name(club_name)
	if target == "":
		return -1
	var clubs = _field(world, "clubs", {})
	if not (clubs is Dictionary):
		return -1
	for cid in clubs.keys():
		var c = clubs[cid]
		if c == null:
			continue
		var nm := _norm_name(str(_field(c, "name", "")))
		var sn := _norm_name(str(_field(c, "short_name", "")))
		if nm == target or sn == target:
			return int(_field(c, "reputation", 50))
	return -1


static func _match_context(world, home_name: String, away_name: String) -> Dictionary:
	var derby: bool = _is_derby(home_name, away_name)
	var big: bool = false
	if not derby:
		var rh: int = _club_reputation(world, home_name)
		var ra: int = _club_reputation(world, away_name)
		if rh >= 0 and ra >= 0:
			big = (rh >= 76 and ra >= 76) or (rh >= 70 and ra >= 70 and rh + ra >= 155)
	return {"derby": derby, "big": big}


static func _weather_id(ev: Dictionary) -> String:
	var w = ev.get("weather", null)
	if typeof(w) == TYPE_DICTIONARY and not w.is_empty():
		var wid := _norm_name(str(w.get("id", ""))).replace(" ", "_")
		if wid != "":
			return wid
		var lbl := _norm_name(str(w.get("label", ""))).replace(" ", "_")
		if lbl != "":
			return lbl
	return _norm_name(str(ev.get("weather_id", ""))).replace(" ", "_")


static func _weather_note(wid: String, tr: bool) -> String:
	if wid == "":
		return ""
	if tr:
		match wid:
			"snow": return "Kar yağışı altında oynanıyor."
			"rain": return "Yağmur zemini kayganlaştırıyor."
			"heavy_rain": return "Sağanak yağış oyunu zorlaştırıyor."
			"windy": return "Rüzgâr topların yönünü değiştiriyor."
			"fog": return "Sis görüş mesafesini düşürüyor."
			"hot": return "Sıcak hava tempoyu düşürüyor."
			"cloudy": return "Kapalı havada mücadele sürüyor."
			"clear": return "Berrak havada ideal futbol koşulları var."
	else:
		match wid:
			"snow": return "Snow is making the surface tricky."
			"rain": return "Rain is slickening the pitch."
			"heavy_rain": return "Heavy rain is making conditions difficult."
			"windy": return "The wind is swirling through the stadium."
			"fog": return "Fog is limiting visibility."
			"hot": return "The heat is sapping the players' energy."
			"cloudy": return "Overcast skies hang over the ground."
			"clear": return "Clear skies and perfect conditions for football."
	return ""


static func _flavor_suffix(tr: bool, ctx: Dictionary, wid: String, pick: int) -> String:
	var roll: int = posmod(pick / 7, 5)
	if roll == 0 and bool(ctx.get("derby", false)):
		return " Derbi atmosferi her an hissediliyor." if tr else " The derby atmosphere is electric."
	if roll == 1 and bool(ctx.get("big", false)):
		return " Büyük maçın ağırlığı sahada." if tr else " This is a big match and it shows."
	if roll == 2 and wid != "":
		var note: String = _weather_note(wid, tr)
		if note != "":
			return " " + note
	return ""


static func _full_time_line(home_name: String, away_name: String, home_goals: int, away_goals: int, tr: bool, ctx: Dictionary, wid: String, pick: int) -> String:
	var score := "%d-%d" % [home_goals, away_goals]
	var options: Array = []
	var draw: bool = home_goals == away_goals
	var winner: String = ""
	if home_goals > away_goals:
		winner = home_name
	elif away_goals > home_goals:
		winner = away_name
	if tr:
		if draw:
			options = [
				"Maç sonu: %s %s %s. Taraflar bir puanla ayrılıyor." % [home_name, score, away_name],
				"Maç sonu: %s %s %s, eşitlik bozulmadı." % [home_name, score, away_name],
				"Maç sonu: %s %s %s. Kazanan çıkmadı." % [home_name, score, away_name],
			]
		else:
			options = [
				"Maç sonu: %s %s %s. %s kazanıyor." % [home_name, score, away_name, winner],
				"Maç sonu: %s %s %s, üç puan %s hanesine yazılıyor." % [home_name, score, away_name, winner],
				"Maç sonu: %s %s %s. %s galibiyetle ayrılıyor." % [home_name, score, away_name, winner],
			]
	else:
		if draw:
			options = [
				"Full-time: %s %s %s. Points shared." % [home_name, score, away_name],
				"Full-time: %s %s %s, honours even." % [home_name, score, away_name],
				"Full-time: %s %s %s. All square at the final whistle." % [home_name, score, away_name],
			]
		else:
			options = [
				"Full-time: %s %s %s. %s take the win." % [home_name, score, away_name, winner],
				"Full-time: %s %s %s, three points for %s." % [home_name, score, away_name, winner],
				"Full-time: %s %s %s. %s seal the victory." % [home_name, score, away_name, winner],
			]
	var out: String = _pick(options, pick)
	if bool(ctx.get("derby", false)):
		if draw:
			out += " Derbide taraflar yine eşit." if tr else " Derby honours shared."
		else:
			out += (" Derbide gülen taraf %s." % winner) if tr else (" Derby bragging rights go to %s." % winner)
	elif bool(ctx.get("big", false)) or wid != "":
		var extra: String = ""
		if bool(ctx.get("big", false)):
			extra = " Büyük maç beklenen heyecanı verdi." if tr else " The big match lived up to the billing."
		if wid != "":
			var note: String = _weather_note(wid, tr)
			if note != "":
				extra += " " + note
		out += extra
	return out


static func line(ev: Dictionary, world, home_name: String = "Home", away_name: String = "Away", home_goals: int = 0, away_goals: int = 0) -> String:
	## A commentary line for one engine event. Falls back to the event text.
	var etype: String = str(ev.get("type", ""))
	var minute: int = int(ev.get("minute", 0))
	var team: String = str(ev.get("team", "home"))
	var team_name: String = home_name if team == "home" else away_name
	var opp_name: String = away_name if team == "home" else home_name
	var pname: String = _pname(world, str(ev.get("player", "")))
	var tr: bool = _is_tr()
	var who: String = _who(pname, team_name, tr)
	var ctx: Dictionary = _match_context(world, home_name, away_name)
	var wid: String = _weather_id(ev)
	var pick: int = absi(hash("%s|%s|%s|%d|%s|%d|%d|%s|%d|%s" % [
		etype, str(ev.get("player", "")), str(ev.get("assist", "")), minute,
		str(ev.get("text", "")), home_goals, away_goals, str(ev.get("out", "")),
		int(float(ev.get("xg", 0.0)) * 100.0), team]))
	match etype:
		"goal":
			var score := "%d-%d" % [home_goals, away_goals]
			var total_goals: int = home_goals + away_goals
			var margin: int = absi(home_goals - away_goals)
			var ahead: bool = (team == "home" and home_goals > away_goals) or (team != "home" and away_goals > home_goals)
			var assist_name: String = _pname(world, str(ev.get("assist", "")))
			if assist_name == who or assist_name == pname:
				assist_name = ""
			var is_pen: bool = bool(ev.get("penalty", false))
			var state := "normal"
			if is_pen:
				state = "penalty"
			elif total_goals <= 1:
				state = "opener"
			elif home_goals == away_goals:
				state = "equaliser"
			elif ahead and margin == 1:
				state = "lead"
			elif ahead:
				state = "cushion"
			elif not ahead:
				state = "consolation"
			if minute >= 85 and ahead and margin == 1:
				state = "late"
			if assist_name != "" and posmod(pick, 2) == 0:
				var assist_lines: Array = []
				if tr:
					assist_lines = [
						"GOOOL! %s ağları buluyor, asisti yapan %s. Skor %s (%d')" % [who, assist_name, score, minute],
						"GOOOL! %s, %s ile girdiği iş birliğini golle bitiriyor: %s (%d')" % [who, assist_name, score, minute],
						"GOOOL! %s (%s asistiyle) skoru %s yapıyor! (%d')" % [who, assist_name, score, minute],
					]
				else:
					assist_lines = [
						"GOAL! %s finds the net, set up by %s. %s (%d')" % [who, assist_name, score, minute],
						"GOAL! %s links up with %s and finishes it off. %s (%d')" % [who, assist_name, score, minute],
						"GOAL! %s converts the chance created by %s. %s (%d')" % [who, assist_name, score, minute],
					]
				return _pick(assist_lines, pick) + _flavor_suffix(tr, ctx, wid, pick)
			var goals: Array = []
			if tr:
				match state:
					"opener":
						goals = [
							"GOOOL! %s perdeyi açıyor, skor %s! (%d')" % [who, score, minute],
							"GOOOL! %s ilk golü kaydediyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s takımını öne geçiren ilk golü atıyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s kilidi açıyor, %s (%d')" % [who, score, minute],
						]
					"equaliser":
						goals = [
							"GOOOL! %s eşitliği sağlıyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s takımını skora ortak ediyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s beraberliği getiren golü atıyor! %s (%d')" % [who, score, minute],
							"GOOOL! %s cevap veriyor, skor %s! (%d')" % [who, score, minute],
						]
					"lead":
						goals = [
							"GOOOL! %s takımını öne geçiriyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s skoru lehine çeviriyor, %s! (%d')" % [who, score, minute],
							"GOOOL! %s öne geçiren golü atıyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s takımını liderliğe taşıyor: %s (%d')" % [who, score, minute],
						]
					"cushion":
						goals = [
							"GOOOL! %s farkı büyütüyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s takımının avantajını artırıyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s bir gol daha ekliyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s skoru %s yaparak rahatlatıyor. (%d')" % [who, score, minute],
						]
					"consolation":
						goals = [
							"GOOOL! %s takımına umut veriyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s farkı azaltıyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s teselli golünü kaydediyor: %s (%d')" % [who, score, minute],
						]
					"late":
						goals = [
							"GOOOL! %s son dakikalarda sahneye çıkıyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s takımını öne geçiren kritik golü atıyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s son anlarda skoru değiştiriyor: %s (%d')" % [who, score, minute],
						]
					"penalty":
						goals = [
							"GOOOL! %s penaltıdan affetmiyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s beyaz noktadan soğukkanlı: %s (%d')" % [who, score, minute],
							"GOOOL! %s penaltı vuruşunu gole çeviriyor: %s (%d')" % [who, score, minute],
						]
					_:
						goals = [
							"GOOOL! %s topu ağlara gönderiyor! %s (%d')" % [who, score, minute],
							"GOOOL! %s, %s adına farkı yazdırıyor: %s (%d')" % [who, team_name, score, minute],
							"GOOOL! %s affetmiyor, skor %s! (%d')" % [who, score, minute],
							"GOOOL! %s vuruşuyla fileleri havalandırıyor! %s (%d')" % [who, score, minute],
							"GOOOL! %s takımını öne taşıyan golü atıyor: %s (%d')" % [who, score, minute],
							"GOOOL! %s soğukkanlı bir vuruşla ağları buluyor! %s (%d')" % [who, score, minute],
						]
			else:
				match state:
					"opener":
						goals = [
							"GOAL! %s breaks the deadlock for %s. %s (%d')" % [who, team_name, score, minute],
							"GOAL! %s scores the opening goal of the match. %s (%d')" % [who, score, minute],
							"GOAL! First blood to %s through %s. %s (%d')" % [team_name, who, score, minute],
							"GOAL! %s gets the breakthrough, and it's %s. (%d')" % [who, score, minute],
						]
					"equaliser":
						goals = [
							"GOAL! %s equalises for %s! %s (%d')" % [who, team_name, score, minute],
							"GOAL! %s pulls %s level at %s. (%d')" % [who, team_name, score, minute],
							"GOAL! %s finds the leveller for %s. %s (%d')" % [who, team_name, score, minute],
							"GOAL! %s answers back for %s! %s (%d')" % [who, team_name, score, minute],
						]
					"lead":
						goals = [
							"GOAL! %s puts %s in front! %s (%d')" % [who, team_name, score, minute],
							"GOAL! %s gives %s the lead at %s. (%d')" % [who, team_name, score, minute],
							"GOAL! %s fires %s ahead! %s (%d')" % [who, team_name, score, minute],
							"GOAL! %s strikes to move %s in front, %s. (%d')" % [who, team_name, score, minute],
						]
					"cushion":
						goals = [
							"GOAL! %s extends %s's lead. %s (%d')" % [who, team_name, score, minute],
							"GOAL! %s makes it %s for %s. (%d')" % [who, score, team_name, minute],
							"GOAL! %s adds another for %s. %s (%d')" % [who, team_name, score, minute],
							"GOAL! %s puts %s firmly in control at %s. (%d')" % [who, team_name, score, minute],
						]
					"consolation":
						goals = [
							"GOAL! %s pulls one back for %s. %s (%d')" % [who, team_name, score, minute],
							"GOAL! %s gives %s hope with a consolation. %s (%d')" % [who, team_name, score, minute],
							"GOAL! %s reduces the deficit for %s. %s (%d')" % [who, team_name, score, minute],
						]
					"late":
						goals = [
							"GOAL! Late drama! %s puts %s ahead at %s. (%d')" % [who, team_name, score, minute],
							"GOAL! %s strikes late to put %s in front! %s (%d')" % [who, team_name, score, minute],
							"GOAL! A late twist as %s makes it %s for %s. (%d')" % [who, score, team_name, minute],
						]
					"penalty":
						goals = [
							"GOAL! %s makes no mistake from the spot. %s (%d')" % [who, score, minute],
							"GOAL! %s sends the keeper the wrong way from the penalty spot. %s (%d')" % [who, score, minute],
							"GOAL! Cool finish from %s on the penalty. %s (%d')" % [who, score, minute],
						]
					_:
						goals = [
							"GOAL! %s finds the net. %s (%d')" % [who, score, minute],
							"GOAL! %s scores for %s, and it's %s. (%d')" % [who, team_name, score, minute],
							"GOAL! %s finishes it clinically. %s (%d')" % [who, score, minute],
							"GOAL! %s puts it away for %s. %s (%d')" % [who, team_name, score, minute],
							"GOAL! %s makes no mistake. The score is now %s. (%d')" % [who, score, minute],
							"GOAL! %s tucks it home with real composure. %s (%d')" % [who, score, minute],
						]
			return _pick(goals, pick) + _flavor_suffix(tr, ctx, wid, pick)
		"save":
			var shooter_name: String = _pname(world, str(ev.get("shooter", "")))
			if shooter_name == who or shooter_name == pname:
				shooter_name = ""
			var is_pen: bool = bool(ev.get("penalty", false)) or str(ev.get("text", "")).to_lower().contains("penalty saved")
			var rebound: bool = bool(ev.get("rebound", false))
			var big_chance: bool = float(ev.get("xg", 0.0)) >= 0.25
			var saves: Array = []
			if is_pen and rebound:
				if tr:
					saves = [
						"%d' Penaltı kurtarıldı! %s topu çeliyor, oyun devam ediyor." % [minute, who],
						"%d' %s penaltıyı çıkarıyor ama top oyunda kalıyor!" % [minute, who],
					]
				else:
					saves = [
						"%d' Penalty saved by %s, but the ball rebounds into play!" % [minute, who],
						"%d' %s keeps out the penalty and the rebound is live!" % [minute, who],
					]
			elif is_pen:
				if tr:
					saves = [
						"%d' Penaltı kurtarıldı! %s doğru köşeyi seçiyor." % [minute, who],
						"%d' %s penaltıda kahramanlaşıyor!" % [minute, who],
						"%d' %s beyaz noktadan gelen vuruşu çıkarıyor." % [minute, who],
					]
				else:
					saves = [
						"%d' Penalty saved! %s guesses right and keeps it out." % [minute, who],
						"%d' %s heroics from the spot! The penalty is stopped." % [minute, who],
						"%d' %s stands firm to deny the penalty." % [minute, who],
					]
			elif big_chance:
				if tr:
					saves = [
						"%d' Müthiş kurtarış! %s altın değerinde bir fırsatı çıkarıyor." % [minute, who],
						"%d' %s yakın mesafeden gelen vuruşu engelliyor." % [minute, who],
						"%d' %s kritik anda devleşiyor, golü önlüyor." % [minute, who],
						"%d' Harika kurtarış! %s gole izin vermiyor." % [minute, who],
					]
				else:
					saves = [
						"%d' Huge save! %s keeps out a golden chance." % [minute, who],
						"%d' %s comes to the rescue from close range." % [minute, who],
						"%d' What a save from %s, that was heading in." % [minute, who],
						"%d' Big save by %s to keep it out." % [minute, who],
					]
			elif shooter_name != "" and posmod(pick, 2) == 0:
				if tr:
					saves = [
						"%d' %s, %s'in vuruşunu güzel bir kurtarışla engelliyor." % [minute, who, shooter_name],
						"%d' %s açıyı kapatıyor ve %s'e fırsat vermiyor." % [minute, who, shooter_name],
						"%d' %s ile %s karşı karşıya; kazanan kaleci oluyor!" % [minute, who, shooter_name],
					]
				else:
					saves = [
						"%d' %s denies %s with a fine save." % [minute, who, shooter_name],
						"%d' %s shuts down the angle and stops %s." % [minute, who, shooter_name],
						"%d' %s gets the better of %s with a strong save." % [minute, who, shooter_name],
					]
			else:
				if tr:
					saves = [
						"%d' Harika kurtarış! %s gole izin vermiyor." % [minute, who],
						"%d' %s kritik bir pozisyonda devleşiyor." % [minute, who],
						"%d' %s son anda müdahale ediyor, tehlike geçiyor." % [minute, who],
						"%d' %s güçlü vuruşu çıkarmayı başarıyor." % [minute, who],
						"%d' Müthiş refleks! %s topu uzaklaştırıyor." % [minute, who],
						"%d' %s ayakta kalıyor ve vuruşu kontrol ediyor." % [minute, who],
						"%d' Güvenli eller! %s topu oyuna sokuyor." % [minute, who],
					]
				else:
					saves = [
						"%d' Big save by %s to keep it out." % [minute, who],
						"%d' %s reacts brilliantly and denies the chance." % [minute, who],
						"%d' %s gets down well to make the stop." % [minute, who],
						"%d' Denied by %s, a crucial intervention." % [minute, who],
						"%d' What a save from %s, that was heading in." % [minute, who],
						"%d' %s stands tall and keeps the shot out." % [minute, who],
						"%d' Safe hands from %s under pressure." % [minute, who],
					]
			return _pick(saves, pick) + _flavor_suffix(tr, ctx, wid, pick)
		"miss":
			var big_miss: bool = float(ev.get("xg", 0.0)) >= 0.25
			var late_miss: bool = minute >= 80
			var misses: Array = []
			if tr:
				if big_miss:
					misses = [
						"%d' %s için net fırsat, ama isabet yok." % [minute, who],
						"%d' %s vuruşunu çerçeveye gönderemiyor." % [minute, who],
						"%d' %s bu pozisyonda topu dışarı yolluyor." % [minute, who],
						"%d' Büyük fırsat kaçıyor! %s isabet ettiremiyor." % [minute, who],
					]
				elif late_miss:
					misses = [
						"%d' %s kritik anda vuruşunu dışarı gönderiyor." % [minute, who],
						"%d' %s vuruşunda isabet yok." % [minute, who],
						"%d' %s vuruşu az farkla dışarıda kalıyor." % [minute, who],
					]
				else:
					misses = [
						"%d' %s için net fırsat, ama isabet yok." % [minute, who],
						"%d' %s vuruşunu çerçeveye gönderemiyor." % [minute, who],
						"%d' %s bu pozisyonda topu dışarı yolluyor." % [minute, who],
						"%d' %s vuruşunda isabet yok." % [minute, who],
						"%d' %s vuruşu az farkla dışarıda kalıyor." % [minute, who],
						"%d' %s aceleyle vuruyor, top auta gidiyor." % [minute, who],
						"%d' %s topu üstten dışarı gönderiyor." % [minute, who],
					]
			else:
				if big_miss:
					misses = [
						"%d' Big chance goes begging for %s, off target." % [minute, who],
						"%d' %s will be disappointed with that miss from a promising position." % [minute, who],
						"%d' %s goes for goal, but it misses the target." % [minute, who],
						"%d' A real chance for %s, dragged just wide." % [minute, who],
					]
				elif late_miss:
					misses = [
						"%d' %s is off target in a crucial moment." % [minute, who],
						"%d' %s can't keep the effort on target." % [minute, who],
						"%d' %s lets fly, but it drifts wide." % [minute, who],
					]
				else:
					misses = [
						"%d' %s goes for goal, but it misses the target." % [minute, who],
						"%d' A real chance for %s, dragged just wide." % [minute, who],
						"%d' %s can't keep the effort on target." % [minute, who],
						"%d' Off target from %s after a promising move." % [minute, who],
						"%d' %s lets fly, but it drifts wide." % [minute, who],
						"%d' %s snatches at the shot and sends it wide." % [minute, who],
						"%d' The effort from %s flies over the bar." % [minute, who],
					]
			return _pick(misses, pick) + _flavor_suffix(tr, ctx, wid, pick)
		"yellow":
			var late_card: bool = minute >= 75
			var yellows: Array = []
			if tr:
				if late_card and posmod(pick, 2) == 0:
					yellows = [
						"%d' %s geç kalan müdahalesiyle sarı kart görüyor." % [minute, who],
						"%d' %s oyunu hızlandırmak isterken sarı kartla cezalandırılıyor." % [minute, who],
						"%d' %s takımını on kişi bırakmamak için dikkatli olmalı." % [minute, who],
					]
				else:
					yellows = [
						"%d' %s sarı kart görüyor." % [minute, who],
						"%d' Hakem %s için sarı kartı çıkarıyor." % [minute, who],
						"%d' %s bu faulün ardından sarı kartla cezalandırılıyor." % [minute, who],
						"%d' Sert müdahale: %s sarı kartla uyarılıyor." % [minute, who],
						"%d' %s faul yaparak sarı kart görüyor." % [minute, who],
						"%d' %s itirazı sonrası sarı kartla uyarılıyor." % [minute, who],
					]
			else:
				if late_card and posmod(pick, 2) == 0:
					yellows = [
						"%d' %s is booked late on for stopping the break." % [minute, who],
						"%d' A late yellow for %s as the referee loses patience." % [minute, who],
						"%d' %s will have to be careful now after that booking." % [minute, who],
					]
				else:
					yellows = [
						"%d' Yellow card shown to %s." % [minute, who],
						"%d' %s is booked by the referee." % [minute, who],
						"%d' A caution for %s after that challenge." % [minute, who],
						"%d' %s goes into the book for a late foul." % [minute, who],
						"%d' The referee has a word and then books %s." % [minute, who],
						"%d' %s is cautioned for dissent." % [minute, who],
					]
			return _pick(yellows, pick) + _flavor_suffix(tr, ctx, wid, pick)
		"red":
			var second_yellow: bool = bool(ev.get("second_yellow", false)) or str(ev.get("text", "")).to_lower().contains("second yellow")
			var reds: Array = []
			if tr:
				if second_yellow:
					reds = [
						"%d' İkinci sarıdan kırmızı! %s oyun dışı kalıyor." % [minute, who],
						"%d' %s ikinci sarı kartının ardından atılıyor." % [minute, who],
						"%d' İki sarı bir kırmızı: %s soyunma odasının yolunu tutuyor." % [minute, who],
						"%d' %s ikinci sarıyla cezalandırılıyor, %s on kişi kalıyor." % [minute, who, team_name],
					]
				else:
					reds = [
						"%d' KIRMIZI KART! %s oyun dışı kalıyor." % [minute, who],
						"%d' %s kırmızı kart görüyor, %s 10 kişi kalıyor." % [minute, who, team_name],
						"%d' Hakem %s için kırmızı kartı gösteriyor!" % [minute, who],
						"%d' %s atılıyor, maçın dengesi değişiyor." % [minute, who],
						"%d' Doğrudan kırmızı! %s takımını yalnız bırakıyor." % [minute, who],
						"%d' %s ciddi bir faulün ardından oyundan atılıyor." % [minute, who],
					]
			else:
				if second_yellow:
					reds = [
						"%d' Second yellow! %s is sent off after two bookings." % [minute, who],
						"%d' %s picks up a second booking and is off." % [minute, who],
						"%d' Two yellows make red for %s." % [minute, who],
						"%d' %s is dismissed for a second bookable offence, and %s are down to ten." % [minute, who, team_name],
					]
				else:
					reds = [
						"%d' RED CARD! %s is sent off." % [minute, who],
						"%d' %s is shown a straight red. %s are down to ten." % [minute, who, team_name],
						"%d' Dismissal for %s, a huge moment in this match." % [minute, who],
						"%d' %s sees red and has to leave the pitch." % [minute, who],
						"%d' A straight red for %s after that challenge." % [minute, who],
						"%d' %s is ordered off, and the numbers are reduced." % [minute, who],
					]
			return _pick(reds, pick) + _flavor_suffix(tr, ctx, wid, pick)
		"offside":
			var offs: Array = []
			if tr:
				offs = [
					"%d' Ofsayt kararı. Hücum yarıda kalıyor." % minute,
					"%d' Yan hakem bayrağını kaldırıyor: ofsayt." % minute,
					"%d' %s atağında ofsayt bayrağı çıkıyor." % [minute, team_name],
					"%d' Pozisyon ofsayt nedeniyle geçersiz sayılıyor." % minute,
					"%d' Erken koşu var, ofsayt düdüğü çalıyor." % minute,
					"%d' %s ofsayta düşüyor, hücum kesiliyor." % [minute, who],
					"%d' %s'in koşusu erken, bayrak yukarıda." % [minute, who],
				]
			else:
				offs = [
					"%d' Offside. The attack breaks down." % minute,
					"%d' The flag goes up for offside." % minute,
					"%d' %s are caught offside as the move develops." % [minute, team_name],
					"%d' Offside called, and play is brought back." % minute,
					"%d' Too early with the run, and it's offside." % minute,
					"%d' %s is caught offside." % [minute, who],
					"%d' The linesman raises the flag against %s." % [minute, who],
				]
			return _pick(offs, pick)
		"corner":
			var short_corner: bool = bool(ev.get("short", false))
			var corners: Array = []
			if tr:
				if short_corner:
					corners = [
						"%d' %s kısa kornerle oyunu başlatıyor." % [minute, team_name],
						"%d' Kısa korner: %s yeni bir hücum kuruyor." % [minute, team_name],
					]
				else:
					corners = [
						"%d' %s için korner kazandı." % [minute, team_name],
						"%d' Top son çizgiden çıktı, korner: %s." % [minute, team_name],
						"%d' %s korneri kullanacak." % [minute, who],
						"%d' %s savunması topu korneye gönderiyor." % [minute, opp_name],
						"%d' %s baskısının ardından korner kazanıyor." % [minute, team_name],
						"%d' Köşe vuruşu %s için." % [minute, team_name],
					]
			else:
				if short_corner:
					corners = [
						"%d' Short corner for %s." % [minute, team_name],
						"%d' %s play it short from the flag." % [minute, team_name],
					]
				else:
					corners = [
						"%d' Corner for %s." % [minute, team_name],
						"%d' %s will take the corner." % [minute, who],
						"%d' Deflected behind for a %s corner." % [minute, team_name],
						"%d' %s force a corner kick." % [minute, team_name],
						"%d' %s win a corner after sustained pressure." % [minute, team_name],
						"%d' Another set piece for %s from the corner flag." % [minute, team_name],
					]
			return _pick(corners, pick)
		"freekick":
			var indirect: bool = bool(ev.get("indirect", false))
			var fks: Array = []
			if tr:
				if indirect:
					fks = [
						"%d' %s için endirekt serbest vuruş." % [minute, team_name],
						"%d' Endirekt serbest vuruş: top %s oyuncusuna bırakılacak." % [minute, team_name],
					]
				else:
					fks = [
						"%d' %s için tehlikeli bir serbest vuruş." % [minute, team_name],
						"%d' Faul sonrası topun başına %s geçiyor." % [minute, who],
						"%d' %s lehine serbest vuruş verildi." % [minute, team_name],
						"%d' %s serbest vuruşu kullanacak." % [minute, who],
						"%d' Bu pozisyonda %s için iyi bir duran top fırsatı." % [minute, team_name],
						"%d' Duran top şansı %s için." % [minute, team_name],
					]
			else:
				if indirect:
					fks = [
						"%d' Indirect free kick awarded to %s." % [minute, team_name],
						"%d' %s will take the indirect free kick." % [minute, team_name],
					]
				else:
					fks = [
						"%d' Free kick awarded to %s." % [minute, team_name],
						"%d' %s stands over the free kick." % [minute, who],
						"%d' A free kick in a promising area for %s." % [minute, team_name],
						"%d' %s will take the set piece." % [minute, who],
						"%d' A handy free kick for %s in a dangerous spot." % [minute, team_name],
						"%d' Set-piece opportunity for %s." % [minute, team_name],
					]
			return _pick(fks, pick)
		"penalty":
			var late_pen: bool = minute >= 80
			var pens: Array = []
			if tr:
				pens = [
					"%d' PENALTI! %s beyaz noktayı gösterecek." % [minute, who],
					"%d' Penaltı kararı! %s için büyük fırsat." % [minute, team_name],
					"%d' PENALTI! %s topun başına geliyor." % [minute, who],
					"%d' Hakem penaltı noktasını gösteriyor, %s atışı kullanacak." % [minute, who],
					"%d' PENALTI! %s bu golden dönen fırsatı değerlendirmek isteyecek." % [minute, who],
					"%d' Penaltı! %s taraftarının önünde büyük bir şans yakalıyor." % [minute, team_name],
				]
				if late_pen:
					pens.append("%d' Son dakikalarda penaltı! %s için kritik bir an." % [minute, team_name])
					pens.append("%d' PENALTI! %s beyaz noktadan kaderi değiştirebilir." % [minute, team_name])
			else:
				pens = [
					"%d' PENALTY! %s steps up to the spot." % [minute, who],
					"%d' Penalty awarded to %s. A massive chance." % [minute, team_name],
					"%d' PENALTY! %s has the opportunity from twelve yards." % [minute, who],
					"%d' Spot kick for %s, and %s will take it." % [minute, team_name, who],
					"%d' PENALTY! A golden chance here for %s." % [minute, team_name],
					"%d' The referee points to the spot for %s." % [minute, team_name],
				]
				if late_pen:
					pens.append("%d' Late penalty drama for %s!" % [minute, team_name])
					pens.append("%d' PENALTY! %s have a huge chance to change the game late on." % [minute, team_name])
			return _pick(pens, pick) + _flavor_suffix(tr, ctx, wid, pick)
		"injury":
			var inj: Array = []
			if tr:
				inj = [
					"%d' %s sakatlanıyor, oyun durdu." % [minute, who],
					"%d' %s yerde kaldı, sağlık ekibi sahada." % [minute, who],
					"%d' %s devam edemeyecek gibi görünüyor." % [minute, who],
					"%d' %s için endişe verici bir an, müdahale gerekiyor." % [minute, who],
					"%d' Sert temas sonrası %s tedavi için kenara alınıyor." % [minute, who],
					"%d' %s takımı için sakatlık molası." % [minute, team_name],
				]
			else:
				inj = [
					"%d' %s is down injured and needs treatment." % [minute, who],
					"%d' Concern for %s as play stops for an injury." % [minute, who],
					"%d' %s looks unable to continue after that knock." % [minute, who],
					"%d' Injury break here, with %s receiving attention." % [minute, who],
					"%d' %s takes a knock and the physios are called on." % [minute, who],
					"%d' An injury concern for %s." % [minute, team_name],
				]
			return _pick(inj, pick)
		"sub":
			var in_name: String = pname
			var out_name: String = _pname(world, str(ev.get("out", "")))
			var sub_text: String = str(ev.get("text", "")).strip_edges()
			if sub_text.to_lower().begins_with("sub:"):
				var body: String = sub_text.substr(4).strip_edges()
				var sep_idx: int = body.find(" for ")
				if sep_idx > 0:
					if in_name == "":
						in_name = body.substr(0, sep_idx).strip_edges()
					if out_name == "":
						out_name = body.substr(sep_idx + 5).strip_edges()
			else:
				var sep2: int = sub_text.find(" for ")
				if sep2 > 0 and in_name == "" and out_name == "":
					pass
			var sub_named: bool = in_name != "" and out_name != ""
			var generic_text: bool = sub_text == "" or sub_text.to_lower() in ["substitution", "sub", "sub:"]
			if sub_named:
				var subs_named: Array = []
				if tr:
					subs_named = [
						"%d' Oyuncu değişikliği: %s oyuna giriyor, %s çıkıyor." % [minute, in_name, out_name],
						"%d' %s takımında değişiklik: %s oyuna giriyor, %s kenara geliyor." % [minute, team_name, in_name, out_name],
						"%d' %s oyuna alınıyor; %s yerini bırakıyor." % [minute, in_name, out_name],
						"%d' %s takıma taze güç katıyor, %s oyundan çıkıyor." % [minute, in_name, out_name],
					]
				else:
					subs_named = [
						"%d' Substitution for %s: %s comes on for %s." % [minute, team_name, in_name, out_name],
						"%d' Change for %s: %s replaces %s." % [minute, team_name, in_name, out_name],
						"%d' %s makes way for %s." % [minute, out_name, in_name],
						"%d' Fresh legs for %s as %s comes on for %s." % [minute, team_name, in_name, out_name],
					]
				return _pick(subs_named, pick)
			var clean_text: String = sub_text
			if clean_text.to_lower().begins_with("sub:"):
				clean_text = clean_text.substr(4).strip_edges()
			if generic_text or clean_text == "":
				var subs: Array = []
				if tr:
					if minute >= 75:
						subs = [
							"%d' %s oyuncu değişikliğine gidiyor." % [minute, team_name],
							"%d' %s teknik ekibinden hamle: oyuncu değişikliği." % [minute, team_name],
							"%d' Son bölümde %s taze isimleri oyuna alıyor." % [minute, team_name],
						]
					else:
						subs = [
							"%d' %s oyuncu değişikliğine gidiyor." % [minute, team_name],
							"%d' %s teknik ekibinden hamle: oyuncu değişikliği." % [minute, team_name],
							"%d' %s kenardan takıma yeni bir isim ekliyor." % [minute, team_name],
						]
				else:
					if minute >= 75:
						subs = [
							"%d' Substitution for %s." % [minute, team_name],
							"%d' %s make a change." % [minute, team_name],
							"%d' Late change for %s as they freshen things up." % [minute, team_name],
						]
					else:
						subs = [
							"%d' Substitution for %s." % [minute, team_name],
							"%d' %s make a change." % [minute, team_name],
							"%d' %s turn to the bench for fresh legs." % [minute, team_name],
						]
				return _pick(subs, pick)
			if tr:
				var named_subs: Array = [
					"%d' Oyuncu değişikliği: %s." % [minute, clean_text],
					"%d' %s takımında değişiklik: %s." % [minute, team_name, clean_text],
					"%d' %s takımdaki değişikliği duyuruyor." % [minute, team_name] if false else "%d' %s oyuncu değişikliği yapıyor: %s." % [minute, team_name, clean_text],
				]
				return _pick(named_subs, pick)
			var named_subs_en: Array = [
				"%d' Substitution: %s." % [minute, clean_text],
				"%d' Change for %s: %s." % [minute, team_name, clean_text],
				"%d' %s make a change: %s." % [minute, team_name, clean_text],
			]
			return _pick(named_subs_en, pick)
		"half":
			var score := "%d-%d" % [home_goals, away_goals]
			var halves: Array = []
			if tr:
				if home_goals == 0 and away_goals == 0:
					halves = [
						"İlk yarı sona erdi: %s %s %s, gol yok." % [home_name, score, away_name],
						"İlk devrenin son düdüğü geldi: %s %s %s, skor değişmedi." % [home_name, score, away_name],
					]
				elif home_goals == away_goals:
					halves = [
						"İlk yarı sona erdi: %s %s %s, skor dengede." % [home_name, score, away_name],
						"İlk devrenin son düdüğü geldi: %s %s %s." % [home_name, score, away_name],
					]
				else:
					var leader: String = home_name if home_goals > away_goals else away_name
					halves = [
						"İlk yarı sona erdi: %s %s %s. %s önde." % [home_name, score, away_name, leader],
						"İlk devrenin son düdüğü geldi: %s %s %s, %s avantajlı." % [home_name, score, away_name, leader],
						"İlk yarı sona erdi: %s %s %s." % [home_name, score, away_name],
					]
			else:
				if home_goals == 0 and away_goals == 0:
					halves = [
						"Half-time: %s %s %s, still goalless." % [home_name, score, away_name],
						"Half-time: %s %s %s. No goals at the break." % [home_name, score, away_name],
					]
				elif home_goals == away_goals:
					halves = [
						"Half-time: %s %s %s, all square." % [home_name, score, away_name],
						"That's the end of the first half: %s %s %s." % [home_name, score, away_name],
					]
				else:
					var leader_en: String = home_name if home_goals > away_goals else away_name
					halves = [
						"Half-time: %s %s %s. %s lead at the break." % [home_name, score, away_name, leader_en],
						"That's the end of the first half: %s %s %s, with %s ahead." % [home_name, score, away_name, leader_en],
						"Half-time: %s %s %s." % [home_name, score, away_name],
					]
			return _pick(halves, pick) + _flavor_suffix(tr, ctx, wid, pick)
		"full", "full_time", "fulltime", "full-time", "ft", "end":
			return _full_time_line(home_name, away_name, home_goals, away_goals, tr, ctx, wid, pick)
		"weather":
			var note: String = _weather_note(wid, tr)
			if note != "":
				return note
			var wtext: String = str(ev.get("text", "")).strip_edges()
			if wtext != "":
				return wtext
			return "Hava koşulları oyunu etkiliyor." if tr else "The conditions are affecting play."
		_:
			var fallback: String = str(ev.get("text", "")).strip_edges()
			var fallback_lower: String = fallback.to_lower()
			if fallback_lower in ["full time", "full-time", "fulltime", "maç sonu"]:
				return _full_time_line(home_name, away_name, home_goals, away_goals, tr, ctx, wid, pick)
			if fallback == "":
				if tr:
					return "%d' Oyun sürüyor." % minute
				return "%d' Play goes on." % minute
			return "%d' %s" % [minute, fallback]
