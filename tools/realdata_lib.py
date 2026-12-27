"""Shared helpers for building the real football database from Wikipedia."""
import json, re, time, urllib.parse, urllib.request

UA = "UFU-GameBuilder/1.0 (offline football game data build; https://github.com/deepunn/ultimate-football-universe)"

def _get(url, timeout=60):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return r.read().decode("utf-8")
        except Exception as e:
            if attempt == 3:
                raise
            time.sleep(2 + attempt * 3)

def wiki_api(params):
    params = dict(params); params["format"] = "json"
    return json.loads(_get("https://en.wikipedia.org/w/api.php?" + urllib.parse.urlencode(params)))

def wikitext_batch(titles):
    """Returns {requested_title: {"title": resolved_title, "text": wikitext} or None}."""
    out = {}
    for i in range(0, len(titles), 8):
        chunk = titles[i:i+8]
        d = wiki_api({"action": "query", "prop": "revisions", "rvprop": "content", "rvslots": "main",
                      "redirects": "1", "titles": "|".join(chunk)})
        norm = {n["from"]: n["to"] for n in d["query"].get("normalized", [])}
        redir = {r["from"]: r["to"] for r in d["query"].get("redirects", [])}
        pages = {p["title"]: p for p in d["query"]["pages"].values()}
        for t in chunk:
            tt = norm.get(t, t)
            tt = redir.get(tt, tt)
            p = pages.get(tt)
            if p and "revisions" in p:
                out[t] = {"title": p["title"], "text": p["revisions"][0]["slots"]["main"]["*"]}
            else:
                out[t] = None
    return out

# ---------------------------------------------------------------- wikitext helpers

def strip_refs(s):
    s = re.sub(r"<ref[^>]*/>", "", s)
    s = re.sub(r"<ref[^>]*>.*?</ref>", "", s, flags=re.S)
    s = re.sub(r"<!--.*?-->", "", s, flags=re.S)
    return s

def find_templates(text, name_regex):
    """Yields (start, end, inner) for {{name|...}} templates with balanced braces."""
    pat = re.compile(r"\{\{\s*(?:" + name_regex + r")\s*(?=[|}])", re.I)
    pos = 0
    while True:
        m = pat.search(text, pos)
        if not m:
            break
        i = m.start(); depth = 0; j = i
        while j < len(text) - 1:
            if text[j:j+2] == "{{":
                depth += 1; j += 2; continue
            if text[j:j+2] == "}}":
                depth -= 1; j += 2
                if depth == 0:
                    break
                continue
            j += 1
        if depth != 0:
            break
        inner = text[i+2:j-2]
        yield i, j, inner
        pos = j

def split_params(inner):
    """Split template inner text by top-level pipes."""
    parts = []; cur = []; depth_b = 0; depth_s = 0; i = 0
    while i < len(inner):
        two = inner[i:i+2]
        if two == "{{": depth_b += 1; cur.append(two); i += 2; continue
        if two == "}}": depth_b -= 1; cur.append(two); i += 2; continue
        if two == "[[": depth_s += 1; cur.append(two); i += 2; continue
        if two == "]]": depth_s -= 1; cur.append(two); i += 2; continue
        ch = inner[i]
        if ch == "|" and depth_b == 0 and depth_s == 0:
            parts.append("".join(cur)); cur = []; i += 1; continue
        cur.append(ch); i += 1
    parts.append("".join(cur))
    return parts

def clean_wiki(s):
    s = strip_refs(s)
    s = re.sub(r"\[\[\s*(?:File|Image|Category|Media)\s*:[^\]]*\]\]", "", s, flags=re.I)
    # Iteratively unwrap simple display wrappers, then strip innermost templates.
    for _ in range(6):
        prev = s
        # unwrap single-arg/simple wrappers
        s = re.sub(r"\{\{\s*(?:small|nowrap|nobold|Nts|nts)\s*\|([^{}|]*)\}\}", r"\1", s, flags=re.I)
        # abbr: keep abbreviation (first arg)
        s = re.sub(r"\{\{\s*abbr\s*\|([^{}|]*)(?:\|[^{}]*)?\}\}", r"\1", s, flags=re.I)
        if s != prev:
            continue
        new = re.sub(r"\{\{[^{}]*\}\}", "", s)
        if new == s:
            break
        s = new
    s = re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]", r"\1", s)
    s = re.sub(r"\[https?://[^\s\]]+\s*([^\]]*)\]", r"\1", s)
    s = re.sub(r"<[^>]+>", "", s)
    s = s.replace("&nbsp;", " ").replace("&ndash;", "–").replace("&mdash;", "—").replace("&amp;", "&")
    s = s.replace("'''", "").replace("''", "")
    # Remove leftover template braces from unbalanced/malformed cases.
    s = s.replace("{{", "").replace("}}", "")
    s = re.sub(r"\s+", " ", s)
    return s.strip()

