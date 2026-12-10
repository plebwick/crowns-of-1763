class_name EventSystem
extends GameSystem
## Events and decisions, loaded from every .json file in data/events/ and
## data/decisions/. Conditions and effects use ScriptEngine.
##
## Event fields: id, title, text, trigger (condition), mtth_months (average
## months until it fires while the trigger holds), once (fires once per
## country), global_once (once in the whole world), province (condition for
## picking one of the country's provinces the event is about), options
## [{name, effects, ai_weight}]. Text may use {country}, {province},
## {ruler}, {capital}.
##
## Decision fields: id, name, text, potential (when it is listed), allow
## (when it can be taken), effects, once (default true), ai (bool: whether
## computer nations take it).

const EVENT_DIR := "res://data/events"
const DECISION_DIR := "res://data/decisions"

signal player_event(pending: Dictionary)

var events: Array[Dictionary] = []
var decisions: Array[Dictionary] = []
var _event_by_id := {}
var engine := ScriptEngine.new()
var rng := RandomNumberGenerator.new()

var fired := {}                    ## "TAG:event_id" -> true (for once events), "event_id" for global_once
var taken := {}                    ## "TAG:decision_id" -> true
## Events waiting for the player's answer: {event, country, province, date}
var pending: Array[Dictionary] = []
var history: Array[Dictionary] = [] ## last events of the player: {date, title, option}

## Linked by Simulation.create_default.
var realm: RealmSystem
var economy: EconomySystem
var military: MilitarySystem
var diplomacy: DiplomacySystem
var ideas: IdeaSystem
var buildings: BuildingSystem
var mods: ModifierSystem


func get_id() -> StringName:
	return &"events"


func setup(w: World) -> void:
	super.setup(w)
	rng.seed = 1766
	engine.setup(w)
	engine.realm = realm
	engine.economy = economy
	engine.military = military
	engine.diplomacy = diplomacy
	engine.ideas = ideas
	engine.buildings = buildings
	engine.mods = mods
	engine.rng = rng
	events = _load_dir(EVENT_DIR, "events")
	decisions = _load_dir(DECISION_DIR, "decisions")
	_event_by_id.clear()
	for e in events:
		_event_by_id[e["id"]] = e
	fired.clear()
	taken.clear()
	pending.clear()
	history.clear()


