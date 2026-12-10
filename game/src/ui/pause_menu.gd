class_name PauseMenu
extends Control
## Escape menu during play.

signal resume_pressed
signal save_pressed
signal load_pressed
signal main_menu_pressed
signal quit_pressed

var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(300, 0)
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var t := UiTheme.title_label("Paused")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	for pair in [["Resume", resume_pressed], ["Quicksave", save_pressed], ["Load quicksave", load_pressed],
			["Main menu", main_menu_pressed], ["Quit to desktop", quit_pressed]]:
		var b := Button.new()
		b.text = pair[0]
		b.custom_minimum_size = Vector2(0, 38)
		var sig: Signal = pair[1]
		b.pressed.connect(func() -> void: sig.emit())
		box.add_child(b)
	_status = UiTheme.dim_label("")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)
	visibility_changed.connect(func() -> void: _status.text = "")


func set_status(text: String) -> void:
	_status.text = text
