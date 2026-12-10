class_name BuildingSystem
extends GameSystem
## Province buildings: temples, workshops, docks, forts and so on.
##
## Everything a building does is a modifier from data/common/buildings.json,
## fed to the ModifierSystem as a province source. Forts are buildings too:
## MilitarySystem.fort_level() reads the summed "local_fort" value.
## Construction takes money and months; a province has a limited number of
## building slots that grows with development.

const CONFIG_FILE := "res://data/common/buildings.json"

var cfg: Dictionary
var defs: Dictionary = {}                 ## id -> definition
var order: Array[String] = []             ## ids in file order (for menus)

var built := {}                           ## pid -> Array[String]
var _upkeep_cache := {}                   ## ci -> float
var queue: Array[Dictionary] = []         ## {pid, id, owner, left, total}

## Linked by Simulation.create_default.
var mods: ModifierSystem
var realm: RealmSystem
var economy: EconomySystem
var military: MilitarySystem


func get_id() -> StringName:
	return &"buildings"


func setup(w: World) -> void:
	super.setup(w)
	cfg = DataLoader.read_json(CONFIG_FILE)
	defs = cfg["buildings"]
	order.clear()
	for id: String in defs:
		order.append(id)
	built.clear()
	queue.clear()
	if mods and not mods.province_providers.has(_province_sources):
		mods.province_providers.append(_province_sources)
	if economy and not economy.expense_providers.has(&"forts"):
		economy.expense_providers[&"forts"] = upkeep
	if not world.owner_changed.is_connected(_on_owner_changed):
		world.owner_changed.connect(_on_owner_changed)
	_seed_scenario()


# --- queries ---------------------------------------------------------------------

func name_of(id: String) -> String:
	return defs.get(id, {}).get("name", id.capitalize())


func buildings_in(pid: int) -> Array:
	return built.get(pid, [])


func has_building(pid: int, id: String) -> bool:
	return built.has(pid) and (built[pid] as Array).has(id)


func slots(pid: int) -> int:
	var s: Dictionary = cfg["slots"]
	var dev := world.provinces[pid].development
	return mini(int(s["max"]), int(s["base"]) + int(dev / float(s["per_development"])))


func used_slots(pid: int) -> int:
	var n := buildings_in(pid).size()
	for q in queue:
		if q["pid"] == pid and not _is_upgrade(pid, q["id"]):
			n += 1
	return n


func in_progress(pid: int) -> Dictionary:
	for q in queue:
		if q["pid"] == pid:
			return q
	return {}


func cost(ci: int, id: String) -> float:
	var m := 1.0 + (mods.country(ci, &"building_cost") if mods else 0.0)
	return float(defs[id]["cost"]) * maxf(0.1, m)


## Why a building cannot be built, or "" when it can.
func build_block_reason(ci: int, pid: int, id: String) -> String:
	if not defs.has(id):
		return "Unknown building."
	var p := world.get_province(pid)
	if p == null or p.is_sea or p.owner != ci:
		return "You do not own this province."
	if p.controller != ci:
		return "The province is occupied."
	if has_building(pid, id):
		return "Already built."
	if not in_progress(pid).is_empty():
		return "Construction already under way here."
	var d: Dictionary = defs[id]
	var req: Dictionary = d.get("requires", {})
	if realm:
		for k in 3:
			var key: String = RealmSystem.KINDS[k] + "_tech"
			if req.has(key) and realm.tech_level(ci, k) < int(req[key]):
				return "Needs %s technology %d." % [RealmSystem.KIND_LABELS[k].to_lower(), int(req[key])]
	if req.get("coastal", false) and not p.coastal:
		return "Needs a coastal province."
	if p.development < int(req.get("min_development", 0)):
		return "Needs development %d." % int(req["min_development"])
	if req.has("building") and not has_building(pid, req["building"]):
		return "Needs a %s first." % name_of(req["building"]).to_lower()
	if _blocked_by_better(pid, id):
		return "A better building of this kind stands here."
	if not _is_upgrade(pid, id) and buildings_in(pid).size() >= slots(pid):
		return "No free building slots (%d)." % slots(pid)
	if economy and economy.treasury[ci] < cost(ci, id):
		return "Costs %d ducats." % roundi(cost(ci, id))
	return ""


func can_build(ci: int, pid: int, id: String) -> bool:
	return build_block_reason(ci, pid, id) == ""


