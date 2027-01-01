"""Build godot/data/world_real.json from collected Wikipedia data.

No-fabrication notes:
- Real squad/player rows come only from collected Wikipedia/Wikidata inputs.
- Missing country codes are logged and the affected league is skipped (no crash).
- Synthetic squad filling is OFF by default. Enable explicitly with
  BUILD_FILL_MODE=min_squad (or "none" to force off).
- A JSON build report is written next to the output (or BUILD_REPORT_PATH).
"""
import json, os, re, hashlib, random, sys, datetime

OUT = os.environ.get("BUILD_OUT_PATH", "/root/projeler/ilk-proje/godot/data/world_real.json")
REPORT_OUT = os.environ.get("BUILD_REPORT_PATH", os.path.splitext(OUT)[0] + "_build_report.json")
# Fill behavior is explicit/configurable. Default "none" avoids fabricated data.
# Supported values:
#   none      - do not invent players; keep squads as collected (may be short/no GK)
#   min_squad - generate placeholder academy players to reach min squad / ensure GK
FILL_MODE = os.environ.get("BUILD_FILL_MODE", "none").strip().lower()
if FILL_MODE not in ("none", "min_squad"):
    print(f"WARN: unknown BUILD_FILL_MODE={FILL_MODE!r}, falling back to 'none'", file=sys.stderr)
    FILL_MODE = "none"
MIN_SQUAD_SIZE = int(os.environ.get("BUILD_MIN_SQUAD_SIZE", "16"))
MAX_SQUAD_SIZE = int(os.environ.get("BUILD_MAX_SQUAD_SIZE", "30"))

leagues = json.load(open("/tmp/realdata/leagues_resolved.json"))
squads = json.load(open("/tmp/realdata/squads_raw.json"))
prev_tables = json.load(open("/tmp/realdata/prev_tables.json")) if os.path.exists("/tmp/realdata/prev_tables.json") else {}
dob_map = json.load(open("/tmp/realdata/player_dob.json")) if os.path.exists("/tmp/realdata/player_dob.json") else {}

def _prev_title(t):
    if not t: return None
    if t.startswith("2026–27 "): return "2025–26 " + t[8:]
    if t.startswith("2026-27 "): return "2025-26 " + t[8:]
    if t.startswith("2026 "): return "2025 " + t[5:]
    if t.startswith("2025–26 "): return "2024–25 " + t[8:]
    if t.startswith("2025-26 "): return "2024-25 " + t[8:]
    if t.startswith("2025 "): return "2024 " + t[5:]
    return None

COUNTRY_CODES = {
    "Türkiye": "TR", "England": "EN", "Spain": "ES", "Germany": "DE", "Italy": "IT", "France": "FR",
    "Netherlands": "NL", "Portugal": "PT", "Belgium": "BE", "Scotland": "SC", "Austria": "AT",
    "Switzerland": "CH", "Greece": "GR", "Russia": "RU", "Ukraine": "UA", "Poland": "PL",
    "Czech Republic": "CZ", "Denmark": "DK", "Sweden": "SE", "Norway": "NO", "Croatia": "HR",
    "Serbia": "RS", "Romania": "RO", "Hungary": "HU", "Bulgaria": "BG", "Brazil": "BR",
    "Argentina": "AR", "USA": "US", "Mexico": "MX", "Saudi Arabia": "SA", "Japan": "JP",
    "South Korea": "KR", "Australia": "AU", "Morocco": "MA", "Egypt": "EG", "South Africa": "ZA",
    "Qatar": "QA", "United Arab Emirates": "AE", "Israel": "IL",
    "Colombia": "CO", "Chile": "CL", "Uruguay": "UY", "Paraguay": "PY", "Peru": "PE",
    "Ecuador": "EC", "Venezuela": "VE", "Bolivia": "BO", "China": "CN", "India": "IN",
    "Indonesia": "ID", "Nigeria": "NG", "Ghana": "GH", "Ivory Coast": "CI", "Senegal": "SN",
    "Tunisia": "TN", "Algeria": "DZ", "Cameroon": "CM", "Canada": "CA", "Costa Rica": "CR",
    "Wales": "WL", "Northern Ireland": "NI", "Republic of Ireland": "IE", "Finland": "FI", "Iceland": "IS",
    "Slovakia": "SK", "Slovenia": "SI", "Bosnia and Herzegovina": "BA", "Georgia": "GE", "Armenia": "AM",
    "Azerbaijan": "AZ", "Kazakhstan": "KZ", "Belarus": "BY", "Cyprus": "CY", "Malta": "MT",
    "Luxembourg": "LU", "Estonia": "EE", "Latvia": "LV", "Lithuania": "LT", "Moldova": "MD",
    "Albania": "AL", "North Macedonia": "MK", "Montenegro": "ME", "Kosovo": "XK", "Faroe Islands": "FO",
    "Andorra": "AD", "Gibraltar": "GI", "Iran": "IR", "Iraq": "IQ", "Jordan": "JO", "Bahrain": "BH",
    "Oman": "OM", "Lebanon": "LB", "Syria": "SY", "Uzbekistan": "UZ", "Tajikistan": "TJ",
    "Turkmenistan": "TM", "Kyrgyzstan": "KG", "Thailand": "TH", "Vietnam": "VN", "Malaysia": "MY",
    "Singapore": "SG", "Philippines": "PH", "Hong Kong": "HK", "New Zealand": "NZ", "Zambia": "ZM",
    "Zimbabwe": "ZW", "Kenya": "KE", "Tanzania": "TZ", "Uganda": "UG", "Angola": "AO",
    "DR Congo": "CD", "Mali": "ML", "Libya": "LY", "Ethiopia": "ET", "Rwanda": "RW",
    "Botswana": "BW", "Namibia": "NA", "Malawi": "MW", "El Salvador": "SV", "Nicaragua": "NCA",
    "Jamaica": "JM", "Dominican Republic": "DO", "Cuba": "CU", "Puerto Rico": "PR",
    # Known unresolved countries observed in realdata inputs (no fabricated data).
    "Kuwait": "KW", "Mozambique": "MZ", "Gabon": "GA", "Burkina Faso": "BF",
    "Guinea": "GN", "Sudan": "SD", "Honduras": "HN", "Guatemala": "GT",
    "Panama": "PA", "Trinidad and Tobago": "TT", "Haiti": "HT", "Suriname": "SR",
    # New countries added for v1.3 expansion
    "Afghanistan": "AF", "Benin": "BJ", "Bhutan": "BT", "Brunei": "BN",
    "Chad": "TD", "Comoros": "KM", "Congo": "CG", "Eswatini": "SZ",
    "French Guiana": "GF", "Gambia": "GM", "Guadeloupe": "GP",
    "Guinea-Bissau": "GW", "Lesotho": "LS", "Liberia": "LR", "Macau": "MO",
    "Martinique": "MQ", "Mauritania": "MR", "Mongolia": "MN", "Niger": "NE",
    "San Marino": "SM", "Sierra Leone": "SL", "Togo": "TG", "United States": "US",
}

