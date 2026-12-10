class_name ScriptEngine
extends RefCounted
## Evaluates the small condition/effect language used by events and
## decisions in data files. Everything is plain JSON so new content needs no
## code. A scope is a country (always) and optionally a province.
##
## Conditions (a Dictionary; several keys in one Dictionary must all hold):
##   {"all": [c, ...]}  {"any": [c, ...]}  {"not": c}
##   {"tag": "GBR"}  {"tags": ["GBR", "FRA"]}  {"major": true}  {"player": true}
##   {"religion": "catholic"}  {"religion_group": "christian"}  {"at_war": true}
##   {"has_flag": "x"}  {"has_global_flag": "x"}  {"has_modifier": "id"}
##   {"has_idea_group": "trade"}  {"ideas_in": {"group": "trade", ">=": 3}}
##   {"exists": "PLC"}  {"is_subject": true}  {"owns": "province_key"}
##   {"chance": 0.25}
##   Numbers: {"<value>": {">=": n}} or {"<value>": n} (meaning >=) for values
##   year, stability, prestige, war_exhaustion, treasury, debt, income,
##   debt_months, provinces, development, adm_tech, dip_tech, mil_tech,
##   adm, dip, mil, manpower_fraction, ruler_adm, ruler_dip, ruler_mil, ruler_age.
##   Province scope: {"province": {conditions}} with development, coastal,
##   is_capital, terrain, has_building, occupied.
##
## Effects (a Dictionary of effect -> argument, applied in key order, or an
## Array of such Dictionaries):
##   add_treasury: n | {"months_income": n}     add_stability / add_prestige /
##   add_war_exhaustion / add_adm / add_dip / add_mil: n
##   add_manpower: fraction of maximum      add_debt: {"months_income": n}
##   add_country_modifier: {id, name, months (0 = permanent), modifiers}
##   remove_country_modifier: id     set_flag / clear_flag / set_global_flag: name
##   add_province_modifier: {id, name, months, modifiers} (event province, else capital)
##   add_development: n (event province, else capital)
##   add_building: id (event province, else capital)
##   add_opinion: {"tag": "FRA", "value": 25}   message: "text"

var world: World
var realm: RealmSystem
var economy: EconomySystem
var military: MilitarySystem
var diplomacy: DiplomacySystem
var ideas: IdeaSystem
var buildings: BuildingSystem
var mods: ModifierSystem
var rng: RandomNumberGenerator

var country_flags: Array[Dictionary] = []   ## ci -> {flag: true}
var global_flags := {}

const NUMBER_OPS := [">=", "<=", ">", "<", "=="]


func setup(w: World) -> void:
	world = w
	country_flags.clear()
	for c in w.countries:
		country_flags.append({})
	global_flags.clear()


# --- conditions ------------------------------------------------------------------

func check(cond: Variant, ci: int, pid := 0) -> bool:
	if cond == null:
		return true
	if cond is Array:
		for c: Variant in cond:
			if not check(c, ci, pid):
				return false
		return true
	if not cond is Dictionary:
		push_warning("ScriptEngine: bad condition %s" % str(cond))
		return false
	for key: String in cond:
		if key.begins_with("_"):
			continue
		if not _check_one(key, cond[key], ci, pid):
			return false
	return true


