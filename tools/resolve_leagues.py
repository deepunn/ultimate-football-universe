"""Resolve each league to a season page and parse its participating clubs."""
import json, os, re, sys, time
# Support running from repo root or from tools/ directory.
sys.path.insert(0, ".")
sys.path.insert(0, os.path.dirname(__file__) or ".")
from realdata_lib import *

leagues = json.load(open("/tmp/realdata/leagues.json"))

# Real Wikipedia title variants observed for leagues whose season pages use a
# different naming convention than the league page/title in leagues.json.
# Only verified/real title forms are listed (no fabricated names).
ALIASES = {
    # Austria: season pages are "YYYY–YY Austrian Football Second League"
    "2. Liga (Austria)": ["Austrian Football Second League"],
    # England: season pages are "YYYY–YY National League" (not "...(English football)")
    "National League (English football)": ["National League", "National League (division)"],
    # Kuwait: season pages use "Kuwaiti Premier League"
    "Kuwait Premier League": ["Kuwaiti Premier League"],
    # Mozambique: league is commonly titled Moçambola; older season pages exist (e.g. 2023)
    "Moçambola": ["Moçambola"],
    # Gabon: keep the known league title; season pages are inconsistent/missing on Wikipedia
    "Gabon Championnat National D1": ["Gabon Championnat National D1"],
    # Burkina Faso: Wikipedia league page is "Ligue 1 (Burkina Faso)"
    "Burkinabé Premier League": ["Ligue 1 (Burkina Faso)", "Burkinabé Premier League"],
    # Guinea: Wikipedia also uses "Ligue 1 (Guinea)"
    "Guinée Championnat National": ["Ligue 1 (Guinea)", "Guinée Championnat National"],
    # Sudan: no recent season page title confirmed; plain league page is used as fallback
    "Sudan Premier League": ["Sudan Premier League"],
    # Honduras: season pages are "YYYY–YY Honduran Liga Nacional"
    "Liga Nacional de Fútbol Profesional de Honduras": ["Honduran Liga Nacional", "Liga Nacional de Fútbol de Honduras"],
    # Guatemala: season pages use "Liga Guate" / "Liga Nacional de Guatemala" (redirect to Liga Bantrab)
    "Liga Nacional de Fútbol de Guatemala": ["Liga Guate", "Liga Nacional de Guatemala", "Liga Nacional de Fútbol de Guatemala", "Liga Bantrab"],
    # Panama: league page redirects to Liga LPF
    "Liga Panameña de Fútbol": ["Liga LPF", "Liga Panameña de Fútbol"],
    # Trinidad and Tobago
    "TT Premier Football League": ["TT Pro League", "TT Premier Football League"],
    # Haiti
    "Ligue Haïtienne": ["Ligue Haïtienne"],
    # Suriname: dotted abbreviation in data but real pages use "SVB Eerste Divisie"
    "S.V.B. Eerste Divisie": ["SVB Eerste Divisie", "SVB Topklasse", "S.V.B. Eerste Divisie"],
}

# Real season-page title shortcuts (verified via Wikipedia API during this fix).
# These are tried first to resolve quickly and robustly.
EXTRA_SEASON_TITLES = {
    "2. Liga (Austria)": [
        "2025–26 Austrian Football Second League", "2024–25 Austrian Football Second League",
    ],
    "National League (English football)": [
        "2025–26 National League", "2024–25 National League",
    ],
    "Kuwait Premier League": [
        "2025–26 Kuwaiti Premier League", "2024–25 Kuwaiti Premier League", "2023–24 Kuwaiti Premier League",
    ],
    "Moçambola": [
        "2023 Moçambola",
    ],
    "Gabon Championnat National D1": [
        # No confirmed season-page title found on Wikipedia at check time; plain league page fallback applies.
    ],
    "Burkinabé Premier League": [
        # No confirmed season-page title found on Wikipedia at check time; plain league page fallback applies.
    ],
    "Guinée Championnat National": [
        "2023–24 Guinée Championnat National",
    ],
    "Sudan Premier League": [
        # No confirmed season-page title found on Wikipedia at check time; plain league page fallback applies.
    ],
    "Liga Nacional de Fútbol Profesional de Honduras": [
        "2025–26 Honduran Liga Nacional", "2024–25 Honduran Liga Nacional",
    ],
    "Liga Nacional de Fútbol de Guatemala": [
        "2025–26 Liga Guate", "2024–25 Liga Guate", "2025–26 Liga Nacional de Guatemala",
    ],
    "Liga Panameña de Fútbol": [
        # No confirmed recent season-page title found; plain league page fallback applies.
    ],
    "TT Premier Football League": [
        "2023 TT Premier Football League",
    ],
    "Ligue Haïtienne": [
        "2020–21 Ligue Haïtienne",
    ],
    "S.V.B. Eerste Divisie": [
        "2024 SVB Eerste Divisie",
    ],
}


