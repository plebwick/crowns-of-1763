class_name RealmSystem
extends GameSystem
## Court and government: rulers, power points (administrative, diplomatic,
## military), stability, prestige, war exhaustion and technology.
## Every number comes from data/common/realm.json; starting rulers from the
## scenario's rulers.json.

const CONFIG_FILE := "res://data/common/realm.json"
const ADM := 0
const DIP := 1
const MIL := 2
const KINDS := ["adm", "dip", "mil"]
const KIND_LABELS := ["Administrative", "Diplomatic", "Military"]

const FIRST_NAMES := {
	"christian": ["Charles", "Frederick", "Louis", "John", "Philip", "Henry", "William", "Ferdinand",
		"Francis", "Augustus", "Leopold", "Maximilian", "Peter", "Anna", "Elizabeth", "Maria"],
	"muslim": ["Ahmad", "Mahmud", "Mustafa", "Abdullah", "Ali", "Hasan", "Ibrahim", "Muhammad",
		"Osman", "Selim", "Yusuf", "Murad", "Karim", "Husayn"],
	"dharmic": ["Raghunath", "Balaji", "Madhav", "Shivaji", "Ranjit", "Jai Singh", "Pratap",
		"Krishna", "Narayan", "Devaraja"],
	"eastern": ["Rama", "Bodawpaya", "Taksin", "Gia Long", "Yongzheng", "Ienari", "Sejo",
		"Hsinbyushin", "Thammaracha", "Anouvong"],
	"default": ["Mansa", "Osei", "Agaja", "Kpengla", "Tegbesu", "Sitting Hawk", "Red Cloud",
		"Tamanend", "Mwata", "Askia"],
}

var cfg: Dictionary
var rng := RandomNumberGenerator.new()

var power := PackedFloat64Array()        ## 3 per country: adm, dip, mil
var tech := PackedInt32Array()           ## 3 per country
var stability := PackedInt32Array()
var prestige := PackedFloat64Array()
var war_exhaustion := PackedFloat64Array()
var rulers: Array[Dictionary] = []       ## {name, born, adm, dip, mil}


func get_id() -> StringName:
	return &"realm"


func setup(w: World) -> void:
	super.setup(w)
	cfg = DataLoader.read_json(CONFIG_FILE)
	rng.seed = 1763
	var n := w.countries.size()
	power.resize(n * 3)
	tech.resize(n * 3)
	stability.resize(n)
	prestige.resize(n)
	war_exhaustion.resize(n)
	rulers.clear()
	var starts: Dictionary = cfg["technology"]["start_levels"]
	var given: Dictionary = {}
	var rdata: Variant = DataLoader.read_json(w.scenario_path.get_base_dir().path_join("rulers.json"))
	if rdata is Dictionary:
		given = rdata.get("rulers", {})
	for c in w.countries:
		var i := c.index
		var group := w.religions[c.religion].group
		var lvl := int(starts.get(group, starts["default"]))
		for k in 3:
			tech[i * 3 + k] = lvl
			power[i * 3 + k] = 50.0
		stability[i] = 1
		prestige[i] = 10.0 if c.major else 0.0
		if given.has(c.tag):
			var r: Dictionary = given[c.tag].duplicate()
			r["born"] = int(r["born"])
			rulers.append(r)
		else:
			rulers.append(_random_ruler(c, w.date.year - rng.randi_range(25, 55)))


func _random_ruler(c: Country, born: int) -> Dictionary:
	var group := world.religions[c.religion].group
	var names: Array = FIRST_NAMES.get(group, FIRST_NAMES["default"])
	var nm: String = names[rng.randi() % names.size()]
	var numeral: String = ["", " I", " II", " III", " IV"][rng.randi() % 5]
	return {"name": nm + numeral, "born": born,
		"adm": rng.randi_range(0, 6), "dip": rng.randi_range(0, 6), "mil": rng.randi_range(0, 6)}


# --- queries ---------------------------------------------------------------------

func points(ci: int, kind: int) -> float:
	return power[ci * 3 + kind]


func monthly_points(ci: int, kind: int) -> float:
	return float(cfg["power"]["base_monthly"]) + float(rulers[ci][KINDS[kind]])


func tech_level(ci: int, kind: int) -> int:
	return tech[ci * 3 + kind]


func tech_name(kind: int, level: int) -> String:
	var names: Array = cfg["technology"]["names"][KINDS[kind]]
	return names[clampi(level - 1, 0, names.size() - 1)]


func tech_cost(ci: int, kind: int) -> float:
	var t: Dictionary = cfg["technology"]
	return float(t["base_cost"]) + float(t["cost_per_level"]) * tech_level(ci, kind)


func ruler_age(ci: int) -> int:
	return world.date.year - int(rulers[ci]["born"])


## Income multiplier from stability, prestige, war exhaustion and admin tech.
func tax_modifier(ci: int) -> float:
	var s: Dictionary = cfg["stability"]
	var m := 1.0 + float(s["tax_per_level"]) * stability[ci]
	m += float(cfg["prestige"]["tax_per_point"]) * prestige[ci]
	m -= float(cfg["war_exhaustion"]["tax_per_point"]) * war_exhaustion[ci]
	m += 0.03 * (tech_level(ci, ADM) - 12)
	return maxf(0.2, m)


func land_combat_modifier(ci: int) -> float:
	return 1.0 + 0.04 * (tech_level(ci, MIL) - 12)


func naval_combat_modifier(ci: int) -> float:
	return 1.0 + 0.04 * (tech_level(ci, DIP) - 12)


