extends RefCounted
## Deterministic match commentary. Turns engine events into varied broadcast
## lines shared by the 2D and 3D match views. The pick is a stable hash of the
## event, so the same match always reads the same way while repeated event
## types (saves, corners, cards...) get different phrasings.

const KINDS := ["goal", "save", "miss", "yellow", "red", "offside", "corner", "freekick", "penalty", "injury", "sub", "half"]


static func line(ev: Dictionary, world, home_name: String = "Home", away_name: String = "Away", home_goals: int = 0, away_goals: int = 0) -> String:
	## A commentary line for one engine event. Falls back to the event text.
	var etype: String = str(ev.get("type", ""))
	var minute: int = int(ev.get("minute", 0))
	var team: String = str(ev.get("team", "home"))
	var team_name: String = home_name if team == "home" else away_name
	var pname := ""
	if world != null:
		var p = world.players.get(str(ev.get("player", "")))
		if p != null:
			pname = p.short_name()
	var pick: int = absi(hash("%s|%s|%d|%s" % [etype, str(ev.get("player", "")), minute, str(ev.get("text", ""))]))
	match etype:
		"goal":
			var score := "%d-%d" % [home_goals, away_goals]
			var goals := [
				"GOAL!  %s makes it %s  (%d')" % [pname, score, minute],
				"GOAL!  %s scores for %s  %s  (%d')" % [pname, team_name, score, minute],
				"GOAL!  %s finds the net  %s  (%d')" % [pname, score, minute],
			]
			return goals[pick % goals.size()]
		"save":
			var saves := [
				"%d'  Save!  %s keeps it out" % [minute, pname],
				"%d'  %s with a fine save" % [minute, pname],
				"%d'  Denied by %s" % [minute, pname],
			]
			return saves[pick % saves.size()]
		"miss":
			var misses := [
				"%d'  Off target  %s" % [minute, pname],
				"%d'  %s drags it wide" % [minute, pname],
				"%d'  %s cannot hit the target" % [minute, pname],
			]
			return misses[pick % misses.size()]
		"yellow":
			var yellows := [
				"%d'  Yellow card  %s" % [minute, pname],
				"%d'  %s is booked" % [minute, pname],
				"%d'  Caution for %s" % [minute, pname],
			]
			return yellows[pick % yellows.size()]
		"red":
			var reds := [
				"%d'  RED CARD  %s" % [minute, pname],
				"%d'  %s is sent off" % [minute, pname],
				"%d'  %s sees red" % [minute, pname],
			]
			return reds[pick % reds.size()]
		"offside":
			var offs := ["%d'  Offside", "%d'  Flag is up - offside", "%d'  Offside, the move breaks down"]
			return offs[pick % offs.size()] % minute
		"corner":
			var corners := [
				"%d'  Corner  %s" % [minute, pname],
				"%d'  %s swings in a corner" % [minute, pname],
				"%d'  Corner for %s" % [minute, team_name],
			]
			return corners[pick % corners.size()]
		"freekick":
			var fks := [
				"%d'  Free kick  %s" % [minute, pname],
				"%d'  %s stands over the free kick" % [minute, pname],
				"%d'  Free kick for %s" % [minute, team_name],
			]
			return fks[pick % fks.size()]
		"penalty":
			var pens := [
				"%d'  PENALTY!  %s" % [minute, pname],
				"%d'  Spot kick!  %s steps up" % [minute, pname],
				"%d'  PENALTY for %s" % [minute, team_name],
			]
			return pens[pick % pens.size()]
		"injury":
			var inj := [
				"%d'  Injury  %s" % [minute, pname],
				"%d'  %s is down injured" % [minute, pname],
				"%d'  %s cannot continue" % [minute, pname],
			]
			return inj[pick % inj.size()]
		"sub":
			return "%d'  %s" % [minute, str(ev.get("text", "Substitution"))]
		"half":
			return "Half time"
		_:
			return "%d'  %s" % [minute, str(ev.get("text", ""))]