def first_wikilink(s):
    m = re.search(r"\[\[([^|\]]+)(?:\|([^\]]*))?\]\]", s)
    if not m:
        return None, None
    target = m.group(1).strip()
    display = (m.group(2) or target).strip()
    display = clean_wiki(display)
    return target, display

# ---------------------------------------------------------------- season page table parser

STADIUM_HEADING = re.compile(
    r"^=+\s*(?:"
    r"Stadiums? and locations|Stadia and locations|Locations? and stadiums?|"
    r"Stadiums? and teams|Teams? and stadiums?|Teams? and locations?|Locations? and teams?|"
    r"Stadiums?|Stadia|Venues?|Grounds?|"
    r"Clubs?\s*(?:and\s+(?:stadiums?|venues?|locations?))?|"
    r"Teams?\s*(?:and\s+(?:stadiums?|venues?|locations?))?|"
    r"Member clubs?|Current clubs?|Participating (?:teams?|clubs?)|"
    r"Club information"
    r")(?:\s*[:\-–—]\s*[^=\n]{0,40}|\s*\([^=\n)]{0,40}\))?\s*=+\s*$",
    re.M | re.I,
)


def _extract_tables(sec):
    """Return raw text of all top-level {| ... |} tables in sec."""
    out = []
    pos = 0
    while True:
        t0 = sec.find("{|", pos)
        if t0 < 0:
            break
        depth = 0
        t1 = -1
        for mm in re.finditer(r"\{\||\|\}", sec[t0:]):
            if mm.group(0) == "{|":
                depth += 1
            else:
                depth -= 1
                if depth == 0:
                    t1 = t0 + mm.end()
                    break
        if t1 < 0:
            break
        out.append(sec[t0:t1])
        pos = t1
    return out


def _split_cells(body, sep_re):
    parts = []; cur = []; db = 0; ds = 0; k = 0
    while k < len(body):
        two = body[k:k+2]
        if two == "{{": db += 1; cur.append(two); k += 2; continue
        if two == "}}": db -= 1; cur.append(two); k += 2; continue
        if two == "[[": ds += 1; cur.append(two); k += 2; continue
        if two == "]]": ds -= 1; cur.append(two); k += 2; continue
        if db == 0 and ds == 0 and re.match(sep_re, body[k:]):
            m = re.match(sep_re, body[k:])
            parts.append("".join(cur)); cur = []; k += m.end(); continue
        cur.append(body[k]); k += 1
    parts.append("".join(cur))
    return parts


def _parse_wikitable(table):
    rows_raw = []
    cur = []
    for line in table.split("\n"):
        ls = line.strip()
        if ls.startswith("{|") or ls.startswith("|}"):
            continue
        if ls.startswith("|-"):
            if cur:
                rows_raw.append(cur)
            cur = []
            continue
        if ls.startswith("|+"):
            continue
        if ls.startswith("!") or ls.startswith("|"):
            cur.append(ls)
    if cur:
        rows_raw.append(cur)

    def parse_row(lines):
        cells = []
        for ln in lines:
            is_header = ln.startswith("!")
            body = ln[1:]
            if is_header:
                # header lines can mix !! and ||
                parts = _split_cells(body, r"!!|\|\|")
            else:
                parts = _split_cells(body, r"\|\|")
            for p in parts:
                attrs = ""
                content = p
                db = 0; ds = 0; k = 0
                while k < len(p):
                    two = p[k:k+2]
                    if two == "{{": db += 1; k += 2; continue
                    if two == "}}": db -= 1; k += 2; continue
                    if two == "[[": ds += 1; k += 2; continue
                    if two == "]]": ds -= 1; k += 2; continue
                    if p[k] == "|" and db == 0 and ds == 0:
                        attrs = p[:k]; content = p[k+1:]; break
                    k += 1
                # data rows sometimes use "!" for the first cell (scope=row)
                cells.append({"header": is_header, "attrs": attrs.strip(), "raw": content.strip()})
        return cells

    parsed_rows = [parse_row(r) for r in rows_raw]
    grid = []
    pending = {}
    headers = None
    for cells in parsed_rows:
        if not cells:
            continue
        if len(cells) == 1 and "colspan" in cells[0]["attrs"].lower():
            continue
        if headers is None and cells and all(c["header"] for c in cells):
            headers = [clean_wiki(c["raw"]).lower() for c in cells]
            continue
        row = []
        col = 0
        ci = 0
        while ci < len(cells) or any(v[0] > 0 for v in pending.values()):
            while col in pending and pending[col][0] > 0:
                c = pending[col][1]; pending[col] = (pending[col][0] - 1, c)
                row.append(c); col += 1
            if ci >= len(cells):
                break
            c = cells[ci]; ci += 1
            rs = re.search(r"rowspan\s*=\s*\"?(\d+)", c["attrs"], re.I)
            cs = re.search(r"colspan\s*=\s*\"?(\d+)", c["attrs"], re.I)
            ncols = int(cs.group(1)) if cs else 1
            nrows = int(rs.group(1)) if rs else 1
            for _k in range(ncols):
                row.append(c)
                if nrows > 1:
                    pending[col] = (nrows - 1, c)
                col += 1
        grid.append(row)
    return headers, grid


