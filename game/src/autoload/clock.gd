extends Node
## Game time. Advances World.date at the selected speed and drives the
## Simulation.

const MIN_SPEED := 1
const MAX_SPEED := 5
## Real seconds per game day for speeds 1..5.
const SECONDS_PER_DAY := [0.0, 1.0, 0.5, 0.2, 0.08, 0.025]
## Upper bound on days processed in one frame, so a slow frame can't snowball.
const MAX_DAYS_PER_FRAME := 10

var speed := 2
var paused := true
var _accum := 0.0
var _world: World


func reset(world: World, reset_speed := true) -> void:
	_world = world
	_accum = 0.0
	paused = true
	if reset_speed:
		speed = 2
	speed_changed()


func speed_changed() -> void:
	Events.speed_changed.emit(speed, paused)


func set_paused(p: bool) -> void:
	if paused == p:
		return
	paused = p
	_accum = 0.0
	speed_changed()


func toggle_pause() -> void:
	if Game.state == Game.State.PLAYING:
		set_paused(not paused)


func set_speed(s: int) -> void:
	speed = clampi(s, MIN_SPEED, MAX_SPEED)
	speed_changed()


func faster() -> void:
	set_speed(speed + 1)


func slower() -> void:
	set_speed(speed - 1)


func _process(delta: float) -> void:
	if paused or _world == null or Game.state != Game.State.PLAYING:
		return
	_accum += delta
	var spd: float = SECONDS_PER_DAY[speed]
	var steps := 0
	if _accum > spd * MAX_DAYS_PER_FRAME:
		_accum = spd * MAX_DAYS_PER_FRAME
	while _accum >= spd and steps < MAX_DAYS_PER_FRAME:
		_accum -= spd
		advance_one_day()
		steps += 1


## Advances exactly one day. Public so tests and tools can step the game.
func advance_one_day() -> void:
	var flags := _world.date.advance_day()
	Game.simulation.tick(_world.date, flags)
	Events.day_passed.emit(_world.date)
	if flags & GameDate.NEW_MONTH:
		Events.month_passed.emit(_world.date)
	if flags & GameDate.NEW_YEAR:
		Events.year_passed.emit(_world.date)
