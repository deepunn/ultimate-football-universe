# REALDATA 4393 Expansion Plan (No-Fabrication)

## Scope
- This document is a **planning-only** artifact for reaching the target dataset size:
  - **158 countries / 298 leagues / 4393 clubs**
- Baseline (as provided from `build_realdb_report.json` snapshot): **124 countries / 166 leagues / 2517 clubs**.
- Current candidate inventory (`tools/leagues_extended.json`): **180 league entries / 136 countries / tiers 1-5** (input list; built DB may be lower after resolution/filtering).
- Delta to target: **+34 countries, +132 leagues, +1876 clubs** (avg ~14.2 clubs/added league).
- **No fake data. No manual club invention. No commit.**

## Hard Rules (Non-Negotiable)
1. **Real sources only:** Wikipedia league-season pages/tables (same pipeline as `tools/realdata_lib.py` / `tools/build_realdata.py`) and official competition pages already used by the pipeline. No synthetic names.
2. **Only pipeline-extracted entities:** a club/league counts only if the existing resolver/build pipeline extracts it from a real source.
3. **No fabrication fallback:** if a league page has no parseable team table, roster, or stable club list, skip it (do not hand-fill).
4. **Deterministic IDs/naming:** keep existing `leagues_extended.json` schema (`country`, `tier`, `name`, `wiki_title`, optional `qid`, `_code`).
5. **Audit trail:** every added league must record source wiki title and build result (resolved/parsed/club count) in the build report.

## Source & Pipeline (already in repo)
- Source of league candidates: `tools/leagues_extended.json`.
- Wikipedia fetch/parse helpers: `tools/realdata_lib.py` (`wiki_api`, `wikitext_batch`, table/template parsing, `User-Agent: UFU-GameBuilder/1.0`).
- Build/resolution entrypoints: `tools/build_realdata.py`, `tools/resolve_leagues.py`.
- Validation artifacts: `build_realdb_report.json` (build-time report; numbers used as baseline).
- Allowed source pattern for new entries: `wiki_title` pointing to the real league page (or current season page pattern already supported by pipeline). Prefer stable league pages with "Current season/Clubs" tables.

## Gap Analysis (from current candidate inventory)
Current `leagues_extended.json` coverage (180 entries):
- UEFA (Europe): strong tier-1 base; depth exists for ENG/ESP/GER/ITA/FRA/NED/POR/SCO + selected tier-2s. Missing many tier-2/tier-3 leagues and several small UEFA members.
- CONMEBOL: all 10 members have tier 1; only ARG/BRA have lower tiers.
- CONCACAF: USA/CAN/MEX/CRC/HON/GUA/SLV/PAN/NIC/JAM/TTO/HTI/DOM/SUR/CUB/PRI present (mostly tier 1). Missing several Caribbean/Central American members and tier-2 depth.
- AFC: good tier-1 spread; limited tier-2 depth (JPN/KOR/CHN/SAU only).
- CAF: 24 countries tier 1. Missing many FIFA/CAF members and almost no tier-2.
- OFC: only New Zealand tier 1.

To reach +34 countries, add 34 real national top divisions (FIFA/continental member countries not currently in built set). To reach +132 leagues, add those 34 plus 98 lower divisions in existing/new countries.

## Prioritized Batches (concrete, real leagues)

