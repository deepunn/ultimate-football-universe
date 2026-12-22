"""Fetch dates of birth for linked players from Wikidata (batched, cached)."""
import json, os, sys, threading, time, queue, urllib.parse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from realdata_lib import _get

CACHE = "/tmp/realdata/player_dob.json"
leagues = json.load(open("/tmp/realdata/leagues_resolved.json"))
cache = json.load(open("/tmp/realdata/squads_raw.json"))
links = []
seen = set()
for l in leagues:
    for t in l["teams"]:
        for p in cache.get(t["article"], {}).get("players", []):
            lk = p.get("link")
            if lk and lk not in seen:
                seen.add(lk); links.append(lk)
dob = json.load(open(CACHE)) if os.path.exists(CACHE) else {}
todo = [l for l in links if l not in dob]
batches = [todo[i:i+50] for i in range(0, len(todo), 50)]
print(f"{len(links)} links, {len(dob)} cached, {len(todo)} todo, {len(batches)} batches", flush=True)
q = queue.Queue()
for b in batches: q.put(b)
lock = threading.Lock(); done = [0]; t0 = time.time()

def worker():
    while True:
        try:
            b = q.get_nowait()
        except queue.Empty:
            return
        try:
            url = "https://www.wikidata.org/w/api.php?" + urllib.parse.urlencode(
                {"action": "wbgetentities", "sites": "enwiki", "titles": "|".join(b), "props": "claims|sitelinks", "sitefilter": "enwiki", "format": "json"})
            d = json.loads(_get(url, timeout=90))
            found = {}
            for qid, e in d.get("entities", {}).items():
                title = e.get("sitelinks", {}).get("enwiki", {}).get("title")
                if not title: continue
                val = None
                for c in e.get("claims", {}).get("P569", []):
                    try:
                        val = c["mainsnak"]["datavalue"]["value"]["time"]; break
                    except Exception: pass
                if val:
                    found[title] = val[1:11]  # YYYY-MM-DD
            with lock:
                for t in b:
                    if t in found: dob[t] = found[t]
                    else: dob[t] = None
        except Exception as e:
            with lock: print("batch error2", e, flush=True)
            continue
        with lock:
            done[0] += 1
            if done[0] % 15 == 0:
                print(f"  {done[0]}/{len(batches)} ({round(time.time()-t0,1)}s)", flush=True)
                json.dump(dob, open(CACHE, "w"), ensure_ascii=False)
        q.task_done()

threads = [threading.Thread(target=worker, daemon=True) for _ in range(6)]
for t in threads: t.start()
for t in threads: t.join()
json.dump(dob, open(CACHE, "w"), ensure_ascii=False)
got = sum(1 for l in links if dob.get(l))
print(f"DONE in {round(time.time()-t0,1)}s: {got}/{len(links)} with DOB", flush=True)
