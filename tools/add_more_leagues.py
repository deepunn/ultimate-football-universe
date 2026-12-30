import json

# Read existing extended list
with open('tools/leagues_extended.json', 'r', encoding='utf-8') as f:
    ext = json.load(f)

# Additional tiers for major football nations that currently only have tier 1
new_entries = [
    # Europe - second divisions
    {"country": "Türkiye", "tier": 2, "name": "TFF First League", "wiki_title": "TFF 1. Lig", "qid": ""},
    {"country": "Greece", "tier": 2, "name": "Super League Greece 2", "wiki_title": "Super League Greece 2", "qid": ""},
    {"country": "Portugal", "tier": 2, "name": "Liga Portugal 2", "wiki_title": "Liga Portugal 2", "qid": ""},
    {"country": "Netherlands", "tier": 2, "name": "Eerste Divisie", "wiki_title": "Eerste Divisie", "qid": ""},
    {"country": "Belgium", "tier": 2, "name": "Challenger Pro League", "wiki_title": "Challenger Pro League", "qid": ""},
    {"country": "Scotland", "tier": 2, "name": "Scottish Championship", "wiki_title": "Scottish Championship", "qid": ""},
    {"country": "Switzerland", "tier": 2, "name": "Challenge League", "wiki_title": "Challenge League", "qid": ""},
    {"country": "Austria", "tier": 2, "name": "2. Liga", "wiki_title": "2. Liga", "qid": ""},
    {"country": "Denmark", "tier": 2, "name": "Danish 1st Division", "wiki_title": "Danish 1st Division", "qid": ""},
    {"country": "Sweden", "tier": 2, "name": "Superettan", "wiki_title": "Superettan", "qid": ""},
    {"country": "Norway", "tier": 2, "name": "OBOS-ligaen", "wiki_title": "OBOS-ligaen", "qid": ""},
    {"country": "Finland", "tier": 2, "name": "Ykkösliiga", "wiki_title": "Ykkösliiga", "qid": ""},
    {"country": "Poland", "tier": 2, "name": "I liga", "wiki_title": "I liga", "qid": ""},
    {"country": "Czech Republic", "tier": 2, "name": "Czech National Football League", "wiki_title": "Czech National Football League", "qid": ""},
    {"country": "Romania", "tier": 2, "name": "Liga II", "wiki_title": "Liga II", "qid": ""},
    {"country": "Serbia", "tier": 2, "name": "Prva Liga", "wiki_title": "Prva Liga", "qid": ""},
    {"country": "Croatia", "tier": 2, "name": "Prva NL", "wiki_title": "Prva NL", "qid": ""},
    {"country": "Ukraine", "tier": 2, "name": "Ukrainian First League", "wiki_title": "Ukrainian First League", "qid": ""},
    {"country": "Russia", "tier": 2, "name": "Russian Football National League", "wiki_title": "Russian Football National League", "qid": ""},
    # South America - second divisions
    {"country": "Brazil", "tier": 4, "name": "Campeonato Brasileiro Série D", "wiki_title": "Campeonato Brasileiro Série D", "qid": ""},
    {"country": "Argentina", "tier": 2, "name": "Primera Nacional", "wiki_title": "Primera Nacional", "qid": ""},
    # Africa - second divisions for major nations
    {"country": "Egypt", "tier": 2, "name": "Egyptian Second Division", "wiki_title": "Egyptian Second Division", "qid": ""},
    {"country": "Morocco", "tier": 2, "name": "Botola 2", "wiki_title": "Botola 2", "qid": ""},
    {"country": "Tunisia", "tier": 2, "name": "Tunisian Ligue Professionnelle 2", "wiki_title": "Tunisian Ligue Professionnelle 2", "qid": ""},
    {"country": "Nigeria", "tier": 2, "name": "Nigeria National League", "wiki_title": "Nigeria National League", "qid": ""},
    {"country": "South Africa", "tier": 2, "name": "Motsepe Foundation Championship", "wiki_title": "Motsepe Foundation Championship", "qid": ""},
    {"country": "Cameroon", "tier": 2, "name": "Elite Two", "wiki_title": "Elite Two", "qid": ""},
    {"country": "Ghana", "tier": 2, "name": "Division One League", "wiki_title": "Division One League", "qid": ""},
    {"country": "Senegal", "tier": 2, "name": "Senegal Ligue 2", "wiki_title": "Senegal Ligue 2", "qid": ""},
    {"country": "Ivory Coast", "tier": 2, "name": "Ligue 2 (Ivory Coast)", "wiki_title": "Ligue 2 (Ivory Coast)", "qid": ""},
    # Asia - second divisions
    {"country": "Japan", "tier": 2, "name": "J2 League", "wiki_title": "J2 League", "qid": ""},
    {"country": "South Korea", "tier": 2, "name": "K League 2", "wiki_title": "K League 2", "qid": ""},
    {"country": "China", "tier": 2, "name": "China League One", "wiki_title": "China League One", "qid": ""},
    {"country": "India", "tier": 2, "name": "I-League", "wiki_title": "I-League", "qid": ""},
    {"country": "Australia", "tier": 2, "name": "National Premier Leagues", "wiki_title": "National Premier Leagues", "qid": ""},
    # North America - second divisions
    {"country": "Mexico", "tier": 2, "name": "Liga de Expansión MX", "wiki_title": "Liga de Expansión MX", "qid": ""},
    {"country": "United States", "tier": 2, "name": "USL Championship", "wiki_title": "USL Championship", "qid": ""},
    {"country": "Canada", "tier": 2, "name": "Canadian Premier League", "wiki_title": "Canadian Premier League", "qid": ""},
]

# Add entries that don't already exist
existing = {(e.get("country"), e.get("name")) for e in ext}
added = 0
for entry in new_entries:
    key = (entry["country"], entry["name"])
    if key not in existing:
        ext.append(entry)
        added += 1

# Write back
with open('tools/leagues_extended.json', 'w', encoding='utf-8') as f:
    json.dump(ext, f, indent=1, ensure_ascii=False)

print(f"Added {added} new entries. Total: {len(ext)} leagues, {len(set(e.get('country','') for e in ext))} countries")
