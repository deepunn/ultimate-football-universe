import json

# Read existing extended list
with open('tools/leagues_extended.json', 'r', encoding='utf-8') as f:
    ext = json.load(f)

# Additional leagues - more divisions
new_entries = [
    # Europe - more divisions
    {"country": "Germany", "tier": 5, "name": "Oberliga", "wiki_title": "Oberliga", "qid": ""},
    {"country": "Spain", "tier": 5, "name": "Tercera Federación", "wiki_title": "Tercera Federación", "qid": ""},
    {"country": "Italy", "tier": 5, "name": "Eccellenza", "wiki_title": "Eccellenza", "qid": ""},
    {"country": "France", "tier": 5, "name": "National 3", "wiki_title": "National 3", "qid": ""},
    {"country": "Portugal", "tier": 4, "name": "Campeonato de Portugal", "wiki_title": "Campeonato de Portugal", "qid": ""},
    {"country": "Netherlands", "tier": 4, "name": "Derde Divisie", "wiki_title": "Derde Divisie", "qid": ""},
    {"country": "Belgium", "tier": 3, "name": "Belgian Division 2", "wiki_title": "Belgian Division 2", "qid": ""},
    {"country": "Scotland", "tier": 5, "name": "Highland Football League", "wiki_title": "Highland Football League", "qid": ""},
    {"country": "Scotland", "tier": 5, "name": "Lowland Football League", "wiki_title": "Lowland Football League", "qid": ""},
    {"country": "Denmark", "tier": 3, "name": "Danish 2nd Division", "wiki_title": "Danish 2nd Division", "qid": ""},
    {"country": "Sweden", "tier": 3, "name": "Ettan", "wiki_title": "Ettan", "qid": ""},
    {"country": "Norway", "tier": 3, "name": "Norwegian Second Division", "wiki_title": "Norwegian Second Division", "qid": ""},
    {"country": "Finland", "tier": 3, "name": "Kakkonen", "wiki_title": "Kakkonen", "qid": ""},
    {"country": "Poland", "tier": 3, "name": "II liga", "wiki_title": "II liga", "qid": ""},
    {"country": "Czech Republic", "tier": 3, "name": "Czech National Football League", "wiki_title": "Czech National Football League", "qid": ""},
    {"country": "Romania", "tier": 3, "name": "Liga III", "wiki_title": "Liga III", "qid": ""},
    {"country": "Serbia", "tier": 3, "name": "Serbian League", "wiki_title": "Serbian League", "qid": ""},
    {"country": "Croatia", "tier": 3, "name": "Croatian Third Football League", "wiki_title": "Croatian Third Football League", "qid": ""},
    # South America
    {"country": "Brazil", "tier": 5, "name": "Campeonato Brasileiro Série D", "wiki_title": "Campeonato Brasileiro Série D", "qid": ""},
    {"country": "Argentina", "tier": 4, "name": "Primera C", "wiki_title": "Primera C", "qid": ""},
    # Africa
    {"country": "South Africa", "tier": 3, "name": "SAFA Second Division", "wiki_title": "SAFA Second Division", "qid": ""},
    {"country": "Cameroon", "tier": 3, "name": "Regional League", "wiki_title": "Regional League", "qid": ""},
    # Asia
    {"country": "Iran", "tier": 3, "name": "Iran Football's 2nd Division", "wiki_title": "Iran Football's 2nd Division", "qid": ""},
    {"country": "Saudi Arabia", "tier": 3, "name": "Saudi Second Division League", "wiki_title": "Saudi Second Division League", "qid": ""},
    {"country": "Thailand", "tier": 2, "name": "Thai League 2", "wiki_title": "Thai League 2", "qid": ""},
    {"country": "Vietnam", "tier": 2, "name": "V.League 2", "wiki_title": "V.League 2", "qid": ""},
    {"country": "Indonesia", "tier": 2, "name": "Liga 2", "wiki_title": "Liga 2", "qid": ""},
    # North America
    {"country": "United States", "tier": 4, "name": "USL League Two", "wiki_title": "USL League Two", "qid": ""},
    {"country": "Mexico", "tier": 4, "name": "Con Liga", "wiki_title": "Con Liga", "qid": ""},
    {"country": "Canada", "tier": 3, "name": "League1 Ontario", "wiki_title": "League1 Ontario", "qid": ""},
    # Oceania
    {"country": "New Zealand", "tier": 2, "name": "Southern League", "wiki_title": "Southern League", "qid": ""},
    {"country": "New Zealand", "tier": 2, "name": "Central League", "wiki_title": "Central League", "qid": ""},
    {"country": "New Zealand", "tier": 2, "name": "Northern League", "wiki_title": "Northern League", "qid": ""},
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