func _check_one(key: String, arg: Variant, ci: int, pid: int) -> bool:
	var c := world.countries[ci]
	match key:
		"all":
			return check(arg, ci, pid)
		"any":
			for x: Variant in arg:
				if check(x, ci, pid):
					return true
			return false
		"not":
			return not check(arg, ci, pid)
		"tag":
			return c.tag == arg
		"tags":
			return (arg as Array).has(c.tag)
		"major":
			return c.major == bool(arg)
		"player":
			return (ci == world.player) == bool(arg)
		"religion":
			return world.religions[c.religion].id == arg
		"religion_group":
			return world.religions[c.religion].group == arg
		"at_war":
			return (diplomacy != null and diplomacy.is_at_war(ci)) == bool(arg)
		"has_flag":
			return country_flags[ci].has(arg)
		"has_global_flag":
			return global_flags.has(arg)
		"has_modifier":
			return mods != null and mods.has_country(ci, arg)
		"has_idea_group":
			return ideas != null and ideas.has_group(ci, arg)
		"ideas_in":
			return ideas != null and _compare(float(ideas.taken(ci, arg["group"])), arg)
		"exists":
			var o := world.country_by_tag(arg)
			return o != null and o.exists()
		"is_subject":
			return (diplomacy != null and diplomacy.overlord_of(ci) >= 0) == bool(arg)
		"owns":
			var p: int = world.key_to_id.get(arg, 0)
			return p != 0 and world.provinces[p].owner == ci
		"chance":
			return rng.randf() < float(arg)
		"province":
			return pid != 0 and _check_province(arg, pid)
	var v: Variant = value_of(key, ci)
	if v == null:
		push_warning("ScriptEngine: unknown condition '%s'" % key)
		return false
	return _compare(float(v), arg)


func _check_province(cond: Dictionary, pid: int) -> bool:
	var p := world.provinces[pid]
	for key: String in cond:
		var arg: Variant = cond[key]
		var ok := true
		match key:
			"development":
				ok = _compare(float(p.development), arg)
			"coastal":
				ok = p.coastal == bool(arg)
			"is_capital":
				ok = (p.owner >= 0 and world.countries[p.owner].capital == pid) == bool(arg)
			"terrain":
				ok = world.terrains[p.terrain].id == arg
			"has_building":
				ok = buildings != null and buildings.has_building(pid, arg)
			"occupied":
				ok = (p.controller != p.owner) == bool(arg)
			_:
				push_warning("ScriptEngine: unknown province condition '%s'" % key)
				ok = false
		if not ok:
			return false
	return true


func _compare(v: float, arg: Variant) -> bool:
	if arg is Dictionary:
		for op: String in arg:
			if not NUMBER_OPS.has(op):
				continue
			var n := float(arg[op])
			var ok := true
			match op:
				">=": ok = v >= n
				"<=": ok = v <= n
				">": ok = v > n
				"<": ok = v < n
				"==": ok = is_equal_approx(v, n)
			if not ok:
				return false
		return true
	return v >= float(arg)


## Numeric values conditions can test. Null when unknown.
func value_of(key: String, ci: int) -> Variant:
	var c := world.countries[ci]
	match key:
		"year": return world.date.year
		"month": return world.date.month
		"provinces": return c.provinces.size()
		"development":
			var t := 0
			for pid in c.provinces:
				t += world.provinces[pid].development
			return t
	if realm:
		match key:
			"stability": return realm.stability[ci]
			"prestige": return realm.prestige[ci]
			"war_exhaustion": return realm.war_exhaustion[ci]
			"adm_tech": return realm.tech_level(ci, RealmSystem.ADM)
			"dip_tech": return realm.tech_level(ci, RealmSystem.DIP)
			"mil_tech": return realm.tech_level(ci, RealmSystem.MIL)
			"adm": return realm.points(ci, RealmSystem.ADM)
			"dip": return realm.points(ci, RealmSystem.DIP)
			"mil": return realm.points(ci, RealmSystem.MIL)
			"ruler_adm": return int(realm.rulers[ci]["adm"])
			"ruler_dip": return int(realm.rulers[ci]["dip"])
			"ruler_mil": return int(realm.rulers[ci]["mil"])
			"ruler_age": return realm.ruler_age(ci)
	if economy:
		match key:
			"treasury": return economy.treasury[ci]
			"debt": return economy.debt[ci]
			"income": return economy.monthly_income(ci)
			"debt_months": return economy.debt[ci] / maxf(0.1, economy.monthly_income(ci))
	if military:
		match key:
			"manpower_fraction": return military.manpower[ci] / maxf(1.0, military.max_manpower(ci))
			"regiments": return military.regiment_count(ci, false)
			"ships": return military.regiment_count(ci, true)
	return null


# --- effects ---------------------------------------------------------------------

