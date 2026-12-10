extends Node
## Owns the World and Simulation and the overall game flow
## (main menu -> country selection -> playing).

enum State { LOADING, MAIN_MENU, COUNTRY_SELECT, PLAYING }

const SAVE_DIR := "user://saves/"
const QUICKSAVE := "user://saves/quicksave.json"
const SAVE_VERSION := 4

var state: State = State.LOADING
var world: World
var simulation: Simulation
var scenario_path := DataLoader.DEFAULT_SCENARIO
## Country index of the player, -1 when observing.
var player := -1
## Army/fleet ids the player has selected on the map.
var selected_armies: Array[int] = []
## Recent messages: {date, country, text, category}
var messages: Array[Dictionary] = []


func load_world() -> bool:
	world = DataLoader.load_world(scenario_path)
	if world == null:
		return false
	world.owner_changed.connect(func(pid: int, o: int, n: int) -> void:
		Events.province_owner_changed.emit(pid, o, n))
	world.province_changed.connect(func(pid: int) -> void: Events.province_changed.emit(pid))
	world.treasury_changed.connect(func(ci: int) -> void: Events.treasury_changed.emit(ci))
	world.country_bankrupt.connect(func(ci: int) -> void: Events.country_bankrupt.emit(ci))
	world.armies_changed.connect(func() -> void: Events.armies_changed.emit())
	world.war_changed.connect(func() -> void: Events.war_changed.emit())
	world.message.connect(func(ci: int, t: String, cat: StringName) -> void:
		messages.append({"date": world.date.to_display(), "country": ci, "text": t, "category": cat})
		if messages.size() > 300:
			messages.pop_front()
		Events.message.emit(ci, t, cat))
	_make_simulation()
	Clock.reset(world)
	Events.world_loaded.emit()
	return true


func _make_simulation() -> void:
	simulation = Simulation.create_default(world)
	var ev := events()
	if ev:
		print("Content: %d events, %d decisions" % [ev.events.size(), ev.decisions.size()])
		ev.player_event.connect(func(entry: Dictionary) -> void: Events.game_event.emit(entry))


func set_state(s: State) -> void:
	state = s
	Clock.set_paused(true)
	Events.state_changed.emit(s)


## Restores the scenario's start position (used for New Game).
func reset_to_scenario() -> void:
	DataLoader.apply_scenario(world, scenario_path)
	_make_simulation()
	Clock.reset(world)
	messages.clear()
	select_armies([])
	player = -1
	world.player = -1
	Events.world_loaded.emit()


func start_playing(country_index: int) -> void:
	player = country_index
	world.player = country_index
	Events.player_changed.emit(player)
	set_state(State.PLAYING)


func player_country() -> Country:
	return world.get_country(player) if world else null


# --- save / load -------------------------------------------------------------

func save_game(path := QUICKSAVE) -> Error:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var owners := {}
	var pstate := {}
	for i in world.land_ids():
		var p := world.provinces[i]
		if p.owner != Province.NO_OWNER:
			owners[p.key] = world.countries[p.owner].tag
		pstate[p.key] = DataLoader.province_state(world, p)
	# capitals move when they are lost, so they are part of the save
	var capitals := {}
	for c in world.countries:
		if c.capital:
			capitals[c.tag] = world.provinces[c.capital].key
	var data := {
		"version": SAVE_VERSION,
		"scenario": scenario_path,
		"date": world.date.to_iso(),
		"player": world.countries[player].tag if player >= 0 else "",
		"owners": owners,
		"capitals": capitals,
		"provinces": pstate,
		"systems": simulation.save_state(),
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data))
	return OK


func has_save(path := QUICKSAVE) -> bool:
	return FileAccess.file_exists(path)


func load_game(path := QUICKSAVE) -> Error:
	var data: Variant = DataLoader.read_json(path)
	if not data is Dictionary or int(data.get("version", 0)) != SAVE_VERSION:
		return ERR_FILE_UNRECOGNIZED
	scenario_path = data["scenario"]
	DataLoader.apply_scenario(world, scenario_path)
	for i in range(1, world.provinces.size()):
		world.provinces[i].owner = Province.NO_OWNER
		world.provinces[i].controller = Province.NO_OWNER
	var owners: Dictionary = data["owners"]
	for key: String in owners:
		var pid: int = world.key_to_id.get(key, 0)
		var ci: int = world.tag_to_index.get(owners[key], -1)
		if pid and ci >= 0:
			world.provinces[pid].owner = ci
			world.provinces[pid].controller = ci
	var pstate: Dictionary = data.get("provinces", {})
	for key: String in pstate:
		var pid: int = world.key_to_id.get(key, 0)
		if pid:
			DataLoader.apply_province_state(world, world.provinces[pid], pstate[key])
	world.rebuild_country_index()
	var capitals: Dictionary = data.get("capitals", {})
	for c in world.countries:
		if capitals.has(c.tag):
			c.capital = world.key_to_id.get(capitals[c.tag], c.capital)
		if c.capital and not c.provinces.has(c.capital):
			world._move_capital(c)
	world.date = GameDate.parse(data["date"])
	_make_simulation()
	simulation.load_state(data.get("systems", {}))
	messages.clear()
	select_armies([])
	Clock.reset(world, false)
	Events.world_loaded.emit()
	start_playing(world.tag_to_index.get(data["player"], -1))
	return OK


func economy() -> EconomySystem:
	return simulation.get_system(&"economy") as EconomySystem if simulation else null


func military() -> MilitarySystem:
	return simulation.get_system(&"military") as MilitarySystem if simulation else null


func diplomacy() -> DiplomacySystem:
	return simulation.get_system(&"diplomacy") as DiplomacySystem if simulation else null


func realm() -> RealmSystem:
	return simulation.get_system(&"realm") as RealmSystem if simulation else null


func mods() -> ModifierSystem:
	return simulation.get_system(&"modifiers") as ModifierSystem if simulation else null


func buildings() -> BuildingSystem:
	return simulation.get_system(&"buildings") as BuildingSystem if simulation else null


func ideas() -> IdeaSystem:
	return simulation.get_system(&"ideas") as IdeaSystem if simulation else null


func advisors() -> AdvisorSystem:
	return simulation.get_system(&"advisors") as AdvisorSystem if simulation else null


func leaders() -> LeaderSystem:
	return simulation.get_system(&"leaders") as LeaderSystem if simulation else null


func events() -> EventSystem:
	return simulation.get_system(&"events") as EventSystem if simulation else null


func select_armies(ids: Array) -> void:
	selected_armies.assign(ids)
	Events.armies_selected.emit(ids)
