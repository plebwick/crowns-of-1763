class_name UiTheme
extends RefCounted
## The game's visual style, built in code so it is easy to tweak in one place.
##
## Panels are dark slate with a thin gold frame; titles use a serif face
## (Caladea), body text a clean sans (Inter). Frames and buttons are small
## generated gradient images used as nine-patch styleboxes, so there are no
## image assets to maintain. Colours are constants below; icons come from
## Icons (src/ui/icons.gd).

const BG := Color("#171b21")
const BG_TOP := Color("#232933")
const BG_LIGHT := Color("#262c35")
const BG_DEEP := Color("#0f1216")
const BORDER := Color("#a8874a")
const BORDER_DIM := Color("#5c4b2c")
const TEXT := Color("#ece3cf")
const TEXT_DIM := Color("#a39a88")
const ACCENT := Color("#e2b65e")
const GOOD := Color("#8fd16a")
const BAD := Color("#ee7a5f")
const ADM_COLOR := Color("#6fb3d2")
const DIP_COLOR := Color("#8fa6f0")
const MIL_COLOR := Color("#e08d5a")

const FONT_BODY_PATH := "res://assets/fonts/Inter-Regular.otf"
const FONT_MEDIUM_PATH := "res://assets/fonts/Inter-Medium.otf"
const FONT_BOLD_PATH := "res://assets/fonts/Inter-SemiBold.otf"
const FONT_TITLE_PATH := "res://assets/fonts/Caladea-Bold.ttf"

static var _fonts := {}


static func font(kind := "body") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var path: String = {"body": FONT_BODY_PATH, "medium": FONT_MEDIUM_PATH, "bold": FONT_BOLD_PATH,
		"title": FONT_TITLE_PATH}.get(kind, FONT_BODY_PATH)
	var f: Font = load(path) if ResourceLoader.exists(path) else ThemeDB.fallback_font
	_fonts[kind] = f
	return f


# --- generated frames ------------------------------------------------------------

## A vertical gradient rectangle with a border and a soft top highlight, as an
## image for a nine-patch StyleBoxTexture.
static func frame_image(top: Color, bottom: Color, border: Color, border_w := 1, radius := 4,
		highlight := 0.08, size := 48) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var r := float(radius)
	var half := Vector2(size, size) * 0.5
	for y in size:
		var t := float(y) / (size - 1)
		var base := top.lerp(bottom, t)
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5) - half
			var q := Vector2(absf(p.x), absf(p.y)) - (half - Vector2(r, r))
			var outside := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r
			var inside := -outside
			var a := clampf(inside + 0.5, 0.0, 1.0)
			if a <= 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var c := base
			if inside <= border_w:
				c = border
			elif inside <= border_w + 1.0:
				c = base.lerp(Color.WHITE, highlight) if p.y < 0.0 else base.darkened(0.15)
			c.a *= a
			img.set_pixel(x, y, c)
	return img


static func frame(top: Color, bottom: Color, border: Color, border_w := 1, radius := 4,
		margin := 10.0, highlight := 0.08) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = ImageTexture.create_from_image(frame_image(top, bottom, border, border_w, radius, highlight))
	var m := float(radius + border_w + 2)
	s.texture_margin_left = m
	s.texture_margin_right = m
	s.texture_margin_top = m
	s.texture_margin_bottom = m
	s.set_content_margin_all(margin)
	return s


## Plain flat panel style (used where code wants its own colours).
static func panel_style(bg := BG, border := BORDER, radius := 5, margin := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(bg, 0.96)
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 3)
	s.anti_aliasing = true
	return s


static func window_style(margin := 12.0) -> StyleBox:
	var s := frame(BG_TOP, BG, BORDER, 1, 6, margin, 0.06)
	return s


