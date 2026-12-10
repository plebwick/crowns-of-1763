class_name War
extends RefCounted
## A war between two sides. Side 0 = attackers (led by attackers[0]),
## side 1 = defenders (led by defenders[0]).

var id: int
var name: String
var goal := ""                         ## casus belli / war goal description
var attackers := PackedInt32Array()
var defenders := PackedInt32Array()
var start: String                      ## ISO date
var battle_score := 0.0                ## attacker's perspective, -40..40


func leader(side: int) -> int:
	return attackers[0] if side == 0 else defenders[0]


func side_of(country: int) -> int:
	if attackers.has(country):
		return 0
	if defenders.has(country):
		return 1
	return -1


func members(side: int) -> PackedInt32Array:
	return attackers if side == 0 else defenders


func participants() -> PackedInt32Array:
	var p := attackers.duplicate()
	p.append_array(defenders)
	return p


func to_dict() -> Dictionary:
	return {"id": id, "name": name, "goal": goal, "attackers": Array(attackers),
		"defenders": Array(defenders), "start": start, "battle_score": battle_score}


static func from_dict(d: Dictionary) -> War:
	var w := War.new()
	w.id = int(d["id"])
	w.name = d["name"]
	w.goal = d.get("goal", "")
	w.attackers = PackedInt32Array(d["attackers"])
	w.defenders = PackedInt32Array(d["defenders"])
	w.start = d["start"]
	w.battle_score = float(d.get("battle_score", 0.0))
	return w
