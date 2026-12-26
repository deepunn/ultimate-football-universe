extends RefCounted
## Minimal UI localization (EN/TR). Default EN to keep tests stable.

static var lang: String = "en"

const STRINGS := {
	"NEW CAREER": {"tr": "YENİ KARİYER"},
	"LOAD CAREER": {"tr": "KAYIT YÜKLE"},
	"CONTINUE CAREER": {"tr": "KARİYERE DEVAM ET"},
	"CONTINUE": {"tr": "DEVAM ET"},
	"SETTINGS & CREDITS": {"tr": "AYARLAR & EMEĞİ GEÇENLER"},
	"QUIT": {"tr": "ÇIKIŞ"},
	"SAVE": {"tr": "KAYDET"},
	"MAIN MENU": {"tr": "ANA MENÜ"},
	"PLAY MATCH": {"tr": "MAÇI OYNA"},
	"ADVANCE DAY": {"tr": "GÜNÜ İLERLET"},
	"DASHBOARD": {"tr": "ÖZET"},
	"SQUAD": {"tr": "KADRO"},
	"TACTICS": {"tr": "TAKTİK"},
	"FIXTURES": {"tr": "FİKSTÜR"},
	"TRANSFERS": {"tr": "TRANSFERLER"},
	"YOUTH ACADEMY": {"tr": "ALTYAPI"},
	"TRAINING": {"tr": "ANTRENMAN"},
	"FINANCES": {"tr": "FİNANS"},
	"BOARDROOM": {"tr": "YÖNETİM"},
	"STAFF": {"tr": "TEKNİK HEYET"},
	"LEAGUE TABLE": {"tr": "PUAN DURUMU"},
	"MEDIA & PRESS": {"tr": "MEDYA & BASIN"},
	"MATCH ANALYTICS": {"tr": "MAÇ ANALİZİ"},
	"DATABASE EDITOR": {"tr": "VERİTABANI EDİTÖRÜ"},
	"PAUSE": {"tr": "DURAKLAT"},
	"PLAY": {"tr": "DEVAM"},
	"SKIP": {"tr": "ATLA"},
	"REPLAY": {"tr": "TEKRAR"},
	"RATINGS": {"tr": "PUANLAR"},
	"SECOND HALF": {"tr": "İKİNCİ YARI"},
	"START SECOND HALF": {"tr": "2. YARIYI BAŞLAT"},
	"LIVE": {"tr": "CANLI"},
	"HALF TIME": {"tr": "DEVRE ARASI"},
	"FULL TIME": {"tr": "MAÇ SONU"},
	"CHANGE TACTICS": {"tr": "TAKTİK DEĞİŞTİR"},
	"TEAM TALK": {"tr": "TAKIM KONUŞMASI"},
	"SUBSTITUTIONS LEFT": {"tr": "KALAN DEĞİŞİKLİK"},
	"CAMERA": {"tr": "KAMERA"},
	"CAM · BROADCAST": {"tr": "KAM · YAYIN"},
	"CAM · FULL": {"tr": "KAM · TAM SAHA"},
	"CAM · TACTICAL": {"tr": "KAM · TAKTİK"},
	"CAM · BALL": {"tr": "KAM · TOP"},
	"CAM · FREE": {"tr": "KAM · SERBEST"},
	"CAM · IMPORTANT": {"tr": "KAM · ÖNEMLİ AN"},
	"2.5D CAM": {"tr": "2.5D KAM"},
	"2.5D WIDE": {"tr": "2.5D GENİŞ"},
	"3D CAM": {"tr": "3D KAM"},
	"SHOUT AT PLAYERS": {"tr": "OYUNCULARA SESLEN"},
	"CALL OUT": {"tr": "SESLEN"},
	"SUBSTITUTE": {"tr": "OYUNCUYU DEĞİŞTİR"},
	"APPLY": {"tr": "UYGULA"},
	"CANCEL": {"tr": "VAZGEÇ"},
	"CLOSE": {"tr": "KAPAT"},
	"PLAYER ACTIONS": {"tr": "OYUNCU İŞLEMLERİ"},
	"BENCH": {"tr": "YEDEKLER"},
	"FORMATION": {"tr": "DİZİLİŞ"},
	"MENTALITY": {"tr": "ZİHİYET"},
	"PRESSING": {"tr": "PRES"},
	"TEMPO": {"tr": "TEMP"},
	"WIDTH": {"tr": "GENİŞLİK"},
	"PASSING RISK": {"tr": "PAS RİSKİ"},
	"ENERGY": {"tr": "ENERJİ"},
	"SUBSTITUTIONS": {"tr": "DEĞİŞİKLİK"},
	"PAUSED": {"tr": "DURAKLATILDI"},
	"SPEED": {"tr": "HIZ"},
	"MANAGER ASSESSMENT": {"tr": "YÖNETİCİ DEĞERLENDİRMESİ"},
	"NEXT MATCH": {"tr": "SONRAKİ MAÇ"},
	"KEY EVENTS": {"tr": "ÖNEMLİ OLAYLAR"},
	"MATCH STATS": {"tr": "MAÇ İSTATİSTİKLERİ"},
	"TOP PERFORMERS": {"tr": "ÖNE ÇIKANLAR"},
	"PLAYER RATINGS": {"tr": "OYUNCU PUANLARI"},
	"ALL RATINGS": {"tr": "TÜM PUANLAR"},
	"WIN": {"tr": "GALİBİYET"},
	"DRAW": {"tr": "BERABERLİK"},
	"LOSS": {"tr": "MAĞLUBİYET"},
	"TAP PLAYER HINT": {"tr": "Oyuncuya dokun: SESLEN veya OYUNCUYU DEĞİŞTİR"},
	"CALL OUT TITLE": {"tr": "Oyuncuya seslen / takım konuşması"},
	"CHOOSE BENCH PLAYER": {"tr": "Yerine girecek oyuncuyu seç"},
	"NO BENCH": {"tr": "Uygun yedek oyuncu yok."},
	"LIVE CHANGE APPLIED": {"tr": "Değişiklik uygulandı"},
	"LIVE CHANGE FAILED": {"tr": "Değişiklik uygulanamadı"},
	"GOALKEEPER RULE": {"tr": "Kalecinin yerine sadece kaleci girebilir."},
	"NO SUBS LEFT": {"tr": "Tüm oyuncu değişiklikleri kullanıldı."},
	"MATCH SUMMARY": {"tr": "MAÇ ÖZETİ"},
	"NEXT MATCH NONE": {"tr": "Sezon tamamlandı. Puan durumunu inceleyip yeni sezona başlayın."},
}

static func t(text: String) -> String:
	if lang != "tr":
		return text
	var key := str(text)
	if STRINGS.has(key):
		var m: Dictionary = STRINGS[key]
		return str(m.get("tr", key))
	return text


static func toggle() -> String:
	lang = "tr" if lang == "en" else "en"
	return lang


static func tr2(en_text: String, tr_text: String) -> String:
	## Inline bilingual helper for longer sentences that are not static keys.
	return tr_text if lang == "tr" else en_text
