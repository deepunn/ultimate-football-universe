#!/usr/bin/env python3
"""Report real-data coverage for the football world dataset.

Reads:
  - tools/leagues_extended.json (required source list)
  - /tmp/realdata/leagues_resolved.json (optional, resolved source coverage)
  - godot/data/generated/world_real.json (optional, generated world data)

Reports counts vs targets (158 countries / 298 leagues / 4393 clubs),
lists missing/under-covered confederations/countries, and flags entries
missing source coverage. No fabricated data is produced.
"""

from __future__ import annotations

import json
import os
import sys
from collections import Counter, defaultdict
from typing import Any

# Targets stated in project scope (coverage goals, not fabricated data).
TARGET_COUNTRIES = 158
TARGET_LEAGUES = 298
TARGET_CLUBS = 4393

# Factual country -> confederation mapping for classification only.
# Countries not listed are reported as UNKNOWN (not guessed).
COUNTRY_CONFEDERATION: dict[str, str] = {
    # UEFA
    "Albania": "UEFA",
    "Andorra": "UEFA",
    "Armenia": "UEFA",
    "Austria": "UEFA",
    "Azerbaijan": "UEFA",
    "Belarus": "UEFA",
    "Belgium": "UEFA",
    "Bosnia and Herzegovina": "UEFA",
    "Bulgaria": "UEFA",
    "Croatia": "UEFA",
    "Cyprus": "UEFA",
    "Czech Republic": "UEFA",
    "Czechia": "UEFA",
    "Denmark": "UEFA",
    "England": "UEFA",
    "Estonia": "UEFA",
    "Faroe Islands": "UEFA",
    "Finland": "UEFA",
    "France": "UEFA",
    "Georgia": "UEFA",
    "Germany": "UEFA",
    "Gibraltar": "UEFA",
    "Greece": "UEFA",
    "Hungary": "UEFA",
    "Iceland": "UEFA",
    "Ireland": "UEFA",
    "Republic of Ireland": "UEFA",
    "Israel": "UEFA",
    "Italy": "UEFA",
    "Kazakhstan": "UEFA",
    "Kosovo": "UEFA",
    "Latvia": "UEFA",
    "Liechtenstein": "UEFA",
    "Lithuania": "UEFA",
    "Luxembourg": "UEFA",
    "Malta": "UEFA",
    "Moldova": "UEFA",
    "Montenegro": "UEFA",
    "Netherlands": "UEFA",
    "North Macedonia": "UEFA",
    "Northern Ireland": "UEFA",
    "Norway": "UEFA",
    "Poland": "UEFA",
    "Portugal": "UEFA",
    "Romania": "UEFA",
    "Russia": "UEFA",
    "San Marino": "UEFA",
    "Scotland": "UEFA",
    "Serbia": "UEFA",
    "Slovakia": "UEFA",
    "Slovenia": "UEFA",
    "Spain": "UEFA",
    "Sweden": "UEFA",
    "Switzerland": "UEFA",
    "Türkiye": "UEFA",
    "Turkey": "UEFA",
    "Ukraine": "UEFA",
    "Wales": "UEFA",
    # CONMEBOL
    "Argentina": "CONMEBOL",
    "Bolivia": "CONMEBOL",
    "Brazil": "CONMEBOL",
    "Chile": "CONMEBOL",
    "Colombia": "CONMEBOL",
    "Ecuador": "CONMEBOL",
    "Paraguay": "CONMEBOL",
    "Peru": "CONMEBOL",
    "Uruguay": "CONMEBOL",
    "Venezuela": "CONMEBOL",
    # CONCACAF
    "Canada": "CONCACAF",
    "Costa Rica": "CONCACAF",
    "Curaçao": "CONCACAF",
    "Dominican Republic": "CONCACAF",
    "El Salvador": "CONCACAF",
    "Guatemala": "CONCACAF",
    "Honduras": "CONCACAF",
    "Jamaica": "CONCACAF",
    "Mexico": "CONCACAF",
    "Nicaragua": "CONCACAF",
    "Panama": "CONCACAF",
    "Suriname": "CONCACAF",
    "Trinidad and Tobago": "CONCACAF",
    "United States": "CONCACAF",
    "USA": "CONCACAF",
    # AFC
    "Australia": "AFC",
    "Bahrain": "AFC",
    "Bangladesh": "AFC",
    "Cambodia": "AFC",
    "China": "AFC",
    "Hong Kong": "AFC",
    "India": "AFC",
    "Indonesia": "AFC",
    "Iran": "AFC",
    "Iraq": "AFC",
    "Japan": "AFC",
    "Jordan": "AFC",
    "Kuwait": "AFC",
    "Kyrgyzstan": "AFC",
    "Lebanon": "AFC",
    "Malaysia": "AFC",
    "Maldives": "AFC",
    "Myanmar": "AFC",
    "North Korea": "AFC",
    "Oman": "AFC",
    "Pakistan": "AFC",
    "Palestine": "AFC",
    "Philippines": "AFC",
    "Qatar": "AFC",
    "Saudi Arabia": "AFC",
    "Singapore": "AFC",
    "South Korea": "AFC",
    "Syria": "AFC",
    "Tajikistan": "AFC",
    "Thailand": "AFC",
    "Turkmenistan": "AFC",
    "United Arab Emirates": "AFC",
    "Uzbekistan": "AFC",
    "Vietnam": "AFC",
    "Yemen": "AFC",
    # CAF
    "Algeria": "CAF",
    "Angola": "CAF",
    "Benin": "CAF",
    "Botswana": "CAF",
    "Burkina Faso": "CAF",
    "Burundi": "CAF",
    "Cameroon": "CAF",
    "Cape Verde": "CAF",
    "Comoros": "CAF",
    "Congo": "CAF",
    "DR Congo": "CAF",
    "Democratic Republic of the Congo": "CAF",
    "Djibouti": "CAF",
    "Egypt": "CAF",
    "Equatorial Guinea": "CAF",
    "Eritrea": "CAF",
    "Eswatini": "CAF",
    "Ethiopia": "CAF",
    "Gabon": "CAF",
    "Gambia": "CAF",
    "Ghana": "CAF",
    "Guinea": "CAF",
    "Guinea-Bissau": "CAF",
    "Ivory Coast": "CAF",
    "Kenya": "CAF",
    "Lesotho": "CAF",
    "Liberia": "CAF",
    "Libya": "CAF",
    "Madagascar": "CAF",
    "Malawi": "CAF",
    "Mali": "CAF",
    "Mauritania": "CAF",
    "Mauritius": "CAF",
    "Morocco": "CAF",
    "Mozambique": "CAF",
    "Namibia": "CAF",
    "Niger": "CAF",
    "Nigeria": "CAF",
    "Rwanda": "CAF",
    "Senegal": "CAF",
    "Seychelles": "CAF",
    "Sierra Leone": "CAF",
    "Somalia": "CAF",
    "South Africa": "CAF",
    "South Sudan": "CAF",
    "Sudan": "CAF",
    "Tanzania": "CAF",
    "Togo": "CAF",
    "Tunisia": "CAF",
    "Uganda": "CAF",
    "Zambia": "CAF",
    "Zimbabwe": "CAF",
    # OFC
    "Fiji": "OFC",
    "New Zealand": "OFC",
    "Papua New Guinea": "OFC",
    "Solomon Islands": "OFC",
    "Tahiti": "OFC",
    "Vanuatu": "OFC",
    "New Caledonia": "OFC",
    "Samoa": "OFC",
}