def _norm_header(h):
    h = re.sub(r"\([^)]*\)", " ", h.lower())
    h = re.sub(r"[^a-z ]", " ", h)
    return re.sub(r"\s+", " ", h).strip()


def _parse_capacity(raw):
    raw0 = raw or ""
    raw = strip_refs(raw0)
    raw = re.sub(r"\[\[\s*(?:File|Image|Category)\s*:[^\]]*\]\]", "", raw, flags=re.I)
    raw = re.sub(r"\{\{[^{}]*\}\}", "", raw)
    raw = re.sub(r"<[^>]+>", "", raw)
    candidates = []
    for m in re.finditer(r"\d[\d,\.]*", raw):
        tok = m.group(0).rstrip(".,")
        if not tok:
            continue
        if "," in tok and "." not in tok:
            # 12,345 or 12,345,678 (broken) -> treat commas as thousands separators
            try:
                v = int(tok.replace(",", ""))
            except Exception:
                continue
        elif "." in tok and "," not in tok:
            # 12.345 (European thousands) or 12.5
            parts = tok.split(".")
            try:
                if len(parts[-1]) == 3 and len(parts) <= 2:
                    v = int(tok.replace(".", ""))
                else:
                    v = int(float(tok))
            except Exception:
                continue
        else:
            try:
                v = int(tok.replace(",", "").replace(".", ""))
            except Exception:
                continue
        if 100 <= v <= 150000:
            candidates.append((v, tok))
    if not candidates:
        return 0
    # Avoid obvious year-only false positives (e.g. "built 2018").
    if len(candidates) == 1:
        v, tok = candidates[0]
        low0 = (raw0 or "").lower()
        if 1900 <= v <= 2039 and not re.search(r"capacity|seat|spectat|attend", low0):
            # If formatted like 12,345 it's likely a number, not a year.
            if "," not in tok and "." not in tok:
                return 0
    return max(v for v, _ in candidates)


def _rows_to_teams(headers, grid):
    if not headers:
        return []
    norm = [_norm_header(h) for h in headers]

    def col_idx(exact, prefix=()):
        for i, h in enumerate(norm):
            if h in exact:
                return i
        for i, h in enumerate(norm):
            for p in prefix:
                if h.startswith(p):
                    return i
        return -1

    c_team = col_idx(
        ("team", "club", "teams", "clubs", "team name", "club name", "side"),
        ("team ", "club ", "side "),
    )
    c_loc = col_idx(
        ("location", "place", "city", "town", "home city", "location city", "home town", "hometown", "headquarters"),
        ("location", "city", "town", "place", "home town"),
    )
    c_stad = col_idx(
        ("stadium", "arena", "venue", "ground", "stadium name", "home ground", "home stadium", "home venue", "home arena"),
        ("stadium", "arena", "venue", "ground", "home stadium", "home venue", "home ground"),
    )
    c_cap = col_idx(("capacity", "seats", "attendance", "cap.", "cap"), ("capacity", "cap"))
    if c_team < 0:
        return []
    out = []
    seen = set()
    for row in grid:
        if len(row) <= c_team:
            continue
        raw_team = row[c_team]["raw"]
        target, display = first_wikilink(raw_team)
        if not target:
            continue
        target = target.split("#")[0].strip()
        if target.startswith("File:") or target.startswith("Image:"):
            continue
        if target in seen:
            continue
        seen.add(target)
        city = clean_wiki(row[c_loc]["raw"]) if 0 <= c_loc < len(row) else ""
        city = re.sub(r"\s*\d+px\s*$", "", city).split("(")[0].strip() if city else ""
        stadium = clean_wiki(row[c_stad]["raw"]) if 0 <= c_stad < len(row) else ""
        stadium = re.sub(r"\s*\d+px\s*$", "", stadium).strip()
        if stadium.lower().startswith("capacity"):
            stadium = ""
        cap = _parse_capacity(row[c_cap]["raw"]) if 0 <= c_cap < len(row) else 0
        out.append({"article": target, "name": display or target, "city": city, "stadium": stadium, "capacity": cap})
    return out


