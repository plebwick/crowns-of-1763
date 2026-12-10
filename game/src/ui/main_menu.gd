class_name MainMenu
extends Control
## Title screen shown over the slowly drifting map.

signal new_game_pressed
signal load_pressed
signal quit_pressed

var _load_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.BG, UiTheme.BORDER, 6, 32))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(380, 0)
	panel.add_child(box)

	var title := UiTheme.title_label("CROWNS OF 1763", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := UiTheme.dim_label("From the Peace of Paris to the age of revolutions", 15)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	box.add_child(HSeparator.new())

	box.add_child(_button("New Game", func() -> void: new_game_pressed.emit()))
	_load_button = _button("Continue (quicksave)", func() -> void: load_pressed.emit())
	box.add_child(_load_button)
	box.add_child(_button("Quit", func() -> void: quit_pressed.emit()))

	var ver := UiTheme.dim_label("Version %s  ·  map data: Natural Earth" % ProjectSettings.get_setting("application/config/version", "0.1"), 12)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ver)
	visibility_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if _load_button:
		_load_button.disabled = not Game.has_save()


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 42)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	return b
