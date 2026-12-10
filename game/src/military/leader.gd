class_name Leader
extends RefCounted
## A general (land) or admiral (naval). Pips: fire, shock, maneuver, siege
## (admirals have no siege). Assigned to at most one stack via Army.leader.

var id: int
var owner: int
var name: String
var naval := false
var fire := 0
var shock := 0
var maneuver := 0
var siege := 0
var born := 1730


func pips() -> int:
	return fire + shock + maneuver + siege


func title() -> String:
	return ("Admiral " if naval else "General ") + name


func pips_text() -> String:
	if naval:
		return "%d/%d/%d" % [fire, shock, maneuver]
	return "%d/%d/%d/%d" % [fire, shock, maneuver, siege]


func to_dict() -> Dictionary:
	return {"id": id, "owner": owner, "name": name, "naval": naval, "fire": fire, "shock": shock,
		"maneuver": maneuver, "siege": siege, "born": born}


static func from_dict(d: Dictionary) -> Leader:
	var l := Leader.new()
	l.id = int(d["id"])
	l.owner = int(d["owner"])
	l.name = d["name"]
	l.naval = d.get("naval", false)
	l.fire = int(d["fire"])
	l.shock = int(d["shock"])
	l.maneuver = int(d["maneuver"])
	l.siege = int(d.get("siege", 0))
	l.born = int(d.get("born", 1730))
	return l