ALL_CONFEDERATIONS = ["UEFA", "CONMEBOL", "CONCACAF", "AFC", "CAF", "OFC"]


def repo_root() -> str:
    return os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))


def load_json(path: str) -> Any:
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def confed_for(country: str) -> str:
    return COUNTRY_CONFEDERATION.get(country, "UNKNOWN")


def pct(n: int, target: int) -> str:
    if target <= 0:
        return "n/a"
    return f"{(n / target) * 100:.1f}%"


def print_header(title: str) -> None:
    print()
    print("=" * 72)
    print(title)
    print("=" * 72)


def report_counts(label: str, countries: int, leagues: int, clubs: int) -> None:
    print_header(f"COUNTS vs TARGETS ({label})")
    rows = [
        ("Countries", countries, TARGET_COUNTRIES),
        ("Leagues", leagues, TARGET_LEAGUES),
        ("Clubs", clubs, TARGET_CLUBS),
    ]
    for name, value, target in rows:
        delta = value - target
        sign = "+" if delta >= 0 else ""
        print(f"{name:<12} {value:>6} / {target:<6}  ({pct(value, target):>6})  delta {sign}{delta}")


def report_confederations(country_names: list[str], *, context: str) -> None:
    print_header(f"CONFEDERATION COVERAGE ({context})")
    by_confed: dict[str, list[str]] = defaultdict(list)
    unknown: list[str] = []
    for c in sorted(set(country_names)):
        conf = confed_for(c)
        if conf == "UNKNOWN":
            unknown.append(c)
        else:
            by_confed[conf].append(c)

    print(f"{'Confederation':<14} {'Countries':>9}  Countries")
    print("-" * 72)
    for conf in ALL_CONFEDERATIONS:
        members = by_confed.get(conf, [])
        names = ", ".join(members) if members else "-"
        print(f"{conf:<14} {len(members):>9}  {names}")
    if unknown:
        print(f"{'UNKNOWN':<14} {len(unknown):>9}  {', '.join(unknown)}")

    covered = [c for c in ALL_CONFEDERATIONS if by_confed.get(c)]
    missing = [c for c in ALL_CONFEDERATIONS if not by_confed.get(c)]
    print()
    print(f"Confederations with coverage: {len(covered)}/{len(ALL_CONFEDERATIONS)} ({', '.join(covered) if covered else '-'})")
    if missing:
        print(f"Confederations with NO coverage: {', '.join(missing)}")
    else:
        print("Confederations with NO coverage: none")
    if unknown:
        print(f"WARNING: {len(unknown)} countries have UNKNOWN confederation mapping (not guessed): {', '.join(unknown)}")


