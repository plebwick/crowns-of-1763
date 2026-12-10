class_name EconomySystem
extends GameSystem
## Basic economy. Every owned province yields taxes, production and (if
## coastal) trade, scaled by its development, terrain, culture and religion.
## Countries pay for their court, army and navy, and interest on loans.
## Balance values live in data/common/economy.json; starting finances in
## data/scenarios/<scenario>/economy.json.

const CONFIG_FILE := "res://data/common/economy.json"

enum { TAX_LOW, TAX_NORMAL, TAX_HIGH }
const TAX_LEVEL_NAMES := ["Low", "Normal", "High"]

## Ledger line ids, in display order.
const INCOME_LINES := [&"tax", &"production", &"trade"]
const EXPENSE_LINES := [&"court", &"advisors", &"army", &"navy", &"forts", &"interest"]
const LINE_LABELS := {
	&"tax": "Taxes", &"production": "Production", &"trade": "Trade",
	&"court": "Court and administration", &"advisors": "Advisor salaries", &"army": "Army upkeep",
	&"navy": "Navy upkeep", &"forts": "Fort maintenance", &"interest": "Loan interest",
}

var cfg: Dictionary
var symbol := "₵"

# per country (index)
var treasury := PackedFloat64Array()
var debt := PackedFloat64Array()
var tax_level := PackedInt32Array()
var army_maintenance := PackedFloat32Array()
var navy_maintenance := PackedFloat32Array()
var ledgers: Array[Dictionary] = []   ## last computed monthly ledger per country
var bankruptcies := PackedInt32Array()

# per province (id): cached monthly yields
var yield_tax := PackedFloat32Array()
var yield_production := PackedFloat32Array()
var yield_trade := PackedFloat32Array()

var rng := RandomNumberGenerator.new()
## Linked by Simulation.create_default (may be null in isolated tests).
var realm: RealmSystem
var military: MilitarySystem
var mods: ModifierSystem
## Extra expense lines supplied by other systems: line id -> func(ci) -> float.
## (advisors, forts...). Keeps the economy unaware of who pays for what.
var expense_providers := {}


func get_id() -> StringName:
	return &"economy"


func setup(w: World) -> void:
	super.setup(w)
	cfg = DataLoader.read_json(CONFIG_FILE)
	symbol = cfg.get("currency_symbol", "₵")
	rng.seed = 1763
	var n := world.countries.size()
	treasury.resize(n)
	debt.resize(n)
	tax_level.resize(n)
	army_maintenance.resize(n)
	navy_maintenance.resize(n)
	bankruptcies.resize(n)
	ledgers.clear()
	for i in n:
		tax_level[i] = TAX_NORMAL
		army_maintenance[i] = 1.0
		navy_maintenance[i] = 1.0
		ledgers.append({})
	var np := world.provinces.size()
	yield_tax.resize(np)
	yield_production.resize(np)
	yield_trade.resize(np)
	if not world.owner_changed.is_connected(_on_owner_changed):
		world.owner_changed.connect(_on_owner_changed)
	recompute_all()
	_apply_starting_finances()


## Re-derives starting treasuries once every system has been set up.
func reset_starting_finances() -> void:
	for c in world.countries:
		ledgers[c.index] = compute_ledger(c.index)
	_apply_starting_finances()


func _on_owner_changed(pid: int, _old: int, _new: int) -> void:
	recompute_province(pid)


# --- yields --------------------------------------------------------------------

## Multiplier for culture and religion of a province relative to its owner.
func acceptance(p: Province, c: Country) -> float:
	var inc: Dictionary = cfg["income"]
	var m := 1.0
	if not world.culture_accepted(c, p.culture):
		m *= float(inc["foreign_culture"])
	if p.religion != c.religion:
		if world.religions[p.religion].group == world.religions[c.religion].group:
			m *= float(inc["same_religion_group"])
		else:
			m *= float(inc["other_religion"])
	return m