def parse_stadium_table(text):
    """Parse the teams/stadiums table of a season page -> list of dicts."""
    for m in STADIUM_HEADING.finditer(text):
        # Determine heading level to find the next same-or-higher-level heading.
        m0 = re.match(r"^(=+)", m.group(0))
        level = len(m0.group(1)) if m0 else 2
        rest = text[m.end():]
        nxt = re.search(r"^={1," + str(level) + r"}\s*[^=\n]+?\s*={1," + str(level) + r"}\s*$", rest, re.M)
        sec = rest[:nxt.start()] if nxt else rest
        for table in _extract_tables(sec):
            headers, grid = _parse_wikitable(table)
            teams = _rows_to_teams(headers, grid)
            if len(teams) >= 4:
                return teams
    # Fallback: some pages place a usable team/stadium table without a recognized heading.
    return []


def _parse_table_rows(table):
    """Parse a wikitable into rows of cells (header flag, attrs, raw, colspan, rowspan)."""
    rows_raw = []
    cur = []
    for line in table.split("\n"):
        ls = line.strip()
        if ls.startswith("{|") or ls.startswith("|}") or ls.startswith("|+"):
            continue
        if ls.startswith("|-"):
            if cur:
                rows_raw.append(cur)
            cur = []
            continue
        if ls.startswith("!") or ls.startswith("|"):
            cur.append(ls)
    if cur:
        rows_raw.append(cur)
    out_rows = []
    for lines in rows_raw:
        cells = []
        for ln in lines:
            is_header = ln.startswith("!")
            body = ln[1:]
            parts = _split_cells(body, r"!!|\|\|") if is_header else _split_cells(body, r"\|\|")
            for p in parts:
                attrs = ""
                content = p
                db = 0; ds = 0; k = 0
                while k < len(p):
                    two = p[k:k+2]
                    if two == "{{": db += 1; k += 2; continue
                    if two == "}}": db -= 1; k += 2; continue
                    if two == "[[": ds += 1; k += 2; continue
                    if two == "]]": ds -= 1; k += 2; continue
                    if p[k] == "|" and db == 0 and ds == 0:
                        attrs = p[:k]; content = p[k+1:]; break
                    k += 1
                cs = re.search(r"colspan\s*=\s*\"?(\d+)", attrs, re.I)
                rs = re.search(r"rowspan\s*=\s*\"?(\d+)", attrs, re.I)
                cells.append({"header": is_header, "attrs": attrs.strip(), "raw": content.strip(),
                              "colspan": int(cs.group(1)) if cs else 1,
                              "rowspan": int(rs.group(1)) if rs else 1})
        if cells:
            out_rows.append(cells)
    return out_rows


GENERIC_TEAM_HEADERS = {"team", "club", "teams", "clubs", "stadium", "venue", "capacity", "location", "place", "city", "rank", "pos", "notes", "arena", "ground"}