def report_country_coverage(extended: list[dict[str, Any]], resolved: list[dict[str, Any]] | None) -> None:
    print_header("COUNTRY / LEAGUE COVERAGE (extended list)")
    by_country: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for entry in extended:
        country = str(entry.get("country", "")).strip() or "(missing country)"
        by_country[country].append(entry)

    print(f"Unique countries in extended: {len(by_country)} (target {TARGET_COUNTRIES}, gap {TARGET_COUNTRIES - len(by_country)})")
    tier_counts = Counter(int(e.get("tier", 0) or 0) for e in extended)
    print("Leagues by tier: " + ", ".join(f"tier {k}={v}" for k, v in sorted(tier_counts.items())))

    print()
    print("Per-country league counts (sorted by country):")
    for country in sorted(by_country):
        entries = by_country[country]
        tiers = ",".join(str(e.get("tier", "?")) for e in sorted(entries, key=lambda x: (int(x.get("tier", 99) or 99), str(x.get("name", "")))))
        print(f"  - {country}: {len(entries)} league(s) [tiers: {tiers}]")

    # Under-covered heuristic: countries with only 1 league while target is much larger overall.
    # This is a factual observation, not a fabricated requirement per country.
    one_league = [c for c, es in by_country.items() if len(es) == 1]
    print()
    print(f"Countries with only 1 league entry (under-covered relative to multi-tier goal): {len(one_league)}")
    if one_league:
        print("  " + ", ".join(sorted(one_league)))

    if resolved is not None:
        resolved_by_country: dict[str, list[dict[str, Any]]] = defaultdict(list)
        for entry in resolved:
            country = str(entry.get("country", "")).strip() or "(missing country)"
            resolved_by_country[country].append(entry)

        ext_countries = set(by_country)
        res_countries = set(resolved_by_country)
        only_ext = sorted(ext_countries - res_countries)
        only_res = sorted(res_countries - ext_countries)
        print()
        print("Extended vs resolved country presence:")
        print(f"  Countries in extended but not in resolved: {len(only_ext)}")
        if only_ext:
            print("    " + ", ".join(only_ext))
        print(f"  Countries in resolved but not in extended: {len(only_res)}")
        if only_res:
            print("    " + ", ".join(only_res))

        # Per-country resolved club totals
        print()
        print("Per-country resolved club totals (countries with 0 resolved clubs flagged):")
        for country in sorted(ext_countries | res_countries):
            res_entries = resolved_by_country.get(country, [])
            club_total = sum(len(e.get("teams") or []) for e in res_entries)
            league_total = len(res_entries)
            flag = "  [NO RESOLVED CLUBS]" if league_total > 0 and club_total == 0 else ""
            if league_total == 0:
                flag = "  [MISSING IN RESOLVED]"
            print(f"  - {country}: leagues={league_total}, clubs={club_total}{flag}")


