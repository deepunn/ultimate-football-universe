import json

# Read existing extended list
with open('tools/leagues_extended.json', 'r', encoding='utf-8') as f:
    ext = json.load(f)

# Additional leagues - more second/third divisions
new_entries = [
    # Europe - third divisions
    {"country": "England", "tier": 6, "name": "National League North", "wiki_title": "National League North", "qid": ""},
    {"country": "England", "tier": 6, "name": "National League South", "wiki_title": "National League South", "qid": ""},
    {"country": "Germany", "tier": 4, "name": "Regionalliga", "wiki_title": "Regionalliga", "qid": ""},
    {"country": "Spain", "tier": 3, "name": "Primera Federación", "wiki_title": "Primera Federación", "qid": ""},
    {"country": "Spain", "tier": 4, "name": "Segunda Federación", "wiki_title": "Segunda Federación", "qid": ""},
    {"country": "Italy", "tier": 3, "name": "Serie C", "wiki_title": "Serie C", "qid": ""},
    {"country": "Italy", "tier": 4, "name": "Serie D", "wiki_title": "Serie D", "qid": ""},
    {"country": "France", "tier": 3, "name": "Championnat National", "wiki_title": "Championnat National", "qid": ""},
    {"country": "France", "tier": 4, "name": "National 2", "wiki_title": "National 2", "qid": ""},
    {"country": "Portugal", "tier": 3, "name": "Liga 3", "wiki_title": "Liga 3", "qid": ""},
    {"country": "Netherlands", "tier": 3, "name": "Tweede Divisie", "wiki_title": "Tweede Divisie", "qid": ""},
    {"country": "Scotland", "tier": 3, "name": "Scottish League One", "wiki_title": "Scottish League One", "qid": ""},
    {"country": "Scotland", "tier": 4, "name": "Scottish League Two", "wiki_title": "Scottish League Two", "qid": ""},
    {"country": "Türkiye", "tier": 3, "name": "TFF Second League", "wiki_title": "TFF 2. Lig", "qid": ""},
    # South America
    {"country": "Brazil", "tier": 2, "name": "Campeonato Brasileiro Série C", "wiki_title": "Campeonato Brasileiro Série C", "qid": ""},
    {"country": "Argentina", "tier": 3, "name": "Primera B Metropolitana", "wiki_title": "Primera B Metropolitana", "qid": ""},
    # Africa
    {"country": "Egypt", "tier": 3, "name": "Egyptian Third Division", "wiki_title": "Egyptian Third Division", "qid": ""},
    {"country": "Morocco", "tier": 3, "name": "Amateur National", "wiki_title": "Amateur National", "qid": ""},
    {"country": "Nigeria", "tier": 3, "name": "Nigeria Nationwide League", "wiki_title": "Nigeria Nationwide League", "qid": ""},
    # Asia
    {"country": "Japan", "tier": 3, "name": "J3 League", "wiki_title": "J3 League", "qid": ""},
    {"country": "South Korea", "tier": 3, "name": "K3 League", "wiki_title": "K3 League", "qid": ""},
    {"country": "China", "tier": 3, "name": "China League Two", "wiki_title": "China League Two", "qid": ""},
    {"country": "India", "tier": 3, "name": "I-League 2", "wiki_title": "I-League 2", "qid": ""},
    {"country": "Iran", "tier": 2, "name": "Azadegan League", "wiki_title": "Azadegan League", "qid": ""},
    {"country": "Saudi Arabia", "tier": 2, "name": "Saudi First Division League", "wiki_title": "Saudi First Division League", "qid": ""},
    {"country": "United Arab Emirates", "tier": 2, "name": "UAE Division 1", "wiki_title": "UAE Division 1", "qid": ""},
    # North America
    {"country": "Mexico", "tier": 3, "name": "Liga Premier", "wiki_title": "Liga Premier", "qid": ""},
    {"country": "United States", "tier": 3, "name": "USL League One", "wiki_title": "USL League One", "qid": ""},
    {"country": "Costa Rica", "tier": 2, "name": "Liga de Ascenso", "wiki_title": "Liga de Ascenso", "qid": ""},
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
