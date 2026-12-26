"""Resolve each league to a season page and parse its participating clubs."""
import json, re, sys, time
sys.path.insert(0, ".")
from realdata_lib import *

leagues = json.load(open("/tmp/realdata/leagues.json"))

def candidates(l):
    wt = l["wiki_title"]; nm = l["name"]
    names = []
    for x in (wt, nm):
        if x not in names:
            names.append(x)
    cands = []
    for n in names:
        cands += [f"2026–27 {n}", f"2026–27 {n} season", f"2026 {n}", f"2026 {n} season",
                  f"2026-27 {n}", f"2026-27 {n} season",
                  f"2025–26 {n}", f"2025–26 {n} season", f"2025 {n}", f"2025 {n} season",
                  f"2024–25 {n}", f"2024–25 {n} season", f"2024 {n}", f"2024 {n} season"]
    # common exceptions
    extra = {
        "Major League Soccer": ["2026 Major League Soccer season", "2025 Major League Soccer season"],
        "AFA Liga Profesional de Fútbol": ["2026 Argentine Primera División", "2025 Argentine Primera División"],
        "Argentine Primera División": ["2026 Argentine Primera División", "2025 Argentine Primera División"],
        "Campeonato Brasileiro Série A": ["2026 Campeonato Brasileiro Série A", "2025 Campeonato Brasileiro Série A"],
        "Campeonato Brasileiro Série B": ["2026 Campeonato Brasileiro Série B", "2025 Campeonato Brasileiro Série B"],
        "Liga MX": ["2026–27 Liga MX", "2025–26 Liga MX"],
        "Allsvenskan": ["2026 Allsvenskan", "2025 Allsvenskan"],
        "Eliteserien": ["2026 Eliteserien", "2025 Eliteserien"],
        "K League 1": ["2026 K League 1", "2025 K League 1"],
        "Botola Pro": ["2026–27 Botola", "2025–26 Botola"],
        "Botola": ["2026–27 Botola", "2025–26 Botola"],
        "Liga I": ["2026–27 Liga I", "2025–26 Liga I"],
        "Super League Greece": ["2026–27 Super League Greece", "2025–26 Super League Greece"],
    }
    for k, v in extra.items():
        if k in (wt, nm):
            cands = v + cands
    return cands

# Existence check in batches
all_cands = []
for l in leagues:
    l["_cands"] = candidates(l)
    all_cands += l["_cands"]
exists = {}
for i in range(0, len(all_cands), 40):
    chunk = all_cands[i:i+40]
    d = wiki_api({"action": "query", "titles": "|".join(chunk), "redirects": "1"})
    norm = {n["from"]: n["to"] for n in d["query"].get("normalized", [])}
    redir = {r["from"]: r["to"] for r in d["query"].get("redirects", [])}
    pages = {p["title"]: p for p in d["query"]["pages"].values()}
    for t in chunk:
        tt = norm.get(t, t); tt = redir.get(tt, tt)
        p = pages.get(tt)
        exists[t] = (p is not None and "missing" not in p)

resolved = []
for l in leagues:
    pick = None
    for c in l["_cands"]:
        if exists.get(c):
            pick = c
            break
    l["season_title"] = pick
    resolved.append(l)
    print(f"{l['country']:18s} T{l['tier']} {l['name'][:34]:34s} -> {pick}")

# fetch picked pages
picked = [l["season_title"] for l in resolved if l["season_title"]]
wt = wikitext_batch(picked)
out = []
for l in resolved:
    st = l["season_title"]
    teams = []
    if st and wt.get(st):
        txt = wt[st]["text"]
        teams = parse_stadium_table(txt)
        h = parse_horizontal_venues(txt)
        if len(teams) < 8 and len(h) >= 8:
            teams = h
        if len(teams) < 8:
            anyt = parse_teams_from_any_table(txt)
            if len(anyt) >= 8:
                teams = anyt
        if len(teams) < 8:
            loose = parse_loose_team_tables(txt)
            if len(loose) >= 8:
                teams = loose
        if len(teams) < 8:
            st_names = parse_sports_table_names(txt)
            if len(st_names) >= 8:
                teams = st_names
        if len(teams) < 8:
            # location map labels fallback (merge details from horizontal table if available)
            h_by_article = {x["article"]: x for x in h}
            h_by_name = {x["name"]: x for x in h}
            labs = []
            seen = set()
            for m in re.finditer(r"label\s*=\s*([^\n|}]+)", txt):
                t, d = first_wikilink(m.group(1))
                if t and t not in seen and "File:" not in t:
                    t = t.strip()
                    seen.add(t)
                    base = {"article": t, "name": (d or t).strip(), "city": "", "stadium": "", "capacity": 0}
                    if t in h_by_article:
                        base.update(h_by_article[t])
                    elif (d or t) in h_by_name:
                        base.update(h_by_name[d or t])
                    labs.append(base)
            if len(labs) >= 8:
                teams = labs
        # final dedupe by article
        seen_a = set(); dedup = []
        for x in teams:
            if x["article"] in seen_a:
                continue
            seen_a.add(x["article"]); dedup.append(x)
        teams = dedup
    l2 = {k: v for k, v in l.items() if not k.startswith("_")}
    l2["teams"] = teams
    l2["resolved_title"] = wt[st]["title"] if st and wt.get(st) else None
    out.append(l2)
    print(f"  {l['country']:18s} T{l['tier']} {l['name'][:30]:30s} teams={len(teams)} {[x['name'] for x in teams[:5]]}")
json.dump(out, open("/tmp/realdata/leagues_resolved.json", "w"), ensure_ascii=False, indent=1)
print("TOTAL teams:", sum(len(x["teams"]) for x in out), "leagues with >=8 teams:", sum(1 for x in out if len(x["teams"]) >= 8))
