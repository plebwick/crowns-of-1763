class_name HoverTooltip
extends PanelContainer
## Card following the mouse over the map: the hovered province, its owner's
## flag and a line that fits the current map mode.

var world: World
var _flag: TextureRect
var _name: Label
var _owner: Label
var _info: Label
var _mode: StringName = MapModes.POLITICAL


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiTheme.frame(Color("#252b34f0"), Color("#171b21f0"), Color(UiTheme.BORDER, 0.8), 1, 4, 8.0, 0.06))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(h)
	_flag = TextureRect.new()
	_flag.custom_minimum_size = Vector2(28, 28)
	_flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_flag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(_flag)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	_name = UiTheme.title_label("", 16)
	v.add_child(_name)
	_owner = UiTheme.label("", 13)
	v.add_child(_owner)
	_info = UiTheme.dim_label("", 12)
	v.add_child(_info)
	Events.province_hovered.connect(_on_hover)
	Events.mapmode_changed.connect(func(m: StringName) -> void: _mode = m)
	hide()


func _on_hover(pid: int) -> void:
	var p := world.get_province(pid) if world else null
	if p == null:
		hide()
		return
	_name.text = p.name
	if p.is_sea:
		_flag.texture = Icons.tex("anchor", 24, Color("#9cc3dd"))
		_owner.text = "Sea zone"
		_info.text = ""
		_info.visible = false
	else:
		var c := world.get_country(p.owner)
		_flag.texture = UiTheme.flag_texture(c.color, 28) if c else Icons.tex("flag", 24, UiTheme.TEXT_DIM)
		var who := c.name if c else "Unclaimed"
		if p.controller != p.owner and p.controller >= 0:
			who += "  (occupied by %s)" % world.countries[p.controller].name
		_owner.text = who
		_info.text = _mode_line(p)
		_info.visible = _info.text != ""
	reset_size()
	show()


func _mode_line(p: Province) -> String:
	match _mode:
		MapModes.TERRAIN:
			return "Terrain: %s" % world.terrains[p.terrain].name
		MapModes.DEVELOPMENT:
			return "Development: %d" % p.development
		MapModes.CULTURE:
			return "Culture: %s" % world.cultures[p.culture].name
		MapModes.RELIGION:
			return "Religion: %s" % world.religions[p.religion].name
	return "Development %d  ·  %s" % [p.development, world.terrains[p.terrain].name]


func _process(_delta: float) -> void:
	if visible:
		var vp := get_viewport_rect().size
		var pos := get_global_mouse_position() + Vector2(18, 18)
		pos.x = minf(pos.x, vp.x - size.x - 4)
		pos.y = minf(pos.y, vp.y - size.y - 4)
		global_position = pos