def entry_key(entry: dict[str, Any]) -> tuple[str, int, str]:
    return (
        str(entry.get("country", "")).strip(),
        int(entry.get("tier", 0) or 0),
        str(entry.get("name", "")).strip(),
    )


def report_missing_source_coverage(extended: list[dict[str, Any]], resolved: list[dict[str, Any]] | None) -> None:
    print_header("MISSING SOURCE COVERAGE")

    # Extended-level gaps
    missing_qid = [e for e in extended if not e.get("qid")]
    missing_wiki = [e for e in extended if not e.get("wiki_title")]
    missing_country = [e for e in extended if not str(e.get("country", "")).strip()]
    missing_name = [e for e in extended if not str(e.get("name", "")).strip()]

    print("Extended list field coverage:")
    print(f"  Entries total: {len(extended)}")
    print(f"  Missing qid: {len(missing_qid)}")
    print(f"  Missing wiki_title: {len(missing_wiki)}")
    print(f"  Missing country: {len(missing_country)}")
    print(f"  Missing name: {len(missing_name)}")

    if missing_qid:
        print()
        print("Entries missing qid (source identity incomplete):")
        for e in missing_qid:
            print(f"  - [{e.get('country','?')}] tier {e.get('tier','?')}: {e.get('name','?')} (wiki_title={e.get('wiki_title','')!r})")

    if missing_wiki:
        print()
        print("Entries missing wiki_title:")
        for e in missing_wiki:
            print(f"  - [{e.get('country','?')}] tier {e.get('tier','?')}: {e.get('name','?')}")

    if resolved is None:
        print()
        print("Resolved file not present; cannot assess team/season resolution coverage.")
        return

    # Resolved-level gaps
    by_key = {entry_key(e): e for e in resolved}
    ext_keys = {entry_key(e) for e in extended}
    res_keys = set(by_key.keys())

    missing_in_resolved = [e for e in extended if entry_key(e) not in res_keys]
    extra_in_resolved = [e for e in resolved if entry_key(e) not in ext_keys]
    no_teams = [e for e in resolved if not (e.get("teams") or [])]
    no_season = [e for e in resolved if not e.get("season_title")]
    no_resolved_title = [e for e in resolved if not e.get("resolved_title")]

    # Entries with teams but missing key team fields
    team_field_issues: list[str] = []
    for e in resolved:
        for t in e.get("teams") or []:
            missing_fields = [k for k in ("article", "name") if not t.get(k)]
            if missing_fields:
                team_field_issues.append(
                    f"[{e.get('country','?')}] {e.get('name','?')}: team missing {','.join(missing_fields)} (name={t.get('name','')!r})"
                )
        # stadium/capacity/city may be empty but are still source fields; flag only when systematically missing? 
        # We report per-league empties as info, not fabricated.
    # Count team-level empty fields
    team_total = 0
    empty_city = 0
    empty_stadium = 0
    empty_capacity = 0
    for e in resolved:
        for t in e.get("teams") or []:
            team_total += 1
            if not str(t.get("city", "")).strip():
                empty_city += 1
            if not str(t.get("stadium", "")).strip():
                empty_stadium += 1
            cap = t.get("capacity")
            if not cap:
                empty_capacity += 1

    print()
    print("Resolved list coverage:")
    print(f"  Entries total: {len(resolved)}")
    print(f"  Entries with teams: {len(resolved) - len(no_teams)}")
    print(f"  Entries with NO teams: {len(no_teams)}")
    print(f"  Entries missing season_title: {len(no_season)}")
    print(f"  Entries missing resolved_title: {len(no_resolved_title)}")
    print(f"  Extended entries missing in resolved: {len(missing_in_resolved)}")
    print(f"  Resolved entries not in extended: {len(extra_in_resolved)}")

    if team_total:
        print()
        print("Team field coverage (resolved teams):")
        print(f"  Teams total: {team_total}")
        print(f"  Empty city: {empty_city} ({pct(team_total - empty_city, team_total)} filled)")
        print(f"  Empty stadium: {empty_stadium} ({pct(team_total - empty_stadium, team_total)} filled)")
        print(f"  Empty/zero capacity: {empty_capacity} ({pct(team_total - empty_capacity, team_total)} filled)")

    if no_teams:
        print()
        print("Entries with NO resolved teams (missing source coverage):")
        for e in no_teams:
            print(
                f"  - [{e.get('country','?')}] tier {e.get('tier','?')}: {e.get('name','?')}"
                f" | season_title={e.get('season_title','')!r} | resolved_title={e.get('resolved_title','')!r}"
            )

    if missing_in_resolved:
        print()
        print("Extended entries missing in resolved file:")
        for e in missing_in_resolved:
            print(f"  - [{e.get('country','?')}] tier {e.get('tier','?')}: {e.get('name','?')}")

    if extra_in_resolved:
        print()
        print("Resolved entries not present in extended list:")
        for e in extra_in_resolved:
            print(f"  - [{e.get('country','?')}] tier {e.get('tier','?')}: {e.get('name','?')}")

    if team_field_issues:
        print()
        print(f"Team entries missing required identity fields: {len(team_field_issues)}")
        for issue in team_field_issues[:50]:
            print(f"  - {issue}")
        if len(team_field_issues) > 50:
            print(f"  ... and {len(team_field_issues) - 50} more")


