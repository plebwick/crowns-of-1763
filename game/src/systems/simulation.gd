class_name Simulation
extends RefCounted
## Runs registered GameSystems in a fixed order on each calendar tick.
## Order matters and is explicit: e.g. production before trade before taxes.

var world: World
var systems: Array[GameSystem] = []
var _by_id := {}


static func create_default(w: World) -> Simulation:
	var sim := Simulation.new()
	sim.world = w
	# Systems in tick order. They may hold references to each other; link
	# them before setup so each can query the others from the first tick.
	var realm := RealmSystem.new()
	var diplomacy := DiplomacySystem.new()
	var military := MilitarySystem.new()
	var economy := EconomySystem.new()
	diplomacy.realm = realm
	diplomacy.military = military
	military.realm = realm
	military.diplomacy = diplomacy
	military.economy = economy
	economy.realm = realm
	economy.military = military
	sim.add(realm)
	sim.add(diplomacy)
	sim.add(military)
	military.start_scenario()
	sim.add(economy)
	sim.add(RealmStatsSystem.new())
	return sim


func add(system: GameSystem) -> void:
	systems.append(system)
	_by_id[system.get_id()] = system
	system.setup(world)


func get_system(id: StringName) -> GameSystem:
	return _by_id.get(id)


## Advances the simulation by one day. 'flags' comes from GameDate.advance_day().
func tick(date: GameDate, flags: int) -> void:
	for s in systems:
		s.on_day(date)
	if flags & GameDate.NEW_MONTH:
		for s in systems:
			s.on_month(date)
	if flags & GameDate.NEW_YEAR:
		for s in systems:
			s.on_year(date)


func save_state() -> Dictionary:
	var out := {}
	for s in systems:
		out[String(s.get_id())] = s.save_state()
	return out


func load_state(data: Dictionary) -> void:
	for s in systems:
		var key := String(s.get_id())
		if data.has(key):
			s.load_state(data[key])
