class_name UiTheme
extends RefCounted
## The game's visual style, built in code so it is easy to tweak in one place.

const BG := Color("#1c1915")
const BG_LIGHT := Color("#2a251e")
const BORDER := Color("#8c6d3f")
const TEXT := Color("#eadfc8")
const TEXT_DIM := Color("#a89a80")
const ACCENT := Color("#d9ad55")


static func panel_style(bg := BG, border := BORDER, radius := 4, margin := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(bg, 0.94)
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 6
	return s


static func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


static func build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 15
	t.set_stylebox("panel", "PanelContainer", panel_style())
	t.set_stylebox("panel", "Panel", panel_style())

	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(TEXT_DIM, 0.5))
	t.set_stylebox("normal", "Button", _button_style(BG_LIGHT, Color(BORDER, 0.7)))
	t.set_stylebox("hover", "Button", _button_style(Color("#3a3226"), ACCENT))
	t.set_stylebox("pressed", "Button", _button_style(Color("#4a3c26"), ACCENT))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", _button_style(Color(BG_LIGHT, 0.5), Color(BORDER, 0.3)))

	var le := _button_style(Color("#14110e"), Color(BORDER, 0.7))
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", _button_style(Color("#14110e"), ACCENT))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_DIM)

	t.set_stylebox("panel", "ItemList", _button_style(Color("#14110e"), Color(BORDER, 0.5)))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("selected", "ItemList", _button_style(Color("#4a3c26"), ACCENT))
	t.set_stylebox("selected_focus", "ItemList", _button_style(Color("#4a3c26"), ACCENT))
	t.set_stylebox("hovered", "ItemList", _button_style(Color("#2f2920"), Color(BORDER, 0.4)))
	t.set_color("font_color", "ItemList", TEXT)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_constant("v_separation", "ItemList", 6)

	var sep := StyleBoxLine.new()
	sep.color = Color(BORDER, 0.6)
	sep.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep)

	t.set_stylebox("panel", "TooltipPanel", panel_style(BG, BORDER, 3, 6))
	t.set_color("font_color", "TooltipLabel", TEXT)
	return t


## Wraps a panel so it stays pinned to a screen corner at its minimum size,
## re-fitting automatically when its content changes.
static func dock(panel: Control, h_align: BoxContainer.AlignmentMode,
		v_align: BoxContainer.AlignmentMode, margin := 16, top_margin := -1) -> Control:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, margin)
	if top_margin >= 0:
		m.add_theme_constant_override("margin_top", top_margin)
	var v := VBoxContainer.new()
	v.alignment = v_align
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.alignment = h_align
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	v.add_child(h)
	h.add_child(panel)
	return m


static func title_label(text: String, size := 22) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ACCENT)
	return l


static func dim_label(text: String, size := 13) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", TEXT_DIM)
	return l


static func color_swatch(color: Color, size := Vector2(18, 18)) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = size
	return r


static func swatch_texture(color: Color, size := 14) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(color)
	for i in size:
		for e in [0, size - 1]:
			img.set_pixel(i, e, Color(0, 0, 0, 0.6))
			img.set_pixel(e, i, Color(0, 0, 0, 0.6))
	return ImageTexture.create_from_image(img)


static func format_number(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func button(text: String, cb: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func label(text: String, size := 15, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## A thin horizontal bar (0..1) with a colour, e.g. for strength or morale.
static func bar(value: float, color: Color, width := 120.0, height := 8.0) -> Control:
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.5)
	back.custom_minimum_size = Vector2(width, height)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var front := ColorRect.new()
	front.color = color
	front.size = Vector2(width * clampf(value, 0.0, 1.0), height)
	back.add_child(front)
	return back


static func section(text: String) -> Label:
	return dim_label(text.to_upper(), 13)


## Window frame used by the large panels: title, close button, body box.
static func window(panel: PanelContainer, title: String, min_size: Vector2) -> VBoxContainer:
	panel.custom_minimum_size = min_size
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var head := HBoxContainer.new()
	var t := title_label(title, 22)
	t.name = "Title"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(button("✕", panel.hide, "Close (Esc)"))
	box.add_child(head)
	return box


static func good_bad(v: float) -> Color:
	return Color("#8fd16a") if v >= 0 else Color("#e57a5a")


static func short_number(v: float) -> String:
	var a := absf(v)
	if a >= 1000000.0:
		return "%.1fM" % (v / 1000000.0)
	if a >= 10000.0:
		return "%dk" % roundi(v / 1000.0)
	if a >= 1000.0:
		return "%.1fk" % (v / 1000.0)
	return "%d" % roundi(v)