def report_world_real(world: dict[str, Any], *, path: str) -> None:
    print_header(f"WORLD REAL DATA ({path})")
    countries = world.get("countries") or []
    leagues = world.get("leagues") or []
    # clubs can be nested under leagues
    club_total = 0
    league_club_counts: list[tuple[str, str, int]] = []
    for lg in leagues:
        clubs = lg.get("clubs") or lg.get("teams") or []
        n = len(clubs)
        club_total += n
        league_club_counts.append((str(lg.get("country", "?")), str(lg.get("name", "?")), n))

    print(f"Source path: {path}")
    print(f"Countries: {len(countries)}")
    print(f"Leagues: {len(leagues)}")
    print(f"Clubs (sum of league clubs/teams): {club_total}")

    # basic sanity
    country_names = []
    for c in countries:
        if isinstance(c, dict):
            country_names.append(str(c.get("name") or c.get("country") or ""))
        elif isinstance(c, str):
            country_names.append(c)
    country_names = [c for c in country_names if c]
    if country_names:
        print(f"Unique country names: {len(set(country_names))}")
        report_confederations(country_names, context=f"world_real: {path}")

    if league_club_counts:
        empty = [(c, n, cnt) for c, n, cnt in league_club_counts if cnt == 0]
        print()
        print(f"Leagues with 0 clubs: {len(empty)}")
        for c, n, cnt in empty:
            print(f"  - [{c}] {n}")


def summarize_gaps(
    *,
    extended_countries: int,
    extended_leagues: int,
    resolved_clubs: int | None,
    world_countries: int | None,
    world_leagues: int | None,
    world_clubs: int | None,
) -> None:
    print_header("GAP SUMMARY (vs targets)")
    print(f"Targets: {TARGET_COUNTRIES} countries / {TARGET_LEAGUES} leagues / {TARGET_CLUBS} clubs")
    print()
    print("Extended list (source plan):")
    print(f"  countries: {extended_countries}/{TARGET_COUNTRIES} (gap {TARGET_COUNTRIES - extended_countries})")
    print(f"  leagues:   {extended_leagues}/{TARGET_LEAGUES} (gap {TARGET_LEAGUES - extended_leagues})")
    print("  clubs:     n/a (extended list has no club entries)")

    if resolved_clubs is not None:
        print()
        print("Resolved source (actual scraped/resolved coverage):")
        print(f"  clubs:     {resolved_clubs}/{TARGET_CLUBS} (gap {TARGET_CLUBS - resolved_clubs})")
        print("  countries/leagues: see resolved file counts above")

    if world_countries is not None and world_leagues is not None and world_clubs is not None:
        print()
        print("Generated world_real:")
        print(f"  countries: {world_countries}/{TARGET_COUNTRIES} (gap {TARGET_COUNTRIES - world_countries})")
        print(f"  leagues:   {world_leagues}/{TARGET_LEAGUES} (gap {TARGET_LEAGUES - world_leagues})")
        print(f"  clubs:     {world_clubs}/{TARGET_CLUBS} (gap {TARGET_CLUBS - world_clubs})")

    print()
    print("Notes:")
    print("  - This report uses only data found in local files; it does not fabricate missing entries.")
    print("  - 'Missing' counts are gaps to target totals; the identity of missing countries/leagues")
    print("    is not invented here unless explicitly present in source files as unresolved.")