### Batch 1 — UEFA depth (existing countries, low risk)
*Goal: +28 leagues, +0 countries, ~420 clubs. High parse success (Wikipedia tables well-structured).*
Add tier-2/tier-3 where real and parseable:
| Country | League (real) | Tier | Wiki title (candidate) | Confed |
|---|---|---:|---|---|
| Italy | Serie C | 3 | Serie C | UEFA |
| Spain | Primera Federación | 3 | Primera Federación | UEFA |
| Germany | Regionalliga (or 3. Liga feeder only if single table; else skip) | 4 | Regionalliga | UEFA |
| France | Championnat National 2 | 4 | Championnat National 2 | UEFA |
| Türkiye | TFF Second League | 3 | TFF 2. Lig | UEFA |
| Türkiye | TFF Third League | 4 | TFF 3. Lig | UEFA |
| Poland | II liga | 3 | II liga | UEFA |
| Czech Republic | Czech National Football League (2nd) already present; add Bohemian/Moravian FNL? (verify single table) | 3 | Moravian-Silesian Football League | UEFA |
| Belgium | Belgian National Division 1 | 3 | Belgian National Division 1 | UEFA |
| Austria | Austrian Regionalliga (only if single national table; else skip) | 3 | Austrian Regionalliga | UEFA |
| Switzerland | Promotion League | 3 | Swiss Promotion League | UEFA |
| Denmark | Danish 2nd Division | 3 | Danish 2nd Division | UEFA |
| Sweden | Ettan | 3 | Ettan Fotboll | UEFA |
| Norway | 2. divisjon | 3 | Norwegian Second Division | UEFA |
| Finland | Ykkösliiga | 2 | Ykkösliiga | UEFA |
| Finland | Ykkönen | 3 | Ykkönen | UEFA |
| Iceland | 1. deild karla | 2 | 1. deild karla (football) | UEFA |
| Republic of Ireland | League of Ireland First Division | 2 | League of Ireland First Division | UEFA |
| Northern Ireland | NIFL Championship | 2 | NIFL Championship | UEFA |
| Wales | Cymru North / Cymru South (only if parseable; else Cymru Alliance history pages skip) | 2 | Cymru North | UEFA |
| Slovakia | 2. Liga (Slovakia) | 2 | 2. Liga (Slovakia) | UEFA |
| Slovenia | Slovenian Second League | 2 | Slovenian Second League | UEFA |
| Bosnia and Herzegovina | First League of the Federation of BiH / First League of RS (verify structure; prefer single national second tier page) | 2 | First League of the Federation of Bosnia and Herzegovina | UEFA |
| Serbia | Serbian First League already present; add Serbian League (only if stable) | 3 | Serbian League | UEFA |
| Croatia | First Football League already present (tier2); add Second Football League | 3 | Second Football League (Croatia) | UEFA |
| Romania | Liga III (verify table) | 3 | Liga III | UEFA |
| Hungary | Nemzeti Bajnokság III (only if single table; likely fragmented -> skip) | 3 | Nemzeti Bajnokság III | UEFA |
| Greece | Gamma Ethniki (fragmented groups -> skip unless unified page) | 3 | Gamma Ethniki | UEFA |
| Cyprus | Cypriot Second Division | 2 | Cypriot Second Division | UEFA |
| Israel | Liga Alef (fragmented -> skip) | 3 | Liga Alef | UEFA |
| Azerbaijan | Azerbaijan First Division | 2 | Azerbaijan First Division | UEFA |
| Albania | Kategoria e Parë | 2 | Kategoria e Parë | UEFA |

*Execution note:* include only entries whose Wikipedia page resolves and yields a single parseable club table in a dry-run. Fragmented regional/group leagues are **defer/skip** unless parser supports groups.

### Batch 2 — UEFA new countries (country count)
*Goal: +6 countries, +6 leagues, ~72 clubs.*
| Country | League (real) | Tier | Wiki title (candidate) | Confed |
|---|---|---:|---|---|
| San Marino | Campionato Sammarinese di Calcio | 1 | Campionato Sammarinese di Calcio | UEFA |
| Liechtenstein | (no national league; clubs play in Swiss system) | - | SKIP (no real national league) | UEFA |
| Montenegro | already present | - | - | UEFA |
| Malta | already present | - | - | UEFA |
| Kosovo | already present | - | - | UEFA |
| (replacement) Latvia tier2 | Latvian First League | 2 | Latvian First League | UEFA |
| (replacement) Estonia tier2 | Esiliiga | 2 | Esiliiga | UEFA |
| (replacement) Lithuania tier2 | I Lyga | 2 | I Lyga | UEFA |