LEAGUE_STRENGTH = {
    "EN_L1": 90, "EN_L2": 72, "EN_L3": 60, "EN_L4": 52,
    "ES_L1": 89, "ES_L2": 70, "IT_L1": 88, "IT_L2": 70,
    "DE_L1": 88, "DE_L2": 71, "DE_L3": 60, "FR_L1": 85, "FR_L2": 68,
    "NL_L1": 78, "NL_L2": 62, "PT_L1": 80, "PT_L2": 64, "BE_L1": 76, "BE_L2": 60,
    "SC_L1": 70, "SC_L2": 56, "TR_L1": 79, "TR_L2": 64,
    "AT_L1": 72, "CH_L1": 72, "GR_L1": 72, "RU_L1": 74, "UA_L1": 70, "PL_L1": 70,
    "CZ_L1": 69, "DK_L1": 70, "SE_L1": 68, "NO_L1": 68, "HR_L1": 68, "RS_L1": 68,
    "RO_L1": 67, "HU_L1": 65, "BG_L1": 64,
    "BR_L1": 82, "BR_L2": 68, "AR_L1": 79, "US_L1": 75, "MX_L1": 77, "SA_L1": 77,
    "JP_L1": 73, "KR_L1": 72, "AU_L1": 67, "MA_L1": 66, "EG_L1": 66, "ZA_L1": 64,
    "QA_L1": 68, "AE_L1": 66, "IL_L1": 67,
}

NAT_NAMES = {
    "AFG":"Afghanistan","ALB":"Albania","ALG":"Algeria","AND":"Andorra","ANG":"Angola","ARG":"Argentina","ARM":"Armenia","AUS":"Australia","AUT":"Austria","AZE":"Azerbaijan",
    "BLR":"Belarus","BEL":"Belgium","BEN":"Benin","BER":"Bermuda","BIH":"Bosnia and Herzegovina","BOL":"Bolivia","BOT":"Botswana","BRA":"Brazil","BUL":"Bulgaria","BFA":"Burkina Faso","BDI":"Burundi",
    "CMR":"Cameroon","CAN":"Canada","CPV":"Cape Verde","CAF":"Central African Republic","CHA":"Chad","CHI":"Chile","CHN":"China","COL":"Colombia","COM":"Comoros","CGO":"Congo","COD":"DR Congo","CRC":"Costa Rica","CRO":"Croatia","CUB":"Cuba","CUW":"Curaçao","CYP":"Cyprus","CZE":"Czech Republic",
    "DEN":"Denmark","DJI":"Djibouti","DOM":"Dominican Republic","ECU":"Ecuador","EGY":"Egypt","SLV":"El Salvador","EQG":"Equatorial Guinea","ERI":"Eritrea","EST":"Estonia","ETH":"Ethiopia",
    "FRO":"Faroe Islands","FIJ":"Fiji","FIN":"Finland","FRA":"France","GAB":"Gabon","GAM":"Gambia","GEO":"Georgia","GER":"Germany","GHA":"Ghana","GIB":"Gibraltar","GRE":"Greece","GRN":"Grenada","GUA":"Guatemala","GUI":"Guinea","GNB":"Guinea-Bissau","GUY":"Guyana",
    "HAI":"Haiti","HON":"Honduras","HKG":"Hong Kong","HUN":"Hungary","ISL":"Iceland","IND":"India","IDN":"Indonesia","IRN":"Iran","IRQ":"Iraq","IRL":"Ireland","ISR":"Israel","ITA":"Italy","CIV":"Ivory Coast",
    "JAM":"Jamaica","JPN":"Japan","JOR":"Jordan","KAZ":"Kazakhstan","KEN":"Kenya","KOR":"South Korea","PRK":"North Korea","KUW":"Kuwait","KGZ":"Kyrgyzstan","KOS":"Kosovo",
    "LVA":"Latvia","LBN":"Lebanon","LES":"Lesotho","LBR":"Liberia","LBY":"Libya","LIE":"Liechtenstein","LTU":"Lithuania","LUX":"Luxembourg",
    "MAC":"Macau","MAD":"Madagascar","MWI":"Malawi","MAS":"Malaysia","MDV":"Maldives","MLI":"Mali","MLT":"Malta","MTN":"Mauritania","MRI":"Mauritius","MEX":"Mexico","MDA":"Moldova","MNG":"Mongolia","MNE":"Montenegro","MAR":"Morocco","MOZ":"Mozambique","MYA":"Myanmar",
    "NAM":"Namibia","NEP":"Nepal","NED":"Netherlands","NZL":"New Zealand","NCA":"Nicaragua","NIG":"Niger","NGA":"Nigeria","MKD":"North Macedonia","NOR":"Norway",
    "OMA":"Oman","PAK":"Pakistan","PLE":"Palestine","PAN":"Panama","PNG":"Papua New Guinea","PAR":"Paraguay","PER":"Peru","PHI":"Philippines","POL":"Poland","POR":"Portugal",
    "QAT":"Qatar","ROU":"Romania","RUS":"Russia","RWA":"Rwanda","SKN":"Saint Kitts and Nevis","LCA":"Saint Lucia","VIN":"Saint Vincent and the Grenadines","SAM":"Samoa","SMR":"San Marino","KSA":"Saudi Arabia","SEN":"Senegal","SRB":"Serbia","SEY":"Seychelles","SLE":"Sierra Leone","SIN":"Singapore","SVK":"Slovakia","SVN":"Slovenia","SOL":"Solomon Islands","SOM":"Somalia","RSA":"South Africa","SSD":"South Sudan","ESP":"Spain","SRI":"Sri Lanka","SDN":"Sudan","SUR":"Suriname","SWZ":"Eswatini","SWE":"Sweden","SUI":"Switzerland","SYR":"Syria",
    "TPE":"Chinese Taipei","TJK":"Tajikistan","TAN":"Tanzania","THA":"Thailand","TLS":"Timor-Leste","TOG":"Togo","TGA":"Tonga","TRI":"Trinidad and Tobago","TUN":"Tunisia","TUR":"Türkiye","TKM":"Turkmenistan",
    "UGA":"Uganda","UKR":"Ukraine","UAE":"United Arab Emirates","ENG":"England","SCO":"Scotland","WAL":"Wales","NIR":"Northern Ireland","USA":"United States","URU":"Uruguay","UZB":"Uzbekistan",
    "VAN":"Vanuatu","VEN":"Venezuela","VIE":"Vietnam","YEM":"Yemen","ZAM":"Zambia","ZIM":"Zimbabwe",
}

