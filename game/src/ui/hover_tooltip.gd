class_name HoverTooltip
extends PanelContainer
## Small label following the mouse with the hovered province and owner.

var world: World
var _label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.BG, Color(UiTheme.BORDER, 0.8), 3, 6))
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 13)
	add_child(_label)
	Events.province_hovered.connect(_on_hover)
	hide()


func _on_hover(pid: int) -> void:
	var p := world.get_province(pid) if world else null
	if p == null:
		hide()
		return
	var c := world.get_country(p.owner)
	if p.is_sea:
		_label.text = "%s\nSea zone" % p.name
	else:
		_label.text = "%s\n%s" % [p.name, c.name if c else "Unclaimed"]
	reset_size()
	show()


func _process(_delta: float) -> void:
	if visible:
		var vp := get_viewport_rect().size
		var pos := get_global_mouse_position() + Vector2(18, 18)
		pos.x = minf(pos.x, vp.x - size.x - 4)
		pos.y = minf(pos.y, vp.y - size.y - 4)
		global_position = pos
