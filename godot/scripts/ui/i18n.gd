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
}

static func tr(text: String) -> String:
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