# Curated colours for well-known clubs (article title -> [primary, secondary]).
COLORS = {
    "Galatasaray S.K. (football)": ["FDB912", "A90432"], "Fenerbahçe S.K. (football)": ["FFED00", "0A1E5C"],
    "Beşiktaş J.K.": ["000000", "FFFFFF"], "Trabzonspor": ["7A1730", "5EB6E4"],
    "Arsenal F.C.": ["EF0107", "FFFFFF"], "Manchester City F.C.": ["6CABDD", "1C2C5B"], "Manchester United F.C.": ["DA291C", "FBE122"],
    "Liverpool F.C.": ["C8102E", "00B2A9"], "Chelsea F.C.": ["034694", "FFFFFF"], "Tottenham Hotspur F.C.": ["132257", "FFFFFF"],
    "Newcastle United F.C.": ["241F20", "FFFFFF"], "Aston Villa F.C.": ["670E36", "95BFE5"], "Everton F.C.": ["003399", "FFFFFF"],
    "West Ham United F.C.": ["7A263A", "1BB1E7"], "Leeds United F.C.": ["FFFFFF", "1D428A"], "Sunderland A.F.C.": ["EB172B", "FFFFFF"],
    "Real Madrid CF": ["FFFFFF", "FEBE10"], "FC Barcelona": ["A50044", "004D98"], "Atlético Madrid": ["CB3524", "FFFFFF"],
    "Sevilla FC": ["D0021B", "FFFFFF"], "Valencia CF": ["F5A623", "000000"], "Athletic Bilbao": ["EE2523", "FFFFFF"],
    "Real Betis": ["00954C", "FFFFFF"], "Real Sociedad": ["0067B1", "FFFFFF"], "Villarreal CF": ["FFE667", "005187"],
    "FC Bayern Munich": ["DC052D", "FFFFFF"], "Borussia Dortmund": ["FDE100", "000000"], "RB Leipzig": ["DD0741", "001F47"],
    "Bayer 04 Leverkusen": ["E32221", "000000"], "Eintracht Frankfurt": ["E1000F", "000000"], "VfB Stuttgart": ["FFFFFF", "E32219"],
    "FC Schalke 04": ["004D9D", "FFFFFF"], "SV Werder Bremen": ["1D9053", "FFFFFF"],
    "Juventus FC": ["000000", "FFFFFF"], "Inter Milan": ["0068A8", "000000"], "AC Milan": ["FB090B", "000000"],
    "SSC Napoli": ["12A0D7", "FFFFFF"], "AS Roma": ["8E1F2F", "F0BC42"], "SS Lazio": ["87D8F7", "FFFFFF"],
    "ACF Fiorentina": ["482E92", "FFFFFF"], "Atalanta BC": ["1E71B8", "000000"], "Bologna FC 1909": ["1A2F48", "A21C25"],
    "Paris Saint-Germain FC": ["004170", "DA291C"], "Olympique de Marseille": ["2FAEE0", "FFFFFF"], "AS Monaco FC": ["E51B22", "FFFFFF"],
    "Olympique Lyonnais": ["FFFFFF", "DA001A"], "LOSC Lille": ["E01E13", "1B2B67"],
    "AFC Ajax": ["D2122E", "FFFFFF"], "PSV Eindhoven": ["EE2223", "FFFFFF"], "Feyenoord": ["DD0000", "FFFFFF"],
    "AZ Alkmaar": ["DC0714", "FFFFFF"], "FC Twente": ["E2001A", "FFFFFF"],
    "S.L. Benfica": ["DA291C", "FFFFFF"], "FC Porto": ["003DA5", "FFFFFF"], "Sporting CP": ["008057", "FFFFFF"],
    "SC Braga": ["A50021", "FFFFFF"], "Celtic F.C.": ["018749", "FFFFFF"], "Rangers F.C.": ["1B458F", "FFFFFF"],
    "Club Brugge KV": ["0055A4", "000000"], "RSC Anderlecht": ["4B2E83", "FFFFFF"], "KRC Genk": ["1B4F9C", "FFFFFF"],
    "FC Red Bull Salzburg": ["D50029", "FFFFFF"], "SK Sturm Graz": ["000000", "FFFFFF"], "SK Rapid Wien": ["006633", "FFFFFF"],
    "FC Basel": ["D11317", "003D8F"], "BSC Young Boys": ["FFDD00", "000000"], "FC Zürich": ["FFFFFF", "0054A6"],
    "Olympiacos F.C.": ["DA291C", "FFFFFF"], "Panathinaikos F.C.": ["008A45", "FFFFFF"], "AEK Athens F.C.": ["FFDD00", "000000"], "PAOK FC": ["000000", "FFFFFF"],
    "FC Zenit Saint Petersburg": ["0F4C9C", "87CEEB"], "FC Spartak Moscow": ["D6001C", "FFFFFF"], "PFC CSKA Moscow": ["C8102E", "1B458F"],
    "FC Dynamo Moscow": ["0A4A9C", "FFFFFF"], "FC Lokomotiv Moscow": ["C8102E", "008A45"],
    "Shakhtar Donetsk": ["FF6600", "000000"], "Dynamo Kyiv": ["0057B8", "FFFFFF"],
    "Legia Warsaw": ["00613C", "FFFFFF"], "Lech Poznań": ["0055A4", "FFFFFF"], "Raków Częstochowa": ["C8102E", "1B458F"],
    "SK Slavia Prague": ["D71920", "FFFFFF"], "AC Sparta Prague": ["8B1A1A", "FFFFFF"], "FC Viktoria Plzeň": ["C8102E", "004B8D"],
    "F.C. Copenhagen": ["FFFFFF", "0F4C9C"], "Brøndby IF": ["FFE500", "003D7C"], "FC Midtjylland": ["000000", "C8102E"],
    "AIK Fotboll": ["000000", "FFDD00"], "Malmö FF": ["79C7F4", "FFFFFF"], "IFK Göteborg": ["0055A4", "FFFFFF"],
    "FK Bodø/Glimt": ["FFE500", "000000"], "Rosenborg BK": ["FFFFFF", "000000"], "SK Brann": ["C8102E", "FFFFFF"],
    "GNK Dinamo Zagreb": ["005DAA", "FFFFFF"], "HNK Hajduk Split": ["FFFFFF", "005DAA"], "Red Star Belgrade": ["C8102E", "FFFFFF"], "FK Partizan": ["000000", "FFFFFF"],
    "FCSB": ["C8102E", "0055A4"], "CFR Cluj": ["7A1F2B", "FFFFFF"], "Ferencvárosi TC": ["008A45", "FFFFFF"],
    "PFC Ludogorets Razgrad": ["008A45", "FFFFFF"], "PFC CSKA Sofia": ["C8102E", "FFFFFF"],
    "SE Palmeiras": ["006437", "FFFFFF"], "CR Flamengo": ["C8102E", "000000"], "SC Corinthians Paulista": ["FFFFFF", "000000"],
    "São Paulo FC": ["C8102E", "FFFFFF"], "Santos FC": ["FFFFFF", "000000"], "Grêmio FBPA": ["0D80BF", "000000"], "SC Internacional": ["C8102E", "FFFFFF"],
    "Club Atlético Boca Juniors": ["0055A4", "FFDD00"], "Club Atlético River Plate": ["FFFFFF", "C8102E"], "Racing Club de Avellaneda": ["6FB7E8", "FFFFFF"],
    "Inter Miami CF": ["F7B5CD", "231F20"], "LA Galaxy": ["00245D", "FFD200"], "Seattle Sounders FC": ["5D9741", "005595"],
    "Atlanta United FC": ["80000A", "000000"], "Club América": ["FFE600", "003D7C"], "C.D. Guadalajara": ["C8102E", "FFFFFF"],
    "Al Nassr FC": ["FFD700", "1C2E6D"], "Al Hilal SFC": ["0055A4", "FFFFFF"], "Al-Ittihad Club": ["FFD700", "000000"], "Al Ahly SC": ["C8102E", "FFFFFF"],
    "Urawa Red Diamonds": ["C8102E", "000000"], "Kashima Antlers": ["C8102E", "1B2B67"], "Yokohama F. Marinos": ["0055A4", "FFFFFF"],
    "Jeonbuk Hyundai Motors": ["008A45", "FFFFFF"], "Ulsan HD FC": ["0055A4", "FFFFFF"], "FC Seoul": ["C8102E", "000000"],
    "Melbourne Victory FC": ["1B2B67", "FFFFFF"], "Sydney FC": ["1B458F", "FF6B00"],
    "Raja CA": ["008A45", "FFFFFF"], "Wydad AC": ["C8102E", "FFFFFF"], "Zamalek SC": ["FFFFFF", "C8102E"], "Mamelodi Sundowns F.C.": ["FFDD00", "0055A4"],
    "Al Sadd SC": ["FFFFFF", "000000"], "Al Duhail SC": ["C8102E", "FFFFFF"], "Al Ain FC": ["8A2BE2", "FFFFFF"], "Maccabi Tel Aviv F.C.": ["FFDD00", "0055A4"],
}