*Country-count adjustment:* UEFA has limited missing FIFA members with parseable national leagues; San Marino is the main missing one. Remaining country delta must come from AFC/CAF/CONCACAF/OFC/CONMEBOL (see Batches 3-5). Add the 3 Baltic tier-2 leagues here for depth (counted in league delta).

### Batch 3 — AFC expansion (countries + depth)
*Goal: +10 countries, +18 leagues, ~240 clubs.*
New countries (real top divisions):
| Country | League (real) | Tier | Wiki title (candidate) | Confed |
|---|---|---:|---|---|
| Bangladesh | Bangladesh Premier League (football) | 1 | Bangladesh Premier League (football) | AFC |
| Cambodia | Cambodian Premier League | 1 | Cambodian Premier League | AFC |
| Laos | Lao League 1 | 1 | Lao League 1 | AFC |
| Myanmar | Myanmar National League | 1 | Myanmar National League | AFC |
| Maldives | Dhivehi Premier League | 1 | Dhivehi Premier League | AFC |
| Nepal | Martyr's Memorial A-Division League | 1 | Martyr's Memorial A-Division League | AFC |
| Pakistan | Pakistan Premier League | 1 | Pakistan Premier League | AFC |
| Sri Lanka | Sri Lanka Super League | 1 | Sri Lanka Super League | AFC |
| Afghanistan | Afghanistan Champions League | 1 | Afghanistan Champions League | AFC |
| Yemen | Yemeni League | 1 | Yemeni League | AFC |

Depth (existing AFC countries):
| Country | League (real) | Tier | Wiki title (candidate) | Confed |
|---|---|---:|---|---|
| Iran | Azadegan League | 2 | Azadegan League | AFC |
| Saudi Arabia | Saudi Second Division League | 3 | Saudi Second Division League | AFC |
| Qatar | Qatari Second Division | 2 | Qatari Second Division | AFC |
| UAE | UAE First Division League | 2 | UAE First Division League | AFC |
| Thailand | Thai League 2 | 2 | Thai League 2 | AFC |
| Vietnam | V.League 2 | 2 | V.League 2 | AFC |
| Indonesia | Liga 2 (Indonesia) | 2 | Liga 2 (Indonesia) | AFC |
| Malaysia | Malaysia M3 League (only if single table) / Malaysia Premier League (historical name check) | 2 | Malaysia A1 Semi-Pro League | AFC |

*Note:* verify current Wikipedia title names (some leagues renamed recently). Use resolver to confirm.

### Batch 4 — CAF expansion (countries + depth)
*Goal: +10 countries, +16 leagues, ~240 clubs.*
New countries (real top divisions):
| Country | League (real) | Tier | Wiki title (candidate) | Confed |
|---|---|---:|---|---|
| Benin | Benin Premier League | 1 | Benin Premier League | CAF |
| Togo | Togolese Championnat National | 1 | Togolese Championnat National | CAF |
| Niger | Super Ligue (Niger) | 1 | Super Ligue (Niger) | CAF |
| Congo | Congo Premier League | 1 | Congo Premier League | CAF |
| Mauritania | Super D1 | 1 | Super D1 | CAF |
| Sierra Leone | Sierra Leone National Premier League | 1 | Sierra Leone National Premier League | CAF |
| Liberia | Liberian First Division | 1 | Liberian First Division | CAF |
| Gambia | GFA League First Division | 1 | GFA League First Division | CAF |
| Madagascar | Madagascar Pro League | 1 | Madagascar Pro League | CAF |
| Cape Verde | Cape Verdean Football Championship | 1 | Cape Verdean Football Championship | CAF |

Depth (existing CAF countries):
| Country | League (real) | Tier | Wiki title (candidate) | Confed |
|---|---|---:|---|---|
| Egypt | Egyptian Second Division A | 2 | Egyptian Second Division A | CAF |
| Morocco | Botola 2 | 2 | Botola 2 | CAF |
| Algeria | Algerian Ligue 2 | 2 | Algerian Ligue 2 | CAF |
| Tunisia | Tunisian Ligue Professionnelle 2 | 2 | Tunisian Ligue Professionnelle 2 | CAF |
| South Africa | National First Division | 2 | National First Division | CAF |
| Nigeria | Nigeria National League | 2 | Nigeria National League | CAF |

