class_name ProvincePanel
extends PanelContainer
## Details of the selected province. Economy, buildings and armies will add
## sections here later.

var world: World
var _title: Label
var _owner_swatch: ColorRect
var _owner: Button
var _body: Label
var _province := 0


func _ready() -> void:
	custom_minimum_size = Vector2(340, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)

	var head := HBoxContainer.new()
	_title = UiTheme.title_label("", 22)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size = Vector2(280, 0)
	head.add_child(_title)
	var close := Button.new()
	close.text = "✕"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func() -> void: Events.province_selected.emit(0))
	head.add_child(close)
	box.add_child(head)

	var owner_row := HBoxContainer.new()
	owner_row.add_theme_constant_override("separation", 8)
	_owner_swatch = UiTheme.color_swatch(Color.GRAY)
	_owner_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	owner_row.add_child(_owner_swatch)
	_owner = Button.new()
	_owner.flat = true
	_owner.focus_mode = Control.FOCUS_NONE
	_owner.tooltip_text = "Show this nation's capital"
	_owner.pressed.connect(_on_owner_pressed)
	owner_row.add_child(_owner)
	box.add_child(owner_row)
	box.add_child(HSeparator.new())
	_body = Label.new()
	box.add_child(_body)
	box.add_child(UiTheme.dim_label("Economy, buildings and armies arrive in later versions."))

	Events.province_selected.connect(show_province)
	Events.province_owner_changed.connect(func(pid: int, _o: int, _n: int) -> void:
		if pid == _province: show_province(pid))
	hide()


func show_province(pid: int) -> void:
	_province = pid
	var p := world.get_province(pid) if world else null
	if p == null:
		hide()
		return
	_title.text = p.name
	var c := world.get_country(p.owner)
	_owner_swatch.color = c.color if c else MapModes.UNCLAIMED
	_owner.text = c.name if c else "Unclaimed land"
	_owner.disabled = c == null
	var capital_note := ""
	if c and c.capital == pid:
		capital_note = "Capital of %s\n" % c.name
	_body.text = "%sArea: %s km²\nCoastal: %s\nBordering provinces: %d\nLocation: %.1f°%s, %.1f°%s" % [
		capital_note, UiTheme.format_number(p.area_km2), "yes" if p.coastal else "no",
		p.neighbors.size(), absf(p.lat), "N" if p.lat >= 0 else "S", absf(p.lon),
		"E" if p.lon >= 0 else "W"]
	show()


func _on_owner_pressed() -> void:
	var p := world.get_province(_province)
	var c := world.get_country(p.owner) if p else null
	if c and c.capital:
		Events.province_selected.emit(c.capital)
		Events.focus_map_on.emit(world.get_province(c.capital).center)