def parse_horizontal_venues(text):
    """Parse 'venue card' tables where each column is a club (Swiss/Scottish/Russian/Saudi style)."""
    teams = {}
    order = []
    for table in _extract_tables(text):
        rows = _parse_table_rows(table)
        if len(rows) < 2:
            continue
        cards = None
        pending = {}
        for cells in rows:
            # expand row into columns (handling colspan and rowspan)
            expanded = []  # list of (col, cell)
            col = 0
            ci = 0
            row = []
            guard = 0
            while (ci < len(cells) or any(v[0] > 0 for v in pending.values())) and guard < 500:
                guard += 1
                while col in pending and pending[col][0] > 0:
                    pc = pending[col][1]
                    pending[col] = (pending[col][0] - 1, pc)
                    row.append((col, pc))
                    col += 1
                if ci >= len(cells):
                    # fill remaining pending columns only
                    if not any(v[0] > 0 for v in pending.values()):
                        break
                    col += 1
                    continue
                c = cells[ci]; ci += 1
                for _k in range(c["colspan"]):
                    row.append((col, c))
                    if c["rowspan"] > 1:
                        pending[col] = (c["rowspan"] - 1, c)
                    col += 1
            if not row:
                continue
            # Is this a team header row?
            uniq = []
            seen_ids = set()
            for col_i, c in row:
                if id(c) in seen_ids:
                    continue
                seen_ids.add(id(c))
                uniq.append((col_i, c))
            team_cells = []
            for col_i, c in uniq:
                raw = c["raw"]
                if "location map" in raw.lower() or "{{location" in raw.lower():
                    continue
                target, display = first_wikilink(raw)
                if not target or target.startswith("File:") or target.startswith("Image:"):
                    continue
                if _norm_header(display or target) in GENERIC_TEAM_HEADERS:
                    continue
                # cell column span
                end_col = col_i
                for cc, cc_cell in row:
                    if cc_cell is c:
                        end_col = max(end_col, cc)
                team_cells.append((col_i, end_col, c))
            is_team_header = len(team_cells) >= 2 and all(c["header"] for _, _, c in team_cells) and len(uniq) == len(team_cells)
            if is_team_header:
                cards = []
                for col_i, end_col, c in team_cells:
                    target, display = first_wikilink(c["raw"])
                    target = target.split("#")[0].strip()
                    if not target or target in teams:
                        # still create a card placeholder that won't be stored
                        card = {"article": target, "name": display or target, "city": "", "stadium": "", "capacity": 0, "_dup": True}
                    else:
                        card = {"article": target, "name": display or target, "city": "", "stadium": "", "capacity": 0}
                        teams[target] = card
                        order.append(target)
                    card["_cols"] = (col_i, end_col)
                    cards.append(card)
                continue
            if not cards:
                continue
            # Data row: assign overlapping cell to each card.
            for card in cards:
                if card.get("_dup"):
                    continue
                c0, c1 = card["_cols"]
                chosen = None
                for col_i, c in row:
                    if c0 <= col_i <= c1:
                        chosen = c
                        break
                if chosen is None:
                    continue
                raw = chosen["raw"]
                low = raw.lower()
                if "location map" in low or "{{location" in low:
                    continue
                if re.search(r"\[\[\s*(?:File|Image)\s*:", raw, re.I):
                    # image-only cell (or image with caption)
                    txt = clean_wiki(raw)
                    if not txt:
                        continue
                if "capacity" in low:
                    cap = _parse_capacity(raw)
                    if cap > 0:
                        card["capacity"] = cap
                    continue
                txt = clean_wiki(raw)
                if not txt or re.fullmatch(r"[\d\s,\.]+", txt):
                    continue
                if not card["stadium"]:
                    card["stadium"] = re.sub(r"\s*\d+px\s*$", "", txt).strip()
                elif not card["city"]:
                    card["city"] = txt.split("(")[0].strip()
        # cleanup
    for k in order:
        teams[k].pop("_cols", None)
        teams[k].pop("_dup", None)
    return [teams[k] for k in order]


def parse_loose_team_tables(text):
    """Fallback parser for stadium tables whose header cells sit on separate
    lines (! Team / ! Location ...). Scans rows of each wikitable and keeps
    rows whose first cell links to a club article."""
    best = []
    for table in _extract_tables(text):
        rows = _parse_table_rows(table)
        out = []
        seen = set()
        for cells in rows:
            if not cells or cells[0]["header"]:
                continue
            raw = cells[0]["raw"]
            if raw.startswith("{") or raw.lower().strip() in ("team", "club"):
                continue
            target, display = first_wikilink(raw)
            team_cell_idx = 0
            if not target:
                # Common league-table shape: rank | team | ...
                if len(cells) > 1:
                    c0 = clean_wiki(cells[0]["raw"]).strip().lower()
                    if re.fullmatch(r"\d{1,2}[.\)]?|[–\-—]", c0 or ""):
                        target, display = first_wikilink(cells[1]["raw"])
                        team_cell_idx = 1
            if not target:
                continue
            target = target.split("#")[0].strip()
            if target.startswith("File:") or target.startswith("Image:") or target in seen:
                continue
            if len(cells) < team_cell_idx + 2:
                # still allow if there is at least the team cell
                if len(cells) <= team_cell_idx:
                    continue
            seen.add(target)
            def _cell(i):
                if i >= len(cells):
                    return ""
                v = clean_wiki(cells[i]["raw"])
                v = re.sub(r"\s*\d+px\s*$", "", v)
                return v.strip()
            base = team_cell_idx
            city = _cell(base + 1)
            stadium = _cell(base + 2) if len(cells) > base + 2 else ""
            if stadium.lower().startswith("capacity"):
                stadium = ""
            cap = 0
            # Prefer explicit capacity column (base+3), but fall back to any cell with a plausible capacity.
            if len(cells) > base + 3:
                cap = _parse_capacity(cells[base + 3]["raw"])
            if cap == 0:
                for i in range(base + 1, len(cells)):
                    v = _parse_capacity(cells[i]["raw"])
                    if v > cap:
                        cap = v
            out.append({"article": target, "name": (display or target).strip(), "city": city.split("(")[0].strip(),
                        "stadium": stadium, "capacity": cap})
        if len(out) > len(best):
            best = out
    return best


