class_name Army
extends RefCounted
## A stack of regiments (an army) or of ships (a fleet, naval = true) at one
## location. Movement follows 'path', a list of province or sea zone ids; the
## stack reaches path[0] when 'move_left' (days) runs out.

var id: int
var owner: int
var name: String
var naval := false
var location: int
var units: Array[Regiment] = []
var path := PackedInt32Array()
var move_left := 0.0       ## days until arriving at path[0]
var move_total := 0.0      ## days the current step takes (for progress display)
var retreating := false    ## moving away after a lost battle; cannot be engaged or ordered
var battle_id := 0         ## nonzero while fighting
var siege_progress := 0.0  ## days of siege work done on 'location'
var ai_goal := 0           ## province the AI is heading for (0 = none)
var max_morale := 2.5      ## refreshed from technology each month
var leader := 0            ## id of the commanding Leader (0 = none)


func is_moving() -> bool:
	return not path.is_empty()


func destination() -> int:
	return path[path.size() - 1] if not path.is_empty() else location


func unit_count() -> int:
	return units.size()


func count(t: StringName) -> int:
	var n := 0
	for u in units:
		if u.type == t:
			n += 1
	return n


## Men for armies, total hull fraction for fleets.
func strength() -> float:
	var s := 0.0
	for u in units:
		s += u.strength
	return s * (1000.0 if not naval else 1.0)


func men() -> int:
	return int(strength()) if not naval else 0


## Average morale as a fraction of max_morale-scaled points.
func morale() -> float:
	if units.is_empty():
		return 0.0
	var m := 0.0
	for u in units:
		m += u.morale
	return m / units.size() * max_morale


func morale_fraction() -> float:
	return morale() / max_morale if max_morale > 0.0 else 0.0


func strength_label() -> String:
	if naval:
		return "%d" % units.size()
	var m := men()
	if m >= 10000:
		return "%dk" % roundi(m / 1000.0)
	return "%.1fk" % (m / 1000.0)


func to_dict() -> Dictionary:
	var u := []
	for r in units:
		u.append(r.to_dict())
	return {"id": id, "owner": owner, "name": name, "naval": naval, "location": location,
		"units": u, "path": Array(path), "move_left": move_left, "move_total": move_total,
		"retreating": retreating, "siege": siege_progress, "leader": leader}


static func from_dict(d: Dictionary) -> Army:
	var a := Army.new()
	a.id = int(d["id"])
	a.owner = int(d["owner"])
	a.name = d["name"]
	a.naval = d["naval"]
	a.location = int(d["location"])
	for r: Dictionary in d["units"]:
		a.units.append(Regiment.from_dict(r))
	a.path = PackedInt32Array(d["path"])
	a.move_left = float(d["move_left"])
	a.move_total = float(d["move_total"])
	a.retreating = d.get("retreating", false)
	a.siege_progress = float(d.get("siege", 0.0))
	a.leader = int(d.get("leader", 0))
	return a
