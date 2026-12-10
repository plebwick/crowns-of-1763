class_name LeaderSystem
extends GameSystem
## Generals and admirals. Recruited for military power, assigned to one
## army or fleet each. Their pips add to battle dice (fire, shock), offset
## terrain (maneuver) and speed sieges (siege). Leaders age and can die,
## also in battle. Balance values: data/common/units.json ("leader_*").

var leaders := {}                 ## id -> Leader
var rng := RandomNumberGenerator.new()
var _next_id := 1
var _surnames := {}

## Linked by Simulation.create_default.
var military: MilitarySystem
var realm: RealmSystem
var mods: ModifierSystem


func get_id() -> StringName:
	return &"leaders"


func setup(w: World) -> void:
	super.setup(w)
	rng.seed = 1765
	leaders.clear()
	_next_id = 1
	_surnames = DataLoader.read_json(AdvisorSystem.CONFIG_FILE)["surnames"]


func _rule(key: String) -> float:
	return float(military.rules[key])


# --- queries ---------------------------------------------------------------------

func get_leader(id: int) -> Leader:
	return leaders.get(id)


func of_army(a: Army) -> Leader:
	return leaders.get(a.leader) if a and a.leader else null


func leaders_of(ci: int, naval := false) -> Array[Leader]:
	var out: Array[Leader] = []
	for l: Leader in leaders.values():
		if l.owner == ci and l.naval == naval:
			out.append(l)
	return out


func army_of(l: Leader) -> Army:
	for a in military.armies:
		if a.leader == l.id:
			return a
	return null


func unassigned(ci: int, naval := false) -> Array[Leader]:
	var used := {}
	for a in military.armies:
		if a.leader:
			used[a.leader] = true
	var out: Array[Leader] = []
	for l in leaders_of(ci, naval):
		if not used.has(l.id):
			out.append(l)
	return out


func recruit_cost(ci: int) -> float:
	return _rule("leader_cost_mil") * maxf(0.1, 1.0 + (mods.country(ci, &"leader_cost") if mods else 0.0))


func can_recruit(ci: int, naval := false) -> bool:
	return realm != null and realm.can_spend(ci, RealmSystem.MIL, recruit_cost(ci)) \
		and leaders_of(ci, naval).size() < int(_rule("leader_max_per_country"))


## The best (most pips) leader commanding any stack of a battle side.
func side_leader(stacks: Array) -> Leader:
	var best: Leader = null
	for a: Army in stacks:
		var l := of_army(a)
		if l and (best == null or l.pips() > best.pips()):
			best = l
	return best


# --- actions ---------------------------------------------------------------------

func recruit(ci: int, naval := false) -> Leader:
	if not can_recruit(ci, naval):
		return null
	realm.spend(ci, RealmSystem.MIL, recruit_cost(ci))
	var l := _generate(ci, naval, 0)
	world.message.emit(ci, "%s (%s) enters service." % [l.title(), l.pips_text()], &"military")
	return l


func assign(a: Army, l: Leader) -> bool:
	if a == null or l == null or l.owner != a.owner or l.naval != a.naval:
		return false
	var other := army_of(l)
	if other:
		other.leader = 0
	a.leader = l.id
	world.armies_changed.emit()
	return true


func unassign(a: Army) -> void:
	if a and a.leader:
		a.leader = 0
		world.armies_changed.emit()


## Recruits a leader if needed and puts the best free one in command.
func ensure_leader(a: Army) -> bool:
	if a.leader:
		return true
	var free := unassigned(a.owner, a.naval)
	if free.is_empty():
		if recruit(a.owner, a.naval) == null:
			return false
		free = unassigned(a.owner, a.naval)
	free.sort_custom(func(x: Leader, y: Leader) -> bool: return x.pips() > y.pips())
	return assign(a, free[0])


func kill(l: Leader, reason := "has died") -> void:
	var a := army_of(l)
	if a:
		a.leader = 0
	leaders.erase(l.id)
	world.message.emit(l.owner, "%s %s." % [l.title(), reason], &"military")
	world.armies_changed.emit()


## Called by MilitarySystem at the end of a battle.
func on_battle_end(stacks: Array) -> void:
	for a: Army in stacks:
		var l := of_army(a)
		if l and rng.randf() < _rule("leader_battle_death_chance"):
			kill(l, "has fallen in battle")


# --- generation ------------------------------------------------------------------

func _generate(ci: int, naval: bool, bonus: int) -> Leader:
	var c := world.countries[ci]
	var l := Leader.new()
	l.id = _next_id
	_next_id += 1
	l.owner = ci
	l.naval = naval
	var group := world.religions[c.religion].group
	var firsts: Array = RealmSystem.FIRST_NAMES.get(group, RealmSystem.FIRST_NAMES["default"])
	var surs := _surnames
	var lasts: Array = surs.get(group, surs["default"])
	l.name = "%s %s" % [firsts[rng.randi() % firsts.size()], lasts[rng.randi() % lasts.size()]]
	var budget := rng.randi_range(2, 7) + bonus
	var slots := 3 if naval else 4
	var p := [0, 0, 0, 0]
	for _i in budget:
		var k := rng.randi() % slots
		if p[k] < 6:
			p[k] += 1
	l.fire = p[0]
	l.shock = p[1]
	l.maneuver = p[2]
	l.siege = p[3]
	l.born = world.date.year - rng.randi_range(28, 55)
	leaders[l.id] = l
	return l


## Starting leaders: every major gets a general (and an admiral when it has
## a fleet) commanding its largest stacks; a few minor nations get one too.
func seed_scenario() -> void:
	for c in world.countries:
		if not c.exists():
			continue
		var chance := 1.0 if c.major else 0.25
		if rng.randf() > chance:
			continue
		for naval in [false, true]:
			var best: Army = null
			for a in military.armies_of(c.index, naval):
				if best == null or a.units.size() > best.units.size():
					best = a
			if best:
				var l := _generate(c.index, naval, 2 if c.major else 0)
				best.leader = l.id


# --- ticks -----------------------------------------------------------------------

func on_month(_date: GameDate) -> void:
	var death := _rule("leader_death_chance_monthly")
	for l: Leader in leaders.values():
		if not world.countries[l.owner].exists():
			leaders.erase(l.id)
			continue
		var age := world.date.year - l.born
		if rng.randf() < death * (1.0 + maxi(0, age - 55) * 0.25):
			kill(l)
	for c in world.countries:
		if c.exists() and c.index != world.player:
			_ai(c.index)


## AI: at war, put a leader on its biggest armies and main fleet.
func _ai(ci: int) -> void:
	if military.diplomacy == null or not military.diplomacy.is_at_war(ci):
		return
	for naval in [false, true]:
		var best: Army = null
		for a in military.armies_of(ci, naval):
			if a.leader == 0 and a.units.size() >= (8 if not naval else 4) and (best == null or a.units.size() > best.units.size()):
				best = a
		if best and realm.points(ci, RealmSystem.MIL) > recruit_cost(ci) + 100.0:
			ensure_leader(best)


# --- saves -----------------------------------------------------------------------

func save_state() -> Dictionary:
	var arr := []
	for l: Leader in leaders.values():
		arr.append(l.to_dict())
	return {"leaders": arr, "next_id": _next_id, "rng": str(rng.state)}


func load_state(data: Dictionary) -> void:
	leaders.clear()
	for d: Dictionary in data.get("leaders", []):
		var l := Leader.from_dict(d)
		leaders[l.id] = l
	_next_id = int(data.get("next_id", leaders.size() + 1))
	if data.has("rng"):
		rng.state = int(data["rng"])