func recompute_province(pid: int) -> void:
	var p := world.provinces[pid]
	if p.owner == Province.NO_OWNER:
		yield_tax[pid] = 0.0
		yield_production[pid] = 0.0
		yield_trade[pid] = 0.0
		return
	var c := world.countries[p.owner]
	var inc: Dictionary = cfg["income"]
	var m := acceptance(p, c)
	if c.capital == pid:
		m *= 1.0 + float(inc["capital_bonus"])
	var dev := float(p.development)
	var lt := 1.0 + _pmod(pid, &"local_tax")
	var lp := 1.0 + _pmod(pid, &"local_production")
	var ltr := 1.0 + _pmod(pid, &"local_trade")
	yield_tax[pid] = maxf(0.0, dev * float(inc["tax_per_development"]) * m * float(inc["tax_levels"][tax_level[c.index]]) * lt)
	yield_production[pid] = maxf(0.0, dev * float(inc["production_per_development"]) * m \
		* world.terrains[p.terrain].get_float("production") * lp)
	yield_trade[pid] = maxf(0.0, dev * float(inc["trade_per_coastal_development"]) * m * ltr) if p.coastal else \
		maxf(0.0, dev * float(inc["trade_per_coastal_development"]) * m * (ltr - 1.0))


func _pmod(pid: int, key: StringName) -> float:
	return mods.province(pid, key) if mods else 0.0


func _cmod(ci: int, key: StringName) -> float:
	return mods.country(ci, key) if mods else 0.0


func recompute_all() -> void:
	for pid in world.land_ids():
		recompute_province(pid)
	for c in world.countries:
		ledgers[c.index] = compute_ledger(c.index)


## Monthly income and expenses for a country, by line.
func compute_ledger(ci: int) -> Dictionary:
	var c := world.countries[ci]
	var ex: Dictionary = cfg["expenses"]
	var l := {&"tax": 0.0, &"production": 0.0, &"trade": 0.0}
	var dev := 0.0
	var coastal_dev := 0.0
	for pid in c.provinces:
		l[&"tax"] += yield_tax[pid]
		l[&"production"] += yield_production[pid]
		l[&"trade"] += yield_trade[pid]
		var p := world.provinces[pid]
		dev += p.development
		if p.coastal:
			coastal_dev += p.development
	l[&"tax"] *= maxf(0.1, 1.0 + _cmod(ci, &"tax_income"))
	l[&"production"] *= maxf(0.1, 1.0 + _cmod(ci, &"production_income"))
	l[&"trade"] *= maxf(0.1, 1.0 + _cmod(ci, &"trade_income"))
	l[&"court"] = float(ex["court_base"]) + float(ex["court_per_province"]) * c.provinces.size() if c.exists() else 0.0
	if military:
		l[&"army"] = military.upkeep(ci, false) * army_maintenance[ci]
		l[&"navy"] = military.upkeep(ci, true) * navy_maintenance[ci]
	else:
		l[&"army"] = dev * float(ex["army_per_development"]) * army_maintenance[ci]
		l[&"navy"] = coastal_dev * float(ex["navy_per_coastal_development"]) * navy_maintenance[ci]
	l[&"interest"] = debt[ci] * float(cfg["loans"]["annual_interest"]) / 12.0 * maxf(0.0, 1.0 + _cmod(ci, &"interest"))
	for line: StringName in [&"advisors", &"forts"]:
		l[line] = 0.0
	for line: StringName in expense_providers:
		l[line] = float(expense_providers[line].call(ci)) if c.exists() else 0.0
	return l


static func income_of(l: Dictionary) -> float:
	var s := 0.0
	for k in INCOME_LINES:
		s += l.get(k, 0.0)
	return s


static func expenses_of(l: Dictionary) -> float:
	var s := 0.0
	for k in EXPENSE_LINES:
		s += l.get(k, 0.0)
	return s


func monthly_income(ci: int) -> float:
	return income_of(ledgers[ci])


func monthly_balance(ci: int) -> float:
	return income_of(ledgers[ci]) - expenses_of(ledgers[ci])


# --- ticks -----------------------------------------------------------------------

func on_month(_date: GameDate) -> void:
	# Province yields are cached and refreshed when a province changes
	# (development, tax level, owner via recompute_province); only the
	# per-country sums are rebuilt here.
	for c in world.countries:
		ledgers[c.index] = compute_ledger(c.index)
		if c.exists() and c.index != world.player and _ai_budget(c.index, ledgers[c.index]):
			ledgers[c.index] = compute_ledger(c.index)
	for c in world.countries:
		if not c.exists():
			continue
		var i := c.index
		treasury[i] += monthly_balance(i)
		if treasury[i] < 0.0:
			_cover_deficit(i)


