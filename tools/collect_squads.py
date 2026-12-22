"""Fetch current-squad sections for all resolved clubs from Wikipedia (cached)."""
import json, os, sys, threading, time, queue
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from realdata_lib import *

CACHE = "/tmp/realdata/squads_raw.json"
leagues = json.load(open("/tmp/realdata/leagues_resolved.json"))
clubs = []
for l in leagues:
    for t in l["teams"]:
        clubs.append({"article": t["article"], "name": t["name"], "country": l["country"], "league": l["name"]})
cache = json.load(open(CACHE)) if os.path.exists(CACHE) else {}
todo = [c for c in clubs if c["article"] not in cache]
print(f"{len(clubs)} clubs, {len(cache)} cached, {len(todo)} to fetch", flush=True)

lock = threading.Lock()
q = queue.Queue()
for c in todo:
    q.put(c)
t0 = time.time()
done = [0]

def worker():
    while True:
        try:
            c = q.get_nowait()
        except queue.Empty:
            return
        try:
            wt = wikitext_batch([c["article"]])
            r = wt.get(c["article"])
            if r:
                sq, heading = parse_squad(r["text"])
                rec = {"title": r["title"], "heading": heading, "players": sq, "fetched": int(time.time())}
            else:
                rec = {"title": None, "heading": None, "players": [], "fetched": int(time.time()), "missing": True}
        except Exception as e:
            print("ERR", c["article"], e, flush=True)
            rec = {"title": None, "heading": None, "players": [], "error": str(e)}
        with lock:
            cache[c["article"]] = rec
            done[0] += 1
            if done[0] % 25 == 0:
                print(f"  {done[0]}/{len(todo)} ({round(time.time()-t0,1)}s)", flush=True)
                json.dump(cache, open(CACHE, "w"), ensure_ascii=False)
        q.task_done()

threads = [threading.Thread(target=worker, daemon=True) for _ in range(4)]
for t in threads: t.start()
for t in threads: t.join()
json.dump(cache, open(CACHE, "w"), ensure_ascii=False)
ok = sum(1 for c in clubs if cache.get(c["article"], {}).get("players"))
players = sum(len(cache.get(c["article"], {}).get("players", [])) for c in clubs)
print(f"DONE in {round(time.time()-t0,1)}s: {ok}/{len(clubs)} clubs with squads, {players} player entries", flush=True)