func apply(effects: Variant, ci: int, pid := 0) -> void:
	if effects == null:
		return
	if effects is Array:
		for e: Variant in effects:
			apply(e, ci, pid)
		return
	for key: String in effects:
		if key.begins_with("_"):
			continue
		_apply_one(key, effects[key], ci, pid)


func _apply_one(key: String, arg: Variant, ci: int, pid: int) -> void:
	var c := world.countries[ci]
	var target_pid := pid if pid != 0 else c.capital
	match key:
		"add_treasury":
			if economy:
				economy.treasury[ci] += _amount(arg, ci)
				world.treasury_changed.emit(ci)
		"add_debt":
			if economy:
				economy.debt[ci] = maxf(0.0, economy.debt[ci] + _amount(arg, ci))
		"add_stability":
			if realm: realm.add_stability(ci, int(arg))
		"add_prestige":
			if realm: realm.add_prestige(ci, float(arg))
		"add_war_exhaustion":
			if realm: realm.add_war_exhaustion(ci, float(arg))
		"add_adm", "add_dip", "add_mil":
			if realm:
				var k := ["add_adm", "add_dip", "add_mil"].find(key)
				var cap := float(realm.cfg["power"]["cap"])
				realm.power[ci * 3 + k] = clampf(realm.power[ci * 3 + k] + float(arg), 0.0, cap)
		"add_manpower":
			if military:
				military.manpower[ci] = clampf(military.manpower[ci] + float(arg) * military.max_manpower(ci),
					0.0, military.max_manpower(ci))
		"add_country_modifier":
			if mods:
				mods.add_country(ci, arg["id"], arg.get("name", arg["id"]), arg["modifiers"], int(arg.get("months", 0)))
		"remove_country_modifier":
			if mods: mods.remove_country(ci, arg)
		"add_province_modifier":
			if mods and target_pid:
				mods.add_province(target_pid, arg["id"], arg.get("name", arg["id"]), arg["modifiers"], int(arg.get("months", 0)))
				if economy: economy.recompute_province(target_pid)
				if military: military.mark_dev_dirty()
		"set_flag":
			country_flags[ci][arg] = true
		"clear_flag":
			country_flags[ci].erase(arg)
		"set_global_flag":
			global_flags[arg] = true
		"add_development":
			if target_pid:
				var p := world.provinces[target_pid]
				p.development = maxi(1, p.development + int(arg))
				if economy: economy.recompute_province(target_pid)
				if military: military.mark_dev_dirty()
				world.province_changed.emit(target_pid)
		"add_building":
			if buildings and target_pid:
				buildings.add_building(target_pid, arg)
		"add_opinion":
			var o := world.country_by_tag(arg["tag"])
			if diplomacy and o:
				# both directions: an event about a neighbour colours both courts
				diplomacy.add_opinion(ci, o.index, float(arg["value"]))
				diplomacy.add_opinion(o.index, ci, float(arg["value"]))
		"message":
			world.message.emit(ci, String(arg), &"event")
		_:
			push_warning("ScriptEngine: unknown effect '%s'" % key)


func _amount(arg: Variant, ci: int) -> float:
	if arg is Dictionary:
		var inc := economy.monthly_income(ci) if economy else 0.0
		return float(arg.get("months_income", 0.0)) * inc + float(arg.get("flat", 0.0))
	return float(arg)


## Human-readable summary of effects for tooltips and option buttons.
func describe(effects: Variant, ci: int) -> String:
	if effects == null:
		return ""
	if effects is Array:
		var all := []
		for e: Variant in effects:
			all.append(describe(e, ci))
		return "\n".join(all)
	var lines := []
	for key: String in effects:
		var arg: Variant = effects[key]
		match key:
			"add_treasury": lines.append("%+d ducats" % roundi(_amount(arg, ci)))
			"add_debt": lines.append("%+d ducats of debt" % roundi(_amount(arg, ci)))
			"add_stability": lines.append("Stability %+d" % int(arg))
			"add_prestige": lines.append("Prestige %+d" % roundi(float(arg)))
			"add_war_exhaustion": lines.append("War exhaustion %+.1f" % float(arg))
			"add_adm": lines.append("%+d administrative power" % int(arg))
			"add_dip": lines.append("%+d diplomatic power" % int(arg))
			"add_mil": lines.append("%+d military power" % int(arg))
			"add_manpower": lines.append("%+d%% manpower" % roundi(float(arg) * 100.0))
			"add_country_modifier", "add_province_modifier":
				var months := int(arg.get("months", 0))
				lines.append("'%s'%s: %s" % [arg.get("name", arg["id"]),
					" for %d years" % (months / 12) if months >= 12 else (" for %d months" % months if months > 0 else ""),
					mods.describe(arg["modifiers"]) if mods else ""])
			"remove_country_modifier": lines.append("Removes '%s'" % arg)
			"add_development": lines.append("Development %+d" % int(arg))
			"add_building": lines.append("Builds a %s" % (buildings.name_of(arg).to_lower() if buildings else arg))
			"add_opinion": lines.append("Relations with %s %+d" % [arg["tag"], int(arg["value"])])
	return "\n".join(lines)