static func button_style(state: String) -> StyleBoxTexture:
	var s: StyleBoxTexture
	match state:
		"hover":
			s = frame(Color("#47505d"), Color("#2c323b"), ACCENT, 1, 4, 0.0, 0.18)
		"pressed":
			s = frame(Color("#1d2228"), Color("#2b3139"), ACCENT, 1, 4, 0.0, 0.0)
		"disabled":
			s = frame(Color("#22272e"), Color("#1c2026"), Color(BORDER_DIM, 0.5), 1, 4, 0.0, 0.0)
		"toggled":
			s = frame(Color("#5a4a2c"), Color("#3a301e"), ACCENT, 1, 4, 0.0, 0.15)
		_:
			s = frame(Color("#3a414c"), Color("#262b33"), BORDER_DIM, 1, 4, 0.0, 0.14)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	return s


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = 14
	t.set_stylebox("panel", "PanelContainer", window_style())
	t.set_stylebox("panel", "Panel", window_style())

	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.0))
	for cls in ["Button", "OptionButton", "MenuButton", "CheckBox"]:
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_hover_color", cls, Color.WHITE)
		t.set_color("font_pressed_color", cls, ACCENT)
		t.set_color("font_hover_pressed_color", cls, ACCENT)
		t.set_color("font_focus_color", cls, TEXT)
		t.set_color("font_disabled_color", cls, Color(TEXT_DIM, 0.45))
		t.set_font("font", cls, font("medium"))
	t.set_stylebox("normal", "Button", button_style("normal"))
	t.set_stylebox("hover", "Button", button_style("hover"))
	t.set_stylebox("pressed", "Button", button_style("toggled"))
	t.set_stylebox("hover_pressed", "Button", button_style("toggled"))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", button_style("disabled"))
	t.set_constant("h_separation", "Button", 6)
	t.set_constant("icon_max_width", "Button", 22)

	var le := frame(BG_DEEP, Color("#161a1f"), BORDER_DIM, 1, 4, 6.0, 0.0)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", frame(BG_DEEP, Color("#161a1f"), ACCENT, 1, 4, 6.0, 0.0))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_DIM)

	t.set_stylebox("panel", "ItemList", frame(BG_DEEP, Color("#14171c"), BORDER_DIM, 1, 4, 4.0, 0.0))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	var sel := frame(Color("#5a4a2c"), Color("#3a301e"), ACCENT, 1, 3, 4.0, 0.1)
	t.set_stylebox("selected", "ItemList", sel)
	t.set_stylebox("selected_focus", "ItemList", sel)
	t.set_stylebox("hovered", "ItemList", frame(Color("#2b313a"), Color("#232830"), BORDER_DIM, 1, 3, 4.0, 0.0))
	t.set_color("font_color", "ItemList", TEXT)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_constant("v_separation", "ItemList", 6)

	var sep := StyleBoxLine.new()
	sep.color = Color(BORDER, 0.35)
	sep.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", 8)
	var vsep := StyleBoxLine.new()
	vsep.color = Color(BORDER, 0.35)
	vsep.vertical = true
	t.set_stylebox("separator", "VSeparator", vsep)

	# tabs
	t.set_stylebox("tab_selected", "TabContainer", frame(Color("#4a3e27"), Color("#2c271d"), ACCENT, 1, 4, 8.0, 0.15))
	t.set_stylebox("tab_unselected", "TabContainer", frame(Color("#2b313a"), Color("#20252c"), BORDER_DIM, 1, 4, 8.0, 0.08))
	t.set_stylebox("tab_hovered", "TabContainer", frame(Color("#3a414c"), Color("#2a3038"), BORDER, 1, 4, 8.0, 0.12))
	t.set_stylebox("panel", "TabContainer", frame(Color(BG_DEEP, 0.6), Color(BG_DEEP, 0.6), Color(BORDER_DIM, 0.6), 1, 4, 10.0, 0.0))
	t.set_color("font_selected_color", "TabContainer", ACCENT)
	t.set_color("font_unselected_color", "TabContainer", TEXT_DIM)
	t.set_color("font_hovered_color", "TabContainer", TEXT)
	t.set_font("font", "TabContainer", font("medium"))

	# scrollbars
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(BORDER, 0.55)
	grab.set_corner_radius_all(3)
	grab.content_margin_left = 4
	grab.content_margin_right = 4
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = ACCENT
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0.25)
	track.set_corner_radius_all(3)
	track.content_margin_left = 4
	track.content_margin_right = 4
	for cls in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("grabber", cls, grab)
		t.set_stylebox("grabber_highlight", cls, grab_hi)
		t.set_stylebox("grabber_pressed", cls, grab_hi)
		t.set_stylebox("scroll", cls, track)

	# sliders
	var slider := StyleBoxFlat.new()
	slider.bg_color = Color(0, 0, 0, 0.45)
	slider.set_corner_radius_all(3)
	slider.content_margin_top = 3
	slider.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", slider)
	var fill := slider.duplicate() as StyleBoxFlat
	fill.bg_color = Color(ACCENT, 0.8)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)

	var tip := frame(Color("#20252d"), Color("#15181d"), BORDER, 1, 4, 8.0, 0.05)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font("font", "TooltipLabel", font("body"))
	t.set_font_size("font_size", "TooltipLabel", 13)
	t.set_color("font_outline_color", "TooltipLabel", Color(0, 0, 0, 0))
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
	l.add_theme_font_override("font", font("title"))
	l.add_theme_font_size_override("font_size", size + 2)
	l.add_theme_color_override("font_color", ACCENT)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 1)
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