*Risk:* some CAF league Wikipedia pages have inconsistent tables. Dry-run mandatory; skip on parse failure.

### Batch 5 — CONCACAF / CONMEBOL / OFC (countries + depth)
*Goal: +8 countries, +14 leagues, ~170 clubs.*
New countries:
| Country | League (real) | Tier | Wiki title (candidate) | Confed |
|---|---|---:|---|---|
| Guyana | GFF Elite League | 1 | GFF Elite League | CONCACAF |
| Barbados | Barbados Premier League | 1 | Barbados Premier League | CONCACAF |
| Antigua and Barbuda | Antigua and Barbuda Premier Division | 1 | Antigua and Barbuda Premier Division | CONCACAF |
| Saint Kitts and Nevis | SKNFA Premier League | 1 | SKNFA Premier League | CONCACAF |
| Bermuda | Bermudian Premier Division | 1 | Bermudian Premier Division | CONCACAF |
| Belize | Premier League of Belize | 1 | Premier League of Belize | CONCACAF |
| Curaçao | Curaçao Promé Divishon | 1 | Curaçao Promé Divishon | CONCACAF |
| Solomon Islands | Solomon Islands S-League | 1 | Solomon Islands S-League | OFC |

Depth:
| Country | League (real) | Tier | Wiki title (candidate) | Confed |
|---|---|---:|---|---|
| Costa Rica | Liga de Ascenso (Costa Rica) | 2 | Liga de Ascenso (Costa Rica) | CONCACAF |
| Honduras | Honduran Liga Nacional de Ascenso | 2 | Honduran Liga Nacional de Ascenso | CONCACAF |
| Guatemala | Primera División de Ascenso | 2 | Primera División de Ascenso | CONCACAF |
| Jamaica | JFF Championship (tier 2; verify) | 2 | Jamaica Premier League (only tier 1 exists reliably) | CONCACAF |
| Colombia | Categoría Primera B | 2 | Categoría Primera B | CONMEBOL |
| Chile | Primera B de Chile | 2 | Primera B de Chile | CONMEBOL |
| Ecuador | Ecuadorian Serie B | 2 | Ecuadorian Serie B | CONMEBOL |
| Peru | Liga 2 (Peru) | 2 | Liga 2 (Peru) | CONMEBOL |
| Uruguay | Uruguayan Segunda División | 2 | Uruguayan Segunda División | CONMEBOL |
| Paraguay | Paraguayan División Intermedia | 2 | Paraguayan División Intermedia | CONMEBOL |

*Note:* replace Jamaica tier-2 candidate with another verified CONCACAF tier-2 (e.g., El Salvador Segunda División / Panama Liga Prom) only after dry-run confirms a parseable table. Do not guess.

### Batch 6 — Americas/Asia depth (club-count push)
*Goal: +0 countries, +30 leagues, ~430 clubs.*
| Country | League (real) | Tier | Wiki title (candidate) | Confed |
|---|---|---:|---|---|
| Brazil | Campeonato Brasileiro Série D | 4 | Campeonato Brasileiro Série D | CONMEBOL |
| Argentina | Torneo Federal A | 3 | Torneo Federal A | CONMEBOL |
| Mexico | Liga Premier de México (Serie A) | 3 | Liga Premier de México | CONCACAF |
| USA | USL League One | 3 | USL League One | CONCACAF |
| USA | MLS Next Pro (only if club list parseable; may be MLS reserve-heavy) | 3 | MLS Next Pro | CONCACAF |
| Colombia | (none reliable below B) | - | SKIP | CONMEBOL |
| Japan | J3 League | 3 | J3 League | AFC |
| South Korea | K3 League | 3 | K3 League | AFC |
| China | China League Two | 3 | China League Two | AFC |
| India | I-League | 2 | I-League | AFC |
| Australia | National Premier Leagues (fragmented by state -> SKIP) | 2 | National Premier Leagues | AFC |
| Indonesia | Liga Nusantara (verify) | 3 | Liga 3 (Indonesia) | AFC |
| Iran | League 2 (Iran) (verify) | 3 | League 2 (Iran) | AFC |
| Egypt | Egyptian Second Division B (fragmented -> SKIP) | 3 | Egyptian Second Division B | CAF |
| Morocco | National (Moroccan football) | 3 | National (Moroccan football) | CAF |
| South Africa | SAFA Second Division (fragmented -> SKIP) | 3 | SAFA Second Division | CAF |
| Saudi Arabia | (covered) | - | - | AFC |
| Turkey | (covered) | - | - | UEFA |
| Spain/Italy/Germany | (covered) | - | - | UEFA |