func stability_cost(ci: int) -> float:
	var s: Dictionary = cfg["stability"]
	return float(s["increase_cost_base"]) + float(s["increase_cost_per_level"]) * absi(stability[ci])


# --- actions ---------------------------------------------------------------------

func can_spend(ci: int, kind: int, amount: float) -> bool:
	return points(ci, kind) >= amount


func spend(ci: int, kind: int, amount: float) -> bool:
	if not can_spend(ci, kind, amount):
		return false
	power[ci * 3 + kind] -= amount
	return true


func can_buy_tech(ci: int, kind: int) -> bool:
	return tech_level(ci, kind) < int(cfg["technology"]["max_level"]) and can_spend(ci, kind, tech_cost(ci, kind))


func buy_tech(ci: int, kind: int) -> bool:
	if not can_buy_tech(ci, kind):
		return false
	spend(ci, kind, tech_cost(ci, kind))
	tech[ci * 3 + kind] += 1
	world.message.emit(ci, "%s adopts %s (%s technology %d)." % [world.countries[ci].name,
		tech_name(kind, tech_level(ci, kind)), KIND_LABELS[kind].to_lower(), tech_level(ci, kind)], &"tech")
	return true


func can_raise_stability(ci: int) -> bool:
	return stability[ci] < int(cfg["stability"]["max"]) and can_spend(ci, ADM, stability_cost(ci))


func raise_stability(ci: int) -> bool:
	if not can_raise_stability(ci):
		return false
	spend(ci, ADM, stability_cost(ci))
	stability[ci] += 1
	return true


func add_stability(ci: int, delta: int) -> void:
	var s: Dictionary = cfg["stability"]
	stability[ci] = clampi(stability[ci] + delta, int(s["min"]), int(s["max"]))


func add_prestige(ci: int, delta: float) -> void:
	var p: Dictionary = cfg["prestige"]
	prestige[ci] = clampf(prestige[ci] + delta, float(p["min"]), float(p["max"]))


func add_war_exhaustion(ci: int, delta: float) -> void:
	war_exhaustion[ci] = clampf(war_exhaustion[ci] + delta, 0.0, float(cfg["war_exhaustion"]["max"]))


func can_reduce_war_exhaustion(ci: int) -> bool:
	return war_exhaustion[ci] > 0.0 and can_spend(ci, DIP, float(cfg["war_exhaustion"]["reduce_cost"]))


func reduce_war_exhaustion(ci: int) -> bool:
	if not can_reduce_war_exhaustion(ci):
		return false
	spend(ci, DIP, float(cfg["war_exhaustion"]["reduce_cost"]))
	add_war_exhaustion(ci, -float(cfg["war_exhaustion"]["reduce_amount"]))
	return true


# --- ticks -----------------------------------------------------------------------

func on_month(_date: GameDate) -> void:
	var cap := float(cfg["power"]["cap"])
	var decay := float(cfg["prestige"]["monthly_decay"])
	var r: Dictionary = cfg["ruler"]
	for c in world.countries:
		if not c.exists():
			continue
		var i := c.index
		for k in 3:
			power[i * 3 + k] = minf(cap, power[i * 3 + k] + monthly_points(i, k))
		prestige[i] -= prestige[i] * decay
		# ruler mortality
		var age := ruler_age(i)
		var chance := float(r["monthly_death_chance_base"]) + \
			float(r["monthly_death_chance_per_year_over_50"]) * maxi(0, age - 50)
		if rng.randf() < chance:
			var old: String = rulers[i]["name"]
			rulers[i] = _random_ruler(c, world.date.year - rng.randi_range(16, 40))
			world.message.emit(i, "%s of %s has died. %s takes the throne." % [old, c.name, rulers[i]["name"]], &"court")
		if i != world.player:
			_ai(i)


## AI: buy technology when affordable, keep stability up, reduce exhaustion.
func _ai(ci: int) -> void:
	if stability[ci] < 1 and can_raise_stability(ci):
		raise_stability(ci)
	if war_exhaustion[ci] > 6.0 and can_reduce_war_exhaustion(ci):
		reduce_war_exhaustion(ci)
	for k in 3:
		if can_buy_tech(ci, k) and points(ci, k) > tech_cost(ci, k) + 100.0:
			buy_tech(ci, k)


func on_war_exhaustion_decay(ci: int, at_war: bool) -> void:
	if not at_war:
		add_war_exhaustion(ci, -float(cfg["war_exhaustion"]["monthly_decay_at_peace"]))


func save_state() -> Dictionary:
	var per := {}
	for c in world.countries:
		var i := c.index
		per[c.tag] = {"power": [power[i * 3], power[i * 3 + 1], power[i * 3 + 2]],
			"tech": [tech[i * 3], tech[i * 3 + 1], tech[i * 3 + 2]],
			"stability": stability[i], "prestige": prestige[i], "we": war_exhaustion[i],
			"ruler": rulers[i]}
	return {"countries": per, "rng": rng.state}


func load_state(data: Dictionary) -> void:
	var per: Dictionary = data.get("countries", {})
	for tag: String in per:
		var c := world.country_by_tag(tag)
		if c == null:
			continue
		var i := c.index
		var d: Dictionary = per[tag]
		for k in 3:
			power[i * 3 + k] = float(d["power"][k])
			tech[i * 3 + k] = int(d["tech"][k])
		stability[i] = int(d["stability"])
		prestige[i] = float(d["prestige"])
		war_exhaustion[i] = float(d["we"])
		rulers[i] = d["ruler"]
	if data.has("rng"):
		rng.state = int(data["rng"])
