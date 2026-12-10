class_name AdvisorSystem
extends GameSystem
## Court advisors. One per kind of power (administrative, diplomatic,
## military). Each gives monthly power equal to its skill plus the modifiers
## of its type, for a monthly salary. Candidates come from a pool that is
## refreshed every year. Data: data/common/advisors.json.

const CONFIG_FILE := "res://data/common/advisors.json"

var cfg: Dictionary
var types: Dictionary = {}
var rng := RandomNumberGenerator.new()

## Per country: [adm, dip, mil] -> advisor Dictionary or {} when the seat is empty.
## An advisor is {name, type, skill, born}.
var hired: Array[Array] = []
## Per country: Array of candidate advisors.
var pool: Array[Array] = []
var _months := 0

## Linked by Simulation.create_default.
var mods: ModifierSystem
var realm: RealmSystem
var economy: EconomySystem


func get_id() -> StringName:
	return &"advisors"


func setup(w: World) -> void:
	super.setup(w)
	cfg = DataLoader.read_json(CONFIG_FILE)
	types = cfg["types"]
	rng.seed = 1764
	hired.clear()
	pool.clear()
	for c in w.countries:
		hired.append([{}, {}, {}])
		pool.append([])
	if mods and not mods.country_providers.has(_modifier_sources):
		mods.country_providers.append(_modifier_sources)
	if economy and not economy.expense_providers.has(&"advisors"):
		economy.expense_providers[&"advisors"] = salaries
	for c in w.countries:
		_refresh_pool(c.index)
		_seed(c)


# --- queries ---------------------------------------------------------------------

func type_name(t: String) -> String:
	return types.get(t, {}).get("name", t.capitalize())


func kind_of(t: String) -> int:
	return RealmSystem.KINDS.find(types[t]["kind"])


func salary(ci: int, adv: Dictionary) -> float:
	if adv.is_empty():
		return 0.0
	var s: Array = cfg["salary_by_skill"]
	var m := 1.0 + (mods.country(ci, &"advisor_cost") if mods else 0.0)
	return float(s[clampi(int(adv["skill"]) - 1, 0, s.size() - 1)]) * maxf(0.1, m)


func hire_cost(ci: int, adv: Dictionary) -> float:
	return salary(ci, adv) * float(cfg["hire_cost_months"])


func salaries(ci: int) -> float:
	var t := 0.0
	for a: Dictionary in hired[ci]:
		t += salary(ci, a)
	return t


func advisor(ci: int, kind: int) -> Dictionary:
	return hired[ci][kind]


func candidates(ci: int, kind := -1) -> Array:
	var out := []
	for a: Dictionary in pool[ci]:
		if kind < 0 or kind_of(a["type"]) == kind:
			out.append(a)
	return out


func describe(adv: Dictionary) -> String:
	if adv.is_empty():
		return ""
	var t: Dictionary = types[adv["type"]]
	var parts := ["+%d %s power a month" % [int(adv["skill"]), RealmSystem.KIND_LABELS[kind_of(adv["type"])].to_lower()]]
	if mods:
		parts.append(mods.describe(t["modifiers"]))
	return ", ".join(parts)


func can_hire(ci: int, adv: Dictionary) -> bool:
	return pool[ci].has(adv) and economy != null and economy.treasury[ci] >= hire_cost(ci, adv)


# --- actions ---------------------------------------------------------------------

func hire(ci: int, adv: Dictionary) -> bool:
	if not can_hire(ci, adv):
		return false
	economy.treasury[ci] -= hire_cost(ci, adv)
	pool[ci].erase(adv)
	var k := kind_of(adv["type"])
	hired[ci][k] = adv
	_changed(ci)
	world.message.emit(ci, "%s hires %s as %s." % [world.countries[ci].name, adv["name"], type_name(adv["type"]).to_lower()], &"court")
	return true


func dismiss(ci: int, kind: int) -> void:
	if not hired[ci][kind].is_empty():
		hired[ci][kind] = {}
		_changed(ci)


func _changed(ci: int) -> void:
	if mods:
		mods.mark_country(ci)
	if economy:
		economy.ledgers[ci] = economy.compute_ledger(ci)
		world.treasury_changed.emit(ci)


func _modifier_sources(ci: int) -> Array:
	var out := []
	for k in 3:
		var a: Dictionary = hired[ci][k]
		if a.is_empty():
			continue
		var vals: Dictionary = (types[a["type"]]["modifiers"] as Dictionary).duplicate()
		var key: String = RealmSystem.KINDS[k] + "_monthly"
		vals[key] = float(vals.get(key, 0.0)) + float(a["skill"])
		out.append({"label": "%s (%s, skill %d)" % [a["name"], type_name(a["type"]), int(a["skill"])], "values": vals})
	return out


# --- generation ------------------------------------------------------------------

func _new_advisor(c: Country, t: String) -> Dictionary:
	var group := world.religions[c.religion].group
	var firsts: Array = RealmSystem.FIRST_NAMES.get(group, RealmSystem.FIRST_NAMES["default"])
	var surs: Dictionary = cfg["surnames"]
	var lasts: Array = surs.get(group, surs["default"])
	var w: Array = cfg["skill_weights"]
	var total := 0.0
	for x in w:
		total += float(x)
	var r := rng.randf() * total
	var skill := 1
	for i in w.size():
		r -= float(w[i])
		if r <= 0.0:
			skill = i + 1
			break
	return {"name": "%s %s" % [firsts[rng.randi() % firsts.size()], lasts[rng.randi() % lasts.size()]],
		"type": t, "skill": skill, "born": world.date.year - rng.randi_range(25, 55)}


func _refresh_pool(ci: int) -> void:
	var c := world.countries[ci]
	pool[ci] = []
	var by_kind := [[], [], []]
	for t: String in types:
		by_kind[kind_of(t)].append(t)
	for k in 3:
		for _i in int(cfg["pool_per_kind"]):
			var list: Array = by_kind[k]
			pool[ci].append(_new_advisor(c, list[rng.randi() % list.size()]))


func _seed(c: Country) -> void:
	var ci := c.index
	for k in 3:
		if not c.major and rng.randf() < 0.5:
			continue
		var cands := candidates(ci, k)
		if cands.is_empty():
			continue
		var a: Dictionary = cands[rng.randi() % cands.size()]
		if c.major:
			a["skill"] = maxi(int(a["skill"]), 2)
		pool[ci].erase(a)
		hired[ci][k] = a


# --- ticks -----------------------------------------------------------------------

func on_month(_date: GameDate) -> void:
	_months += 1
	var refresh := _months % int(cfg["pool_refresh_months"]) == 0
	var death := float(cfg["death_chance_monthly"])
	for c in world.countries:
		if not c.exists():
			continue
		var i := c.index
		if refresh:
			_refresh_pool(i)
		for k in 3:
			var a: Dictionary = hired[i][k]
			if a.is_empty():
				continue
			var age := world.date.year - int(a["born"])
			if rng.randf() < death * (1.0 + maxi(0, age - 60) * 0.2):
				world.message.emit(i, "Your %s, %s, has died." % [type_name(a["type"]).to_lower(), a["name"]], &"court")
				hired[i][k] = {}
				_changed(i)
		if i != world.player:
			_ai(i)


## AI: fill empty seats with the best advisor it can comfortably pay for;
## dismiss advisors when the treasury is in trouble.
func _ai(ci: int) -> void:
	if economy == null:
		return
	var bal := economy.monthly_balance(ci)
	if bal < 0.0 and economy.treasury[ci] < economy.monthly_income(ci):
		for k in [2, 1, 0]:
			if not hired[ci][k].is_empty():
				dismiss(ci, k)
				return
	for k in 3:
		if not hired[ci][k].is_empty():
			continue
		var best: Dictionary = {}
		for a: Dictionary in candidates(ci, k):
			if salary(ci, a) < bal * 0.5 and can_hire(ci, a) and (best.is_empty() or int(a["skill"]) > int(best["skill"])):
				best = a
		if not best.is_empty():
			hire(ci, best)
			return


# --- saves -----------------------------------------------------------------------

func save_state() -> Dictionary:
	var per := {}
	for c in world.countries:
		per[c.tag] = {"hired": hired[c.index], "pool": pool[c.index]}
	return {"countries": per, "months": _months, "rng": str(rng.state)}


func load_state(data: Dictionary) -> void:
	var per: Dictionary = data.get("countries", {})
	for tag: String in per:
		var c := world.country_by_tag(tag)
		if c == null:
			continue
		var h: Array = per[tag]["hired"]
		for k in 3:
			hired[c.index][k] = _fix(h[k]) if k < h.size() else {}
		pool[c.index] = []
		for a: Dictionary in per[tag]["pool"]:
			if types.has(a.get("type", "")):
				pool[c.index].append(_fix(a))
	_months = int(data.get("months", 0))
	if data.has("rng"):
		rng.state = int(data["rng"])
	if mods:
		mods.mark_all()


static func _fix(a: Dictionary) -> Dictionary:
	if a.is_empty():
		return a
	a["skill"] = int(a["skill"])
	a["born"] = int(a["born"])
	return a
