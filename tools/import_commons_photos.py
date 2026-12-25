#!/usr/bin/env python3
"""Download Wikimedia Commons files only when license is freely reusable.

Usage:
  python3 tools/import_commons_photos.py --query "Lionel Messi 2022" --out godot/assets/portraits/PLAYER_ID.jpg
  python3 tools/import_commons_photos.py --file "File:Example.jpg" --out godot/assets/portraits/PLAYER_ID.jpg

Records attribution in docs/commons_photo_attribution.tsv.
Allowed licenses: CC BY, CC BY-SA, CC0, Public domain (and explicit pd variants).
"""
from __future__ import annotations
import argparse, json, os, sys, urllib.parse, urllib.request

API = "https://commons.wikimedia.org/w/api.php"
UA = "UFU-photo-import/1.0 (football game asset import; respects Wikimedia license metadata)"

ALLOWED = ("cc by", "cc-by", "cc by-sa", "cc-by-sa", "cc0", "public domain", "pd-old", "pd-us", "pd-author")


def _get(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.read()


def api(params: dict) -> dict:
    p = dict(params)
    p["format"] = "json"
    return json.loads(_get(API + "?" + urllib.parse.urlencode(p)))


def find_file(query: str) -> str | None:
    d = api({"action": "query", "list": "search", "srsearch": query, "srnamespace": "6", "srlimit": "5"})
    hits = d.get("query", {}).get("search", [])
    return hits[0]["title"] if hits else None


def imageinfo(title: str) -> dict | None:
    d = api({"action": "query", "titles": title, "prop": "imageinfo",
             "iiprop": "url|extmetadata|mime|size", "iiurlwidth": "512"})
    pages = d.get("query", {}).get("pages", {})
    for page in pages.values():
        infos = page.get("imageinfo")
        if infos:
            return infos[0]
    return None


def license_ok(meta: dict) -> tuple[bool, str]:
    lic = str(meta.get("LicenseShortName", {}).get("value", "")).strip()
    licl = lic.lower()
    ok = any(a in licl for a in ALLOWED)
    return ok, lic


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--query")
    ap.add_argument("--file")
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    title = args.file
    if not title:
        if not args.query:
            print("need --query or --file", file=sys.stderr)
            return 2
        title = find_file(args.query)
        if not title:
            print("no file found", file=sys.stderr)
            return 1
    info = imageinfo(title)
    if not info:
        print("no imageinfo", file=sys.stderr)
        return 1
    meta = info.get("extmetadata", {})
    ok, lic = license_ok(meta)
    artist = str(meta.get("Artist", {}).get("value", "")).strip()
    credit = str(meta.get("Credit", {}).get("value", "")).strip()
    url = info.get("thumburl") or info.get("url")
    if not ok:
        print(f"SKIP not freely reusable: {title} license={lic}", file=sys.stderr)
        return 3
    if not url:
        print("no url", file=sys.stderr)
        return 1
    data = _get(url)
    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    open(args.out, "wb").write(data)
    attr = os.path.join(os.path.dirname(__file__), "..", "docs", "commons_photo_attribution.tsv")
    os.makedirs(os.path.dirname(attr), exist_ok=True)
    exists = os.path.exists(attr)
    with open(attr, "a", encoding="utf-8") as f:
        if not exists:
            f.write("file\ttitle\tlicense\tartist\tcredit\tsource_url\tlocal_path\n")
        f.write("\t".join([title, title, lic, artist.replace('\t',' ')[:200], credit.replace('\t',' ')[:200], url, args.out]) + "\n")
    print(f"OK {title} | {lic} -> {args.out}")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