static func _load_dir(dir: String, key: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var files := DirAccess.get_files_at(dir)
	var names: Array = Array(files)
	names.sort()
	for f: String in names:
		f = f.trim_suffix(".remap")
		if not f.ends_with(".json"):
			continue
		var d: Variant = DataLoader.read_json(dir.path_join(f))
		if d is Dictionary:
			for e: Dictionary in d.get(key, []):
				out.append(e)
	return out


func get_event(id: String) -> Dictionary:
	return _event_by_id.get(id, {})


# --- text ------------------------------------------------------------------------

func format_text(text: String, ci: int, pid: int) -> String:
	var c := world.countries[ci]
	var out := text.replace("{country}", c.name).replace("{adjective}", c.adjective)
	if realm:
		out = out.replace("{ruler}", String(realm.rulers[ci]["name"]))
	if c.capital:
		out = out.replace("{capital}", world.provinces[c.capital].name)
	if pid:
		out = out.replace("{province}", world.provinces[pid].name)
	return out


# --- events ----------------------------------------------------------------------

func on_month(_date: GameDate) -> void:
	for c in world.countries:
		if not c.exists():
			continue
		for e in events:
			if e.get("triggered_only", false):
				continue
			if not _may_fire(e, c):
				continue
			var mtth := maxf(1.0, float(e.get("mtth_months", 120)))
			if rng.randf() >= 1.0 / mtth:
				continue
			if not engine.check(e.get("trigger"), c.index):
				continue
			fire(e, c.index)


func on_year(_date: GameDate) -> void:
	for c in world.countries:
		if c.exists() and c.index != world.player:
			for d in decisions:
				if d.get("ai", true) and can_take(d, c.index) and rng.randf() < float(d.get("ai_chance", 0.5)):
					take(d, c.index)


func _may_fire(e: Dictionary, c: Country) -> bool:
	if e.get("global_once", false) and fired.has(e["id"]):
		return false
	if e.get("once", false) and fired.has(c.tag + ":" + e["id"]):
		return false
	# cheap filters before the full trigger
	var t: Variant = e.get("trigger")
	if t is Dictionary:
		if t.has("tag") and t["tag"] != c.tag:
			return false
		if t.has("tags") and not (t["tags"] as Array).has(c.tag):
			return false
		if t.has("year") and not engine._compare(float(world.date.year), t["year"]):
			return false
	for p: Dictionary in pending:
		if p["event"] == e["id"] and p["country"] == c.index:
			return false
	return true


## Fires an event for a country now (also used by tests and debug).
func fire(e: Dictionary, ci: int) -> bool:
	var pid := 0
	if e.has("province"):
		var cands: Array[int] = []
		for p in world.countries[ci].provinces:
			if engine._check_province(e["province"], p):
				cands.append(p)
		if cands.is_empty():
			return false
		pid = cands[rng.randi() % cands.size()]
	fired[world.countries[ci].tag + ":" + e["id"]] = true
	fired[e["id"]] = true
	var entry := {"event": e["id"], "country": ci, "province": pid, "date": world.date.to_iso()}
	if ci == world.player:
		pending.append(entry)
		player_event.emit(entry)
	else:
		_ai_choose(e, ci, pid)
	return true


func fire_by_id(id: String, ci: int) -> bool:
	var e := get_event(id)
	return not e.is_empty() and fire(e, ci)


func options_of(entry: Dictionary) -> Array:
	return get_event(entry["event"]).get("options", [])


func option_available(entry: Dictionary, i: int) -> bool:
	var opt: Dictionary = options_of(entry)[i]
	return engine.check(opt.get("trigger"), entry["country"], entry["province"])


func choose(entry: Dictionary, option: int) -> void:
	var e := get_event(entry["event"])
	var opts: Array = e.get("options", [])
	if opts.is_empty():
		pending.erase(entry)
		return
	option = clampi(option, 0, opts.size() - 1)
	pending.erase(entry)
	var opt: Dictionary = opts[option]
	engine.apply(opt.get("effects"), entry["country"], entry["province"])
	if entry["country"] == world.player:
		history.push_front({"date": entry["date"], "title": format_text(e.get("title", ""), entry["country"], entry["province"]),
			"option": opt.get("name", "")})
		if history.size() > 30:
			history.resize(30)
	if mods:
		mods.mark_country(entry["country"])


func _ai_choose(e: Dictionary, ci: int, pid: int) -> void:
	var opts: Array = e.get("options", [])
	if opts.is_empty():
		return
	var total := 0.0
	var ok: Array[int] = []
	for i in opts.size():
		if engine.check(opts[i].get("trigger"), ci, pid):
			ok.append(i)
			total += float(opts[i].get("ai_weight", 1.0))
	if ok.is_empty():
		return
	var r := rng.randf() * total
	var pick := ok[0]
	for i in ok:
		r -= float(opts[i].get("ai_weight", 1.0))
		if r <= 0.0:
			pick = i
			break
	engine.apply(opts[pick].get("effects"), ci, pid)


# --- decisions -------------------------------------------------------------------

func visible_decisions(ci: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in decisions:
		if d.get("once", true) and taken.has(world.countries[ci].tag + ":" + d["id"]):
			continue
		if engine.check(d.get("potential"), ci):
			out.append(d)
	return out


func can_take(d: Dictionary, ci: int) -> bool:
	if d.get("once", true) and taken.has(world.countries[ci].tag + ":" + d["id"]):
		return false
	return engine.check(d.get("potential"), ci) and engine.check(d.get("allow"), ci)


func take(d: Dictionary, ci: int) -> bool:
	if not can_take(d, ci):
		return false
	taken[world.countries[ci].tag + ":" + d["id"]] = true
	engine.apply(d.get("effects"), ci)
	world.message.emit(ci, "%s enacts: %s." % [world.countries[ci].name, d.get("name", d["id"])], &"event")
	if mods:
		mods.mark_country(ci)
	return true


# --- saves -----------------------------------------------------------------------

func save_state() -> Dictionary:
	var pend := []
	for p in pending:
		pend.append({"event": p["event"], "country": world.countries[p["country"]].tag,
			"province": world.provinces[p["province"]].key if p["province"] else "", "date": p["date"]})
	return {"fired": fired.keys(), "taken": taken.keys(), "pending": pend, "history": history,
		"script": engine.save_state(), "rng": str(rng.state)}


func load_state(data: Dictionary) -> void:
	fired.clear()
	for k: String in data.get("fired", []):
		fired[k] = true
	taken.clear()
	for k: String in data.get("taken", []):
		taken[k] = true
	pending.clear()
	for p: Dictionary in data.get("pending", []):
		var c := world.country_by_tag(p["country"])
		if c and _event_by_id.has(p["event"]):
			pending.append({"event": p["event"], "country": c.index,
				"province": world.key_to_id.get(p["province"], 0), "date": p["date"]})
	history.assign(data.get("history", []))
	engine.load_state(data.get("script", {}))
	if data.has("rng"):
		rng.state = int(data["rng"])