## A small heraldic shield in a country's colour, used as its "flag".
static func flag_texture(color: Color, size := 32, initial := "") -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var shape := [0.12, 0.08, 0.88, 0.08, 0.88, 0.52, 0.5, 0.94, 0.12, 0.52]
	var px := 1.0 / size
	for y in size:
		for x in size:
			var p := Vector2((x + 0.5) * px, (y + 0.5) * px)
			var d := Icons._poly_sdf(shape, p)
			var cov := clampf(0.5 - d / px, 0.0, 1.0)
			if cov <= 0.0:
				continue
			var c := color
			if d > -px * 1.6:
				c = BORDER
			else:
				# a soft diagonal sheen
				c = color.lerp(Color.WHITE, clampf(0.18 - (p.x + p.y) * 0.18, 0.0, 0.18))
				c = c.darkened(clampf((p.y - 0.3) * 0.35, 0.0, 0.25))
			c.a = cov
			img.set_pixel(x, y, c)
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


## A square button showing only an icon (tooltip explains it).
static func icon_button(icon: String, cb: Callable, tip := "", size := 34, color := TEXT) -> Button:
	var b := Button.new()
	b.icon = Icons.tex(icon, int(size * 0.6), color)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.expand_icon = false
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(size, size)
	b.add_theme_constant_override("icon_max_width", int(size * 0.6))
	b.pressed.connect(cb)
	return b


## An icon as a Control (TextureRect) of a given size.
static func icon(name: String, size := 18, color := TEXT) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Icons.tex(name, size, color)
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func label(text: String, size := 15, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size - 1)
	l.add_theme_color_override("font_color", color)
	return l


static func bold_label(text: String, size := 15, color := TEXT) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", font("bold"))
	return l


## A thin horizontal bar (0..1) with a colour, e.g. for strength or morale.
static func bar(value: float, color: Color, width := 120.0, height := 8.0) -> Control:
	var back := Panel.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0, 0, 0, 0.55)
	bs.set_corner_radius_all(int(height / 2))
	bs.border_color = Color(BORDER_DIM, 0.8)
	bs.set_border_width_all(1)
	back.add_theme_stylebox_override("panel", bs)
	back.custom_minimum_size = Vector2(width, height)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var front := Panel.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = color
	fs.set_corner_radius_all(int(height / 2))
	front.add_theme_stylebox_override("panel", fs)
	front.position = Vector2(1, 1)
	front.size = Vector2(maxf(0.0, (width - 2) * clampf(value, 0.0, 1.0)), height - 2)
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(front)
	return back


## Section heading: small caps text with a fading gold rule.
static func section(text: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_override("font", font("bold"))
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(ACCENT, 0.85))
	l.add_theme_constant_override("line_spacing", 0)
	box.add_child(l)
	var rule := TextureRect.new()
	rule.texture = _rule_texture()
	rule.stretch_mode = TextureRect.STRETCH_SCALE
	rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rule.custom_minimum_size = Vector2(0, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)
	return box


static var _rule: Texture2D


static func _rule_texture() -> Texture2D:
	if _rule == null:
		var g := Gradient.new()
		g.set_color(0, Color(BORDER, 0.8))
		g.set_color(1, Color(BORDER, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 128
		gt.height = 1
		_rule = gt
	return _rule


## Window frame used by the large panels: title, close button, body box.
static func window(panel: PanelContainer, title: String, min_size: Vector2) -> VBoxContainer:
	panel.custom_minimum_size = min_size
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var head := HBoxContainer.new()
	var t := title_label(title, 21)
	t.name = "Title"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(close_button(panel.hide))
	box.add_child(head)
	return box


static func close_button(cb: Callable) -> Button:
	var b := icon_button("close", cb, "Close (Esc)", 26)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


static func good_bad(v: float) -> Color:
	return GOOD if v >= 0 else BAD


static func short_number(v: float) -> String:
	var a := absf(v)
	if a >= 1000000.0:
		return "%.1fM" % (v / 1000000.0)
	if a >= 10000.0:
		return "%dk" % roundi(v / 1000.0)
	if a >= 1000.0:
		return "%.1fk" % (v / 1000.0)
	return "%d" % roundi(v)


static var _vignette: Texture2D

## A soft dark edge around the screen that frames the map.
static func vignette_texture() -> Texture2D:
	if _vignette:
		return _vignette
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.42))
	g.add_point(0.62, Color(0, 0, 0, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.08, 1.08)
	t.width = 256
	t.height = 256
	_vignette = t
	return t
