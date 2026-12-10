class_name MapmodeBar
extends PanelContainer
## Buttons to switch map modes (keys F1..F6 / Q, E cycle).

var _buttons := {}


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.BG, UiTheme.BORDER, 4, 6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	var group := ButtonGroup.new()
	for i in MapModes.ALL.size():
		var m: StringName = MapModes.ALL[i]
		var b := Button.new()
		b.text = MapModes.LABELS[m]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "%s map mode (F%d)" % [MapModes.LABELS[m], i + 1]
		b.pressed.connect(func() -> void: Events.mapmode_changed.emit(m))
		row.add_child(b)
		_buttons[m] = b
	_buttons[MapModes.POLITICAL].button_pressed = true

	Events.mapmode_changed.connect(_on_mapmode_changed)


func _on_mapmode_changed(mode: StringName) -> void:
	for m: StringName in _buttons:
		_buttons[m].set_pressed_no_signal(m == mode)
