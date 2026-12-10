class_name MilitarySystem
extends GameSystem
## Armies, fleets, recruitment, movement, battles, sieges, manpower.
##
## Armies move along land provinces (and across sea zones where their own
## fleets have enough transports); fleets move between sea zones. Hostile
## stacks in the same place fight a battle that lasts several days. An army
## standing in an enemy-held province besieges it; forts make that slower.
## All numbers come from data/common/units.json; starting forces from the
## scenario's military.json.

const CONFIG_FILE := "res://data/common/units.json"
const LAND_TYPES: Array[StringName] = [&"infantry", &"cavalry", &"artillery"]
const NAVAL_TYPES: Array[StringName] = [&"heavy", &"light", &"galley", &"transport"]
const AI_THINK_DAYS := 7
const PATH_NODE_LIMIT := 9000

var realm: RealmSystem
var mods: ModifierSystem
var diplomacy: DiplomacySystem
var economy: EconomySystem
var leaders: LeaderSystem
var cfg: Dictionary
var rules: Dictionary
var rng := RandomNumberGenerator.new()

var armies: Array[Army] = []
var _by_id := {}
var _next_id := 1
var battles: Array[Battle] = []
var _next_battle := 1
var manpower := PackedFloat64Array()
var sailors := PackedFloat64Array()
## Recruitment in progress: {country, province, type, naval, days_left, total}
var queue: Array[Dictionary] = []
var _name_counter := {}           ## "tag:army"/"tag:fleet" -> next ordinal
var _day := 0
# caches (rebuilt lazily)
var _loc_index := {}              ## location -> Array[Army]
var _loc_dirty := true
var _upkeep_cache := PackedFloat64Array()   ## 2 per country: land, naval
var _upkeep_dirty := true
var _dev_cache := PackedFloat64Array()      ## 2 per country: development, port development
var _dev_dirty := true
var _ports := PackedByteArray()   ## pid -> 1 if a land province borders a sea zone


func get_id() -> StringName:
	return &"military"


func setup(w: World) -> void:
	super.setup(w)
	cfg = DataLoader.read_json(CONFIG_FILE)
	rules = cfg["rules"]
	rng.seed = 1756
	armies.clear()
	_by_id.clear()
	battles.clear()
	queue.clear()
	_name_counter.clear()
	_next_id = 1
	var n := w.countries.size()
	manpower.resize(n)
	sailors.resize(n)


## Called by Simulation after every system is set up and linked.
func start_scenario() -> void:
	for c in world.countries:
		manpower[c.index] = max_manpower(c.index)
		sailors[c.index] = max_sailors(c.index)
	_spawn_starting_forces()
	_refresh_morale()


## Fort level of a province: comes from buildings (local_fort modifier).
func fort_level(pid: int) -> int:
	return int(_pmod(pid, &"local_fort")) if world.is_land(pid) else 0


func _cmod(ci: int, key: StringName) -> float:
	return mods.country(ci, key) if mods and ci >= 0 else 0.0


func _pmod(pid: int, key: StringName) -> float:
	return mods.province(pid, key) if mods else 0.0


## Price of a unit for a country, after modifiers.
func unit_cost(ci: int, type: StringName) -> float:
	var base := float(unit_def(type)["cost"])
	return base * maxf(0.1, 1.0 + _cmod(ci, &"ship_cost" if is_naval_type(type) else &"recruit_cost"))


# --- definitions and limits ----------------------------------------------------

func unit_def(type: StringName) -> Dictionary:
	if cfg["land"].has(type):
		return cfg["land"][type]
	return cfg["naval"].get(type, {})


func unit_name(type: StringName) -> String:
	return unit_def(type).get("name", String(type))


func is_naval_type(type: StringName) -> bool:
	return cfg["naval"].has(type)


func force_limit(ci: int) -> int:
	var base := float(rules["force_limit_base"]) + float(rules["force_limit_per_development"]) * _dev(ci)
	return int(base * (1.0 + _cmod(ci, &"force_limit")) + _dev_slot(ci, 4))


func naval_force_limit(ci: int) -> int:
	var base := float(rules["naval_force_limit_base"]) + float(rules["naval_force_limit_per_coastal_development"]) * _coastal_dev(ci)
	return int(base * (1.0 + _cmod(ci, &"naval_force_limit")) + _dev_slot(ci, 5))


const DEV_SLOTS := 6   ## dev, port dev, manpower-weighted dev, sailor-weighted port dev, +force limit, +naval force limit


func _refresh_dev_cache() -> void:
	_dev_cache.resize(world.countries.size() * DEV_SLOTS)
	_dev_cache.fill(0.0)
	if _ports.is_empty():
		_ports.resize(world.provinces.size())
		for pid in world.land_ids():
			_ports[pid] = 1 if _compute_is_port(pid) else 0
	var empty := {}
	for c in world.countries:
		var o := c.index * DEV_SLOTS
		for pid in c.provinces:
			var p := world.provinces[pid]
			var m: Dictionary = mods.province_values(pid) if mods else empty
			_dev_cache[o] += p.development
			_dev_cache[o + 2] += p.development * maxf(0.0, 1.0 + m.get(&"local_manpower", 0.0))
			_dev_cache[o + 4] += m.get(&"local_force_limit", 0.0)
			if _ports[pid]:
				_dev_cache[o + 1] += p.development
				_dev_cache[o + 3] += p.development * maxf(0.0, 1.0 + m.get(&"local_sailors", 0.0))
				_dev_cache[o + 5] += m.get(&"local_naval_force_limit", 0.0)
	_dev_dirty = false


## Call when development, ownership or provincial modifiers change.
func mark_dev_dirty() -> void:
	_dev_dirty = true


func _dev_slot(ci: int, slot: int) -> float:
	if _dev_dirty:
		_refresh_dev_cache()
	return _dev_cache[ci * DEV_SLOTS + slot]


func _dev(ci: int) -> float:
	return _dev_slot(ci, 0)


func _coastal_dev(ci: int) -> float:
	return _dev_slot(ci, 1)


func max_manpower(ci: int) -> float:
	if not world.countries[ci].exists():
		return 0.0
	return (float(rules["manpower_base"]) + float(rules["manpower_per_development"]) * _dev_slot(ci, 2)) \
		* maxf(0.1, 1.0 + _cmod(ci, &"manpower"))


func max_sailors(ci: int) -> float:
	if not world.countries[ci].exists():
		return 0.0
	return (float(rules["sailors_base"]) + float(rules["sailors_per_coastal_development"]) * _dev_slot(ci, 3)) \
		* maxf(0.1, 1.0 + _cmod(ci, &"sailors"))


