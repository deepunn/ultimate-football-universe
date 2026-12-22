import json, urllib.parse, urllib.request, sys, time

UA = "UFU-GameBuilder/1.0 (offline football game data build)"

def api(params):
    params = dict(params); params["format"] = "json"
    req = urllib.request.Request("https://en.wikipedia.org/w/api.php?" + urllib.parse.urlencode(params), headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)

def sparql(q):
    req = urllib.request.Request("https://query.wikidata.org/sparql?" + urllib.parse.urlencode({"query": q, "format": "json"}), headers={"User-Agent": UA, "Accept": "application/sparql-results+json"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.load(r)

LEAGUES = [
 ("Türkiye", 1, "Süper Lig", "Süper Lig"),
 ("Türkiye", 2, "TFF First League", "TFF First League"),
 ("England", 1, "Premier League", "Premier League"),
 ("England", 2, "EFL Championship", "EFL Championship"),
 ("England", 3, "EFL League One", "EFL League One"),
 ("England", 4, "EFL League Two", "EFL League Two"),
 ("Spain", 1, "La Liga", "La Liga"),
 ("Spain", 2, "Segunda División", "Segunda División"),
 ("Germany", 1, "Bundesliga", "Bundesliga"),
 ("Germany", 2, "2. Bundesliga", "2. Bundesliga"),
 ("Germany", 3, "3. Liga", "3. Liga"),
 ("Italy", 1, "Serie A", "Serie A"),
 ("Italy", 2, "Serie B", "Serie B"),
 ("France", 1, "Ligue 1", "Ligue 1"),
 ("France", 2, "Ligue 2", "Ligue 2"),
 ("Netherlands", 1, "Eredivisie", "Eredivisie"),
 ("Netherlands", 2, "Eerste Divisie", "Eerste Divisie"),
 ("Portugal", 1, "Primeira Liga", "Primeira Liga"),
 ("Portugal", 2, "Liga Portugal 2", "Liga Portugal 2"),
 ("Belgium", 1, "Belgian Pro League", "Belgian Pro League"),
 ("Belgium", 2, "Challenger Pro League", "Challenger Pro League"),
 ("Scotland", 1, "Scottish Premiership", "Scottish Premiership"),
 ("Scotland", 2, "Scottish Championship", "Scottish Championship"),
 ("Austria", 1, "Austrian Football Bundesliga", "Austrian Football Bundesliga"),
 ("Switzerland", 1, "Swiss Super League", "Swiss Super League"),
 ("Greece", 1, "Super League Greece", "Super League Greece"),
 ("Russia", 1, "Russian Premier League", "Russian Premier League"),
 ("Ukraine", 1, "Ukrainian Premier League", "Ukrainian Premier League"),
 ("Poland", 1, "Ekstraklasa", "Ekstraklasa"),
 ("Czech Republic", 1, "Czech First League", "Czech First League"),
 ("Denmark", 1, "Danish Superliga", "Danish Superliga"),
 ("Sweden", 1, "Allsvenskan", "Allsvenskan"),
 ("Norway", 1, "Eliteserien", "Eliteserien"),
 ("Croatia", 1, "Croatian Football League", "Croatian Football League"),
 ("Serbia", 1, "Serbian SuperLiga", "Serbian SuperLiga"),
 ("Romania", 1, "Liga I", "Liga I"),
 ("Hungary", 1, "Nemzeti Bajnokság I", "Nemzeti Bajnokság I"),
 ("Bulgaria", 1, "First Professional Football League (Bulgaria)", "First Professional Football League"),
 ("Brazil", 1, "Campeonato Brasileiro Série A", "Campeonato Brasileiro Série A"),
 ("Brazil", 2, "Campeonato Brasileiro Série B", "Campeonato Brasileiro Série B"),
 ("Argentina", 1, "Argentine Primera División", "Argentine Primera División"),
 ("USA", 1, "Major League Soccer", "Major League Soccer"),
 ("Mexico", 1, "Liga MX", "Liga MX"),
 ("Saudi Arabia", 1, "Saudi Pro League", "Saudi Pro League"),
 ("Japan", 1, "J1 League", "J1 League"),
 ("South Korea", 1, "K League 1", "K League 1"),
 ("Australia", 1, "A-League Men", "A-League Men"),
 ("Morocco", 1, "Botola", "Botola"),
 ("Egypt", 1, "Egyptian Premier League", "Egyptian Premier League"),
 ("South Africa", 1, "South African Premiership", "South African Premiership"),
 ("Qatar", 1, "Qatar Stars League", "Qatar Stars League"),
 ("United Arab Emirates", 1, "UAE Pro League", "UAE Pro League"),
 ("Israel", 1, "Israeli Premier League", "Israeli Premier League"),
]

titles = [l[3] for l in LEAGUES]
qids = {}
for i in range(0, len(titles), 20):
    chunk = titles[i:i+20]
    d = api({"action": "query", "prop": "pageprops", "ppprop": "wikibase_item", "redirects": "1", "titles": "|".join(chunk)})
    norm = {n["from"]: n["to"] for n in d["query"].get("normalized", [])}
    redir = {r["from"]: r["to"] for r in d["query"].get("redirects", [])}
    pages = {p["title"]: p for p in d["query"]["pages"].values()}
    for t in chunk:
        tt = redir.get(norm.get(t, t), norm.get(t, t))
        p = pages.get(tt)
        if p and "missing" not in p:
            qids[t] = (p["title"], p.get("pageprops", {}).get("wikibase_item"))
        else:
            qids[t] = (None, None)
out = []
for country, tier, name, title in LEAGUES:
    rt, qid = qids[title]
    out.append({"country": country, "tier": tier, "name": name, "wiki_title": rt, "qid": qid})
    print(f"{country:18s} T{tier} {name:38s} -> {rt} [{qid}]")
json.dump(out, open("/tmp/realdata/leagues.json", "w"), ensure_ascii=False, indent=1)

# Count clubs per league
qids_set = " ".join("wd:" + l["qid"] for l in out if l["qid"])
q = f"""
SELECT ?league ?club WHERE {{
  VALUES ?league {{ {qids_set} }}
  ?club wdt:P118 ?league .
  ?club wdt:P31/wdt:P279* wd:Q476028 .
  ?club wdt:P31 ?type .
  FILTER(?type IN (wd:Q476028, wd:Q245553, wd:Q1531186, wd:Q2914474, wd:Q2914476, wd:Q245553))
}}
"""
# simpler: all clubs linked to league (filter later)
q = f"""
SELECT ?league (COUNT(DISTINCT ?club) AS ?cnt) WHERE {{
  VALUES ?league {{ {qids_set} }}
  ?club wdt:P118 ?league .
  ?club wdt:P31/wdt:P279* wd:Q476028 .
}} GROUP BY ?league
"""
d = sparql(q)
counts = {b["league"]["value"].rsplit("/",1)[-1]: int(b["cnt"]["value"]) for b in d["results"]["bindings"]}
total = 0
for l in out:
    c = counts.get(l["qid"], 0)
    l["club_count"] = c
    total += c
    print(f"{l['country']:18s} T{l['tier']} {l['name']:38s} clubs={c}")
print("TOTAL clubs:", total)
json.dump(out, open("/tmp/realdata/leagues.json", "w"), ensure_ascii=False, indent=1)
