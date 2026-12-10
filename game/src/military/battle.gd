class_name Battle
extends RefCounted
## An ongoing land or naval battle in one province / sea zone.
## Side 0 is the attacker (the side that arrived last), side 1 the defender.

var id: int
var location: int
var naval := false
var days := 0
var sides: Array = [[], []]         ## Array[Army] per side
var countries := PackedInt32Array([-1, -1])  ## leading country per side
var start_strength := PackedFloat64Array([0.0, 0.0])
var losses := PackedFloat64Array([0.0, 0.0])
var rolls := PackedInt32Array([0, 0])
var terrain_penalty := 0            ## attacker dice penalty from terrain


func side_of(a: Army) -> int:
	if sides[0].has(a):
		return 0
	if sides[1].has(a):
		return 1
	return -1


func side_strength(s: int) -> float:
	var t := 0.0
	for a: Army in sides[s]:
		t += a.strength()
	return t