func is_port(pid: int) -> bool:
	if not _ports.is_empty():
		return pid > 0 and pid < _ports.size() and _ports[pid] == 1
	return _compute_is_port(pid)


func _compute_is_port(pid: int) -> bool:
	if not world.is_land(pid):
		return false
	for n in world.provinces[pid].neighbors:
		if world.is_sea(n):
			return true
	return false


func sea_neighbor(pid: int) -> int:
	for n in world.provinces[pid].neighbors:
		if world.is_sea(n):
			return n
	return 0


func regiment_count(ci: int, naval: bool) -> int:
	var n := 0
	for a in armies:
		if a.owner == ci and a.naval == naval:
			n += a.units.size()
	return n


func armies_of(ci: int, naval := false) -> Array[Army]:
	var out: Array[Army] = []
	for a in armies:
		if a.owner == ci and a.naval == naval:
			out.append(a)
	return out


func armies_at(pid: int) -> Array[Army]:
	if _loc_dirty:
		_loc_index.clear()
		for a in armies:
			if not _loc_index.has(a.location):
				var arr: Array[Army] = []
				_loc_index[a.location] = arr
			_loc_index[a.location].append(a)
		_loc_dirty = false
	var out: Array[Army] = []
	if _loc_index.has(pid):
		out.assign(_loc_index[pid])
	return out


## Call after changing any stack's location or unit list.
func mark_dirty() -> void:
	_loc_dirty = true
	_upkeep_dirty = true


func get_army(id: int) -> Army:
	return _by_id.get(id)


## Rough fighting strength used by the AI (thousands of effective men).
func land_power(ci: int) -> float:
	var s := 0.0
	for a in armies:
		if a.owner == ci and not a.naval:
			s += a.strength() / 1000.0
	return s * (1.0 + _cmod(ci, &"land_combat"))


func upkeep(ci: int, naval: bool) -> float:
	if _upkeep_dirty or _upkeep_cache.size() != world.countries.size() * 2:
		_upkeep_cache.resize(world.countries.size() * 2)
		_upkeep_cache.fill(0.0)
		for a in armies:
			var k := a.owner * 2 + (1 if a.naval else 0)
			for u in a.units:
				_upkeep_cache[k] += float(unit_def(u.type)["upkeep"])
		_upkeep_dirty = false
	var t := _upkeep_cache[ci * 2 + (1 if naval else 0)]
	var limit := naval_force_limit(ci) if naval else force_limit(ci)
	var count := regiment_count(ci, naval)
	if count > limit and count > 0:
		# units over the limit cost extra
		var over := float(count - limit) / count
		t *= 1.0 + over * (float(rules["over_limit_upkeep_factor"]) - 1.0)
	return t * maxf(0.1, 1.0 + _cmod(ci, &"naval_upkeep" if naval else &"land_upkeep"))


func max_morale_of(ci: int, naval := false) -> float:
	var m := float(rules["base_morale"]) * (1.0 + _cmod(ci, &"naval_morale" if naval else &"land_morale"))
	if economy and ci < economy.army_maintenance.size():
		m *= 0.3 + 0.7 * (economy.navy_maintenance[ci] if naval else economy.army_maintenance[ci])
	return maxf(0.5, m)


# --- creation ------------------------------------------------------------------

func _next_name(ci: int, naval: bool) -> String:
	var key := "%s:%s" % [world.countries[ci].tag, "fleet" if naval else "army"]
	var n: int = _name_counter.get(key, 1)
	_name_counter[key] = n + 1
	return "%s %s" % [_ordinal(n), "Fleet" if naval else "Army"]


static func _ordinal(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		suffix = ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][n % 10]
	return "%d%s" % [n, suffix]


func create_army(ci: int, location: int, units: Array[Regiment], naval := false, name := "") -> Army:
	var a := Army.new()
	a.id = _next_id
	_next_id += 1
	a.owner = ci
	a.naval = naval
	a.location = location
	a.units = units
	a.name = name if name != "" else _next_name(ci, naval)
	a.max_morale = max_morale_of(ci, naval)
	armies.append(a)
	_by_id[a.id] = a
	mark_dirty()
	return a


func remove_army(a: Army) -> void:
	armies.erase(a)
	_by_id.erase(a.id)
	mark_dirty()
	for b in battles:
		for s in 2:
			b.sides[s].erase(a)


func _spawn_starting_forces() -> void:
	var data: Variant = DataLoader.read_json(world.scenario_path.get_base_dir().path_join("military.json"))
	var per: Dictionary = data.get("countries", {}) if data is Dictionary else {}
	var share := float(data.get("default_army_share", 0.4)) if data is Dictionary else 0.4
	var cap := int(data.get("default_army_max", 40)) if data is Dictionary else 40
	var navy_min := float(data.get("default_navy_min_development", 120)) if data is Dictionary else 120.0
	for c in world.countries:
		if not c.exists() or c.capital == 0:
			continue
		if per.has(c.tag):
			for d: Dictionary in per[c.tag].get("armies", []):
				var loc := _place(c, d, false)
				create_army(c.index, loc, _units_from(d, LAND_TYPES), false, d.get("name", ""))
			for d: Dictionary in per[c.tag].get("fleets", []):
				var loc := _place(c, d, true)
				if loc:
					create_army(c.index, loc, _units_from(d, NAVAL_TYPES), true, d.get("name", ""))
			continue
		var regs := mini(cap, maxi(1, int(force_limit(c.index) * share)))
		var art := int(regs * 0.1) if regs >= 10 else 0
		var cav := int(regs * 0.2)
		var units: Array[Regiment] = []
		for i in regs - art - cav:
			units.append(Regiment.make(&"infantry"))
		for i in cav:
			units.append(Regiment.make(&"cavalry"))
		for i in art:
			units.append(Regiment.make(&"artillery"))
		create_army(c.index, c.capital, units)
		if is_port(c.capital) and c.total_development(world) >= navy_min:
			var ships: Array[Regiment] = []
			for i in clampi(naval_force_limit(c.index) / 3, 2, 8):
				ships.append(Regiment.make(&"light"))
			ships.append(Regiment.make(&"transport"))
			create_army(c.index, sea_neighbor(c.capital), ships, true)


func _units_from(d: Dictionary, types: Array[StringName]) -> Array[Regiment]:
	var units: Array[Regiment] = []
	for t in types:
		for i in int(d.get(String(t), 0)):
			units.append(Regiment.make(t))
	return units


