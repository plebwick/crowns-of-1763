class_name MapCamera
extends Camera2D
## Strategy-map camera: wheel zooms toward the cursor, left/middle/right drag
## pans, WASD/arrow keys pan, and the view wraps east-west around the globe.

const MIN_ZOOM := 0.1
const MAX_ZOOM := 8.0
const ZOOM_STEP := 1.15
const KEY_PAN_SPEED := 900.0  # screen pixels per second

var map_view: MapView
var _target_zoom := 0.3
var _drag_last := Vector2.ZERO
var _drag_button := 0


func setup(view: MapView) -> void:
	map_view = view
	zoom = Vector2.ONE * _target_zoom
	position = Vector2(view.world.map_width * 0.5, view.world.map_height * 0.35)
	Events.focus_map_on.connect(focus_on)
	_clamp()
	_notify_zoom()


func focus_on(map_pos: Vector2, min_zoom := 0.7) -> void:
	position = map_pos
	if _target_zoom < min_zoom:
		_target_zoom = min_zoom
		zoom = Vector2.ONE * _target_zoom
		_notify_zoom()
	_clamp()


func _process(delta: float) -> void:
	if map_view == null:
		return
	var dir := Vector2.ZERO
	if not _text_input_focused():
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			dir.x -= 1
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			dir.x += 1
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			dir.y -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			dir.y += 1
	if dir != Vector2.ZERO:
		position += dir.normalized() * KEY_PAN_SPEED * delta / zoom.x
		_clamp()


func _unhandled_input(event: InputEvent) -> void:
	if map_view == null:
		return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var factor := ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP
			_zoom_at(event.position, factor)
			get_viewport().set_input_as_handled()
		elif event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			if event.pressed:
				_drag_button = event.button_index
				_drag_last = event.position
			elif event.button_index == _drag_button:
				_drag_button = 0
	elif event is InputEventMouseMotion and _drag_button != 0:
		position -= (event.position - _drag_last) / zoom.x
		_drag_last = event.position
		_clamp()
	elif event is InputEventMagnifyGesture:
		_zoom_at(event.position, event.factor)
	elif event is InputEventPanGesture:
		position += event.delta * 20.0 / zoom.x
		_clamp()


func _zoom_at(screen_pos: Vector2, factor: float) -> void:
	var before := _screen_to_world(screen_pos)
	_target_zoom = clampf(_target_zoom * factor, min_zoom(), MAX_ZOOM)
	zoom = Vector2.ONE * _target_zoom
	var after := _screen_to_world(screen_pos)
	position += before - after
	_clamp()
	_notify_zoom()


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	return position + (screen_pos - get_viewport_rect().size * 0.5) / zoom.x


## The map's height always fills the screen: no empty bands above or below.
func min_zoom() -> float:
	var vh := get_viewport_rect().size.y
	return maxf(MIN_ZOOM, vh / float(map_view.world.map_height) * 1.02)


func _clamp() -> void:
	if _target_zoom < min_zoom():
		_target_zoom = min_zoom()
		zoom = Vector2.ONE * _target_zoom
		_notify_zoom()
	var w := float(map_view.world.map_width)
	var h := float(map_view.world.map_height)
	position.x = fposmod(position.x, w)
	var half_h := get_viewport_rect().size.y * 0.5 / zoom.x
	if half_h * 2.0 >= h:
		position.y = h * 0.5
	else:
		position.y = clampf(position.y, half_h, h - half_h)


func _notify_zoom() -> void:
	map_view.on_zoom_changed(_target_zoom)


func _text_input_focused() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit
