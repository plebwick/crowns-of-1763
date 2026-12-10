class_name Minimap
extends Control
## A small overview of the whole world in the current map mode, with the
## camera's view drawn as a frame. Click or drag to move the camera.

const W := 300
const H := 132

var world: World
var camera: MapCamera
var mode: StringName = MapModes.POLITICAL
var _ids := PackedInt32Array()
var _img: Image
var _tex: ImageTexture
var _dirty := true
var _dragging := false


func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Click to look at that part of the world"
	Events.mapmode_changed.connect(func(m: StringName) -> void:
		mode = m
		_dirty = true)
	Events.month_passed.connect(func(_d: GameDate) -> void: _dirty = true)
	Events.province_owner_changed.connect(func(_p: int, _o: int, _n: int) -> void: _dirty = true)
	Events.world_loaded.connect(func() -> void: _dirty = true)


func _sample() -> void:
	_ids.resize(W * H)
	var sx := float(world.map_width) / W
	var sy := float(world.map_height) / H
	for y in H:
		for x in W:
			_ids[y * W + x] = world.province_at(Vector2((x + 0.5) * sx, (y + 0.5) * sy))
	_img = Image.create(W, H, false, Image.FORMAT_RGBA8)


func _rebuild() -> void:
	if world == null:
		return
	if _ids.is_empty():
		_sample()
	var cache := {}
	var sea := Color("#1d3a52")
	for i in _ids.size():
		var id := _ids[i]
		var col: Color
		if id == 0 or world.is_sea(id):
			col = sea
		elif cache.has(id):
			col = cache[id]
		else:
			col = MapModes.color_for(mode, world, world.provinces[id])
			cache[id] = col
		_img.set_pixel(i % W, i / W, col)
	# dark outline along coasts and borders, for legibility
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var id := _ids[y * W + x]
			if id == 0 or world.is_sea(id):
				continue
			var right := _ids[y * W + x + 1]
			var down := _ids[(y + 1) * W + x]
			var o := world.provinces[id].owner
			if right == 0 or world.is_sea(right) or down == 0 or world.is_sea(down) \
					or (world.provinces[right].owner != o) or (world.provinces[down].owner != o):
				_img.set_pixel(x, y, _img.get_pixel(x, y).darkened(0.45))
	if _tex == null:
		_tex = ImageTexture.create_from_image(_img)
	else:
		_tex.update(_img)
	_dirty = false


func _process(_d: float) -> void:
	if not is_visible_in_tree():
		return
	if _dirty:
		_rebuild()
	queue_redraw()


func _draw() -> void:
	if _tex == null:
		return
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, size), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color(UiTheme.BORDER, 0.9), false, 1.0)
	if camera == null or world == null:
		return
	var vp := camera.get_viewport_rect().size / camera.zoom.x
	var scale := size / Vector2(world.map_width, world.map_height)
	var r := Rect2((camera.position - vp * 0.5) * scale, vp * scale)
	# the map wraps east-west: draw the frame on both sides of the seam
	for off in [-size.x, 0.0, size.x]:
		var rr := Rect2(r.position + Vector2(off, 0), r.size)
		if rr.end.x > 0 and rr.position.x < size.x:
			draw_rect(rr.intersection(Rect2(Vector2.ZERO, size)), Color(1, 0.95, 0.8, 0.9), false, 1.5)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			_jump(event.position)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_jump(event.position)
		accept_event()


func _jump(at: Vector2) -> void:
	if camera == null:
		return
	camera.position = at / size * Vector2(world.map_width, world.map_height)
	camera._clamp()