*Batch 6 rule:* only keep leagues with a single national table. Fragmented regional/state systems are excluded unless the pipeline already supports group merging; otherwise they create noisy/partial data.

### Batch 7 — Controlled top-up to hit exact target
*Goal: +0 countries, remaining leagues/clubs to reach 158/298/4393.*
Use a ranked backlog (fill in order until target met, stop exactly when thresholds reached):
1. **UEFA tier-2/3 singles-table leagues** (highest parse reliability): e.g., `Superettan` already in? (present), add `Belarusian First League`, `Kazakhstan First League`, `Georgian Erovnuli Liga 2`, `Macedonian Second Football League`, `Montenegrin Second League`, `Armenian First League`, `Kosovo First Football League`.
2. **CONMEBOL tier-2**: `Bolivian Primera División` has no tier2? add `Copa Simón Bolívar` only if stable (often cup-format -> SKIP); prefer `Venezuelan Segunda División`.
3. **AFC tier-2**: `Hong Kong First Division League`, `Iraq Division One`, `Jordanian First Division League`, `Uzbekistan Pro League`.
4. **CAF tier-2**: `Tanzanian Championship League`, `Kenyan National Super League`, `Zambian National Division One` (verify parseability).
5. **CONCACAF tier-2**: `Liga de Expansión MX` already present; add `Canadian Soccer League` NO (not FIFA-sanctioned top pyramid) -> SKIP; use `Nicaragua Segunda División` only if parseable.

**Stop condition:** after each batch build, recompute totals from `build_realdb_report.json`. Stop adding when `countries >= 158 && leagues >= 298 && clubs >= 4393`. If clubs overshoot, prefer keeping real leagues but trim only by not adding further optional batches (never delete real extracted clubs to "fit" a number).

## Concrete Candidate Additions (initial `leagues_extended.json` entries)
The following are *candidate* entries to add (real leagues, Wikipedia titles). Add only after dry-run resolve passes:

