import json

# Read existing extended list
with open('tools/leagues_extended.json', 'r', encoding='utf-8') as f:
    ext = json.load(f)

# New entries to add (country, tier, name, wiki_title, qid)
new_entries = [
    # CAF - West Africa
    {"country": "Cape Verde", "tier": 1, "name": "Campeonato Cabo-Verdiano de Futebol", "wiki_title": "Campeonato Caboverdiano de Futebol", "qid": ""},
    {"country": "Benin", "tier": 1, "name": "Benin Premier League", "wiki_title": "Benin Premier League", "qid": ""},
    {"country": "Guinea-Bissau", "tier": 1, "name": "Campeonato Nacional da Guiné-Bissau", "wiki_title": "Campeonato Nacional da Guiné-Bissau", "qid": ""},
    {"country": "Liberia", "tier": 1, "name": "Liberian First Division", "wiki_title": "Liberian First Division", "qid": ""},
    {"country": "Sierra Leone", "tier": 1, "name": "Sierra Leone National Premier League", "wiki_title": "Sierra Leone National Premier League", "qid": ""},
    {"country": "Togo", "tier": 1, "name": "Togolese Championnat National", "wiki_title": "Togolese Championnat National", "qid": ""},
    {"country": "Gambia", "tier": 1, "name": "GFA League First Division", "wiki_title": "GFA League First Division", "qid": ""},
    {"country": "Congo", "tier": 1, "name": "Congo Premier League", "wiki_title": "Congo Premier League", "qid": ""},
    {"country": "Niger", "tier": 1, "name": "Niger Premier League", "wiki_title": "Niger Premier League", "qid": ""},
    {"country": "Mauritania", "tier": 1, "name": "Mauritanian Premier League", "wiki_title": "Mauritanian Premier League", "qid": ""},
    {"country": "Chad", "tier": 1, "name": "Chad Premier League", "wiki_title": "Chad Premier League", "qid": ""},
    {"country": "Lesotho", "tier": 1, "name": "Lesotho Premier League", "wiki_title": "Lesotho Premier League", "qid": ""},
    {"country": "Eswatini", "tier": 1, "name": "Eswatini Premier League", "wiki_title": "Eswatini Premier League", "qid": ""},
    {"country": "Comoros", "tier": 1, "name": "Comoros Premier League", "wiki_title": "Comoros Premier League", "qid": ""},
    # AFC - Asia
    {"country": "Afghanistan", "tier": 1, "name": "Afghanistan Champions League", "wiki_title": "Afghanistan Champions League", "qid": ""},
    {"country": "Bhutan", "tier": 1, "name": "Bhutan A-Division", "wiki_title": "Bhutan A-Division", "qid": ""},
    {"country": "Brunei", "tier": 1, "name": "Brunei Super League", "wiki_title": "Brunei Super League", "qid": ""},
    {"country": "Macau", "tier": 1, "name": "Liga de Elite", "wiki_title": "Liga de Elite", "qid": ""},
    {"country": "Mongolia", "tier": 1, "name": "Mongolian Premier League", "wiki_title": "Mongolian Premier League", "qid": ""},
    # UEFA - Europe
    {"country": "Liechtenstein", "tier": 1, "name": "Liechtenstein Cup", "wiki_title": "Liechtenstein Cup", "qid": ""},
    {"country": "San Marino", "tier": 1, "name": "Campionato Sammarinese di Calcio", "wiki_title": "Campionato Sammarinese di Calcio", "qid": ""},
    # CONCACAF - North/Central America
    {"country": "French Guiana", "tier": 1, "name": "French Guiana Honor Division", "wiki_title": "French Guiana Honor Division", "qid": ""},
    {"country": "Martinique", "tier": 1, "name": "Martinique Championnat National", "wiki_title": "Martinique Championnat National", "qid": ""},
    {"country": "Guadeloupe", "tier": 1, "name": "Guadeloupe Division of Honor", "wiki_title": "Guadeloupe Division of Honor", "qid": ""},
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