def _dedupe(seq):
    seen = set()
    out = []
    for x in seq:
        if x not in seen:
            seen.add(x)
            out.append(x)
    return out


def candidates(l):
    wt = l["wiki_title"]; nm = l["name"]
    names = []
    for x in (wt, nm):
        if x and x not in names:
            names.append(x)
    # alias variants (real Wikipedia naming forms)
    for key in (wt, nm):
        for a in ALIASES.get(key, []):
            if a not in names:
                names.append(a)
    cands = []
    # confirmed season-title shortcuts first (most reliable)
    for key in (wt, nm):
        cands += EXTRA_SEASON_TITLES.get(key, [])
    for n in names:
        cands += [f"2026–27 {n}", f"2026–27 {n} season", f"2026 {n}", f"2026 {n} season",
                  f"2026-27 {n}", f"2026-27 {n} season",
                  f"2025–26 {n}", f"2025–26 {n} season", f"2025 {n}", f"2025 {n} season",
                  f"2024–25 {n}", f"2024–25 {n} season", f"2024 {n}", f"2024 {n} season",
                  f"2023–24 {n}", f"2023–24 {n} season", f"2023 {n}", f"2023 {n} season",
                  f"2022–23 {n}", f"2022–23 {n} season", f"2022 {n}", f"2022 {n} season"]
    # common exceptions (real, observed naming patterns)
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
    # Last-resort fallbacks: the league page itself (some pages include a current
    # season/team table) and a plain-name seasonless form. Kept at the end so a
    # real season page is preferred.
    for n in names:
        cands.append(n)
    return _dedupe(cands)

# Existence check in batches
all_cands = []
for l in leagues:
    l["_cands"] = candidates(l)
    all_cands += l["_cands"]
exists = {}
for i in range(0, len(all_cands), 40):
    chunk = all_cands[i:i + 40]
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
    # keep all existing candidates in priority order for fallback parsing
    l["_existing"] = [c for c in l["_cands"] if exists.get(c)]
    pick = l["_existing"][0] if l["_existing"] else None
    l["season_title"] = pick
    resolved.append(l)
    print(f"{l['country']:18s} T{l['tier']} {l['name'][:34]:34s} -> {pick}")


def _parse_teams_from_text(txt):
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
    return dedup


# fetch picked pages
picked = [l["season_title"] for l in resolved if l["season_title"]]
wt = wikitext_batch(picked)
out = []
# Collect backup candidates for leagues whose first pick parses poorly.
# This improves robustness when a redirect/league page exists but lacks a team table.
backup_needed = []
for l in resolved:
    st = l["season_title"]
    existing = [c for c in l.get("_existing", []) if c != st]
    if not st or not wt.get(st):
        # no primary page/text; try a few other existing candidates
        for c in existing[:3]:
            if c not in picked:
                backup_needed.append(c)
        continue
    teams = _parse_teams_from_text(wt[st]["text"])
    if len(teams) < 8:
        # add up to 3 alternates per unresolved league
        for c in existing[:3]:
            if c not in picked:
                backup_needed.append(c)
# de-dupe backups while preserving order
_seen_b = set(); _bn = []
for b in backup_needed:
    if b not in _seen_b:
        _seen_b.add(b); _bn.append(b)
backup_needed = _bn
if backup_needed:
    wt_backup = wikitext_batch(backup_needed)
    wt.update({k: v for k, v in wt_backup.items() if v})

for l in resolved:
    st = l["season_title"]
    teams = []
    used = None
    # try primary then fallback existing candidates until one yields enough teams
    tried = []
    for c in ([st] if st else []) + [x for x in l.get("_existing", []) if x != st]:
        if c in tried:
            continue
        tried.append(c)
        page = wt.get(c)
        if not page:
            continue
        cand_teams = _parse_teams_from_text(page["text"])
        if len(cand_teams) > len(teams):
            teams = cand_teams
            used = c
        if len(teams) >= 8:
            break
    if used:
        st = used
    l2 = {k: v for k, v in l.items() if not k.startswith("_")}
    l2["teams"] = teams
    l2["season_title"] = st
    l2["resolved_title"] = wt[st]["title"] if st and wt.get(st) else None
    out.append(l2)
    print(f"  {l['country']:18s} T{l['tier']} {l['name'][:30]:30s} teams={len(teams)} {[x['name'] for x in teams[:5]]}")
json.dump(out, open("/tmp/realdata/leagues_resolved.json", "w"), ensure_ascii=False, indent=1)
print("TOTAL teams:", sum(len(x["teams"]) for x in out), "leagues with >=8 teams:", sum(1 for x in out if len(x["teams"]) >= 8))
