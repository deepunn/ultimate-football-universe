# ASSET CATALOG

Inventory of shipped assets in `godot/assets/` and `godot/data/`, with provenance and licence status. For full attribution text see `ATTRIBUTION.md`; per-file photo records are in `docs/commons_photo_attribution.tsv`.

Last audited: 2026-12-26 (local working tree; Android export not run locally - see `TEST_REPORT.md`).

## Summary

| Asset group | Location | Count | Size (approx.) | Source | Licence status |
|---|---|---|---:|---|---|
| Real-world database | `godot/data/world_real.json` | 1 JSON | 3.1 MB | English Wikipedia 2026-27 pages + Wikidata DOB; generated fill | CC BY-SA 4.0 derivative; generated fields are game data, see `ATTRIBUTION.md` |
| Country flags | `godot/assets/flags/*.png` | 124 PNG (80 px wide) | 504 KB | Flagcdn | Public-domain / free national symbols, source noted |
| Player portraits | `godot/assets/portraits/*.jpg` | 13 JPG | 4.9 MB | Wikimedia Commons (13 files) | CC BY 4.0 (2), CC BY-SA 4.0 (10), CC BY-SA 3.0 AT (1); per-file TSV |
| Fonts | `godot/assets/fonts/*.ttf` | 8 TTF (Barlow + Barlow Condensed) | 856 KB | Barlow Project Authors | SIL OFL 1.1; licence texts in `godot/assets/licenses/` |
| Audio cues | `godot/assets/audio/*.wav` | 14 WAV | 46 MB | Original procedural synthesis (`tools/gen_audio.py`) | Original work |
| Textures / key art / icons | `godot/assets/textures/*.png` | 11 PNG | 15 MB | Original procedural generation (`godot/tools/`) | Original work |
| 3D geometry | runtime GDScript | n/a | 0 | Original procedural geometry | Original work |
| Club crests | runtime `ClubCrest` | n/a | 0 | Procedural from club colours/name (no real logos) | Original work |
| 2.5D match figures | runtime `match_2d.gd` | n/a | 0 | Procedural stylised figures, Taso-card-style deterministic looks | Original work; not real likenesses |

## Database

- **File:** `godot/data/world_real.json` (compact JSON, 124 countries / 166 leagues / 2,517 clubs / 62,915 players).
- **Build pipeline:** `tools/build_realdata.py` using `tools/realdata_lib.py` and `tools/resolve_leagues.py`; candidate league pool in `tools/leagues_extended.json` (180 resolved candidates, 136 countries) and caches in `/tmp/realdata/` (not shipped).
- **Honest status:** 2,221 clubs carry scraped real squads; 57,889 real players; 5,026 generated players fill short/empty squads to 16 and ensure a goalkeeper; 17,296 ages come from Wikidata DOB, rest estimated. Still short of the 158 / 298 / 4,393 target; no data was invented to pad counts.
- **Player tuple format:** `[first, last, nationality, position, shirt, age]`; club objects carry colours, stadium, capacity, reputation and squad list. Attributes/ratings/values are generated at runtime from a seed and are not claims about real people.

## Flags

- **Path:** `godot/assets/flags/<code>.png`, lowercase database country codes; 124 files for 124 database countries (verified 1:1 mapping on 2026-12-26).
- **Notable mapping:** Nicaragua uses `nca.png` to avoid colliding with Northern Ireland `ni.png`; England `en.png`, Wales `wl.png`, Scotland-specific codes are not present because they are not separate DB countries.
- **Source:** Flagcdn (`https://flagcdn.com`), 80 px wide PNGs.
- Used in new-career country selector, career top bar and match/competition headers.

## Player portraits

13 real, freely licensed photographs mapped to player IDs. Each row in `docs/commons_photo_attribution.tsv` records Commons title, licence, artist, credit, source URL and local path.