KIT_PAIRS = [
    ["C62828", "FFFFFF"], ["1A237E", "FFFFFF"], ["1B5E20", "FFFFFF"], ["F9A825", "1A1A1A"],
    ["0D47A1", "F9A825"], ["6A1B9A", "FFFFFF"], ["00695C", "FFFFFF"], ["E65100", "FFFFFF"],
    ["880E4F", "FFFFFF"], ["37474F", "FFC107"], ["2E7D32", "FFEB3B"], ["5D4037", "FFFFFF"],
    ["B71C1C", "000000"], ["01579B", "FFFFFF"], ["283593", "FF8F00"], ["4A148C", "FFD600"],
    ["00838F", "FFFFFF"], ["33691E", "FFFFFF"], ["BF360C", "FFFFFF"], ["212121", "F44336"],
]

SQUAD_POS_PATTERNS = {
    "DF": ["DC", "DC", "DL", "DR", "DC", "DL", "DR", "DC", "DL", "DR"],
    "MF": ["DM", "MC", "MC", "AML", "AMR", "AMC", "ML", "MR", "MC", "DM", "AML", "AMR", "ML", "MR", "AMC", "MC"],
    "FW": ["ST", "ST", "AMR", "AML", "ST", "AMC", "ST", "AMR"],
}

