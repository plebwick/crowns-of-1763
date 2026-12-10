class_name GameSystem
extends RefCounted
## Base class for simulation systems (economy, population, diplomacy, war...).
##
## A system owns its own state, usually packed arrays indexed by province id
## or country index, and reacts to calendar ticks. Systems never call each
## other's internals; they read World and communicate through Events signals
## or small public query methods. Register new systems in Simulation.create_default().

var world: World


## Short unique id, used as the key for this system's data in save files.
func get_id() -> StringName:
	return &"system"


## Called once after the world is loaded or reset to a scenario.
func setup(_world: World) -> void:
	world = _world


func on_day(_date: GameDate) -> void:
	pass


func on_month(_date: GameDate) -> void:
	pass


func on_year(_date: GameDate) -> void:
	pass


## Returns JSON-compatible state for save games.
func save_state() -> Dictionary:
	return {}


func load_state(_data: Dictionary) -> void:
	pass