func _place(c: Country, d: Dictionary, naval: bool) -> int:
	var pid := c.capital
	if d.has("at_lonlat"):
		var ll: Array = d["at_lonlat"]
		var at := world.province_at(world.pixel_of(float(ll[0]), float(ll[1])))
		if at > 0:
			pid = at
	if not naval:
		return pid if world.is_land(pid) else c.capital
	if world.is_sea(pid):
		return pid
	if is_port(pid):
		return sea_neighbor(pid)
	# nearest own port to the capital
	var best := 0
	var best_d := INF
	for q in c.provinces:
		if is_port(q):
			var dd := world.map_distance(world.provinces[q].center, world.provinces[c.capital].center)
			if dd < best_d:
				best_d = dd
				best = q
	return sea_neighbor(best) if best else 0


# --- recruitment ----------------------------------------------------------------

## "" if ci can recruit 'type' in pid, otherwise the reason.
func recruit_block_reason(ci: int, pid: int, type: StringName) -> String:
	var p := world.get_province(pid)
	if p == null or p.owner != ci:
		return "Not your province."
	if p.controller != ci:
		return "The province is occupied."
	var d := unit_def(type)
	if d.is_empty():
		return "Unknown unit."
	var naval := is_naval_type(type)
	if naval and not is_port(pid):
		return "Ships need a port."
	if economy and economy.treasury[ci] < unit_cost(ci, type):
		return "Not enough money (%d needed)." % int(unit_cost(ci, type))
	if not naval and manpower[ci] < float(d["manpower"]):
		return "Not enough manpower."
	if naval and sailors[ci] < float(d["sailors"]):
		return "Not enough sailors."
	for o in armies_at(sea_neighbor(pid) if naval else pid):
		if _hostile(ci, o.owner):
			return "Enemy forces are here."
	return ""


func recruit(ci: int, pid: int, type: StringName) -> bool:
	if recruit_block_reason(ci, pid, type) != "":
		return false
	var d := unit_def(type)
	var naval := is_naval_type(type)
	if economy:
		economy.treasury[ci] -= unit_cost(ci, type)
		world.treasury_changed.emit(ci)
	if naval:
		sailors[ci] -= float(d["sailors"])
	else:
		manpower[ci] -= float(d["manpower"])
	var days := int(d["build_days"])
	queue.append({"country": ci, "province": pid, "type": String(type), "naval": naval,
		"days_left": days, "total": days})
	world.armies_changed.emit()
	return true


