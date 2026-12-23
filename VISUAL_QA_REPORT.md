# Visual QA Report

Method: `tests/_shot.gd` boots the real `main.tscn` on Godot 4.8 under `xvfb-run` at 1280x800 (OpenGL3), drives the UI programmatically, and saves PNGs to `/tmp/shots/`; each screenshot is inspected manually. Latest run: v0.11.0 work.

| Shot | Screen | Verified |
|---|---|---|
| 01 | Main menu | Title, primary actions, load slots, version label readable |
| 02 | New career | Country/league/club picker, start disabled/enabled states |
| 03 | Dashboard | Next fixture, PLAY MATCH, media prompt, board target sub-line, stat cards, news |
| 04 | Squad | Header actions, every player row, sorted columns |
| 05 | Player profile | Attribute groups, condition bars, season/career stats |
| 06 | League table | All rows, user highlight |
| 07 | Match live (2D) | Pitch markings, 22 figures with kits/numbers, ball, scoreboard, ticker, controls |
| 08 | Match end | Full-time score, stats line with possession/shots/xG/MOTM, CONTINUE button |
| 09 | Tactics | Formation buttons, projected XI, sliders, auto-subs toggle text |
| 10 | Transfers | Window banner, filters, player rows with report/status, BUY/BID/SCOUT buttons |
| 11 | Training | Focus options and weekly report |
| 12 | Finances | Club ledger, personal finances |
| 13-14 | Phone / Social | App grid, social feed and posting |
| 15 | Settings | Presentation default, save slots, credits |
| 16 | Match ratings | Both teams, minutes, G/A, colour-coded rating chips, MOTM tag, substitutions, close button |
| 17 | Transfer negotiation | Negotiation card (fee + wage sliders, asking price, demand, budget, wage room), scouting notice, scouting section |
| 18 | Youth academy | Prospect table with OVR/POT/wage/value, promote/release buttons, scout quality |
| 19 | Media & Press | Board expectation card, three questions with three options, effect hints, submit button |
| 20 | Media & Press (held) | Confirmation notice, history entry with answers and effects |
| 21 | Boardroom | Confidence/budget cards, funding request buttons, facility rows with level pips and costs, 10-tab sidebar fits |
| 22 | Boardroom (funds approved) | Approval notice, updated budget and board confidence, cooldown message and disabled request buttons |
| 23 | Player profile (talk) | Relationship bar, talk outcome notice, weekly limit message, recent talks history |
| 24 | Half time | First-half score and stats line, five talk options with previews, on-pitch/bench lists with ratings, formation and tactic steppers, start-second-half button, panel fits 1280x800 |
| 25 | Half time (plan) | Talk selected, outfield substitution selected and made, undo available, status line, sent-off notice path |
| 26 | Second half | Resumed 2D match after half time with the applied talk/substitution, live scoreboard and ticking clock |
| 27 | Weather (2D) | Heavy-rain overlay drawn over the pitch and players, readable figures, fog tint subtle |

## Findings fixed during QA

- **Ratings panel opened visible** on first build because new `Control` nodes default to visible: set `visible = false` on creation.
- **Half-time lineup** did not reflect first-half substitutions; `end_lineups` added to the half result.
- **MOTM from losing side**: now prefers the best player on the winning team when within 0.2 of the top rating.
- **Long notices** (press summary, transfer/scout messages) overflowed horizontally and could push the top bar: switched to wrapped labels; toast shortened to "Press held".
- **Answer buttons** were centre-aligned with the radio mark floating mid-button: left-aligned.
- **Dashboard media line** was clipped: shortened to include only opponent and target position.
- **Sidebar** with 9 nav items needed tighter spacing (42 px buttons, 6 px gap) to fit 800 px height without scrolling; with the 10th tab (Boardroom) it is now 40 px buttons, 4 px gap.
- **Funding request buttons** stayed clickable during the cooldown; now disabled while the board is reviewing.
- **Half-time panel overflowed** 1280x800 (footer cut off): player rows shrank to 28 px with custom compact styleboxes and 12 px text, and both player lists plus the panel itself scroll.
- **Sent-off player could be picked as substitution "out"** at half time: the row is now disabled, marked SENT OFF, and both selection and confirmation reject the player.

## Known gaps

- Screenshots are desktop 1280x800 only; no 16:9/4:3 tablet or phone-resolution capture yet (see `MOBILE_UI_QA_REPORT.md`).
- 3D match shots were regenerated this pass (m1-m4 plus the half-time shot m2b); device GPU performance is still unverified.
- Weather is drawn in 2D only; the 3D view shows the conditions in the HUD but has no rain/snow particles yet.