def parse_sports_table_names(text):
    """Extract club links from {{#invoke:sports table|...|name_XXX=[[Club|Display]]}}."""
    out = []
    seen = set()
    # Common param names: name_XXX, team_XXX, club_XXX (seen in sports table / league table invokes).
    for m in re.finditer(r"\|\s*(?:name|team|club)_([A-Za-z0-9_]+)\s*=\s*([^\n]+)", text, re.I):
        key = m.group(1).strip().lower()
        if key in {"width", "order", "header", "link", "template", "notes"}:
            continue
        raw = m.group(2).strip().rstrip("}")
        target, display = first_wikilink(raw)
        if not target:
            continue
        target = target.split("#")[0].strip()
        if target.startswith("File:") or target.startswith("Image:") or target in seen:
            continue
        # skip obvious non-club links
        if target.lower().startswith("template:") or target.lower().startswith("module:"):
            continue
        seen.add(target)
        out.append({"article": target, "name": (display or target).strip(), "city": "", "stadium": "", "capacity": 0})
    return out


def parse_teams_from_any_table(text):
    """Fallback: scan every wikitable on the page for a team/stadium table."""
    best = []
    for table in _extract_tables(text):
        headers, grid = _parse_wikitable(table)
        teams = _rows_to_teams(headers, grid)
        if len(teams) > len(best):
            best = teams
    return best


# ---------------------------------------------------------------- squad parser

SQUAD_HEADING = re.compile(
    r"^(=+)\s*(Current squad|Current senior squad|Current first[- ]team squad|First[- ]team squad|First team squad|First team|Senior squad|Senior team squad|Senior team|Squad|Players|Current players|Current team|Men's first[- ]team squad|Roster|Current roster|First[- ]team roster|Team roster|Playing squad)\s*\1\s*$",
    re.M | re.I,
)
BAD_SECTION = re.compile(
    r"loan|women'?s|under[- ]?\d|u-?\d\d|academy|youth|former|reserve|notable|staff|coach|manager|honours?|records?|futsal|b team|development|retired|legends?",
    re.I,
)
FS_START = re.compile(
    r"\{\{\s*(?:Fs\s+start|Fs2\s+start|football\s+squad\s+start|football\s+squad2\s+start|Efs\s+start|nat\s+fs\s+start|nat\s+fs\s+g\s+start)\b",
    re.I,
)
FS_END = re.compile(
    r"\{\{\s*(?:Fs\s+end|Fs2\s+end|football\s+squad\s+end|football\s+squad2\s+end|Efs\s+end|nat\s+fs\s+end|nat\s+fs\s+g\s+end)\b",
    re.I,
)


def _heading_chain(text, pos):
    """Return the list of heading texts active at pos."""
    hs = [m for m in re.finditer(r"^(=+)\s*([^=\n]+?)\s*\1\s*$", text[:pos], re.M)]
    chain = []
    for m in hs:
        chain.append(m.group(2))
    return chain


def _normalize_pos(raw):
    p = clean_wiki(raw).upper().strip()
    p = re.sub(r"[^A-Z/ ]", "", p).strip()
    if not p:
        return ""
    # common exact/alias forms
    if p in ("GK", "GOALKEEPER", "GKP", "POR"):
        return "GK"
    if p in ("DF", "DEFENDER", "DEF"):
        return "DF"
    if p in ("MF", "MIDFIELDER", "MID"):
        return "MF"
    if p in ("FW", "FORWARD", "ST", "STRIKER", "ATT"):
        return "FW"
    # map common role codes to coarse position buckets (no fabrication, just normalization)
    df_codes = {"CB", "LB", "RB", "LWB", "RWB", "WB", "SW", "FB", "CD"}
    mf_codes = {"CM", "DM", "AM", "RM", "LM", "CDM", "CAM", "CMF", "DMF", "AMF", "WM"}
    fw_codes = {"CF", "SS", "LW", "RW", "WF", "LWF", "RWF"}
    # take first token if multiple (e.g. "MF/DF")
    for tok in re.split(r"[/\s,]+", p):
        if not tok:
            continue
        if tok in ("GK",):
            return "GK"
        if tok in df_codes or tok == "DF":
            return "DF"
        if tok in mf_codes or tok == "MF":
            return "MF"
        if tok in fw_codes or tok == "FW":
            return "FW"
    # fallback by prefix
    if p.startswith("GK"):
        return "GK"
    if p.startswith("D"):
        return "DF"
    if p.startswith("M"):
        return "MF"
    if p.startswith("F") or p.startswith("S"):
        return "FW"
    return ""