## Monthly upkeep of a country's buildings (forts).
func upkeep(ci: int) -> float:
	if _upkeep_cache.has(ci):
		return _upkeep_cache[ci]
	var t := 0.0
	for pid in world.countries[ci].provinces:
		for id: String in buildings_in(pid):
			t += float(defs[id].get("upkeep", 0.0))
	_upkeep_cache[ci] = t
	return t


# --- actions ---------------------------------------------------------------------

func build(ci: int, pid: int, id: String) -> bool:
	if not can_build(ci, pid, id):
		return false
	var c := cost(ci, id)
	if economy:
		economy.treasury[ci] -= c
		world.treasury_changed.emit(ci)
	var months := maxi(1, roundi(float(defs[id]["months"]) * float(cfg["rules"]["build_months_cost_factor"])))
	queue.append({"pid": pid, "id": id, "owner": ci, "left": months, "total": months})
	world.province_changed.emit(pid)
	return true


func cancel(pid: int) -> void:
	for q in queue.duplicate():
		if q["pid"] == pid:
			queue.erase(q)
	world.province_changed.emit(pid)


## Places a building immediately (scenario setup, events). Replaces any
## lesser building of the same group.
func add_building(pid: int, id: String) -> void:
	if not defs.has(id):
		push_warning("Unknown building '%s'" % id)
		return
	var list: Array = built.get(pid, [])
	var group: String = defs[id].get("group", "")
	if group != "":
		for other: String in list.duplicate():
			if defs[other].get("group", "") == group:
				list.erase(other)
	if not list.has(id):
		list.append(id)
	built[pid] = list
	_changed(pid)


func remove_building(pid: int, id: String) -> void:
	if has_building(pid, id):
		(built[pid] as Array).erase(id)
		_changed(pid)


func _changed(pid: int) -> void:
	_upkeep_cache.clear()
	if mods:
		mods.mark_province(pid)
	if economy:
		economy.recompute_province(pid)
	if military:
		military.mark_dev_dirty()
	world.province_changed.emit(pid)


func _is_upgrade(pid: int, id: String) -> bool:
	var group: String = defs.get(id, {}).get("group", "")
	if group == "":
		return false
	for other: String in buildings_in(pid):
		if defs[other].get("group", "") == group:
			return true
	return false


func _blocked_by_better(pid: int, id: String) -> bool:
	var group: String = defs[id].get("group", "")
	if group == "":
		return false
	var mine := order.find(id)
	for other: String in buildings_in(pid):
		if defs[other].get("group", "") == group and order.find(other) > mine:
			return true
	return false


func _province_sources(pid: int) -> Array:
	var out := []
	for id: String in buildings_in(pid):
		out.append({"label": name_of(id), "values": defs[id].get("modifiers", {})})
	return out


func _on_owner_changed(pid: int, _old: int, _new: int) -> void:
	_upkeep_cache.clear()
	for q in queue.duplicate():
		if q["pid"] == pid:
			queue.erase(q)


# --- ticks -----------------------------------------------------------------------

func on_month(_date: GameDate) -> void:
	for q in queue.duplicate():
		var p := world.provinces[q["pid"]]
		if p.owner != q["owner"]:
			queue.erase(q)
			continue
		if p.controller != p.owner:
			continue   # construction halts under occupation
		q["left"] -= 1
		if q["left"] <= 0:
			queue.erase(q)
			add_building(q["pid"], q["id"])
			world.message.emit(q["owner"], "%s completed in %s." % [name_of(q["id"]), p.name], &"economy")


func on_year(_date: GameDate) -> void:
	for c in world.countries:
		if c.exists() and c.index != world.player:
			_ai_build(c.index)


## AI: build the building with the best yearly return it can afford while
## keeping a reserve; forts only at the capital and on high development.
func _ai_build(ci: int) -> void:
	if economy == null:
		return
	var r: Dictionary = cfg["rules"]
	var reserve := economy.monthly_income(ci) * float(r["ai_reserve_months"])
	var c := world.countries[ci]
	# Only buildings the country's technology allows are worth scanning.
	var ids: Array[String] = []
	var cheapest := INF
	for id in order:
		var req: Dictionary = defs[id].get("requires", {})
		var ok := true
		for k in 3:
			var key: String = RealmSystem.KINDS[k] + "_tech"
			if realm and req.has(key) and realm.tech_level(ci, k) < int(req[key]):
				ok = false
		if ok:
			ids.append(id)
			cheapest = minf(cheapest, cost(ci, id))
	# rich treasuries build more
	var rounds := int(r["ai_max_per_year"]) + clampi(int(economy.treasury[ci] / maxf(1.0, economy.monthly_income(ci) * 12.0)), 0, 8)
	for _n in rounds:
		if ids.is_empty() or economy.treasury[ci] - cheapest < reserve:
			return
		var best_pid := 0
		var best_id := ""
		var best_score := 0.0
		for pid in c.provinces:
			if not in_progress(pid).is_empty():
				continue
			for id in ids:
				if not can_build(ci, pid, id):
					continue
				var s := _ai_score(ci, pid, id)
				if s > best_score:
					best_score = s
					best_pid = pid
					best_id = id
		if best_pid == 0 or economy.treasury[ci] - cost(ci, best_id) < reserve:
			return
		build(ci, best_pid, best_id)


