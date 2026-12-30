import json

# Read existing extended list
with open('tools/leagues_extended.json', 'r', encoding='utf-8') as f:
    ext = json.load(f)

# Additional leagues to reach target
new_entries = [
    # Europe
    {"country": "Austria", "tier": 3, "name": "Regionalliga", "wiki_title": "Regionalliga", "qid": ""},
    {"country": "Switzerland", "tier": 3, "name": "Promotion League", "wiki_title": "Promotion League", "qid": ""},
    {"country": "Denmark", "tier": 4, "name": "Danish Series", "wiki_title": "Danish Series", "qid": ""},
    {"country": "Sweden", "tier": 4, "name": "Division 2", "wiki_title": "Division 2", "qid": ""},
    {"country": "Norway", "tier": 4, "name": "Norwegian Third Division", "wiki_title": "Norwegian Third Division", "qid": ""},
    {"country": "Finland", "tier": 4, "name": "Kolmonen", "wiki_title": "Kolmonen", "qid": ""},
    {"country": "Poland", "tier": 4, "name": "III liga", "wiki_title": "III liga", "qid": ""},
    {"country": "Romania", "tier": 4, "name": "Liga IV", "wiki_title": "Liga IV", "qid": ""},
    {"country": "Serbia", "tier": 4, "name": "Serbian League Belgrade", "wiki_title": "Serbian League Belgrade", "qid": ""},
    {"country": "Croatia", "tier": 4, "name": "Croatian Fourth Football League", "wiki_title": "Croatian Fourth Football League", "qid": ""},
    # South America
    {"country": "Brazil", "tier": 3, "name": "Campeonato Brasileiro Série B", "wiki_title": "Campeonato Brasileiro Série B", "qid": ""},
    {"country": "Argentina", "tier": 3, "name": "Torneo Federal A", "wiki_title": "Torneo Federal A", "qid": ""},
    # Africa
    {"country": "Egypt", "tier": 2, "name": "Egyptian Second Division A", "wiki_title": "Egyptian Second Division", "qid": ""},
    {"country": "Morocco", "tier": 2, "name": "Botola Pro 2", "wiki_title": "Botola 2", "qid": ""},
    {"country": "Nigeria", "tier": 3, "name": "Nigeria National League", "wiki_title": "Nigeria National League", "qid": ""},
    # Asia
    {"country": "Thailand", "tier": 3, "name": "Thai League 3", "wiki_title": "Thai League 3", "qid": ""},
    {"country": "Vietnam", "tier": 3, "name": "V.League 3", "wiki_title": "V.League 3", "qid": ""},
    {"country": "Indonesia", "tier": 3, "name": "Liga 3", "wiki_title": "Liga 3", "qid": ""},
    {"country": "Saudi Arabia", "tier": 3, "name": "Saudi Third Division League", "wiki_title": "Saudi Third Division League", "qid": ""},
    # Oceania
    {"country": "Australia", "tier": 2, "name": "A-League Men", "wiki_title": "A-League Men", "qid": ""},
]

# Add entries that don't already exist (check country+name+tier)
existing = {(e.get("country"), e.get("name"), e.get("tier")) for e in ext}
added = 0
for entry in new_entries:
    key = (entry["country"], entry["name"], entry["tier"])
    if key not in existing:
        ext.append(entry)
        added += 1

# Write back
with open('tools/leagues_extended.json', 'w', encoding='utf-8') as f:
    json.dump(ext, f, indent=1, ensure_ascii=False)

print(f"Added {added} new entries. Total: {len(ext)} leagues, {len(set(e.get('country','') for e in ext))} countries")