func queue_of(ci: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q in queue:
		if q["country"] == ci:
			out.append(q)
	return out


func _advance_queue() -> void:
	var done := []
	for q in queue:
		q["days_left"] = int(q["days_left"]) - 1
		if q["days_left"] <= 0:
			done.append(q)
	for q in done:
		queue.erase(q)
		var ci: int = q["country"]
		var pid: int = q["province"]
		if world.provinces[pid].owner != ci:
			continue
		var naval: bool = q["naval"]
		var loc := sea_neighbor(pid) if naval else pid
		var r := Regiment.make(StringName(q["type"]))
		var target: Army = null
		for a in armies_at(loc):
			if a.owner == ci and a.naval == naval and not a.is_moving() and a.battle_id == 0:
				target = a
				break
		mark_dirty()
		if target:
			target.units.append(r)
		else:
			var u: Array[Regiment] = [r]
			create_army(ci, loc, u, naval)
	if not done.is_empty():
		world.armies_changed.emit()


# --- orders ---------------------------------------------------------------------

func can_order(a: Army) -> bool:
	return a != null and not a.retreating and a.battle_id == 0


## Orders a stack to move. Returns false if there is no route.
func order_move(a: Army, target: int) -> bool:
	if not can_order(a) or target == a.location or target <= 0:
		if a and target == a.location:
			a.path = PackedInt32Array()
			world.armies_changed.emit()
		return false
	var path := find_path(a, target)
	if path.is_empty():
		return false
	_set_path(a, path)
	world.armies_changed.emit()
	return true


func _set_path(a: Army, path: PackedInt32Array) -> void:
	var keep_progress := a.is_moving() and not path.is_empty() and path[0] == a.path[0]
	a.path = path
	if not keep_progress:
		a.move_total = travel_days(a, a.location, path[0])
		a.move_left = a.move_total


func split(a: Army) -> Army:
	if not can_order(a) or a.units.size() < 2:
		return null
	var half: Array[Regiment] = []
	# take every other unit so the mix stays balanced
	var keep: Array[Regiment] = []
	for i in a.units.size():
		if i % 2 == 1:
			half.append(a.units[i])
		else:
			keep.append(a.units[i])
	a.units = keep
	var b := create_army(a.owner, a.location, half, a.naval)
	mark_dirty()
	world.armies_changed.emit()
	return b


## Merges every idle stack of the same owner and kind at a's location into a.
func merge_here(a: Army) -> int:
	if not can_order(a):
		return 0
	var n := 0
	for b in armies_at(a.location):
		if b != a and b.owner == a.owner and b.naval == a.naval and can_order(b):
			a.units.append_array(b.units)
			# the better commander takes over the merged stack
			if leaders and b.leader:
				var lb := leaders.get_leader(b.leader)
				var la := leaders.get_leader(a.leader)
				if la == null or (lb and lb.pips() > la.pips()):
					a.leader = b.leader
				b.leader = 0
			remove_army(b)
			n += 1
	if n:
		a.path = PackedInt32Array()
		world.armies_changed.emit()
	return n


func disband(a: Army) -> void:
	if a == null or a.battle_id != 0:
		return
	# soldiers go home: return part of the manpower
	for u in a.units:
		if a.naval:
			sailors[a.owner] += u.strength * float(unit_def(u.type)["sailors"]) * 0.5
		else:
			manpower[a.owner] += u.strength * 500.0
	remove_army(a)
	world.armies_changed.emit()


# --- movement and paths ---------------------------------------------------------

func travel_days(a: Army, from: int, to: int) -> float:
	return _travel_days(a, from, to, army_speed(a))


## Slowest unit speed times the owner's movement speed modifier.
func army_speed(a: Army) -> float:
	var speed := INF
	for u in a.units:
		speed = minf(speed, float(unit_def(u.type).get("speed", 1.0)))
	if speed == INF:
		speed = 1.0
	return speed * maxf(0.2, 1.0 + _cmod(a.owner, &"movement_speed"))


func _travel_days(a: Army, from: int, to: int, speed: float) -> float:
	var pf := world.provinces[from]
	var pt := world.provinces[to]
	var dist := world.map_distance(pf.center, pt.center)
	var days: float
	if a.naval or pt.is_sea or pf.is_sea:
		days = dist / float(rules["sea_px_per_day"]) / speed
	else:
		var tc := world.terrains[pt.terrain].get_float("movement_cost")
		days = dist / float(rules["land_px_per_day"]) / speed * (tc if tc > 0.0 else 1.0)
	return clampf(days, float(rules["min_move_days"]), 60.0)


func can_enter(a: Army, pid: int) -> bool:
	var p := world.provinces[pid]
	if a.naval:
		return p.is_sea
	if p.is_sea:
		return transport_capacity(a.owner, pid) >= a.units.size()
	if diplomacy == null:
		return true
	return diplomacy.has_access(a.owner, p.owner)


func transport_capacity(ci: int, sea: int) -> int:
	var cap := 0
	for f in armies:
		if f.naval and f.owner == ci and f.location == sea:
			for u in f.units:
				cap += int(unit_def(u.type).get("capacity", 0))
	return cap


## A* over the province graph. Returns the path without the start.
func find_path(a: Army, target: int, allow_sea := true) -> PackedInt32Array:
	if not can_enter(a, target) and not (not a.naval and world.is_land(target) and _hostile_owner(a.owner, target)):
		return PackedInt32Array()
	var start := a.location
	var goal_pos := world.provinces[target].center
	var sp := army_speed(a)
	var px_day := (float(rules["sea_px_per_day"]) if a.naval else float(rules["land_px_per_day"]) * 1.12) * sp
	var g := {start: 0.0}
	var came := {}
	var heap_f := PackedFloat64Array([0.0])
	var heap_n := PackedInt32Array([start])
	var closed := {}
	var expanded := 0
	while heap_n.size() > 0:
		var cur := heap_n[0]
		_heap_pop(heap_f, heap_n)
		if closed.has(cur):
			continue
		closed[cur] = true
		if cur == target:
			var out := PackedInt32Array()
			var n := cur
			while n != start:
				out.append(n)
				n = came[n]
			out.reverse()
			return out
		expanded += 1
		if expanded > PATH_NODE_LIMIT:
			break
		for nb in world.provinces[cur].neighbors:
			if closed.has(nb):
				continue
			if nb != target and not can_enter(a, nb):
				continue
			if not a.naval and world.is_sea(nb) and not allow_sea:
				continue
			var cost: float = g[cur] + _travel_days(a, cur, nb, sp)
			if cost < g.get(nb, INF):
				g[nb] = cost
				came[nb] = cur
				var h := world.map_distance(world.provinces[nb].center, goal_pos) / px_day
				_heap_push(heap_f, heap_n, cost + h, nb)
	return PackedInt32Array()


func _hostile_owner(ci: int, pid: int) -> bool:
	var o := world.provinces[pid].owner
	return diplomacy != null and o >= 0 and diplomacy.at_war(ci, o)


static func _heap_push(f: PackedFloat64Array, n: PackedInt32Array, pri: float, node: int) -> void:
	f.append(pri)
	n.append(node)
	var i := f.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if f[p] <= f[i]:
			break
		var tf := f[p]; f[p] = f[i]; f[i] = tf
		var tn := n[p]; n[p] = n[i]; n[i] = tn
		i = p


static func _heap_pop(f: PackedFloat64Array, n: PackedInt32Array) -> void:
	var last := f.size() - 1
	f[0] = f[last]
	n[0] = n[last]
	f.resize(last)
	n.resize(last)
	var i := 0
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var m := i
		if l < last and f[l] < f[m]:
			m = l
		if r < last and f[r] < f[m]:
			m = r
		if m == i:
			break
		var tf := f[m]; f[m] = f[i]; f[i] = tf
		var tn := n[m]; n[m] = n[i]; n[i] = tn
		i = m


# --- daily tick -----------------------------------------------------------------

func on_day(_date: GameDate) -> void:
	_day += 1
	_advance_queue()
	var moved := false
	for a: Army in armies.duplicate():
		if a.battle_id != 0 or not a.is_moving():
			continue
		a.move_left -= 1.0
		if a.move_left > 0.0:
			continue
		var next := a.path[0]
		if not a.retreating and not can_enter(a, next) and not _hostile_owner(a.owner, next):
			a.path = PackedInt32Array()
			continue
		a.location = next
		a.siege_progress = 0.0
		a.path.remove_at(0)
		moved = true
		_loc_dirty = true
		if a.path.is_empty():
			a.retreating = false
		else:
			a.move_total = travel_days(a, a.location, a.path[0])
			a.move_left = a.move_total
	_detect_battles()
	for b: Battle in battles.duplicate():
		_fight(b)
	_sieges()
	_recover_and_attrit()
	if _day % AI_THINK_DAYS == 0:
		_ai_orders()
	if moved:
		world.armies_changed.emit()


func _recover_and_attrit() -> void:
	var rec := float(rules["daily_morale_recovery"])
	var sea_loss := float(rules["attrition_at_sea_without_transport_daily"])
	var dead := []
	for a in armies:
		if a.battle_id != 0:
			continue
		if not a.retreating:
			for u in a.units:
				u.morale = minf(1.0, u.morale + rec)
		if not a.naval and world.is_sea(a.location) and not a.is_moving() \
				and transport_capacity(a.owner, a.location) < a.units.size():
			for u in a.units:
				u.strength -= sea_loss
			_prune(a)
			if a.units.is_empty():
				dead.append(a)
	for a in dead:
		remove_army(a)


func _prune(a: Army) -> void:
	_upkeep_dirty = true
	var keep: Array[Regiment] = []
	for u in a.units:
		if u.strength > 0.02:
			keep.append(u)
	a.units = keep


# --- battles --------------------------------------------------------------------

func _hostile(a: int, b: int) -> bool:
	return a != b and diplomacy != null and diplomacy.at_war(a, b)


func _detect_battles() -> void:
	var by_loc := {}
	for a in armies:
		if a.retreating or a.units.is_empty():
			continue
		if not a.naval and world.is_sea(a.location):
			continue   # embarked armies do not fight
		if not by_loc.has(a.location):
			by_loc[a.location] = []
		by_loc[a.location].append(a)
	for loc: int in by_loc:
		var here: Array = by_loc[loc]
		if here.size() < 2:
			continue
		for a: Army in here:
			if a.battle_id != 0:
				continue
			# join an existing battle here?
			var joined := false
			for b in battles:
				if b.location != loc or b.naval != a.naval:
					continue
				for s in 2:
					if b.countries[s] >= 0 and (b.countries[s] == a.owner or _same_side(b, s, a.owner)):
						b.sides[s].append(a)
						a.battle_id = b.id
						a.path = PackedInt32Array()
						joined = true
						break
				if joined:
					break
			if joined:
				continue
			for o: Army in here:
				if o != a and o.naval == a.naval and o.battle_id == 0 and _hostile(a.owner, o.owner):
					_start_battle(loc, a, o)
					break


func _same_side(b: Battle, s: int, ci: int) -> bool:
	# fights on side s if it is hostile to side 1-s and not to side s
	var other := b.countries[1 - s]
	return _hostile(ci, other) and not _hostile(ci, b.countries[s])


func _start_battle(loc: int, attacker: Army, defender: Army) -> void:
	var b := Battle.new()
	b.id = _next_battle
	_next_battle += 1
	b.location = loc
	b.naval = attacker.naval
	# the stack that was standing there defends
	if attacker.is_moving() == false and defender.is_moving():
		var t := attacker
		attacker = defender
		defender = t
	b.sides = [[attacker], [defender]]
	b.countries = PackedInt32Array([attacker.owner, defender.owner])
	for a: Army in [attacker, defender]:
		a.battle_id = b.id
		a.path = PackedInt32Array()
	# allies of either side in the same spot join
	for o in armies_at(loc):
		if o.battle_id != 0 or o.naval != b.naval or o.retreating:
			continue
		for s in 2:
			if o.owner == b.countries[s] or _same_side(b, s, o.owner):
				b.sides[s].append(o)
				o.battle_id = b.id
				o.path = PackedInt32Array()
				break
	if not b.naval:
		var p := world.provinces[loc]
		b.terrain_penalty = int(world.terrains[p.terrain].get_float("defender_bonus"))
		if leaders:
			# a skilled attacking commander negates difficult terrain
			var la := leaders.side_leader(b.sides[0])
			var ld := leaders.side_leader(b.sides[1])
			var diff := (la.maneuver if la else 0) - (ld.maneuver if ld else 0)
			b.terrain_penalty = maxi(0, b.terrain_penalty - maxi(0, diff))
	b.start_strength = PackedFloat64Array([b.side_strength(0), b.side_strength(1)])
	battles.append(b)
	if _player_involved(b):
		world.message.emit(world.player, "Battle of %s has begun." % world.provinces[loc].name, &"battle")


func _player_involved(b: Battle) -> bool:
	return world.player >= 0 and (b.countries[0] == world.player or b.countries[1] == world.player
		or (diplomacy and (diplomacy.is_allied(world.player, b.countries[0]) or diplomacy.is_allied(world.player, b.countries[1]))))


func _fight(b: Battle) -> void:
	for s in 2:
		var alive := []
		for a: Army in b.sides[s]:
			if _by_id.has(a.id) and not a.units.is_empty():
				alive.append(a)
		b.sides[s] = alive
	if b.sides[0].is_empty() or b.sides[1].is_empty():
		_end_battle(b, 0 if b.sides[1].is_empty() else 1)
		return
	if b.days % 3 == 0:
		b.rolls = PackedInt32Array([rng.randi_range(0, 9), rng.randi_range(0, 9)])
	var phase_fire := (b.days / 3) % 2 == 0
	var dmg := [0.0, 0.0]
	var mdmg := [0.0, 0.0]
	var counts := [0, 0]
	for s in 2:
		for a: Army in b.sides[s]:
			counts[s] += a.units.size()
	var lead := [null, null]
	if leaders:
		lead = [leaders.side_leader(b.sides[0]), leaders.side_leader(b.sides[1])]
	for s in 2:
		var power := 0.0
		for a: Army in b.sides[s]:
			for u in a.units:
				var d := unit_def(u.type)
				var v: float
				if b.naval:
					v = float(d.get("cannons", 0.5))
				else:
					v = float(d.get("fire" if phase_fire else "shock", 0.5))
				power += v * u.strength * (0.5 + 0.5 * u.morale)
		var width := float(rules["combat_width"])
		if counts[s] > width:
			power *= width / counts[s]
		var roll := b.rolls[s] - (b.terrain_penalty if s == 0 else 0)
		roll += _leader_edge(lead[s], lead[1 - s], phase_fire, b.naval)
		power *= maxf(0.3, 1.0 + 0.12 * roll)
		var leader: int = b.countries[s]
		power *= maxf(0.1, 1.0 + _cmod(leader, &"naval_combat" if b.naval else &"land_combat"))
		dmg[1 - s] = power * float(rules["casualties_per_power"]) / 1000.0
		mdmg[1 - s] = power * float(rules["morale_damage_per_power"]) / maxf(1.0, counts[1 - s])
	for s in 2:
		var total := 0.0
		var defense := 0.0
		for a: Army in b.sides[s]:
			for u in a.units:
				total += u.strength
				var d := unit_def(u.type)
				defense += float(d.get("hull" if b.naval else "defense", 1.0)) * u.strength
		if total <= 0.0:
			continue
		defense /= total
		var lost: float = minf(total, dmg[s] / maxf(0.2, defense))
		b.losses[s] += lost * (1000.0 if not b.naval else 1.0)
		for a: Army in b.sides[s]:
			var mm := max_morale_of(a.owner, a.naval) / 2.5
			for u in a.units:
				u.strength = maxf(0.0, u.strength - lost * (u.strength / total))
				u.morale = maxf(0.0, u.morale - mdmg[s] / mm - lost / total * 0.5)
			_prune(a)
	b.days += 1
	var loser := -1
	for s in 2:
		var str := 0.0
		var mor := 0.0
		var n := 0
		for a: Army in b.sides[s]:
			for u in a.units:
				str += u.strength
				mor += u.morale
				n += 1
		if n == 0 or str < 0.05 or mor / n < 0.04:
			loser = s
			break
	if loser < 0 and b.days >= 40:
		loser = 0
	if loser >= 0:
		_end_battle(b, 1 - loser)


## Extra dice for the better commander in the current phase.
func _leader_edge(mine: Leader, theirs: Leader, phase_fire: bool, _naval: bool) -> int:
	if mine == null:
		return 0
	var m := mine.fire if phase_fire else mine.shock
	var t := 0
	if theirs:
		t = theirs.fire if phase_fire else theirs.shock
	return maxi(0, m - t) * int(rules.get("leader_pip_roll_bonus", 1))


func _end_battle(b: Battle, winner: int) -> void:
	battles.erase(b)
	if leaders:
		leaders.on_battle_end(b.sides[0] + b.sides[1])
	var loser := 1 - winner
	var wc: int = b.countries[winner]
	var lc: int = b.countries[loser]
	for s in 2:
		for a: Army in b.sides[s]:
			a.battle_id = 0
	# war score, prestige, exhaustion
	if diplomacy:
		var w := diplomacy.war_between(wc, lc)
		if w:
			var size_factor := clampf((b.losses[loser] + b.losses[winner]) / (20.0 if b.naval else 20000.0), 0.0, 1.0)
			var delta := 2.0 + 8.0 * size_factor
			w.battle_score = clampf(w.battle_score + (delta if w.side_of(wc) == 0 else -delta), -40.0, 40.0)
	if realm:
		var rp: Dictionary = realm.cfg["prestige"]
		realm.add_prestige(wc, float(rp["battle_won"]))
		realm.add_prestige(lc, float(rp["battle_lost"]))
		var per := float(realm.cfg["war_exhaustion"]["per_battle_thousand_lost"])
		var k := 1.0 if not b.naval else 1000.0 / 3.0
		realm.add_war_exhaustion(wc, b.losses[winner] / 1000.0 * k * per)
		realm.add_war_exhaustion(lc, b.losses[loser] / 1000.0 * k * per)
	# the loser retreats or is destroyed
	var destroyed := 0
	for a: Army in b.sides[loser]:
		if not _by_id.has(a.id):
			continue
		var crushed := a.strength() < (0.5 if a.naval else 500.0) or b.side_strength(winner) > 10.0 * b.side_strength(loser)
		var path := PackedInt32Array() if crushed else _retreat_path(a)
		if path.is_empty():
			remove_army(a)
			destroyed += 1
		else:
			a.retreating = true
			a.path = path
			a.move_total = travel_days(a, a.location, path[0])
			a.move_left = a.move_total
	var place := world.provinces[b.location].name
	var text := "%s wins the %s of %s. Losses: %s %s, %s %s.%s" % [world.countries[wc].name,
		"naval battle" if b.naval else "battle", place,
		world.countries[wc].adjective, _loss_text(b.losses[winner], b.naval),
		world.countries[lc].adjective, _loss_text(b.losses[loser], b.naval),
		" The enemy force was destroyed." if destroyed else ""]
	if _player_involved(b) or world.countries[wc].major or world.countries[lc].major:
		world.message.emit(wc if wc == world.player or lc != world.player else lc, text, &"battle")
	world.armies_changed.emit()


func _loss_text(v: float, naval: bool) -> String:
	if naval:
		return "%.1f ships" % v
	return "%s men" % _thousands(int(v))


static func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


## Where a beaten stack runs to: nearest place that is its own or friendly
## and has no enemies, searched outward over the map.
func _retreat_path(a: Army) -> PackedInt32Array:
	var start := a.location
	var prev := {start: start}
	var frontier := [start]
	var depth := 0
	while not frontier.is_empty() and depth < 14:
		var nxt := []
		for cur: int in frontier:
			for nb in world.provinces[cur].neighbors:
				if prev.has(nb):
					continue
				var p := world.provinces[nb]
				if a.naval != p.is_sea:
					continue
				if not a.naval and not (diplomacy == null or diplomacy.has_access(a.owner, p.owner)):
					continue
				prev[nb] = cur
				if _safe_for(a, nb):
					var out := PackedInt32Array()
					var n := nb
					while n != start:
						out.append(n)
						n = prev[n]
					out.reverse()
					return out
				nxt.append(nb)
		frontier = nxt
		depth += 1
	return PackedInt32Array()


func _safe_for(a: Army, pid: int) -> bool:
	for o in armies_at(pid):
		if _hostile(a.owner, o.owner):
			return false
	var p := world.provinces[pid]
	if a.naval:
		# a sea zone next to one of our ports
		for n in p.neighbors:
			if world.is_land(n) and world.provinces[n].owner == a.owner:
				return true
		return false
	return p.controller == a.owner or (p.owner == a.owner and not _hostile(a.owner, p.controller)) \
		or (diplomacy != null and p.controller >= 0 and diplomacy.is_allied(a.owner, p.controller))


# --- sieges ---------------------------------------------------------------------

func siege_days_needed(pid: int) -> float:
	var f := fort_level(pid)
	if f <= 0:
		return float(rules["occupy_days_no_fort"])
	var days := float(rules["siege_base_days"]) + float(rules["siege_days_per_fort_level"]) * f
	return days * maxf(0.3, 1.0 + _cmod(world.provinces[pid].controller, &"fort_defense"))


## The stack besieging pid, or null.
func besieger(pid: int) -> Army:
	var best: Army = null
	for a in armies_at(pid):
		if not a.naval and a.battle_id == 0 and not a.is_moving() and not a.retreating \
				and _can_siege(a, pid) and (best == null or a.siege_progress > best.siege_progress):
			best = a
	return best


func _can_siege(a: Army, pid: int) -> bool:
	var p := world.provinces[pid]
	if p.controller == a.owner:
		return false
	if p.controller < 0:
		return false
	if _hostile(a.owner, p.controller):
		return true
	return false


func _sieges() -> void:
	var done := {}
	for a in armies:
		if a.naval or a.battle_id != 0 or a.is_moving() or a.retreating or not world.is_land(a.location):
			a.siege_progress = 0.0 if a.is_moving() else a.siege_progress
			continue
		var pid := a.location
		if done.has(pid) or not _can_siege(a, pid):
			continue
		# enemies standing here prevent a siege (a battle will start)
		var blocked := false
		for o in armies_at(pid):
			if _hostile(a.owner, o.owner) and not o.naval:
				blocked = true
				break
		if blocked:
			continue
		done[pid] = true
		var arts := a.count(&"artillery")
		var speed := (1.0 + float(rules["artillery_siege_bonus"]) * minf(arts, 10)) * maxf(0.2, 1.0 + _cmod(a.owner, &"siege_speed"))
		if leaders and a.leader:
			var l := leaders.get_leader(a.leader)
			if l:
				speed *= 1.0 + l.siege * float(rules["leader_siege_per_pip"])
		a.siege_progress += speed * (0.8 + 0.4 * rng.randf())
		if a.siege_progress >= siege_days_needed(pid):
			_occupy(a, pid)


func _occupy(a: Army, pid: int) -> void:
	var p := world.provinces[pid]
	var old := p.controller
	# liberating your own (or an ally's) land returns it to its owner
	if p.owner == a.owner or (diplomacy and p.owner >= 0 and not _hostile(a.owner, p.owner)):
		p.controller = p.owner
	else:
		p.controller = a.owner
	for o in armies_at(pid):
		o.siege_progress = 0.0
	world.province_changed.emit(pid)
	if a.owner == world.player or old == world.player or p.owner == world.player:
		var verb := "liberates" if p.controller == p.owner else ("takes" if fort_level(pid) > 0 else "occupies")
		world.message.emit(a.owner, "%s %s %s." % [world.countries[a.owner].name, verb, p.name], &"siege")


# --- supply and attrition --------------------------------------------------------

## How many regiments a province can feed.
func supply_limit(pid: int, ci: int) -> float:
	var p := world.provinces[pid]
	if p.is_sea:
		return 0.0
	var base := float(rules["supply_base"]) + p.development * float(rules["supply_per_development"])
	base /= maxf(0.5, world.terrains[p.terrain].get_float("movement_cost"))
	base *= 1.0 + _pmod(pid, &"local_supply")
	# friendly land feeds armies better than hostile land
	if p.controller == ci or (diplomacy and p.controller >= 0 and diplomacy.is_allied(ci, p.controller)):
		base *= float(rules["supply_friendly_factor"])
	return maxf(1.0, base)


## Regiments of one side standing in a province.
func regiments_at(pid: int, ci: int) -> int:
	var n := 0
	for o in armies_at(pid):
		if not o.naval and (o.owner == ci or (diplomacy and diplomacy.is_allied(ci, o.owner))):
			n += o.units.size()
	return n


## Monthly strength loss (fraction) for an army where it stands.
func attrition_for(a: Army) -> float:
	if a.naval or a.battle_id != 0:
		return 0.0
	var p := world.provinces[a.location]
	if p.is_sea:
		return 0.0
	var att := 0.0
	if _hostile(a.owner, p.controller) or _hostile(a.owner, p.owner):
		att += float(rules["attrition_hostile_monthly"])
	var limit := supply_limit(a.location, a.owner)
	var n := float(regiments_at(a.location, a.owner))
	if n > limit:
		att += minf(float(rules["attrition_max_over_supply"]), (n / limit - 1.0) * float(rules["attrition_per_over_supply"]))
	return att * maxf(0.0, 1.0 + _cmod(a.owner, &"attrition"))


# --- monthly --------------------------------------------------------------------

func on_month(_date: GameDate) -> void:
	_dev_dirty = true
	mark_dirty()
	for c in world.countries:
		var i := c.index
		if not c.exists():
			continue
		var mm := max_manpower(i)
		var ms := max_sailors(i)
		var months := float(rules["manpower_recovery_months"])
		manpower[i] = minf(mm, manpower[i] + mm / months * maxf(0.1, 1.0 + _cmod(i, &"manpower_recovery")))
		sailors[i] = minf(ms, sailors[i] + ms / months * 1.5)
	_refresh_morale()
	var reinf := float(rules["reinforce_per_month"])
	var repair := float(rules["repair_per_month"])
	var dead := []
	for a in armies:
		if not world.countries[a.owner].exists():
			dead.append(a)
			continue
		if a.battle_id != 0:
			continue
		var maint := economy.army_maintenance[a.owner] if economy else 1.0
		if a.naval:
			maint = economy.navy_maintenance[a.owner] if economy else 1.0
			if _safe_for(a, a.location):
				for u in a.units:
					var need := minf(repair * maint, 1.0 - u.strength)
					var cost := need * float(unit_def(u.type)["sailors"])
					if need > 0.0 and sailors[a.owner] >= cost:
						sailors[a.owner] -= cost
						u.strength += need
			continue
		var p := world.provinces[a.location]
		if p.is_sea:
			continue
		var friendly := p.controller == a.owner or (diplomacy and p.controller >= 0 and diplomacy.is_allied(a.owner, p.controller))
		var att := attrition_for(a)
		if att > 0.0:
			for u in a.units:
				u.strength = maxf(0.0, u.strength - att)
			_prune(a)
			if a.units.is_empty():
				dead.append(a)
				continue
		if friendly:
			var speed := reinf * maint * maxf(0.1, 1.0 + _cmod(a.owner, &"reinforce_speed"))
			for u in a.units:
				var need := minf(speed, 1.0 - u.strength)
				var cost := need * 1000.0
				if need > 0.0 and manpower[a.owner] >= cost:
					manpower[a.owner] -= cost
					u.strength += need
	for a in dead:
		remove_army(a)
	for c in world.countries:
		if c.exists() and c.index != world.player:
			_ai_recruit(c.index)
	world.armies_changed.emit()


func _refresh_morale() -> void:
	for a in armies:
		a.max_morale = max_morale_of(a.owner, a.naval)


## After a peace: stacks left in places they may no longer be go home.
func on_peace(_w: War) -> void:
	for a: Army in armies.duplicate():
		if a.naval:
			continue
		var p := world.provinces[a.location]
		if p.is_sea:
			continue
		if diplomacy.has_access(a.owner, p.owner) and not (p.owner >= 0 and p.owner != a.owner and _hostile(a.owner, p.owner)):
			continue
		var cap := world.countries[a.owner].capital
		if cap == 0:
			remove_army(a)
			continue
		a.location = cap
		mark_dirty()
		a.path = PackedInt32Array()
		a.siege_progress = 0.0
		a.retreating = false
	for b: Battle in battles.duplicate():
		if not _hostile(b.countries[0], b.countries[1]):
			for s in 2:
				for a: Army in b.sides[s]:
					a.battle_id = 0
			battles.erase(b)
	world.armies_changed.emit()


# --- AI -------------------------------------------------------------------------

## Disbands units above the force limits, cheapest to lose first (idle stacks only).
func ai_downsize(ci: int) -> void:
	for naval in [false, true]:
		var over := regiment_count(ci, naval) - (naval_force_limit(ci) if naval else force_limit(ci))
		if over <= 0:
			continue
		for a in armies_of(ci, naval):
			if over <= 0:
				break
			if not can_order(a):
				continue
			# drop the most expensive units first to save the most money
			a.units.sort_custom(func(x: Regiment, y: Regiment) -> bool:
				return float(unit_def(x.type)["upkeep"]) > float(unit_def(y.type)["upkeep"]))
			while over > 0 and a.units.size() > 1:
				var u: Regiment = a.units.pop_front()
				if naval:
					sailors[ci] += u.strength * float(unit_def(u.type)["sailors"]) * 0.5
				else:
					manpower[ci] += u.strength * 500.0
				over -= 1
		mark_dirty()


func _ai_recruit(ci: int) -> void:
	if economy == null:
		return
	var at_war := diplomacy != null and diplomacy.is_at_war(ci)
	var fl := force_limit(ci)
	var have := regiment_count(ci, false)
	for q in queue:
		if q["country"] == ci and not q["naval"]:
			have += 1
	var want := int(fl * (0.95 if at_war else 0.6))
	if have >= want:
		return
	var cap := world.countries[ci].capital
	if cap == 0 or world.provinces[cap].controller != ci:
		return
	var reserve := economy.monthly_income(ci) * (1.0 if at_war else 4.0)
	for i in 3:
		var t: StringName = &"infantry" if i < 2 or have < 10 else &"cavalry"
		var cost := unit_cost(ci, t)
		if economy.treasury[ci] - cost < reserve or manpower[ci] < 2000.0:
			return
		recruit(ci, cap, t)
		have += 1
		if have >= want:
			return


func _ai_orders() -> void:
	if diplomacy == null:
		return
	_ai_consolidate()
	for a: Army in armies.duplicate():
		if a.owner == world.player or a.naval or not can_order(a) or not _by_id.has(a.id):
			continue
		if not diplomacy.is_at_war(a.owner):
			# at peace: go home if abroad
			var p := world.provinces[a.location]
			if p.owner != a.owner and not a.is_moving():
				var cap := world.countries[a.owner].capital
				if cap:
					order_move(a, cap)
			continue
		_ai_war_orders(a)


## AI stacks that meet merge; small detachments at war join the main army.
func _ai_consolidate() -> void:
	var by_owner := {}
	for a in armies:
		if a.naval or a.owner == world.player or not can_order(a):
			continue
		if not by_owner.has(a.owner):
			by_owner[a.owner] = []
		by_owner[a.owner].append(a)
	for ci: int in by_owner:
		var list: Array = by_owner[ci]
		if list.size() < 2:
			continue
		# merge stacks standing together
		for a: Army in list:
			if _by_id.has(a.id) and not a.is_moving():
				merge_here(a)
		if not diplomacy.is_at_war(ci):
			continue
		var main: Army = null
		for a: Army in list:
			if _by_id.has(a.id) and (main == null or a.strength() > main.strength()):
				main = a
		if main == null:
			continue
		for a: Army in list:
			if a == main or not _by_id.has(a.id) or a.is_moving():
				continue
			if a.units.size() < 4 or a.strength() < main.strength() * 0.25:
				a.ai_goal = -1
				order_move(a, main.destination())


func _ai_war_orders(a: Army) -> void:
	if a.ai_goal == -1 and a.is_moving():
		return  # on its way to join the main army
	var mine := a.strength() * a.morale_fraction()
	# weak: go home to reinforce
	if a.morale_fraction() < 0.5 or a.strength() < a.units.size() * 500.0:
		var p := world.provinces[a.location]
		if p.controller != a.owner and not a.is_moving():
			var cap := world.countries[a.owner].capital
			if cap and world.provinces[cap].controller == a.owner:
				order_move(a, cap)
		return
	# keep going if the current goal is still worth it
	if a.is_moving() and a.ai_goal != 0:
		var g := world.provinces[a.ai_goal]
		if _hostile(a.owner, g.controller) or g.controller != g.owner:
			return
	if besieger(a.location) == a:
		return
	# breadth-first search for targets
	var seen := {a.location: 0}
	var frontier := [a.location]
	var best := 0
	var best_score := 0.0
	var depth := 0
	while not frontier.is_empty() and depth < 10:
		var nxt := []
		depth += 1
		for cur: int in frontier:
			for nb in world.provinces[cur].neighbors:
				if seen.has(nb) or not world.is_land(nb):
					continue
				var p := world.provinces[nb]
				if not diplomacy.has_access(a.owner, p.owner) and not _hostile(a.owner, p.controller):
					continue
				seen[nb] = depth
				nxt.append(nb)
				var enemy := 0.0
				var friend := 0.0
				for o in armies_at(nb):
					if o.naval:
						continue
					if _hostile(a.owner, o.owner):
						enemy += o.strength() * o.morale_fraction()
					elif o.owner == a.owner or diplomacy.is_allied(a.owner, o.owner):
						friend += o.strength()
				var score := 0.0
				if enemy > 0.0:
					if enemy < mine * 0.85:
						score = 40.0 + enemy / 1000.0
					else:
						continue   # too strong, avoid
				elif _hostile(a.owner, p.controller):
					score = 10.0 + p.development
					if p.owner == a.owner:
						score += 30.0       # take back our own land
					if p.owner >= 0 and world.countries[p.owner].capital == nb:
						score += 15.0
					if friend > 0.0:
						score *= 0.3          # someone is already there
				if score <= 0.0:
					continue
				score /= 1.0 + depth * 0.35
				if score > best_score:
					best_score = score
					best = nb
		frontier = nxt
	if best:
		a.ai_goal = best
		if not order_move(a, best):
			a.ai_goal = 0


# --- save / load ----------------------------------------------------------------

func save_state() -> Dictionary:
	var arr := []
	for a in armies:
		arr.append(a.to_dict())
	var per := {}
	for c in world.countries:
		per[c.tag] = [manpower[c.index], sailors[c.index]]
	var occupied := {}
	for pid in world.land_ids():
		var p := world.provinces[pid]
		if p.controller != p.owner and p.controller >= 0:
			occupied[p.key] = world.countries[p.controller].tag
	return {"armies": arr, "next_id": _next_id, "pools": per, "queue": queue,
		"occupied": occupied, "names": _name_counter, "day": _day}


func load_state(data: Dictionary) -> void:
	armies.clear()
	_by_id.clear()
	battles.clear()
	for d: Dictionary in data.get("armies", []):
		var a := Army.from_dict(d)
		armies.append(a)
		_by_id[a.id] = a
	_next_id = int(data.get("next_id", armies.size() + 1))
	var per: Dictionary = data.get("pools", {})
	for tag: String in per:
		var c := world.country_by_tag(tag)
		if c:
			manpower[c.index] = float(per[tag][0])
			sailors[c.index] = float(per[tag][1])
	queue.clear()
	for q: Dictionary in data.get("queue", []):
		q["country"] = int(q["country"])
		q["province"] = int(q["province"])
		q["days_left"] = int(q["days_left"])
		q["total"] = int(q["total"])
		queue.append(q)
	var occ: Dictionary = data.get("occupied", {})
	for key: String in occ:
		var pid: int = world.key_to_id.get(key, 0)
		var c := world.country_by_tag(occ[key])
		if pid and c:
			world.provinces[pid].controller = c.index
	_name_counter = data.get("names", {})
	mark_dirty()
	_day = int(data.get("day", 0))
	_refresh_morale()