FILL_NAMES = {
    "Morocco": (["Youssef", "Mehdi", "Ayoub", "Hamza", "Anas", "Reda", "Zakaria", "Ilias", "Oussama", "Bilal", "Nabil", "Sofiane"],
                ["El Amrani", "Bennani", "Ait Lahcen", "El Idrissi", "Ouahbi", "Zerouali", "El Fassi", "Bouzidi", "Chraibi", "Moutaouakil", "El Khannous", "Rahmani"]),
    "Egypt": (["Mohamed", "Ahmed", "Omar", "Mostafa", "Karim", "Youssef", "Mahmoud", "Hossam", "Amr", "Tarek", "Islam", "Ramy"],
              ["El Sayed", "Hassan", "Abdallah", "Salah", "Ibrahim", "Fathy", "El Shenawy", "Gaber", "Soliman", "Farouk", "Zaki", "Nabil"]),
    "South Africa": (["Thabo", "Sipho", "Lucas", "Kabelo", "Sibusiso", "Themba", "Bongani", "Tshepo", "Lebo", "Mpho", "Katlego", "Njabulo"],
                     ["Mokoena", "Nkosi", "Dlamini", "Mahlangu", "Mabaso", "Zulu", "Khumalo", "Molefe", "Radebe", "Mthembu", "Sithole", "Motaung"]),
}

def h32(s):
    return int(hashlib.md5(s.encode("utf-8")).hexdigest()[:8], 16)

def age_from_dob(dob):
    if not dob:
        return None
    try:
        y, m, d = [int(x) for x in dob.split("-")]
        ref = datetime.date(2026, 8, 1)
        age = ref.year - y - ((ref.month, ref.day) < (m, d))
        if 15 <= age <= 42:
            return age
    except Exception:
        pass
    return None

def short_code(name, city):
    s = re.sub(r"\b(FC|CF|SC|AC|AFC|S\.?K\.?|F\.?C\.?|F\.?K\.?|K\.?V\.?|B\.?V\.?|S\.?A\.?D\.?|Club|de|do|da)\b", " ", name, flags=re.I)
    words = [w for w in re.split(r"[\s\-]+", s) if w and w[0].isalnum()]
    letters = "".join(w[0] for w in words).upper()
    if len(letters) >= 3:
        return letters[:3]
    base = re.sub(r"[^A-Za-zÀ-ÿ]", "", (words[0] if words else name)).upper()
    return (base + (letters if len(letters) > 0 else "FC"))[:3] if len(base) < 3 else base[:3]

def clean_club_name(name, article):
    n = name.strip()
    # prefer readable display names; strip trailing wiki disambiguation
    n = re.sub(r"\s*\((?:football club|club|sports club)\)\s*$", "", n, flags=re.I)
    return n