func _ai_score(ci: int, pid: int, id: String) -> float:
	var m: Dictionary = defs[id].get("modifiers", {})
	var gain := 0.0
	gain += economy.yield_tax[pid] * float(m.get("local_tax", 0.0))
	gain += economy.yield_production[pid] * float(m.get("local_production", 0.0))
	gain += economy.yield_trade[pid] * float(m.get("local_trade", 0.0))
	var p := world.provinces[pid]
	gain += float(m.get("local_manpower", 0.0)) * p.development * 0.02
	gain += float(m.get("local_force_limit", 0.0)) * 0.1
	gain += float(m.get("local_naval_force_limit", 0.0)) * 0.05
	if m.has("local_fort"):
		var at_war := military != null and military.diplomacy != null and military.diplomacy.is_at_war(ci)
		var important := pid == world.countries[ci].capital or p.development >= 20
		gain += 0.4 if important and at_war else (0.15 if important else 0.0)
	gain -= float(defs[id].get("upkeep", 0.0))
	return gain / cost(ci, id) * 100.0


# --- scenario ------------------------------------------------------------------

## Starting buildings: forts at capitals and great cities, plus economic
## buildings in developed provinces (data: buildings.json "scenario_seed",
## then an optional scenario buildings.json listing provinces by key).
func _seed_scenario() -> void:
	var sd: Dictionary = cfg.get("scenario_seed", {})
	var by_dev: Array = sd.get("by_development", [])
	for pid in world.land_ids():
		var p := world.provinces[pid]
		if p.owner < 0:
			continue
		var c := world.countries[p.owner]
		if c.capital == pid and sd.has("capital"):
			for id: String in sd["capital"]:
				add_building(pid, id)
		for rule: Dictionary in by_dev:
			if p.development < int(rule["min_development"]):
				continue
			if rule.get("coastal", false) and not p.coastal:
				continue
			if rule.has("religion_groups") and not (rule["religion_groups"] as Array).has(world.religions[c.religion].group):
				continue
			if buildings_in(pid).size() >= slots(pid) and not _is_upgrade(pid, rule["building"]):
				continue
			if not _blocked_by_better(pid, rule["building"]):
				add_building(pid, rule["building"])
	var path := world.scenario_path.get_base_dir().path_join("buildings.json")
	if FileAccess.file_exists(path):
		var d: Variant = DataLoader.read_json(path)
		var per: Dictionary = d.get("provinces", {}) if d is Dictionary else {}
		for key: String in per:
			var pid: int = world.key_to_id.get(key, 0)
			if pid:
				for id: String in per[key]:
					add_building(pid, id)


# --- saves -----------------------------------------------------------------------

func save_state() -> Dictionary:
	var b := {}
	for pid: int in built:
		if not (built[pid] as Array).is_empty():
			b[world.provinces[pid].key] = built[pid]
	var q := []
	for e in queue:
		q.append({"province": world.provinces[e["pid"]].key, "id": e["id"],
			"owner": world.countries[e["owner"]].tag, "left": e["left"], "total": e["total"]})
	return {"built": b, "queue": q}


func load_state(data: Dictionary) -> void:
	_upkeep_cache.clear()
	built.clear()
	queue.clear()
	var b: Dictionary = data.get("built", {})
	for key: String in b:
		var pid: int = world.key_to_id.get(key, 0)
		if pid:
			var list: Array = []
			for id: String in b[key]:
				if defs.has(id):
					list.append(id)
			built[pid] = list
	for e: Dictionary in data.get("queue", []):
		var pid: int = world.key_to_id.get(e["province"], 0)
		var c := world.country_by_tag(e["owner"])
		if pid and c and defs.has(e["id"]):
			queue.append({"pid": pid, "id": e["id"], "owner": c.index, "left": int(e["left"]), "total": int(e["total"])})
	if mods:
		mods.mark_all()
	if military:
		military.mark_dev_dirty()
	if economy:
		economy.recompute_all()
