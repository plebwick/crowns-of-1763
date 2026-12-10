class_name Regiment
extends RefCounted
## One land regiment (up to 1000 men) or one ship. 'strength' is the fraction
## of full men (land) or hull (ships), 0..1.

var type: StringName
var strength := 1.0
var morale := 1.0


static func make(t: StringName, s := 1.0, m := 1.0) -> Regiment:
	var r := Regiment.new()
	r.type = t
	r.strength = s
	r.morale = m
	return r


func to_dict() -> Dictionary:
	return {"t": String(type), "s": snappedf(strength, 0.001), "m": snappedf(morale, 0.001)}


static func from_dict(d: Dictionary) -> Regiment:
	return make(StringName(d["t"]), float(d["s"]), float(d["m"]))
