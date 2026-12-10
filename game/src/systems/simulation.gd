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
	detach_systems(w)
	# Systems in tick order. They may hold references to each other; link
	# them before setup so each can query the others from the first tick.
	var mods := ModifierSystem.new()
	var realm := RealmSystem.new()
	var diplomacy := DiplomacySystem.new()
	var military := MilitarySystem.new()
	var economy := EconomySystem.new()
	var buildings := BuildingSystem.new()
	var ideas := IdeaSystem.new()
	var advisors := AdvisorSystem.new()
	var leaders := LeaderSystem.new()
	ideas.mods = mods
	ideas.realm = realm
	advisors.mods = mods
	advisors.realm = realm
	advisors.economy = economy
	leaders.military = military
	leaders.realm = realm
	leaders.mods = mods
	military.leaders = leaders
	realm.mods = mods
	diplomacy.realm = realm
	diplomacy.military = military
	military.realm = realm
	military.diplomacy = diplomacy
	military.economy = economy
	military.mods = mods
	economy.realm = realm
	economy.military = military
	economy.mods = mods
	buildings.mods = mods
	buildings.realm = realm
	buildings.economy = economy
	buildings.military = military
	sim.add(mods)
	sim.add(realm)
	sim.add(ideas)
	sim.add(diplomacy)
	sim.add(military)
	sim.add(economy)
	# Buildings seed forts and provincial bonuses; recompute yields afterwards
	# so starting treasuries and forces see them.
	sim.add(buildings)
	military.mark_dev_dirty()
	economy.recompute_all()
	sim.add(advisors)
	mods.mark_all()
	military.start_scenario()
	sim.add(leaders)
	leaders.seed_scenario()
	# Seeding changed many modifier sources: start from fresh totals.
	mods.mark_all()
	military.mark_dev_dirty()
	economy.recompute_all()
	economy.reset_starting_finances()
	var events := EventSystem.new()
	events.realm = realm
	events.economy = economy
	events.military = military
	events.diplomacy = diplomacy
	events.ideas = ideas
	events.buildings = buildings
	events.mods = mods
	sim.add(events)
	sim.add(RealmStatsSystem.new())
	return sim


## A world runs one simulation at a time: drop the world-signal connections
## of systems from an earlier simulation (new game, load, tests) so they stop
## reacting and can be freed.
static func detach_systems(w: World) -> void:
	for sig in w.get_signal_list():
		for conn in w.get_signal_connection_list(sig["name"]):
			var target: Object = (conn["callable"] as Callable).get_object()
			if target is GameSystem:
				w.disconnect(sig["name"], conn["callable"])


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