## AI: full maintenance in war; in peace cut maintenance when in deficit and,
## if that is not enough, disband units above the force limit.
## Returns true when it changed anything (the ledger must be recomputed).
func _ai_budget(ci: int, l: Dictionary) -> bool:
	if military == null:
		return false
	var before := Vector2(army_maintenance[ci], navy_maintenance[ci])
	var at_war := military.diplomacy != null and military.diplomacy.is_at_war(ci)
	var bal := income_of(l) - expenses_of(l)
	var inc := income_of(l)
	if at_war:
		army_maintenance[ci] = 1.0
		navy_maintenance[ci] = 1.0 if bal > 0.0 or treasury[ci] > inc * 3.0 else 0.5
		return before != Vector2(army_maintenance[ci], navy_maintenance[ci])
	if bal < 0.0:
		army_maintenance[ci] = maxf(0.5, army_maintenance[ci] - 0.25)
		navy_maintenance[ci] = maxf(0.25, navy_maintenance[ci] - 0.25)
		l = compute_ledger(ci)
		if income_of(l) - expenses_of(l) < 0.0 and treasury[ci] < inc * 6.0:
			military.ai_downsize(ci)
		return true
	elif bal > inc * 0.2:
		army_maintenance[ci] = minf(1.0, army_maintenance[ci] + 0.25)
		navy_maintenance[ci] = minf(1.0, navy_maintenance[ci] + 0.25)
	return before != Vector2(army_maintenance[ci], navy_maintenance[ci])


func on_year(_date: GameDate) -> void:
	_grow_development()
	for c in world.countries:
		if c.exists() and c.index != world.player:
			_ai_invest(c.index)
	recompute_all()


func _cover_deficit(ci: int) -> void:
	var guard := 0
	while treasury[ci] < 0.0 and guard < 20:
		guard += 1
		if not can_take_loan(ci):
			_bankrupt(ci)
			return
		take_loan(ci)


func _bankrupt(ci: int) -> void:
	# Debts are repudiated; the realm's economy suffers.
	debt[ci] = 0.0
	treasury[ci] = 0.0
	bankruptcies[ci] += 1
	if realm:
		realm.add_stability(ci, int(realm.cfg["stability"]["on_bankruptcy"]))
	for pid in world.countries[ci].provinces:
		var p := world.provinces[pid]
		p.development = maxi(1, int(round(p.development * 0.9)))
	world.country_bankrupt.emit(ci)


func _grow_development() -> void:
	var dev_cfg: Dictionary = cfg["development"]
	var base := float(dev_cfg["yearly_growth_chance"])
	for pid in world.land_ids():
		var p := world.provinces[pid]
		if p.owner == Province.NO_OWNER:
			continue
		var chance := base * float(dev_cfg["growth_by_tax_level"][tax_level[p.owner]]) \
			/ world.terrains[p.terrain].get_float("development_cost")
		if rng.randf() < chance:
			_raise_development(pid)


func _raise_development(pid: int) -> void:
	var p := world.provinces[pid]
	p.development += 1
	p.population *= 1.0 + float(cfg["development"]["population_per_level"])
	recompute_province(pid)
	world.province_changed.emit(pid)


## Very simple AI: pay off loans, keep a reserve of half a year's income,
## invest the rest in the cheapest development available.
func _ai_invest(ci: int) -> void:
	var c := world.countries[ci]
	var reserve := monthly_income(ci) * 6.0
	var g := 0
	while debt[ci] > 0.0 and treasury[ci] - minf(debt[ci], loan_size(ci)) > reserve and g < 20:
		g += 1
		repay_loan(ci)
	var guard := 0
	var budget := clampi(int(treasury[ci] / maxf(1.0, monthly_income(ci) * 12.0)) * 2, 5, 30)
	while guard < budget:
		guard += 1
		var best := 0
		var best_cost := INF
		for pid in c.provinces:
			var cost := develop_cost(pid)
			if cost < best_cost:
				best_cost = cost
				best = pid
		if best == 0 or treasury[ci] - best_cost < reserve:
			return
		treasury[ci] -= best_cost
		_raise_development(best)


# --- player actions -------------------------------------------------------------

func develop_cost(pid: int) -> float:
	var p := world.provinces[pid]
	var d: Dictionary = cfg["development"]
	var m := 1.0 + _pmod(pid, &"local_development_cost")
	if p.owner >= 0:
		m += _cmod(p.owner, &"development_cost")
	return (float(d["invest_base_cost"]) + float(d["invest_cost_per_level"]) * p.development) \
		* world.terrains[p.terrain].get_float("development_cost") * maxf(0.1, m)


func can_develop(ci: int, pid: int) -> bool:
	var p := world.get_province(pid)
	return p != null and p.owner == ci and treasury[ci] >= develop_cost(pid)