def _parse_player_name(raw):
    link = None
    sm = re.search(r"\{\{\s*sort\s*name\s*\|([^{}]*)\}\}", raw, re.I)
    if sm:
        sp = [x.strip() for x in sm.group(1).split("|")]
        if len(sp) >= 3 and sp[2]:
            # {{sortname|First|Last|dab}} or {{sortname|First|Last|Article|...}}
            name = (sp[0] + " " + sp[1]).strip()
            link = sp[2]
        elif len(sp) >= 2:
            name = (sp[0] + " " + sp[1]).strip()
        else:
            name = sp[0] if sp else ""
    else:
        # prefer the displayed name but keep the target as link
        lm = re.search(r"\[\[([^|\]#]+)(?:#[^|\]]*)?(?:\|([^\]]*))?\]\]", raw)
        if lm:
            link = lm.group(1).strip()
            name = clean_wiki(lm.group(2) or lm.group(1))
        else:
            name = clean_wiki(raw)
    name = re.sub(r"\s*\((?:footballer|football|soccer|[^)]*born\s+\d{4}[^)]*)\)\s*$", "", name, flags=re.I).strip()
    name = re.sub(r"\s+", " ", name).strip()
    if name in {"", "-", "—", "–", "?"}:
        return "", None
    return name, link


def _parse_fs_block(block):
    players = []
    # Common player template names across English Wikipedia football pages.
    player_tpl_re = (
        r"Fs\s+player2?|Fs2\s+player2?|football\s+squad\s+player2?|"
        r"football\s+squad2\s+player|Efs\s+player|nat\s+fs\s+player|nat\s+fs\s+g\s+player|"
        r"Fs\s+mid2?|Fs2\s+mid2?"
    )
    for _, _, inner in find_templates(block, player_tpl_re):
        parts = split_params(inner)
        params = {}
        anon = []
        for p in parts[1:]:
            if "=" in p:
                k, v = p.split("=", 1)
                params[k.strip().lower()] = v.strip()
            else:
                anon.append(p.strip())
        # skip section markers like Fs mid / Fs blank column that don't represent players
        tname = parts[0].strip().lower() if parts else ""
        if "mid" in tname or "blank" in tname:
            # Fs mid sometimes carries no player; only keep if there's a real name param
            if not (params.get("name") or params.get("player") or params.get("playername")):
                continue

        name_raw = params.get("name") or params.get("player") or params.get("playername") or ""
        name, link = _parse_player_name(name_raw)
        if not name or len(name) > 60:
            continue

        other = clean_wiki(params.get("other", "") or params.get("notes", ""))
        # Loan detection from explicit fields/notes. Keep this conservative (only real loan markers).
        if re.search(r"\b(?:out on loan|loaned (?:out|to)|on loan(?:\s+(?:at|to|from))?)\b", other, re.I):
            continue
        # Some pages mark loan in the name field via parenthesis text; do not drop the player, but note is not fabricated.
        # Number
        no_raw = clean_wiki(params.get("no", "") or params.get("num", "") or params.get("number", "") or params.get("squadnumber", "")).strip()
        m_no = re.search(r"\d+", no_raw)
        no = int(m_no.group(0)) if m_no and m_no.group(0).isdigit() else 0
        if no < 0 or no > 99:
            # keep as 0 if implausible
            if no > 999:
                no = 0
        pos = _normalize_pos(params.get("pos", "") or params.get("position", ""))
        nat = clean_wiki(params.get("nat", "") or params.get("nation", "") or params.get("nationality", "")).upper()
        nat = re.sub(r"[^A-Z]", "", nat)[:3]
        players.append({"no": no, "pos": pos, "nat": nat, "name": name, "other": other, "link": link})
    return players