def build():
    random.seed(20261222)
    countries = []
    country_by_name = {}
    out_leagues = []
    player_counter = 0
    club_counter = 0
    stats = {
        "real_players": 0,
        "generated_players": 0,
        "clubs_with_real_squad": 0,
        "clubs_filled": 0,
        "dob_used": 0,
        "ages_from_dob": 0,
        "ages_estimated": 0,
        "clubs_total": 0,
        "leagues_skipped_missing_country_code": 0,
        "leagues_skipped_small": 0,
        "clubs_missing_goalkeeper": 0,
        "clubs_short_squad": 0,
        "duplicate_player_names_dropped": 0,
        "duplicate_club_names_disambiguated": 0,
    }
    used_club_names = {}
    report = {
        "generated_at": datetime.datetime.utcnow().isoformat() + "Z",
        "out_path": OUT,
        "fill_mode": FILL_MODE,
        "min_squad_size": MIN_SQUAD_SIZE,
        "max_squad_size": MAX_SQUAD_SIZE,
        "skipped_leagues": [],
        "missing_country_codes": [],
        "generated_players": [],
        "short_squads": [],
        "missing_goalkeepers": [],
        "notes": [],
    }

    for l in leagues:
        team_count = len(l.get("teams") or [])
        if team_count < 8:
            # Skip unresolved / non-playable leagues: every shipped league must
            # be a real, playable competition with at least eight clubs.
            stats["leagues_skipped_small"] += 1
            report["skipped_leagues"].append({
                "reason": "too_few_teams",
                "country": l.get("country"),
                "name": l.get("name"),
                "tier": l.get("tier"),
                "team_count": team_count,
            })
            continue
        country = l["country"]
        code = COUNTRY_CODES.get(country) or l.get("_code")
        if not code:
            # No fabrication / no crash: skip unresolved country-code leagues and report.
            msg = f"missing country code for country={country!r} league={l.get('name')!r}; skipping league"
            print("WARN:", msg, file=sys.stderr)
            stats["leagues_skipped_missing_country_code"] += 1
            report["missing_country_codes"].append({
                "country": country,
                "league": l.get("name"),
                "tier": l.get("tier"),
                "team_count": team_count,
            })
            report["skipped_leagues"].append({
                "reason": "missing_country_code",
                "country": country,
                "name": l.get("name"),
                "tier": l.get("tier"),
                "team_count": team_count,
            })
            continue
        if country not in country_by_name:
            country_by_name[country] = code
            countries.append({"code": code, "name": country})
        # Build unique league id: code_Ltier, with a suffix if the same
        # country already has a league at this tier (e.g. England has two
        # tier-6 leagues: National League North and South).
        tier_count = sum(1 for o in out_leagues if o["country_code"] == code and o["tier"] == l["tier"])
        lid = f"{code}_L{l['tier']}" if tier_count == 0 else f"{code}_L{l['tier']}_{tier_count + 1}"
        base = LEAGUE_STRENGTH.get(lid, 70)
        teams = l["teams"]
        # Performance score from this league's previous-season final table.
        pt = _prev_title(l.get("resolved_title"))
        ptab = prev_tables.get(pt, {}).get("table", []) if pt else []
        prev_by_article = {}
        for idx, row in enumerate(ptab):
            if row.get("team") and row["team"] not in prev_by_article:
                prev_by_article[row["team"]] = (int(row.get("pos") or idx + 1), len(ptab))
        perf = {}
        for t in teams:
            article = t["article"]
            if article in prev_by_article:
                pos, n = prev_by_article[article]
                p = 1.0 - float(pos - 1) / float(max(1, n - 1))
            elif len(ptab) >= 8:
                # Promoted / new to this league: lower half of the league.
                p = 0.10 + 0.28 * ((h32(article + "new") % 100) / 100.0)
            else:
                p = 0.15 + 0.60 * ((h32(article + "perf") % 100) / 100.0)
            perf[article] = p

        out_clubs = []
        for ci, t in enumerate(teams):
            club_counter += 1
            article = t["article"]
            name = clean_club_name(t["name"], article)
            cid = f"{lid}_C{ci + 1:02d}"
            # disambiguate duplicate club names deterministically
            if name in used_club_names:
                city_hint = (t.get("city") or "").strip()
                if not city_hint:
                    city_hint = re.sub(r"^(FC|AFC|AC|AS|SS|SC|SK|SV|VfL|VfB|CF|CD|CA|Club)\s+", "", name).strip() or name
                candidate = f"{name} ({city_hint})"
                if candidate in used_club_names:
                    candidate = f"{name} ({city_hint}, {country})"
                if candidate in used_club_names:
                    candidate = f"{name} ({city_hint}, {country}, {cid})"
                stats["duplicate_club_names_disambiguated"] += 1
                report.setdefault("disambiguated_club_names", []).append({
                    "club_id": cid, "league": lid, "original_name": name,
                    "disambiguated_name": candidate, "city": city_hint, "country": country,
                })
                name = candidate
            used_club_names[name] = lid
            p = perf.get(article, 0.3)
            # Wider reputation spread: title contenders at the top of their
            # league, promoted/lower-table sides clearly below.
            rep = int(round(max(30.0, min(96.0, base - 16.0 + 24.0 * (p ** 1.8)))))
            capacity = int(t.get("capacity") or 0)
            if capacity <= 0:
                capacity = 4000 + rep * rep * 3
            city = (t.get("city") or "").strip()
            if not city:
                city = re.sub(r"^(FC|AFC|AC|AS|SS|SC|SK|SV|VfL|VfB|CF|CD|CA|Club)\s+", "", name).strip() or name
            stadium = (t.get("stadium") or "").strip()
            if not stadium:
                stadium = f"{city} Arena"
            colors = COLORS.get(article)
            if not colors:
                hp = h32(name + "|" + lid)
                colors = KIT_PAIRS[hp % len(KIT_PAIRS)]
            # Squad
            rec = squads.get(article, {})
            raw_players = rec.get("players", [])
            # dedupe names within squad
            seen_names = set(); plist = []
            for rp in raw_players:
                nm = rp["name"].strip()
                if not nm:
                    continue
                if nm in seen_names:
                    stats["duplicate_player_names_dropped"] += 1
                    report.setdefault("duplicate_player_names_dropped", []).append({
                        "club_id": cid, "club": name, "league": lid, "player_name": nm,
                    })
                    continue
                seen_names.add(nm); plist.append(rp)
            # sort: GK, DF, MF, FW then number
            order_pos = {"GK": 0, "DF": 1, "MF": 2, "FW": 3}
            plist.sort(key=lambda r: (order_pos.get(r["pos"], 4), r["no"] if r["no"] else 99, r["name"]))
            # Squad fill is explicit/configurable (default: none, no fabricated data).
            club_generated = 0
            had_real_squad = bool(raw_players)
            if len(plist) < MIN_SQUAD_SIZE:
                stats["clubs_short_squad"] += 1
                report["short_squads"].append({
                    "club_id": cid, "club": name, "article": article,
                    "league": lid, "country": country, "player_count": len(plist),
                    "min_squad_size": MIN_SQUAD_SIZE, "fill_mode": FILL_MODE,
                })
                if FILL_MODE == "min_squad":
                    need = MIN_SQUAD_SIZE - len(plist)
                    pool = FILL_NAMES.get(country)
                    if pool is None:
                        # Explicit fallback only in opt-in fill mode; never default.
                        pool = FILL_NAMES["Morocco"]
                        report["notes"].append({
                            "type": "fill_name_fallback",
                            "club_id": cid, "country": country,
                            "message": "No fill-name pool for country; used Morocco pool because BUILD_FILL_MODE=min_squad.",
                        })
                    rnd = random.Random(h32(article + "academy"))
                    used = set(x["name"] for x in plist)
                    have = {k: sum(1 for x in plist if x["pos"] == k) for k in ("GK", "DF", "MF", "FW")}
                    for _ in range(need):
                        for _try in range(20):
                            fn = rnd.choice(pool[0]); ln = rnd.choice(pool[1]); nm = fn + " " + ln
                            if nm not in used: break
                        used.add(nm)
                        # choose the most needed position
                        pos = min(("GK", "DF", "MF", "FW"), key=lambda k: have[k] / {"GK": 2.2, "DF": 6.0, "MF": 6.5, "FW": 3.5}[k])
                        have[pos] += 1
                        plist.append({"no": 0, "pos": pos, "nat": {"Morocco": "MAR", "Egypt": "EGY", "South Africa": "RSA"}.get(country, ""), "name": nm, "link": None, "_gen": True})
                        club_generated += 1
                    report["generated_players"].append({
                        "club_id": cid, "club": name, "country": country,
                        "count": club_generated, "reason": "min_squad",
                    })
                else:
                    print(f"WARN: short squad kept as-is (no fabrication): {cid} {name} ({country}) has {len(plist)} players", file=sys.stderr)
            # Goalkeeper presence: report always; only fabricate in explicit fill mode.
            if not any(x["pos"] == "GK" for x in plist):
                stats["clubs_missing_goalkeeper"] += 1
                report["missing_goalkeepers"].append({
                    "club_id": cid, "club": name, "article": article,
                    "league": lid, "country": country, "player_count": len(plist),
                    "fill_mode": FILL_MODE,
                })
                if FILL_MODE == "min_squad":
                    pool = FILL_NAMES.get(country)
                    if pool is None:
                        pool = FILL_NAMES["Morocco"]
                        report["notes"].append({
                            "type": "fill_name_fallback",
                            "club_id": cid, "country": country,
                            "message": "No fill-name pool for country; used Morocco pool because BUILD_FILL_MODE=min_squad (missing_goalkeeper).",
                        })
                    rnd = random.Random(h32(article + "keeper"))
                    used = set(x["name"] for x in plist)
                    for _try in range(20):
                        nm = rnd.choice(pool[0]) + " " + rnd.choice(pool[1])
                        if nm not in used: break
                    plist.append({"no": 0, "pos": "GK", "nat": {"Morocco": "MAR", "Egypt": "EGY", "South Africa": "RSA"}.get(country, ""), "name": nm, "link": None, "_gen": True})
                    club_generated += 1
                    report["generated_players"].append({
                        "club_id": cid, "club": name, "country": country,
                        "count": 1, "reason": "missing_goalkeeper",
                    })
                else:
                    print(f"WARN: missing GK kept as-is (no fabrication): {cid} {name} ({country})", file=sys.stderr)
            # Cap oversized scraped squads (some league pages list 40-50
            # players including youth/reserves) to a playable MAX_SQUAD_SIZE.
            if len(plist) > MAX_SQUAD_SIZE:
                def _keep(r):
                    pos = r.get("pos") or "MF"
                    no = r.get("no") if isinstance(r.get("no"), int) else 99
                    return ({"GK": 0, "DF": 1, "MF": 2, "FW": 3}.get(pos, 4), no, r["name"])
                plist.sort(key=_keep)
                capped = []
                counts = {"GK": 0, "DF": 0, "MF": 0, "FW": 0}
                limits = {"GK": 4, "DF": 10, "MF": 8, "FW": 8}
                for r in plist:
                    pos = r.get("pos") or "MF"
                    if counts.get(pos, 0) < limits.get(pos, 8):
                        capped.append(r)
                        counts[pos] = counts.get(pos, 0) + 1
                    if len(capped) >= MAX_SQUAD_SIZE:
                        break
                if len(capped) < MAX_SQUAD_SIZE:
                    chosen = set(id(x) for x in capped)
                    for r in plist:
                        if id(r) not in chosen:
                            capped.append(r)
                            if len(capped) >= MAX_SQUAD_SIZE:
                                break
                # keep original order (GK, DF, MF, FW, number)
                capped.sort(key=_keep)
                plist = capped
            if raw_players:
                stats["clubs_with_real_squad"] += 1
            else:
                stats["clubs_filled"] += 1  # legacy name: clubs with no scraped squad rows
            # convert to compact tuples
            idx_by_pos = {"DF": 0, "MF": 0, "FW": 0}
            numbers_used = set()
            players_out = []
            for rp in plist:
                player_counter += 1
                coarse = rp.get("pos") or "MF"
                if coarse not in ("GK", "DF", "MF", "FW"):
                    coarse = "MF"
                if coarse == "GK":
                    pos = "GK"
                else:
                    pat = SQUAD_POS_PATTERNS[coarse]
                    pos = pat[idx_by_pos[coarse] % len(pat)]
                    idx_by_pos[coarse] += 1
                full = rp["name"].strip()
                parts = full.split()
                if len(parts) == 1:
                    first, last = parts[0], ""
                else:
                    first, last = " ".join(parts[:-1]), parts[-1]
                nat_code = rp.get("nat", "")
                nat = NAT_NAMES.get(nat_code, nat_code.title() if nat_code else country)
                age = None
                age_source = "estimated_hash"  # transparent: no real DOB available
                if rp.get("link"):
                    age = age_from_dob(dob_map.get(rp["link"]))
                    if age is not None:
                        stats["dob_used"] += 1
                        stats["ages_from_dob"] += 1
                        age_source = "wikidata_dob"
                if age is None:
                    age = 18 + (h32(full + article) % 15)
                    stats["ages_estimated"] += 1
                    age_source = "estimated_hash"
                num = rp.get("no") or 0
                if not isinstance(num, int) or num <= 0 or num in numbers_used or num > 99:
                    num = 0
                    for cand in range(2, 90):
                        if cand not in numbers_used:
                            num = cand; break
                numbers_used.add(num)
                players_out.append([first, last, nat, pos, num, int(age)])
                if rp.get("_gen"): stats["generated_players"] += 1
                else: stats["real_players"] += 1
            out_clubs.append({
                "id": cid, "name": name, "short": short_code(name, city), "city": city, "stadium": stadium,
                "capacity": capacity, "reputation": rep, "colors": colors, "players": players_out,
            })
            stats["clubs_total"] += 1
        out_leagues.append({
            "id": lid, "name": l["name"], "country": country, "country_code": code, "tier": l["tier"],
            "strength": base, "clubs": out_clubs,
        })

    # Safety guard: default mode must not emit fabricated squad rows silently.
    if FILL_MODE == "none" and stats["generated_players"] != 0:
        raise RuntimeError(
            f"FILL_MODE=none but generated_players={stats['generated_players']} (should be 0)"
        )

    data = {
        "version": 1, "season": 2026,
        "source": "English Wikipedia 2026-27 season pages and club squad sections (retrieved 2026-12-22), CC BY-SA 4.0; ages from Wikidata where available",
        "countries": countries, "leagues": out_leagues,
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))

    # Report output (no fabricated data): makes skips/fills explicit for audit.
    report["tracking"] = {
        "task": "4393",
        "scope": "tools/build_realdata.py",
        "goal": "realdata-no-fabrication-safety",
    }
    report["config"] = {
        "fill_mode": FILL_MODE,
        "min_squad_size": MIN_SQUAD_SIZE,
        "max_squad_size": MAX_SQUAD_SIZE,
        "out_path": OUT,
        "report_path": REPORT_OUT,
        "default_fill_mode": "none",
        "synthetic_squad_rows_default": False,
    }
    report["stats"] = stats
    report["data_quality"] = {
        "synthetic_squad_rows_allowed": FILL_MODE == "min_squad",
        "synthetic_squad_rows_generated": stats["generated_players"],
        "real_players_from_source": stats["real_players"],
        "ages_from_wikidata_dob": stats["ages_from_dob"],
        "ages_estimated_hash_fallback": stats["ages_estimated"],
        "dob_used_legacy_field": stats["dob_used"],
        "clubs_with_real_squad": stats["clubs_with_real_squad"],
        "clubs_without_real_squad_rows": stats["clubs_filled"],
        "clubs_short_squad": stats["clubs_short_squad"],
        "clubs_missing_goalkeeper": stats["clubs_missing_goalkeeper"],
        "note": (
            "Ages marked estimated_hash_fallback are deterministic placeholders when no Wikidata DOB was available; "
            "they are not sourced ages. Synthetic squad rows are only generated when BUILD_FILL_MODE=min_squad."
        ),
    }
    report["output"] = {
        "leagues": len(out_leagues),
        "countries": len(countries),
        "clubs": stats["clubs_total"],
        "bytes": os.path.getsize(OUT),
        "report_path": REPORT_OUT,
    }
    report["warnings"] = {
        "missing_country_code_count": len(report["missing_country_codes"]),
        "skipped_league_count": len(report["skipped_leagues"]),
        "short_squad_count": len(report["short_squads"]),
        "missing_goalkeeper_count": len(report["missing_goalkeepers"]),
        "generated_player_events": len(report["generated_players"]),
        "generated_player_total": stats["generated_players"],
        "estimated_age_count": stats["ages_estimated"],
        "duplicate_player_names_dropped": stats["duplicate_player_names_dropped"],
        "duplicate_club_names_disambiguated": stats["duplicate_club_names_disambiguated"],
    }
    os.makedirs(os.path.dirname(REPORT_OUT), exist_ok=True)
    with open(REPORT_OUT, "w", encoding="utf-8") as f:
        json.dump(report, f, ensure_ascii=False, indent=2)

    print("WROTE", OUT, os.path.getsize(OUT), "bytes")
    print("REPORT", REPORT_OUT)
    print("stats:", json.dumps(stats, ensure_ascii=False))
    print("leagues:", len(out_leagues), "countries:", len(countries))
    if report["missing_country_codes"]:
        missing = sorted({x["country"] for x in report["missing_country_codes"]})
        print("MISSING_COUNTRY_CODES:", ", ".join(missing))
    print(
        "AGES:",
        f"from_wikidata_dob={stats['ages_from_dob']}",
        f"estimated_hash_fallback={stats['ages_estimated']}",
    )
    if FILL_MODE == "none":
        print("fill_mode=none (no synthetic squad rows generated)")
    else:
        print(f"fill_mode={FILL_MODE} (synthetic squad rows may have been generated; see report)")

if __name__ == "__main__":
    build()
