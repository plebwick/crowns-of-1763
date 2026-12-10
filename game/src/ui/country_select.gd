class_name CountrySelect
extends Control
## Choose a nation: pick from the list or click its territory on the map.

signal play_pressed(country_index: int)
signal back_pressed

var world: World
var _list: ItemList
var _search: LineEdit
var _name: Label
var _swatch: ColorRect
var _details: Label
var _play: Button
var _selected := -1
var _shown: Array[Country] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(330, 0)
	add_child(left)
	var lb := VBoxContainer.new()
	lb.add_theme_constant_override("separation", 8)
	left.add_child(lb)
	lb.add_child(UiTheme.title_label("Choose your nation"))
	var scen := UiTheme.dim_label("", 13)
	scen.name = "Scenario"
	scen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.add_child(scen)
	_search = LineEdit.new()
	_search.placeholder_text = "Search nations..."
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t: String) -> void: _populate())
	lb.add_child(_search)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(i: int) -> void: _select(_shown[i].index, true))
	lb.add_child(_list)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(func() -> void: back_pressed.emit())
	lb.add_child(back)
	left.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE, Control.PRESET_MODE_MINSIZE, 16)

	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(360, 0)
	add_child(UiTheme.dock(right, BoxContainer.ALIGNMENT_END, BoxContainer.ALIGNMENT_END))
	var rb := VBoxContainer.new()
	rb.add_theme_constant_override("separation", 8)
	right.add_child(rb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	_swatch = UiTheme.color_swatch(Color.TRANSPARENT, Vector2(28, 28))
	head.add_child(_swatch)
	_name = UiTheme.title_label("Select a nation", 24)
	head.add_child(_name)
	rb.add_child(head)
	_details = Label.new()
	_details.text = "Click a country on the map or pick one from the list."
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.custom_minimum_size = Vector2(330, 0)
	rb.add_child(_details)
	rb.add_child(HSeparator.new())
	_play = Button.new()
	_play.text = "Play"
	_play.disabled = true
	_play.custom_minimum_size = Vector2(0, 44)
	_play.add_theme_font_size_override("font_size", 18)
	_play.pressed.connect(func() -> void: play_pressed.emit(_selected))
	rb.add_child(_play)

	Events.province_clicked.connect(_on_province_clicked)


func open(w: World) -> void:
	world = w
	(find_child("Scenario", true, false) as Label).text = "%s, %s\n%s" % [
		w.scenario_name, w.start_date.to_display(), w.scenario_description]
	_selected = -1
	_search.text = ""
	_populate()
	_play.disabled = true
	_name.text = "Select a nation"
	_swatch.color = Color.TRANSPARENT
	_details.text = "Click a country on the map or pick one from the list."
	show()


func _populate() -> void:
	_list.clear()
	_shown.clear()
	var q := _search.text.strip_edges().to_lower()
	var majors_done := false
	for c in world.living_countries():
		if q != "" and not c.name.to_lower().contains(q) and not c.tag.to_lower().contains(q):
			continue
		if not c.major and not majors_done and q == "":
			majors_done = true
			var i := _list.add_item("— Other nations —", null, false)
			_list.set_item_disabled(i, true)
			_shown.append(null)
		var idx := _list.add_item(c.name, UiTheme.swatch_texture(c.color))
		if c.major:
			_list.set_item_custom_fg_color(idx, UiTheme.ACCENT)
		_shown.append(c)
		if c.index == _selected:
			_list.select(idx)


func _on_province_clicked(pid: int) -> void:
	if not visible or world == null:
		return
	var p := world.get_province(pid)
	if p and p.is_owned():
		_select(p.owner, false)


func _select(country_index: int, focus_map: bool) -> void:
	_selected = country_index
	var c := world.get_country(country_index)
	_swatch.color = c.color
	_name.text = c.name
	var cap := world.get_province(c.capital)
	var eco := Game.economy()
	var pop := 0.0
	for pid in c.provinces:
		pop += world.provinces[pid].population
	_details.text = "Government: %s\nCapital: %s\nCulture: %s\nReligion: %s\nProvinces: %d · Development: %d\nPopulation: %.1f million\nMonthly income: %s %.1f · Treasury: %s %d · Debt: %s %d" % [
		c.government_label(), cap.name if cap else "—", world.cultures[c.culture].name,
		world.religions[c.religion].name, c.provinces.size(), c.total_development(world), pop / 1000.0,
		eco.symbol, eco.monthly_income(c.index), eco.symbol, int(eco.treasury[c.index]),
		eco.symbol, int(eco.debt[c.index])]
	_play.disabled = false
	_play.text = "Play as %s" % c.name
	Events.country_highlighted.emit(country_index)
	if focus_map and cap:
		Events.focus_map_on.emit(cap.center)
	for i in _shown.size():
		if _shown[i] == c:
			_list.select(i)
			_list.ensure_current_is_visible()