const VALUE_LABELS := {
	"adm": "Administrative power", "dip": "Diplomatic power", "mil": "Military power",
	"adm_tech": "Administrative technology", "dip_tech": "Diplomatic technology", "mil_tech": "Military technology",
	"treasury": "Treasury", "debt": "Debt", "income": "Monthly income", "debt_months": "Debt (months of income)",
	"stability": "Stability", "prestige": "Prestige", "war_exhaustion": "War exhaustion", "year": "Year",
	"provinces": "Provinces", "development": "Total development", "regiments": "Regiments", "ships": "Ships",
	"manpower_fraction": "Manpower (share of maximum)",
}


## Readable requirement lines for a condition (decision tooltips).
func describe_condition(cond: Variant, negate := false) -> String:
	if not cond is Dictionary:
		return ""
	var out := []
	for k: String in cond:
		var v: Variant = cond[k]
		var line := ""
		match k:
			"not":
				line = describe_condition(v, not negate)
				if line != "":
					out.append(line)
				continue
			"all":
				for x: Variant in v:
					out.append(describe_condition(x, negate))
				continue
			"any":
				var parts := []
				for x: Variant in v:
					parts.append(describe_condition(x, negate).replace("\n", " and "))
				out.append("One of: " + "; ".join(parts))
				continue
			"at_war":
				line = "At war" if bool(v) != negate else "At peace"
				out.append(line)
				continue
			"has_modifier":
				out.append(("Has '%s'" if not negate else "Does not have '%s'") % String(v).replace("_", " ").capitalize())
				continue
			"has_flag":
				out.append(("Has '%s'" if not negate else "Has not '%s'") % String(v).replace("_", " "))
				continue
			"ideas_in":
				var g := ideas.group_name(v["group"]) if ideas else String(v["group"])
				out.append("At least %d %s ideas" % [int(v.get(">=", 1)), g])
				continue
			"tag", "tags", "religion", "religion_group", "major", "player":
				continue
		var label: String = VALUE_LABELS.get(k, k.replace("_", " ").capitalize())
		if v is Dictionary:
			for op: String in v:
				var n := float(v[op])
				var num := str(int(n)) if is_equal_approx(n, roundf(n)) else "%.1f" % n
				var word: String = {">=": "at least", "<=": "at most", ">": "more than", "<": "less than", "==": "exactly"}.get(op, op)
				out.append("%s%s %s %s" % ["Not: " if negate else "", label, word, num])
		else:
			out.append("%s%s at least %s" % ["Not: " if negate else "", label, str(v)])
	return "\n".join(out)


func save_state() -> Dictionary:
	var per := {}
	for c in world.countries:
		if not country_flags[c.index].is_empty():
			per[c.tag] = country_flags[c.index].keys()
	return {"flags": per, "global": global_flags.keys()}


func load_state(data: Dictionary) -> void:
	for i in country_flags.size():
		country_flags[i] = {}
	var per: Dictionary = data.get("flags", {})
	for tag: String in per:
		var c := world.country_by_tag(tag)
		if c:
			for f: String in per[tag]:
				country_flags[c.index][f] = true
	global_flags.clear()
	for f: String in data.get("global", []):
		global_flags[f] = true