```json
{"country":"San Marino","tier":1,"name":"Campionato Sammarinese di Calcio","wiki_title":"Campionato Sammarinese di Calcio","_code":"SM"}
{"country":"Latvia","tier":2,"name":"Latvian First League","wiki_title":"Latvian First League","_code":"LV"}
{"country":"Estonia","tier":2,"name":"Esiliiga","wiki_title":"Esiliiga","_code":"EE"}
{"country":"Lithuania","tier":2,"name":"I Lyga","wiki_title":"I Lyga","_code":"LT"}
{"country":"Finland","tier":2,"name":"Ykkösliiga","wiki_title":"Ykkösliiga","_code":"FI"}
{"country":"Iceland","tier":2,"name":"1. deild karla","wiki_title":"1. deild karla (football)","_code":"IS"}
{"country":"Republic of Ireland","tier":2,"name":"League of Ireland First Division","wiki_title":"League of Ireland First Division","_code":"IE"}
{"country":"Northern Ireland","tier":2,"name":"NIFL Championship","wiki_title":"NIFL Championship","_code":"GB-NIR"}
{"country":"Slovakia","tier":2,"name":"2. Liga (Slovakia)","wiki_title":"2. Liga (Slovakia)","_code":"SK"}
{"country":"Slovenia","tier":2,"name":"Slovenian Second League","wiki_title":"Slovenian Second League","_code":"SI"}
{"country":"Cyprus","tier":2,"name":"Cypriot Second Division","wiki_title":"Cypriot Second Division","_code":"CY"}
{"country":"Albania","tier":2,"name":"Kategoria e Parë","wiki_title":"Kategoria e Parë","_code":"AL"}
{"country":"Azerbaijan","tier":2,"name":"Azerbaijan First Division","wiki_title":"Azerbaijan First Division","_code":"AZ"}
{"country":"Italy","tier":3,"name":"Serie C","wiki_title":"Serie C","_code":"IT"}
{"country":"Spain","tier":3,"name":"Primera Federación","wiki_title":"Primera Federación","_code":"ES"}
{"country":"France","tier":4,"name":"Championnat National 2","wiki_title":"Championnat National 2","_code":"FR"}
{"country":"Poland","tier":3,"name":"II liga","wiki_title":"II liga","_code":"PL"}
{"country":"Sweden","tier":3,"name":"Ettan","wiki_title":"Ettan Fotboll","_code":"SE"}
{"country":"Denmark","tier":3,"name":"Danish 2nd Division","wiki_title":"Danish 2nd Division","_code":"DK"}
{"country":"Norway","tier":3,"name":"Norwegian Second Division","wiki_title":"Norwegian Second Division","_code":"NO"}
{"country":"Switzerland","tier":3,"name":"Promotion League","wiki_title":"Promotion League","_code":"CH"}
{"country":"Belgium","tier":3,"name":"Belgian National Division 1","wiki_title":"Belgian National Division 1","_code":"BE"}
{"country":"Bangladesh","tier":1,"name":"Bangladesh Premier League","wiki_title":"Bangladesh Premier League (football)","_code":"BD"}
{"country":"Cambodia","tier":1,"name":"Cambodian Premier League","wiki_title":"Cambodian Premier League","_code":"KH"}
{"country":"Myanmar","tier":1,"name":"Myanmar National League","wiki_title":"Myanmar National League","_code":"MM"}
{"country":"Maldives","tier":1,"name":"Dhivehi Premier League","wiki_title":"Dhivehi Premier League","_code":"MV"}
{"country":"Nepal","tier":1,"name":"Martyr's Memorial A-Division League","wiki_title":"Martyr's Memorial A-Division League","_code":"NP"}
{"country":"Pakistan","tier":1,"name":"Pakistan Premier League","wiki_title":"Pakistan Premier League","_code":"PK"}
{"country":"Sri Lanka","tier":1,"name":"Sri Lanka Super League","wiki_title":"Sri Lanka Super League","_code":"LK"}
{"country":"Afghanistan","tier":1,"name":"Afghanistan Champions League","wiki_title":"Afghanistan Champions League","_code":"AF"}
{"country":"Yemen","tier":1,"name":"Yemeni League","wiki_title":"Yemeni League","_code":"YE"}
{"country":"Laos","tier":1,"name":"Lao League 1","wiki_title":"Lao League 1","_code":"LA"}
{"country":"Iran","tier":2,"name":"Azadegan League","wiki_title":"Azadegan League","_code":"IR"}
{"country":"Qatar","tier":2,"name":"Qatari Second Division","wiki_title":"Qatari Second Division","_code":"QA"}
{"country":"UAE","tier":2,"name":"UAE First Division League","wiki_title":"UAE First Division League","_code":"AE"}
{"country":"Thailand","tier":2,"name":"Thai League 2","wiki_title":"Thai League 2","_code":"TH"}
{"country":"Vietnam","tier":2,"name":"V.League 2","wiki_title":"V.League 2","_code":"VN"}
{"country":"Indonesia","tier":2,"name":"Liga 2 (Indonesia)","wiki_title":"Liga 2 (Indonesia)","_code":"ID"}
{"country":"Benin","tier":1,"name":"Benin Premier League","wiki_title":"Benin Premier League","_code":"BJ"}
{"country":"Togo","tier":1,"name":"Togolese Championnat National","wiki_title":"Togolese Championnat National","_code":"TG"}
{"country":"Niger","tier":1,"name":"Super Ligue (Niger)","wiki_title":"Super Ligue (Niger)","_code":"NE"}
{"country":"Congo","tier":1,"name":"Congo Ligue 1","wiki_title":"Congo Ligue 1","_code":"CG"}
{"country":"Mauritania","tier":1,"name":"Super D1","wiki_title":"Super D1","_code":"MR"}
{"country":"Sierra Leone","tier":1,"name":"Sierra Leone National Premier League","wiki_title":"Sierra Leone National Premier League","_code":"SL"}
{"country":"Liberia","tier":1,"name":"LFA First Division","wiki_title":"LFA First Division","_code":"LR"}
{"country":"Gambia","tier":1,"name":"GFA League First Division","wiki_title":"GFA League First Division","_code":"GM"}
{"country":"Madagascar","tier":1,"name":"Madagascar Pro League","wiki_title":"Madagascar Pro League","_code":"MG"}
{"country":"Cape Verde","tier":1,"name":"Cape Verdean Football Championship","wiki_title":"Cape Verdean Football Championship","_code":"CV"}
{"country":"Egypt","tier":2,"name":"Egyptian Second Division A","wiki_title":"Egyptian Second Division A","_code":"EG"}
{"country":"Morocco","tier":2,"name":"Botola 2","wiki_title":"Botola 2","_code":"MA"}
{"country":"Algeria","tier":2,"name":"Algerian Ligue 2","wiki_title":"Algerian Ligue 2","_code":"DZ"}
{"country":"Tunisia","tier":2,"name":"Tunisian Ligue Professionnelle 2","wiki_title":"Tunisian Ligue Professionnelle 2","_code":"TN"}
{"country":"South Africa","tier":2,"name":"National First Division","wiki_title":"National First Division","_code":"ZA"}
{"country":"Nigeria","tier":2,"name":"Nigeria National League","wiki_title":"Nigeria National League","_code":"NG"}
{"country":"Guyana","tier":1,"name":"GFF Elite League","wiki_title":"GFF Elite League","_code":"GY"}
{"country":"Barbados","tier":1,"name":"Barbados Premier League","wiki_title":"Barbados Premier League","_code":"BB"}
{"country":"Antigua and Barbuda","tier":1,"name":"Antigua and Barbuda Premier Division","wiki_title":"Antigua and Barbuda Premier Division","_code":"AG"}
{"country":"Bermuda","tier":1,"name":"Bermudian Premier Division","wiki_title":"Bermudian Premier Division","_code":"BM"}
{"country":"Belize","tier":1,"name":"Premier League of Belize","wiki_title":"Premier League of Belize","_code":"BZ"}
{"country":"Curaçao","tier":1,"name":"Curaçao Promé Divishon","wiki_title":"Curaçao Promé Divishon","_code":"CW"}
{"country":"Solomon Islands","tier":1,"name":"Solomon Islands S-League","wiki_title":"Solomon Islands S-League","_code":"SB"}
{"country":"Colombia","tier":2,"name":"Categoría Primera B","wiki_title":"Categoría Primera B","_code":"CO"}
{"country":"Chile","tier":2,"name":"Primera B de Chile","wiki_title":"Primera B de Chile","_code":"CL"}
{"country":"Ecuador","tier":2,"name":"Ecuadorian Serie B","wiki_title":"Ecuadorian Serie B","_code":"EC"}
{"country":"Peru","tier":2,"name":"Liga 2 (Peru)","wiki_title":"Liga 2 (Peru)","_code":"PE"}
{"country":"Uruguay","tier":2,"name":"Uruguayan Segunda División","wiki_title":"Uruguayan Segunda División","_code":"UY"}
{"country":"Paraguay","tier":2,"name":"Paraguayan División Intermedia","wiki_title":"Paraguayan División Intermedia","_code":"PY"}
{"country":"Japan","tier":3,"name":"J3 League","wiki_title":"J3 League","_code":"JP"}
{"country":"South Korea","tier":3,"name":"K3 League","wiki_title":"K3 League","_code":"KR"}
{"country":"China","tier":3,"name":"China League Two","wiki_title":"China League Two","_code":"CN"}
{"country":"India","tier":2,"name":"I-League","wiki_title":"I-League","_code":"IN"}
{"country":"USA","tier":3,"name":"USL League One","wiki_title":"USL League One","_code":"US"}
{"country":"Brazil","tier":4,"name":"Campeonato Brasileiro Série D","wiki_title":"Campeonato Brasileiro Série D","_code":"BR"}
{"country":"Argentina","tier":3,"name":"Torneo Federal A","wiki_title":"Torneo Federal A","_code":"AR"}
```

