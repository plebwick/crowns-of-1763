class_name MapView
extends Node2D
## Draws the province map and turns mouse input into province events.
## One map pixel = one world unit. The map is drawn three times side by side
## so the camera can scroll around the globe without a seam.

const LUT_WIDTH := 256
const SHADER := preload("res://src/map/map.gdshader")

var world: World
var mode: StringName = MapModes.POLITICAL
var hovered := 0
var selected := 0

var _material: ShaderMaterial
var _color_img: Image
var _owner_img: Image
var _color_tex: ImageTexture
var _owner_tex: ImageTexture
var _sprites: Array[Sprite2D] = []
var _labels: CountryLabels
var _press_pos := Vector2.ZERO
var _dragging := false
var _rpress_pos := Vector2.ZERO
var _country_img: Image
var _country_tex: ImageTexture
var units: UnitLayer


func build(w: World) -> void:
	world = w
	var id_tex := ImageTexture.create_from_image(world.id_image)
	var water_tex := ImageTexture.create_from_image(world.water_image)
	var relief_tex := ImageTexture.create_from_image(world.relief_image)
	var rows := int(ceil(float(world.provinces.size()) / LUT_WIDTH))
	_color_img = Image.create(LUT_WIDTH, rows, false, Image.FORMAT_RGBA8)
	_owner_img = Image.create(LUT_WIDTH, rows, false, Image.FORMAT_RGBA8)
	_country_img = Image.create(LUT_WIDTH, maxi(1, int(ceil(world.countries.size() / float(LUT_WIDTH)))), false, Image.FORMAT_RGBA8)
	for c in world.countries:
		_country_img.set_pixel(c.index % LUT_WIDTH, c.index / LUT_WIDTH, c.color)
	_country_tex = ImageTexture.create_from_image(_country_img)
	_color_tex = ImageTexture.create_from_image(_color_img)
	_owner_tex = ImageTexture.create_from_image(_owner_img)

	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("id_map", id_tex)
	_material.set_shader_parameter("water_map", water_tex)
	_material.set_shader_parameter("relief_map", relief_tex)
	_material.set_shader_parameter("color_lut", _color_tex)
	_material.set_shader_parameter("owner_lut", _owner_tex)
	_material.set_shader_parameter("country_lut", _country_tex)
	_material.set_shader_parameter("lut_width", LUT_WIDTH)
	_material.set_shader_parameter("sea_start", mini(world.sea_start, 65535))

	for s in _sprites:
		s.queue_free()
	_sprites.clear()
	for i in range(-1, 2):
		var s := Sprite2D.new()
		s.texture = id_tex
		s.centered = false
		s.position = Vector2(i * world.map_width, 0)
		s.material = _material
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)
		_sprites.append(s)

	if _labels == null:
		_labels = CountryLabels.new()
		add_child(_labels)
	_labels.world = world
	if units == null:
		units = UnitLayer.new()
		add_child(units)
	units.world = world
	refresh_all()

	if not Events.province_owner_changed.is_connected(_on_owner_changed):
		Events.province_owner_changed.connect(_on_owner_changed)
		Events.mapmode_changed.connect(set_mode)
		Events.province_selected.connect(_on_selected)
		Events.country_highlighted.connect(_on_country_highlighted)
		Events.world_loaded.connect(refresh_all)
		Events.province_changed.connect(func(id: int) -> void:
			# controller (occupation) lives in the owner LUT, always refresh it
			refresh_province(id))
		Events.war_changed.connect(func() -> void:
			if mode in MapModes.DIPLOMATIC_MODES: refresh_colors())
		Events.player_changed.connect(func(_c: int) -> void:
			if mode in MapModes.DIPLOMATIC_MODES: refresh_colors())


func map_size() -> Vector2:
	return Vector2(world.map_width, world.map_height)


func set_mode(m: StringName) -> void:
	mode = m
	refresh_colors()


## Recomputes every province colour and owner (after load or big changes).
func refresh_all() -> void:
	for i in range(1, world.provinces.size()):
		_write_owner(i)
	_owner_tex.update(_owner_img)
	refresh_colors()
	_labels.rebuild()


func refresh_colors() -> void:
	for i in range(1, world.provinces.size()):
		_color_img.set_pixel(i % LUT_WIDTH, i / LUT_WIDTH,
			MapModes.color_for(mode, world, world.provinces[i]))
	_color_tex.update(_color_img)


func refresh_province(id: int) -> void:
	_write_owner(id)
	_owner_tex.update(_owner_img)
	_color_img.set_pixel(id % LUT_WIDTH, id / LUT_WIDTH,
		MapModes.color_for(mode, world, world.provinces[id]))
	_color_tex.update(_color_img)


func _write_owner(id: int) -> void:
	var p := world.provinces[id]
	var o := p.owner + 1  # 0 = unowned
	var c := p.controller + 1 if p.controller != p.owner else 0  # 0 = not occupied
	_owner_img.set_pixel(id % LUT_WIDTH, id / LUT_WIDTH,
		Color((o & 0xFF) / 255.0, ((o >> 8) & 0xFF) / 255.0, (c & 0xFF) / 255.0, ((c >> 8) & 0xFF) / 255.0))


func _on_owner_changed(id: int, _old: int, _new: int) -> void:
	refresh_province(id)
	_labels.rebuild()


func _on_selected(id: int) -> void:
	selected = id
	_material.set_shader_parameter("selected_id", id if id > 0 else -1)


func _on_country_highlighted(country_index: int) -> void:
	_material.set_shader_parameter("highlight_owner", country_index + 1 if country_index >= 0 else -1)


## Called by the camera whenever zoom changes.
func on_zoom_changed(zoom: float) -> void:
	# fade internal province borders when zoomed far out
	_material.set_shader_parameter("province_border_strength", clampf((zoom - 0.28) * 1.4, 0.0, 0.55))
	_material.set_shader_parameter("sea_border_strength", clampf((zoom - 0.2) * 0.5, 0.0, 0.18))
	_labels.set_zoom(zoom)
	if units:
		units.set_zoom(zoom)


# --- input ---------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if world == null:
		return
	if event is InputEventMouseMotion:
		var id := world.province_at(get_global_mouse_position())
		if id != hovered:
			hovered = id
			_material.set_shader_parameter("hovered_id", id if id > 0 else -1)
			Events.province_hovered.emit(id)
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT and event.position.distance_to(_press_pos) > 6.0:
			_dragging = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_pos = event.position
			_dragging = false
		elif not _dragging:
			var mpos := _wrapped_mouse()
			var army := units.army_at(mpos) if units else 0
			if army:
				Events.army_clicked.emit(army, event.shift_pressed)
			else:
				var id := world.province_at(get_global_mouse_position())
				Events.province_clicked.emit(id)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_rpress_pos = event.position
		elif event.position.distance_to(_rpress_pos) < 6.0:
			var id := world.province_at(get_global_mouse_position())
			if id > 0:
				Events.province_right_clicked.emit(id)
				get_viewport().set_input_as_handled()


## Mouse position mapped onto the central copy of the map.
func _wrapped_mouse() -> Vector2:
	var m := get_global_mouse_position()
	return m
