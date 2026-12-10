class_name MapmodeBar
extends PanelContainer
## Bottom-right corner: the minimap above a row of map mode buttons
## (keys 1-7).

const ICONS := {
	MapModes.POLITICAL: "flag", MapModes.DIPLOMATIC: "letter", MapModes.TERRAIN: "mountain",
	MapModes.DEVELOPMENT: "bars", MapModes.CULTURE: "person", MapModes.RELIGION: "sun",
	MapModes.PROVINCES: "grid",
}

var minimap: Minimap
var _buttons := {}
var _label: Label


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.frame(Color("#20252d"), Color("#14171c"), UiTheme.BORDER, 1, 5, 6.0, 0.06))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	minimap = Minimap.new()
	v.add_child(minimap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var group := ButtonGroup.new()
	for i in MapModes.ALL.size():
		var m: StringName = MapModes.ALL[i]
		var b := UiTheme.icon_button(ICONS.get(m, "dot"), func() -> void: Events.mapmode_changed.emit(m),
			"%s map mode (%d)" % [MapModes.LABELS[m], i + 1], 38, Color("#e6d6ae"))
		b.toggle_mode = true
		b.button_group = group
		row.add_child(b)
		_buttons[m] = b
	_label = UiTheme.dim_label("", 12)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_label)
	_buttons[MapModes.POLITICAL].button_pressed = true
	_label.text = "Political map"
	Events.mapmode_changed.connect(_on_mapmode_changed)


func _on_mapmode_changed(mode: StringName) -> void:
	for m: StringName in _buttons:
		_buttons[m].set_pressed_no_signal(m == mode)
	_label.text = "%s map" % MapModes.LABELS.get(mode, "")