> This candidate list is intentionally larger than the minimum delta to absorb dry-run skips. Only entries that resolve + parse via Wikipedia are kept.

## Execution Workflow (per batch)
1. **Select batch** (5-20 leagues max) from the candidate list.
2. **Dry-run resolve**: run resolver for only new `wiki_title`s; confirm page exists, is a football league, and contains a club/team table.
   - `python3 tools/resolve_leagues.py --input tools/leagues_extended.json --only-new` (or equivalent existing flag; if absent, run in isolated temp copy and merge back).
3. **Merge** accepted entries into `tools/leagues_extended.json` (no removals, no renames of existing IDs unless resolver requires).
4. **Build**: `python3 tools/build_realdata.py` (or project’s standard build command) to regenerate real DB + report.
5. **Verify report**: read regenerated `build_realdb_report.json` totals and per-league status.
6. **Reject** any league with 0 extracted clubs, wrong sport, duplicate club explosion, or unresolved wiki title.
7. **Commit checkpoint** only after validation passes (when commits are requested; none in this task).

## Validation Checklist (must pass before counting toward target)
- [ ] Source is real: each new league has a valid Wikipedia `wiki_title` that resolves via API.
- [ ] No fabricated clubs: club rows come only from parsed Wikipedia tables/templates.
- [ ] League is football (association football), correct country, correct tier.
- [ ] No duplicate league entry (same country+tier+wiki_title/name).
- [ ] Club count > 0 and plausible for tier (e.g., 8-30 typical; investigate outliers).
- [ ] No duplicate clubs within a league after normalization.
- [ ] Cross-league duplicates reviewed (same club in two leagues only when real relegation/promotion edge case is explained by source season; otherwise fix).
- [ ] `build_realdb_report.json` regenerated and totals updated.
- [ ] Totals checked: countries/leagues/clubs monotonically increase (no silent regressions).
- [ ] Spot-check 3 random new leagues per batch: Wikipedia page opened mentally by title, team table present (manual reviewer can verify URL `https://en.wikipedia.org/wiki/<wiki_title>`).
- [ ] Re-run build once for determinism (same counts on second run, barring Wikipedia edits).

## Risk & Mitigation
- **Wikipedia page renamed / disambiguation:** keep `wiki_title` exact; resolver should follow redirects. If ambiguous, use disambiguated title (e.g., `Bangladesh Premier League (football)`).
- **Seasonal table format differs:** parser may fail; skip league, do not hand-edit data.
- **Fragmented leagues (groups/states):** exclude unless pipeline supports grouped tables (Serie C, Brazilian Série D, some African/Asian lower tiers may be risky). Prefer single-table leagues first.
- **Club count volatility:** Wikipedia can change; pin by recording build date in report and re-running validation.
- **Country counting definition:** use report's country field normalization; verify "Türkiye/Turkey" etc. are not double-counted.

## Expected Outcome (if batches 1-5 + selected 6/7 pass)
- New countries: ~34 (UEFA +1, AFC +10, CAF +10, CONCACAF +7, OFC +1, plus buffer).
- New leagues: ~132+ candidates available, ~132 accepted after dry-run.
- New clubs: ~1876 (based on typical league sizes 10-24 clubs; actual from parser).
- Final target: **>=158 countries, >=298 leagues, >=4393 clubs**, all real-source derived.
