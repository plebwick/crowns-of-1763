class_name ProvincePanel
extends PanelContainer
## Details of the selected province: geography, people, development and what
## it yields to its owner. The player can invest in development here.

var world: World
var _title: Label
var _owner_swatch: ColorRect
var _owner: Button
var _body: Label
var _economy: Label
var _develop: Button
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
	box.add_child(HSeparator.new())
	_economy = Label.new()
	box.add_child(_economy)
	_develop = Button.new()
	_develop.focus_mode = Control.FOCUS_NONE
	_develop.tooltip_text = "Invest in roads, workshops and farmland. Raises development by 1."
	_develop.pressed.connect(_on_develop)
	box.add_child(_develop)

	Events.province_selected.connect(show_province)
	Events.province_owner_changed.connect(func(pid: int, _o: int, _n: int) -> void:
		if pid == _province: show_province(pid))
	Events.province_changed.connect(func(pid: int) -> void:
		if pid == _province and visible: show_province(pid))
	Events.treasury_changed.connect(func(_ci: int) -> void:
		if visible: show_province(_province))
	Events.month_passed.connect(func(_d: GameDate) -> void:
		if visible: show_province(_province))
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
	var cul := world.cultures[p.culture]
	var rel := world.religions[p.religion]
	var cul_note := ""
	var rel_note := ""
	if c:
		cul_note = "" if world.culture_accepted(c, p.culture) else "  (foreign)"
		rel_note = "" if p.religion == c.religion else "  (not the state faith)"
	_body.text = "%sTerrain: %s\nCulture: %s, %s%s\nReligion: %s%s\nPopulation: %s\nArea: %s km²%s" % [
		capital_note, world.terrains[p.terrain].name, cul.name,
		world.culture_groups.get(cul.group, cul.group), cul_note, rel.name, rel_note,
		_format_population(p.population), UiTheme.format_number(p.area_km2),
		"  ·  coastal" if p.coastal else ""]
	var eco := Game.economy()
	if c and eco:
		var total := eco.yield_tax[pid] + eco.yield_production[pid] + eco.yield_trade[pid]
		_economy.text = "Development: %d\nMonthly to %s: %.2f\n   taxes %.2f · production %.2f · trade %.2f" % [
			p.development, c.name, total, eco.yield_tax[pid], eco.yield_production[pid], eco.yield_trade[pid]]
	else:
		_economy.text = "Development: %d\nNo one collects taxes here." % p.development
	var mine := c != null and c.index == Game.player
	_develop.visible = mine
	if mine:
		_develop.text = "Develop (%s %d)" % [eco.symbol, int(eco.develop_cost(pid))]
		_develop.disabled = not eco.can_develop(Game.player, pid)
	show()


func _format_population(k: float) -> String:
	if k >= 1000.0:
		return "%.2f million" % (k / 1000.0)
	if k >= 1.0:
		return "%s" % UiTheme.format_number(int(round(k * 1000.0)))
	return "fewer than 1,000"


func _on_develop() -> void:
	Game.economy().develop(Game.player, _province)


func _on_owner_pressed() -> void:
	var p := world.get_province(_province)
	var c := world.get_country(p.owner) if p else null
	if c and c.capital:
		Events.province_selected.emit(c.capital)
		Events.focus_map_on.emit(world.get_province(c.capital).center)
