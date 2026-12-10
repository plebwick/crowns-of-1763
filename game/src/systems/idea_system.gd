class_name IdeaSystem
extends GameSystem
## Idea groups and national ideas.
##
## A country picks idea groups into slots (opened by administrative
## technology) and buys their seven ideas in order with power of the group's
## kind. Its national idea set (traditions, seven ideas, ambition) unlocks as
## group ideas are taken. Everything an idea does is a modifier, provided to
## the ModifierSystem. Data: data/common/ideas.json, national_ideas.json and
## the scenario's ideas.json.

const CONFIG_FILE := "res://data/common/ideas.json"
const NATIONAL_FILE := "res://data/common/national_ideas.json"

var cfg: Dictionary
var groups: Dictionary = {}            ## id -> definition
var group_order: Array[String] = []
var national_cfg: Dictionary
var rng := RandomNumberGenerator.new()

## Per country: Array of [group_id, ideas_taken], in slot order.
var picked: Array[Array] = []
var _source_cache := {}                ## ci -> Array of modifier sources

## Linked by Simulation.create_default.
var mods: ModifierSystem
var realm: RealmSystem


func get_id() -> StringName:
	return &"ideas"


func setup(w: World) -> void:
	super.setup(w)
	cfg = DataLoader.read_json(CONFIG_FILE)
	groups = cfg["groups"]
	group_order.clear()
	for id: String in groups:
		group_order.append(id)
	national_cfg = DataLoader.read_json(NATIONAL_FILE)
	rng.seed = 1763
	picked.clear()
	for c in w.countries:
		picked.append([])
	if mods and not mods.country_providers.has(_modifier_sources):
		mods.country_providers.append(_modifier_sources)
	_seed_scenario()


# --- queries ---------------------------------------------------------------------

func group_name(gid: String) -> String:
	return groups.get(gid, {}).get("name", gid.capitalize())


func group_kind(gid: String) -> int:
	return RealmSystem.KINDS.find(groups[gid]["kind"])


func slots(ci: int) -> int:
	if realm == null:
		return 3
	var n := 0
	for t in cfg["slot_tech"]:
		if realm.tech_level(ci, RealmSystem.ADM) >= int(t):
			n += 1
	return n


func next_slot_tech(ci: int) -> int:
	for t in cfg["slot_tech"]:
		if realm and realm.tech_level(ci, RealmSystem.ADM) < int(t):
			return int(t)
	return 0


func taken(ci: int, gid: String) -> int:
	for e in picked[ci]:
		if e[0] == gid:
			return e[1]
	return -1


func has_group(ci: int, gid: String) -> bool:
	return taken(ci, gid) >= 0


func total_ideas(ci: int) -> int:
	var n := 0
	for e in picked[ci]:
		n += int(e[1])
	return n


func idea_cost(ci: int) -> float:
	return float(cfg["cost_per_idea"]) * maxf(0.1, 1.0 + (mods.country(ci, &"idea_cost") if mods else 0.0))


func national_set(ci: int) -> Dictionary:
	var c := world.countries[ci]
	var by_tag: Dictionary = national_cfg.get("by_tag", {})
	if by_tag.has(c.tag):
		return by_tag[c.tag]
	var by_group: Dictionary = national_cfg.get("by_religion_group", {})
	return by_group.get(world.religions[c.religion].group, by_group.get("default", {}))


func national_unlocked(ci: int) -> int:
	return mini(7, total_ideas(ci) / int(cfg["national"]["ideas_per_unlock"]))


func can_pick_group(ci: int, gid: String) -> bool:
	return groups.has(gid) and not has_group(ci, gid) and picked[ci].size() < slots(ci)


func can_take_idea(ci: int, gid: String) -> bool:
	var n := taken(ci, gid)
	if n < 0 or n >= 7 or realm == null:
		return false
	return realm.can_spend(ci, group_kind(gid), idea_cost(ci))


# --- actions ---------------------------------------------------------------------

func pick_group(ci: int, gid: String) -> bool:
	if not can_pick_group(ci, gid):
		return false
	picked[ci].append([gid, 0])
	_changed(ci)
	return true


func take_idea(ci: int, gid: String) -> bool:
	if not can_take_idea(ci, gid):
		return false
	realm.spend(ci, group_kind(gid), idea_cost(ci))
	for e in picked[ci]:
		if e[0] == gid:
			e[1] += 1
			var idea: Dictionary = groups[gid]["ideas"][e[1] - 1]
			world.message.emit(ci, "%s adopts the idea %s (%s)." % [world.countries[ci].name, idea["name"], group_name(gid)], &"ideas")
	_changed(ci)
	return true


## Abandons a group; its ideas are lost. Only allowed for empty groups or
## with 'force' (player confirmation in the UI).
func abandon_group(ci: int, gid: String, force := false) -> bool:
	for e in picked[ci]:
		if e[0] == gid and (e[1] == 0 or force):
			picked[ci].erase(e)
			_changed(ci)
			return true
	return false