| Local file | Player (DB id suffix) | Licence | Author |
|---|---|---|---|
| `us_l1_c12_lionel_messi.jpg` | Lionel Messi | CC BY 4.0 | Hossein Zohrevand |
| `en_l1_c15_erling_haaland.jpg` | Erling Haaland | CC BY 4.0 | Jahrenvisuals |
| `es_l1_c16_kylian_mbapp.jpg` | Kylian Mbappé | CC BY-SA 4.0 | Bryan Berlin |
| `tr_l1_c18_mohamed_salah.jpg` | Mohamed Salah | CC BY-SA 4.0 | Bryan Berlin |
| `es_l1_c16_jude_bellingham.jpg` | Jude Bellingham | CC BY-SA 4.0 | Bryan Berlin |
| `es_l1_c04_lamine_yamal.jpg` | Lamine Yamal | CC BY-SA 4.0 | Bryan Berlin |
| `it_l1_c14_kevin_de_bruyne.jpg` | Kevin De Bruyne | CC BY-SA 4.0 | Bryan Berlin |
| `en_l1_c14_virgil_van_dijk.jpg` | Virgil van Dijk | CC BY-SA 3.0 AT | Ailura |
| `de_l1_c15_harry_kane.jpg` | Harry Kane | CC BY-SA 4.0 | Bryan Berlin |
| `us_l1_c05_robert_lewandowski.jpg` | Robert Lewandowski | CC BY-SA 4.0 | Bryan Berlin |
| `es_l1_c16_vinicius_junior.jpg` | Vinícius Júnior | CC BY-SA 4.0 | Bryan Berlin |
| `sa_l1_c12_cristiano_ronaldo.jpg` | Cristiano Ronaldo | CC BY-SA 4.0 | Bryan Berlin |
| `en_l1_c16_bruno_fernandes.jpg` | Bruno Fernandes | CC BY-SA 4.0 | Bryan Berlin |

- Tool: `tools/import_commons_photos.py` (queries Commons API, rejects licences outside CC BY / CC BY-SA / CC0 / PD, appends to TSV).
- A local `/tmp/test_messi.jpg` test row was removed from the TSV; only bundled files are listed.
- Real photos are never mixed with AI-generated faces. Procedural 2.5D players are illustrations for in-match animation, not photo likenesses.
- Remaining players have no portrait and use the existing placeholder treatment.

## Fonts

`godot/assets/fonts/`: Barlow Regular/Medium/SemiBold/Bold, Barlow Condensed Medium/SemiBold/Bold/ExtraBold. SIL OFL 1.1; licence files in `godot/assets/licenses/`. Used by the global `UI` theme (`UI.bold_font()` etc.).

## Audio

14 original WAV cues synthesised by `tools/gen_audio.py`, in `godot/assets/audio/`: `stadium_ambience`, `crowd_chant`, `crowd_goal`, `crowd_boo`, `rain_loop`, `menu_theme`, `whistle_short`, `whistle_long`, `ball_kick`, `net_swish`, `post_hit`, `victory_sting`, `ui_click`, `ui_hover`. No third-party recordings or samples.

## Textures / key art / icons

In `godot/assets/textures/`: `pitch_grass_albedo.png`, `pitch_grass_normal.png`, `crowd_stands.png`, `glow.png`, `vignette.png`, `beam.png`, `menu_hero.png`, `icon_192.png`, `icon_432.png`, `icon_512.png`, `icon_bg_432.png`. Generated by `godot/tools/gen_textures.gd`, `godot/tools/render_hero.gd`, `godot/tools/gen_icons.gd`; no third-party photos.

## Screenshots (docs only)

`docs/screenshots/` holds historical local QA screenshots (menu, new career, dashboard, squad, player, table, match live/end, tactics, transfers, training, finances, phone, ratings, boardroom, halftime, etc.). They are documentation artifacts, not runtime assets, and may predate the latest match UI redesign; the redesigned match screen has not been re-captured on a physical device.