def _extract_squad_from_table(table):
    headers, grid = _parse_wikitable(table)
    if not headers:
        return []
    norm = [_norm_header(h) for h in headers]

    def col_idx(exact, prefix=()):
        for i, h in enumerate(norm):
            if h in exact:
                return i
        for i, h in enumerate(norm):
            for p in prefix:
                if h.startswith(p):
                    return i
        return -1

    c_name = col_idx(("name", "player", "player name"), ("name", "player"))
    c_no = col_idx(("no", "no.", "number", "squad number", "shirt number", "#"), ("no", "number", "squad"))
    c_pos = col_idx(("pos", "position", "role"), ("pos", "position"))
    c_nat = col_idx(("nat", "nation", "nationality", "nat."), ("nat", "nation"))
    if c_name < 0:
        return []
    # Require at least one supporting squad column to avoid random tables.
    if c_no < 0 and c_pos < 0 and c_nat < 0:
        return []

    players = []
    seen = set()
    for row in grid:
        if len(row) <= c_name:
            continue
        raw_name = row[c_name]["raw"]
        name, link = _parse_player_name(raw_name)
        if not name or len(name) > 60:
            continue
        key = (link or name.lower())
        if key in seen:
            continue
        seen.add(key)
        no = 0
        if 0 <= c_no < len(row):
            m_no = re.search(r"\d+", clean_wiki(row[c_no]["raw"]))
            if m_no:
                try:
                    no = int(m_no.group(0))
                except Exception:
                    no = 0
        pos = _normalize_pos(row[c_pos]["raw"]) if 0 <= c_pos < len(row) else ""
        nat = ""
        if 0 <= c_nat < len(row):
            nat_raw = row[c_nat]["raw"]
            # flag templates often encode country code as {{flagicon|XXX}} or {{fb|XXX}}
            fm = re.search(r"\{\{\s*(?:flagicon|fb|fba|flag)\s*\|\s*([A-Za-z]{2,3})", nat_raw, re.I)
            if fm:
                nat = fm.group(1).upper()
            else:
                nat = re.sub(r"[^A-Z]", "", clean_wiki(nat_raw).upper())[:3]
        players.append({"no": no, "pos": pos, "nat": nat, "name": name, "other": "", "link": link})
    return players


def parse_squad_table_fallback(text):
    """Fallback for pages where current squad is a plain wikitable (no Fs templates)."""
    best = ([], None)
    for m in re.finditer(r"^(=+)\s*([^=\n]+?)\s*\1\s*$", text, re.M):
        heading = m.group(2).strip()
        if not SQUAD_HEADING.match(m.group(0).strip()):
            continue
        if BAD_SECTION.search(heading):
            continue
        level = len(m.group(1))
        start = m.end()
        rest = text[start:]
        nxt = re.search(r"^={1," + str(level) + r"}\s*[^=\n]+?\s*={1," + str(level) + r"}\s*$", rest, re.M)
        sec = rest[:nxt.start()] if nxt else rest
        for table in _extract_tables(sec):
            players = _extract_squad_from_table(table)
            if len(players) > len(best[0]):
                best = (players, heading)
        # also accept if we got a decent squad from this heading
        if len(best[0]) >= 10:
            return best
    # last resort: any table on page that looks like a squad table (very conservative)
    if len(best[0]) < 8:
        for table in _extract_tables(text):
            players = _extract_squad_from_table(table)
            # require strong squad signal
            if len(players) >= 12 and sum(1 for p in players if p.get("pos")) >= 6:
                if len(players) > len(best[0]):
                    best = (players, None)
    return best


def parse_squad(text):
    """Find the current first-team squad block -> (players, heading_used)."""
    candidates = []
    for m in FS_START.finditer(text):
        start = m.start()
        endm = FS_END.search(text, start)
        if not endm:
            continue
        block = text[start:endm.end()]
        # nearest headings before the block
        hs = [mm for mm in re.finditer(r"^(=+)\s*([^=\n]+?)\s*\1\s*$", text[:start], re.M)]
        nearest = [mm.group(2).strip() for mm in hs[-3:]]
        # Skip if any nearby heading indicates non-first-team / non-current context.
        if any(BAD_SECTION.search(h) for h in nearest[-2:]):
            continue
        players = _parse_fs_block(block)
        if not players:
            continue
        # score by heading match + player count
        hscore = 0
        if hs and SQUAD_HEADING.match(hs[-1].group(0).strip()):
            hscore = 2
        elif any(SQUAD_HEADING.match(mm.group(0).strip()) for mm in hs[-3:]):
            hscore = 1
        # slight penalty for suspiciously tiny "squad" blocks when no heading match
        if hscore == 0 and len(players) < 8:
            hscore = -1
        candidates.append((hscore, len(players), players, nearest[-1] if nearest else None))
    if not candidates:
        # Fallback: some pages use a plain wikitable roster without Fs templates.
        # We only parse tables that clearly look like squad lists.
        players, heading = parse_squad_table_fallback(text)
        return players, heading
    # Prefer squad-heading blocks; among them the one with a realistic size (>= 14), else the first.
    candidates.sort(key=lambda c: (-c[0], -min(c[1], 40)))
    for c in candidates:
        if c[0] >= 0 and c[1] >= 12:
            return c[2], c[3]
    # fall back to the best available, but avoid obviously bad tiny no-heading blocks
    for c in candidates:
        if c[0] >= 0:
            return c[2], c[3]
    return candidates[0][2], candidates[0][3]
