class_name ModifierSystem
extends GameSystem
## One place for every bonus and penalty in the game.
##
## A modifier is a named source ("Stability +2", "Quality ideas: Drill",
## "Workshop") that adds values to keys from data/common/modifiers.json.
## Systems never hard-code where bonuses come from: they ask
##   mods.country(ci, &"tax_income")   or   mods.province(pid, &"local_tax")
## and get the sum. There are two ways to add sources:
##  * providers: callables registered by systems that compute their sources on
##    demand (technology, stability, ideas, buildings...). Country sources are
##    re-read when a country is marked dirty and at least once a month;
##    province sources only when the province is marked dirty.
##  * stored sources: added with add_country()/add_province(), optionally for a
##    number of months (events, decisions). These are saved in save games.

const CONFIG_FILE := "res://data/common/modifiers.json"

var types := {}                           ## key -> definition
## Providers: func(ci: int) -> Array of {label: String, values: Dictionary}
var country_providers: Array[Callable] = []
## Providers: func(pid: int) -> Array of {label, values}
var province_providers: Array[Callable] = []

var _country_sources: Array[Dictionary] = []   ## ci -> {id: {label, values, until}}
var _province_sources := {}                    ## pid -> {id: {label, values, until}}
var _country_cache: Array = []                 ## ci -> Dictionary of totals, or null
var _province_cache := {}                      ## pid -> Dictionary of totals


func get_id() -> StringName:
	return &"modifiers"


func setup(w: World) -> void:
	super.setup(w)
	var data: Variant = DataLoader.read_json(CONFIG_FILE)
	types = data.get("modifiers", {}) if data is Dictionary else {}
	_country_sources.clear()
	_country_cache.clear()
	for c in w.countries:
		_country_sources.append({})
		_country_cache.append(null)
	_province_sources.clear()
	_province_cache.clear()


# --- queries ---------------------------------------------------------------------

func country(ci: int, key: StringName) -> float:
	if ci < 0:
		return 0.0
	var cache: Variant = _country_cache[ci]
	if cache == null:
		cache = _sum(_country_list(ci))
		_country_cache[ci] = cache
	return cache.get(key, 0.0)


func province(pid: int, key: StringName) -> float:
	return province_values(pid).get(key, 0.0)


## All summed values of a province (key -> float). Do not modify.
func province_values(pid: int) -> Dictionary:
	var cache: Variant = _province_cache.get(pid)
	if cache == null:
		cache = _sum(_province_list(pid))
		_province_cache[pid] = cache
	return cache


## [label, value] pairs that make up a country value, for tooltips.
func country_breakdown(ci: int, key: StringName) -> Array:
	return _breakdown(_country_list(ci), key)


func province_breakdown(pid: int, key: StringName) -> Array:
	return _breakdown(_province_list(pid), key)


## Every source affecting a country: Array of {label, values}.
func country_sources(ci: int) -> Array:
	return _country_list(ci)


func province_sources(pid: int) -> Array:
	return _province_list(pid)


func country_tooltip(ci: int, key: StringName) -> String:
	var lines := []
	for pair in country_breakdown(ci, key):
		lines.append("%s: %s" % [pair[0], format_value(key, pair[1])])
	return "\n".join(lines) if not lines.is_empty() else "No modifiers."


func format_value(key: StringName, v: float) -> String:
	var t: Dictionary = types.get(String(key), {})
	if t.get("percent", true):
		return "%+.0f%%" % (v * 100.0) if absf(v * 100.0 - roundf(v * 100.0)) < 0.05 else "%+.1f%%" % (v * 100.0)
	return "%+.2f" % v if absf(v - roundf(v)) > 0.001 else "%+d" % roundi(v)


func label_of(key: StringName) -> String:
	return types.get(String(key), {}).get("name", String(key).capitalize())


func is_good(key: StringName, v: float) -> bool:
	var good: bool = types.get(String(key), {}).get("good", true)
	return (v >= 0.0) == good


## "Tax income +10%, Land morale +5%" for a values dictionary.
func describe(values: Dictionary) -> String:
	var parts := []
	for k: String in values:
		parts.append("%s %s" % [label_of(StringName(k)), format_value(StringName(k), float(values[k]))])
	return ", ".join(parts)


# --- changes ---------------------------------------------------------------------