def main(argv: list[str]) -> int:
    root = repo_root()
    extended_path = os.path.join(root, "tools", "leagues_extended.json")
    resolved_path = "/tmp/realdata/leagues_resolved.json"
    world_path = os.path.join(root, "godot", "data", "generated", "world_real.json")
    alt_world_path = os.path.join(root, "godot", "data", "world_real.json")

    print("Real-data coverage check")
    print(f"Repo root: {root}")
    print(f"Extended:  {extended_path}")
    print(f"Resolved:  {resolved_path} (optional)")
    print(f"World:     {world_path} (optional)")

    if not os.path.exists(extended_path):
        print(f"ERROR: required file not found: {extended_path}", file=sys.stderr)
        return 2

    extended = load_json(extended_path)
    if not isinstance(extended, list):
        print("ERROR: leagues_extended.json must be a JSON list", file=sys.stderr)
        return 2

    resolved = None
    if os.path.exists(resolved_path):
        resolved = load_json(resolved_path)
        if not isinstance(resolved, list):
            print("ERROR: leagues_resolved.json must be a JSON list", file=sys.stderr)
            return 2
    else:
        print(f"NOTE: resolved file not found (skipping): {resolved_path}")

    world = None
    world_used_path = None
    if os.path.exists(world_path):
        world = load_json(world_path)
        world_used_path = world_path
    else:
        print(f"NOTE: world file not found (skipping): {world_path}")
        if os.path.exists(alt_world_path):
            print(f"NOTE: alternate world file exists but not used by this check: {alt_world_path}")

    # Extended counts
    ext_countries = sorted({str(e.get("country", "")).strip() for e in extended if str(e.get("country", "")).strip()})
    ext_leagues = len(extended)
    report_counts("extended list / plan", len(ext_countries), ext_leagues, 0)
    report_confederations(ext_countries, context="extended list")
    report_country_coverage(extended, resolved)

    # Resolved counts
    resolved_clubs = None
    if resolved is not None:
        res_countries = sorted({str(e.get("country", "")).strip() for e in resolved if str(e.get("country", "")).strip()})
        res_leagues = len(resolved)
        resolved_clubs = sum(len(e.get("teams") or []) for e in resolved)
        report_counts("resolved source", len(res_countries), res_leagues, resolved_clubs)
        report_confederations(res_countries, context="resolved source")

    report_missing_source_coverage(extended, resolved)

    # World counts
    world_countries = world_leagues = world_clubs = None
    if world is not None and isinstance(world, dict):
        wc = world.get("countries") or []
        wl = world.get("leagues") or []
        world_countries = len(wc)
        world_leagues = len(wl)
        world_clubs = sum(len((lg.get("clubs") or lg.get("teams") or [])) for lg in wl)
        report_counts("world_real.json", world_countries, world_leagues, world_clubs)
        report_world_real(world, path=world_used_path or world_path)
    elif world is not None:
        print()
        print(f"WARNING: world file has unexpected top-level type: {type(world).__name__}")

    summarize_gaps(
        extended_countries=len(ext_countries),
        extended_leagues=ext_leagues,
        resolved_clubs=resolved_clubs,
        world_countries=world_countries,
        world_leagues=world_leagues,
        world_clubs=world_clubs,
    )

    # Exit code: 0 for successful report, 1 if major gaps/missing coverage flagged.
    has_gaps = (
        len(ext_countries) < TARGET_COUNTRIES
        or ext_leagues < TARGET_LEAGUES
        or (resolved_clubs is not None and resolved_clubs < TARGET_CLUBS)
        or (resolved is not None and any(not (e.get("teams") or []) for e in resolved))
    )
    print()
    if has_gaps:
        print("RESULT: coverage gaps detected (see report above).")
        return 1
    print("RESULT: all tracked targets met.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