func develop(ci: int, pid: int) -> bool:
	if not can_develop(ci, pid):
		return false
	treasury[ci] -= develop_cost(pid)
	_raise_development(pid)
	ledgers[ci] = compute_ledger(ci)
	world.treasury_changed.emit(ci)
	return true


func loan_size(ci: int) -> float:
	var l: Dictionary = cfg["loans"]
	return maxf(float(l["minimum_size"]), snappedf(monthly_income(ci) * float(l["size_in_months_of_income"]), 10.0))


func can_take_loan(ci: int) -> bool:
	var l: Dictionary = cfg["loans"]
	return debt[ci] + loan_size(ci) <= maxf(float(l["minimum_size"]) * 4.0,
		monthly_income(ci) * float(l["max_debt_in_months_of_income"]))


func take_loan(ci: int) -> bool:
	if not can_take_loan(ci):
		return false
	var s := loan_size(ci)
	treasury[ci] += s
	debt[ci] += s
	ledgers[ci] = compute_ledger(ci)
	world.treasury_changed.emit(ci)
	return true


func can_repay(ci: int) -> bool:
	return debt[ci] > 0.0 and treasury[ci] >= minf(debt[ci], loan_size(ci))


func repay_loan(ci: int) -> bool:
	if not can_repay(ci):
		return false
	var s := minf(debt[ci], loan_size(ci))
	treasury[ci] -= s
	debt[ci] -= s
	ledgers[ci] = compute_ledger(ci)
	world.treasury_changed.emit(ci)
	return true


func set_tax_level(ci: int, level: int) -> void:
	tax_level[ci] = clampi(level, TAX_LOW, TAX_HIGH)
	for pid in world.countries[ci].provinces:
		recompute_province(pid)
	ledgers[ci] = compute_ledger(ci)
	world.treasury_changed.emit(ci)


func set_army_maintenance(ci: int, v: float) -> void:
	army_maintenance[ci] = clampf(v, 0.25, 1.0)
	ledgers[ci] = compute_ledger(ci)
	world.treasury_changed.emit(ci)


func set_navy_maintenance(ci: int, v: float) -> void:
	navy_maintenance[ci] = clampf(v, 0.0, 1.0)
	ledgers[ci] = compute_ledger(ci)
	world.treasury_changed.emit(ci)


# --- setup and saves --------------------------------------------------------------

func _apply_starting_finances() -> void:
	var months := float(cfg["start"]["treasury_in_months_of_income"])
	for c in world.countries:
		treasury[c.index] = snappedf(monthly_income(c.index) * months, 1.0)
	var path := world.scenario_path.get_base_dir().path_join("economy.json")
	if not FileAccess.file_exists(path):
		return
	var s: Variant = DataLoader.read_json(path)
	var per: Dictionary = s.get("countries", {}) if s is Dictionary else {}
	for tag: String in per:
		var c := world.country_by_tag(tag)
		if c == null:
			continue
		var inc := monthly_income(c.index)
		var d: Dictionary = per[tag]
		if d.has("treasury_months"):
			treasury[c.index] = snappedf(inc * float(d["treasury_months"]), 1.0)
		if d.has("debt_months"):
			debt[c.index] = snappedf(inc * float(d["debt_months"]), 10.0)
		ledgers[c.index] = compute_ledger(c.index)


func save_state() -> Dictionary:
	var per := {}
	for c in world.countries:
		var i := c.index
		per[c.tag] = {"treasury": treasury[i], "debt": debt[i], "tax_level": tax_level[i],
			"army": army_maintenance[i], "navy": navy_maintenance[i], "bankruptcies": bankruptcies[i]}
	return {"countries": per, "rng": str(rng.state)}


func load_state(data: Dictionary) -> void:
	var per: Dictionary = data.get("countries", {})
	for tag: String in per:
		var c := world.country_by_tag(tag)
		if c == null:
			continue
		var d: Dictionary = per[tag]
		var i := c.index
		treasury[i] = float(d.get("treasury", 0.0))
		debt[i] = float(d.get("debt", 0.0))
		tax_level[i] = int(d.get("tax_level", TAX_NORMAL))
		army_maintenance[i] = float(d.get("army", 1.0))
		navy_maintenance[i] = float(d.get("navy", 1.0))
		bankruptcies[i] = int(d.get("bankruptcies", 0))
	if data.has("rng"):
		rng.state = int(data["rng"])
	recompute_all()
