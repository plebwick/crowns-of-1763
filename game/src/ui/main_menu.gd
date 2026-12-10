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
	# darken the left side of the map behind the menu column
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.04, 0.05, 0.92))
	g.set_color(1, Color(0, 0, 0, 0.0))
	g.add_point(0.32, Color(0.03, 0.04, 0.05, 0.85))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var vig := TextureRect.new()
	vig.texture = UiTheme.vignette_texture()
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 90)
	margin.add_theme_constant_override("margin_top", 60)
	margin.add_theme_constant_override("margin_bottom", 40)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size = Vector2(400, 0)
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(box)

	var crest := TextureRect.new()
	crest.texture = Icons.tex("crown", 72, UiTheme.ACCENT)
	crest.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	box.add_child(crest)
	var title := UiTheme.title_label("CROWNS", 64)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var year := UiTheme.title_label("of  1763", 30)
	year.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	year.add_theme_color_override("font_color", UiTheme.TEXT)
	box.add_child(year)
	var sub := UiTheme.dim_label("From the Peace of Paris to the age of revolutions", 15)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var rule := UiTheme.section("")
	box.add_child(rule)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	box.add_child(spacer)

	box.add_child(_button("New Game", "play", func() -> void: new_game_pressed.emit()))
	_load_button = _button("Continue", "save", func() -> void: load_pressed.emit())
	_load_button.tooltip_text = "Load the quicksave (Ctrl+S saves during play)"
	box.add_child(_load_button)
	box.add_child(_button("Quit", "close", func() -> void: quit_pressed.emit()))

	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 24)
	box.add_child(spacer2)
	var ver := UiTheme.dim_label("Version %s  ·  map data: Natural Earth" % ProjectSettings.get_setting("application/config/version", "0.1"), 12)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ver)
	visibility_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if _load_button:
		_load_button.disabled = not Game.has_save()


func _button(text: String, icon_name: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = Icons.tex(icon_name, 18, UiTheme.ACCENT)
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	return b