func add_country(ci: int, id: String, label: String, values: Dictionary, months := 0) -> void:
	var until := _month_number() + months if months > 0 else 0
	_country_sources[ci][id] = {"label": label, "values": values, "until": until}
	mark_country(ci)


func remove_country(ci: int, id: String) -> void:
	if _country_sources[ci].erase(id):
		mark_country(ci)


func has_country(ci: int, id: String) -> bool:
	return _country_sources[ci].has(id)


func add_province(pid: int, id: String, label: String, values: Dictionary, months := 0) -> void:
	if not _province_sources.has(pid):
		_province_sources[pid] = {}
	var until := _month_number() + months if months > 0 else 0
	_province_sources[pid][id] = {"label": label, "values": values, "until": until}
	mark_province(pid)


func remove_province(pid: int, id: String) -> void:
	if _province_sources.has(pid) and _province_sources[pid].erase(id):
		mark_province(pid)


func mark_country(ci: int) -> void:
	if ci >= 0 and ci < _country_cache.size():
		_country_cache[ci] = null


func mark_province(pid: int) -> void:
	_province_cache.erase(pid)


func mark_all() -> void:
	for i in _country_cache.size():
		_country_cache[i] = null
	_province_cache.clear()


func on_month(date: GameDate) -> void:
	var now := date.year * 12 + date.month - 1
	for ci in _country_sources.size():
		for id: String in _country_sources[ci].keys():
			var u: int = _country_sources[ci][id]["until"]
			if u > 0 and u <= now:
				_country_sources[ci].erase(id)
	for pid: int in _province_sources.keys():
		for id: String in _province_sources[pid].keys():
			var u: int = _province_sources[pid][id]["until"]
			if u > 0 and u <= now:
				_province_sources[pid].erase(id)
				mark_province(pid)
	# Country providers depend on values that drift every month (prestige,
	# war exhaustion), so country totals are always rebuilt. Province
	# providers must call mark_province() themselves when they change.
	for i in _country_cache.size():
		_country_cache[i] = null


# --- internals -------------------------------------------------------------------

func _month_number() -> int:
	return world.date.year * 12 + world.date.month - 1


func _country_list(ci: int) -> Array:
	var out := []
	for p in country_providers:
		if p.is_valid():
			out.append_array(p.call(ci))
	for id: String in _country_sources[ci]:
		out.append(_country_sources[ci][id])
	return out


func _province_list(pid: int) -> Array:
	var out := []
	for p in province_providers:
		if p.is_valid():
			out.append_array(p.call(pid))
	if _province_sources.has(pid):
		for id: String in _province_sources[pid]:
			out.append(_province_sources[pid][id])
	return out


static func _sum(list: Array) -> Dictionary:
	var t := {}
	for s: Dictionary in list:
		var vals: Dictionary = s["values"]
		for k: String in vals:
			var key := StringName(k)
			t[key] = t.get(key, 0.0) + float(vals[k])
	return t


static func _breakdown(list: Array, key: StringName) -> Array:
	var out := []
	for s: Dictionary in list:
		var vals: Dictionary = s["values"]
		if vals.has(String(key)):
			out.append([s["label"], float(vals[String(key)])])
	return out


func save_state() -> Dictionary:
	var per := {}
	for c in world.countries:
		if not _country_sources[c.index].is_empty():
			per[c.tag] = _country_sources[c.index]
	var prov := {}
	for pid: int in _province_sources:
		if not _province_sources[pid].is_empty():
			prov[world.provinces[pid].key] = _province_sources[pid]
	return {"countries": per, "provinces": prov}


func load_state(data: Dictionary) -> void:
	for i in _country_sources.size():
		_country_sources[i] = {}
	var per: Dictionary = data.get("countries", {})
	for tag: String in per:
		var c := world.country_by_tag(tag)
		if c:
			_country_sources[c.index] = _fix_ints(per[tag])
	_province_sources.clear()
	var prov: Dictionary = data.get("provinces", {})
	for key: String in prov:
		var pid: int = world.key_to_id.get(key, 0)
		if pid:
			_province_sources[pid] = _fix_ints(prov[key])
	mark_all()


static func _fix_ints(d: Dictionary) -> Dictionary:
	for id: String in d:
		d[id]["until"] = int(d[id]["until"])
	return d
