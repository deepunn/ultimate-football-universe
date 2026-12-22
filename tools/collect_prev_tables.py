"""Fetch previous-season final league tables (for club strength) from Wikipedia HTML."""
import json, os, re, sys, time, urllib.parse, html as htmlmod, threading, queue
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from realdata_lib import _get, wiki_api

CACHE = "/tmp/realdata/prev_tables.json"
leagues = json.load(open("/tmp/realdata/leagues_resolved.json"))

def prev_title(t):
    if not t: return None
    if t.startswith("2026–27 "): return "2025–26 " + t[8:]
    if t.startswith("2026-27 "): return "2025-26 " + t[8:]
    if t.startswith("2026 "): return "2025 " + t[5:]
    if t.startswith("2025–26 "): return "2024–25 " + t[8:]
    if t.startswith("2025-26 "): return "2024-25 " + t[8:]
    if t.startswith("2025 "): return "2024 " + t[5:]
    return None

def fetch_html(page):
    d = json.loads(_get("https://en.wikipedia.org/w/api.php?" + urllib.parse.urlencode(
        {"action": "parse", "page": page, "prop": "text", "format": "json", "redirects": "1"})))
    if "parse" not in d:
        return None, None
    return d["parse"].get("title"), d["parse"].get("text", {}).get("*", "")

def parse_league_table(html):
    for t in re.findall(r'<table[^>]*>.*?</table>', html, re.S):
        rows = re.findall(r'<tr[^>]*>(.*?)</tr>', t, re.S)
        if len(rows) < 8:
            continue
        def cells_of(r):
            cs = re.findall(r'<t[hd][^>]*>(.*?)</t[hd]>', r, re.S)
            out = []
            for c in cs:
                link = re.search(r'<a href="/wiki/([^"#]+)"[^>]*title="([^"]+)"', c)
                txt = htmlmod.unescape(re.sub(r'<[^>]+>', '', c)).replace('\xa0', ' ').strip()
                out.append({"text": txt, "title": link.group(2) if link else None})
            return out
        header = [c["text"].lower() for c in cells_of(rows[0])]
        if not any(h.startswith("pts") for h in header):
            continue
        if not any("pld" in h or h == "p" for h in header):
            continue
        res = []
        for r in rows[1:]:
            cs = cells_of(r)
            if len(cs) < 4:
                continue
            team = None
            for c in cs[:4]:
                if c["title"] and not re.match(r'^\d+$', c["text"]):
                    team = c
                    break
            if not team:
                continue
            pts = None
            for i, h in enumerate(header):
                if h.startswith("pts") and i < len(cs):
                    m = re.search(r'\d+', cs[i]["text"])
                    if m:
                        pts = int(m.group(0))
            pos = None
            for c in cs[:2]:
                m = re.match(r'^\d+$', c["text"])
                if m:
                    pos = int(m.group(0)); break
            res.append({"team": team["title"], "pts": pts, "pos": pos})
        if len(res) >= 8:
            return res
    return []

cache = json.load(open(CACHE)) if os.path.exists(CACHE) else {}
todo = []
for l in leagues:
    pt = prev_title(l.get("resolved_title"))
    if pt and pt not in cache:
        todo.append(pt)
print("to fetch:", len(todo), flush=True)
q = queue.Queue()
for t in todo: q.put(t)
lock = threading.Lock()
def worker():
    while True:
        try:
            t = q.get_nowait()
        except queue.Empty:
            return
        try:
            title, html = fetch_html(t)
            tab = parse_league_table(html) if html else []
            rec = {"resolved": title, "table": tab}
        except Exception as e:
            rec = {"error": str(e), "table": []}
        with lock:
            cache[t] = rec
            print(f"  {t} -> {rec.get('resolved')} rows={len(rec.get('table', []))} {rec.get('error','')}", flush=True)
            json.dump(cache, open(CACHE, "w"), ensure_ascii=False)
        q.task_done()
threads = [threading.Thread(target=worker, daemon=True) for _ in range(4)]
for t in threads: t.start()
for t in threads: t.join()
# map
prev_map = {}
for l in leagues:
    pt = prev_title(l.get("resolved_title"))
    rec = cache.get(pt, {})
    for i, row in enumerate(rec.get("table", [])):
        prev_map.setdefault(row["team"], {"league": l["name"], "pos": row.get("pos", i + 1), "pts": row.get("pts"), "n": len(rec["table"])})
json.dump(prev_map, open("/tmp/realdata/prev_map.json", "w"), ensure_ascii=False, indent=0)
matched = 0; unmatched = []
for l in leagues:
    for t in l["teams"]:
        if t["article"] in prev_map: matched += 1
        else: unmatched.append((l["name"], t["name"]))
print("matched clubs to previous tables:", matched, "unmatched:", len(unmatched))