func _changed(ci: int) -> void:
	_source_cache.erase(ci)
	if mods:
		mods.mark_country(ci)


# --- modifiers -------------------------------------------------------------------

func _modifier_sources(ci: int) -> Array:
	if not _source_cache.has(ci):
		_source_cache[ci] = _build_sources(ci)
	return _source_cache[ci]


func _build_sources(ci: int) -> Array:
	var out := []
	var ns := national_set(ci)
	if not ns.is_empty():
		out.append({"label": "Traditions (%s)" % ns["name"], "values": ns["traditions"]})
		var un := national_unlocked(ci)
		for i in un:
			out.append({"label": ns["ideas"][i]["name"], "values": ns["ideas"][i]["modifiers"]})
		if un >= 7:
			out.append({"label": "Ambition (%s)" % ns["name"], "values": ns["ambition"]})
	for e in picked[ci]:
		var g: Dictionary = groups[e[0]]
		for i in int(e[1]):
			out.append({"label": g["ideas"][i]["name"], "values": g["ideas"][i]["modifiers"]})
		if int(e[1]) >= 7:
			out.append({"label": "%s (complete)" % g["bonus"]["name"], "values": g["bonus"]["modifiers"]})
	return out


# --- AI --------------------------------------------------------------------------

func on_month(_date: GameDate) -> void:
	for c in world.countries:
		if c.exists() and c.index != world.player:
			_ai(c.index)


func _ai(ci: int) -> void:
	while picked[ci].size() < slots(ci):
		var gid := _ai_choose_group(ci)
		if gid == "":
			break
		pick_group(ci, gid)
	if realm == null:
		return
	# Spend only surplus: technology is bought first by the realm AI.
	var best := ""
	var best_left := -1
	for e in picked[ci]:
		if e[1] < 7 and realm.points(ci, group_kind(e[0])) >= idea_cost(ci) + 150.0:
			if 7 - e[1] > best_left:
				best_left = 7 - e[1]
				best = e[0]
	if best != "":
		take_idea(ci, best)


func _ai_choose_group(ci: int) -> String:
	var c := world.countries[ci]
	var coastal := false
	for pid in c.provinces:
		if world.provinces[pid].coastal:
			coastal = true
			break
	var total := 0.0
	var weights := {}
	for gid in group_order:
		if has_group(ci, gid):
			continue
		var g: Dictionary = groups[gid]
		var wgt := float(g.get("ai_weight", 1))
		var bias: Dictionary = g.get("ai_bias", {})
		if coastal and bias.has("coastal"):
			wgt *= float(bias["coastal"])
		if c.major and bias.has("major"):
			wgt *= float(bias["major"])
		if not coastal and gid in ["maritime", "exploration"]:
			wgt *= 0.1
		# keep a balance between the three kinds of power
		var same := 0
		for e in picked[ci]:
			if groups[e[0]]["kind"] == g["kind"]:
				same += 1
		wgt /= 1.0 + same * 1.5
		weights[gid] = wgt
		total += wgt
	if total <= 0.0:
		return ""
	var r := rng.randf() * total
	for gid: String in weights:
		r -= weights[gid]
		if r <= 0.0:
			return gid
	return weights.keys()[0]


# --- scenario and saves ------------------------------------------------------------

func _seed_scenario() -> void:
	var given := {}
	var path := world.scenario_path.get_base_dir().path_join("ideas.json")
	if FileAccess.file_exists(path):
		var d: Variant = DataLoader.read_json(path)
		if d is Dictionary:
			given = d.get("countries", {})
	for c in world.countries:
		var i := c.index
		if given.has(c.tag):
			for gid: String in given[c.tag]:
				if groups.has(gid):
					picked[i].append([gid, clampi(int(given[c.tag][gid]), 0, 7)])
			continue
		var n := mini(slots(i), 3 if c.major else 2)
		for _k in n:
			var gid := _ai_choose_group(i)
			if gid == "":
				break
			picked[i].append([gid, rng.randi_range(2, 5) if c.major else rng.randi_range(0, 3)])
	_source_cache.clear()
	if mods:
		mods.mark_all()


func save_state() -> Dictionary:
	var per := {}
	for c in world.countries:
		if not picked[c.index].is_empty():
			per[c.tag] = picked[c.index]
	return {"countries": per, "rng": str(rng.state)}


func load_state(data: Dictionary) -> void:
	for i in picked.size():
		picked[i] = []
	var per: Dictionary = data.get("countries", {})
	for tag: String in per:
		var c := world.country_by_tag(tag)
		if c == null:
			continue
		for e: Array in per[tag]:
			if groups.has(e[0]):
				picked[c.index].append([String(e[0]), int(e[1])])
	if data.has("rng"):
		rng.state = int(data["rng"])
	_source_cache.clear()
	if mods:
		mods.mark_all()
