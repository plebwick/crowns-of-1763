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
var _military: VBoxContainer
var _recruit: GridContainer
var _buildings: VBoxContainer
var _show_build := false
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
	_owner.tooltip_text = "Open this nation's screen"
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
	_buildings = VBoxContainer.new()
	_buildings.add_theme_constant_override("separation", 4)
	box.add_child(_buildings)
	_military = VBoxContainer.new()
	_military.add_theme_constant_override("separation", 4)
	box.add_child(_military)
	_recruit = GridContainer.new()
	_recruit.columns = 2
	_recruit.add_theme_constant_override("h_separation", 6)
	_recruit.add_theme_constant_override("v_separation", 6)
	box.add_child(_recruit)

	Events.province_selected.connect(show_province)
	Events.province_owner_changed.connect(func(pid: int, _o: int, _n: int) -> void:
		if pid == _province: show_province(pid))
	Events.province_changed.connect(func(pid: int) -> void:
		if pid == _province and visible: show_province(pid))
	Events.treasury_changed.connect(func(_ci: int) -> void:
		if visible: show_province(_province))
	Events.month_passed.connect(func(_d: GameDate) -> void:
		if visible: show_province(_province))
	Events.armies_changed.connect(func() -> void:
		if visible: show_province(_province))
	Events.war_changed.connect(func() -> void:
		if visible: show_province(_province))
	hide()


func show_province(pid: int) -> void:
	_province = pid
	var p := world.get_province(pid) if world else null
	if p == null:
		hide()
		return
	_title.text = p.name
	if p.is_sea:
		_show_sea(p)
		return
	_economy.show()
	_body.show()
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
	_fill_buildings(p, c)
	_fill_military(p, c)
	show()


func _show_sea(p: Province) -> void:
	_owner_swatch.color = Color("#3a5a78")
	_owner.text = "Sea zone"
	_owner.disabled = true
	_body.text = "Area: %s km²\nFleets sail here. Armies can cross\nwhen your transports are here." % UiTheme.format_number(p.area_km2)
	_economy.hide()
	_develop.hide()
	UiTheme.clear(_buildings)
	UiTheme.clear(_recruit)
	_list_stacks(p)
	show()


func _fill_buildings(p: Province, c: Country) -> void:
	UiTheme.clear(_buildings)
	var bs := Game.buildings()
	if bs == null or c == null:
		return
	_buildings.add_child(HSeparator.new())
	var head := HBoxContainer.new()
	var t := UiTheme.section("Buildings  %d / %d" % [bs.buildings_in(p.id).size(), bs.slots(p.id)])
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.tooltip_text = "One slot, plus one for every %d development." % int(bs.cfg["slots"]["per_development"])
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_child(t)
	var mine := c.index == Game.player
	if mine:
		var toggle := UiTheme.button("Build ▾" if not _show_build else "Build ▴", func() -> void:
			_show_build = not _show_build
			show_province(p.id), "Show the buildings you can construct here")
		head.add_child(toggle)
	_buildings.add_child(head)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	for id: String in bs.buildings_in(p.id):
		var chip := UiTheme.label(" %s " % bs.name_of(id), 13)
		chip.add_theme_stylebox_override("normal", UiTheme.panel_style(UiTheme.BG_LIGHT, Color(UiTheme.BORDER, 0.6), 3, 2))
		chip.tooltip_text = Game.mods().describe(bs.defs[id].get("modifiers", {})) + \
			("\nUpkeep %.1f a month" % float(bs.defs[id]["upkeep"]) if bs.defs[id].has("upkeep") else "")
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		flow.add_child(chip)
	if bs.buildings_in(p.id).is_empty():
		flow.add_child(UiTheme.dim_label("None."))
	_buildings.add_child(flow)
	var q := bs.in_progress(p.id)
	if not q.is_empty():
		var row := HBoxContainer.new()
		var l := UiTheme.label("Building %s: %d months left" % [bs.name_of(q["id"]), int(q["left"])], 13, UiTheme.ACCENT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if mine:
			row.add_child(UiTheme.button("Cancel", func() -> void: bs.cancel(p.id), "Stop construction (no refund)"))
		_buildings.add_child(row)
	# local modifiers from events and buildings
	var extra := []
	var names := {}
	for id: String in bs.buildings_in(p.id):
		names[bs.name_of(id)] = true
	for src: Dictionary in Game.mods().province_sources(p.id):
		if not names.has(src["label"]):
			extra.append("%s: %s" % [src["label"], Game.mods().describe(src["values"])])
	for e: String in extra:
		var l2 := UiTheme.label(e, 12, UiTheme.TEXT_DIM)
		l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_buildings.add_child(l2)
	if not mine or not _show_build:
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	var eco := Game.economy()
	for id in bs.order:
		var why := bs.build_block_reason(Game.player, p.id, id)
		if why in ["Already built.", "A better building of this kind stands here."]:
			continue
		var d: Dictionary = bs.defs[id]
		var b := UiTheme.button("%s (%s%d)" % [d["name"], eco.symbol, roundi(bs.cost(Game.player, id))], func() -> void:
			bs.build(Game.player, p.id, id)
			show_province(p.id),
			"%s\n%s\n%d months%s%s" % [d["name"], Game.mods().describe(d.get("modifiers", {})), int(d["months"]),
				("\nUpkeep %.1f a month" % float(d["upkeep"])) if d.has("upkeep") else "", ("\n" + why) if why != "" else ""])
		b.disabled = why != ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		grid.add_child(b)
	_buildings.add_child(grid)


func _list_stacks(p: Province) -> void:
	UiTheme.clear(_military)
	var mil := Game.military()
	if mil == null:
		return
	var here := mil.armies_at(p.id)
	if here.is_empty():
		return
	_military.add_child(HSeparator.new())
	_military.add_child(UiTheme.section("Forces here"))
	for a in here:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = UiTheme.swatch_texture(world.countries[a.owner].color)
		b.text = "%s (%s)  %s" % [a.name, world.countries[a.owner].adjective, a.strength_label()]
		var aid := a.id
		b.pressed.connect(func() -> void: Game.select_armies([aid]))
		_military.add_child(b)


func _fill_military(p: Province, c: Country) -> void:
	var mil := Game.military()
	UiTheme.clear(_recruit)
	_list_stacks(p)
	if mil == null:
		return
	var lines := []
	var f := mil.fort_level(p.id)
	lines.append("Fort level %d" % f if f > 0 else "No fortress")
	if p.controller != p.owner and p.controller >= 0:
		lines.append("Occupied by %s" % world.countries[p.controller].name)
	var sieger := mil.besieger(p.id)
	if sieger:
		lines.append("Under siege by %s: %d%%" % [world.countries[sieger.owner].name,
			roundi(sieger.siege_progress / mil.siege_days_needed(p.id) * 100.0)])
	var l := UiTheme.label("\n".join(lines), 14, UiTheme.TEXT_DIM)
	_military.add_child(l)
	_military.move_child(l, 0)
	if c == null or c.index != Game.player:
		return
	_recruit.add_child(UiTheme.section("Recruit"))
	_recruit.add_child(Control.new())
	var types: Array[StringName] = []
	types.append_array(MilitarySystem.LAND_TYPES)
	if mil.is_port(p.id):
		types.append_array(MilitarySystem.NAVAL_TYPES)
	var eco := Game.economy()
	for t in types:
		var d := mil.unit_def(t)
		var why := mil.recruit_block_reason(Game.player, p.id, t)
		var b := UiTheme.button("%s (%s %d)" % [d["name"], eco.symbol, roundi(mil.unit_cost(Game.player, t))], func() -> void:
			mil.recruit(Game.player, p.id, t)
			show_province(p.id),
			"%s\nCost %d, upkeep %.2f a month, %d days to %s.%s" % [d["name"], int(d["cost"]), float(d["upkeep"]),
				int(d["build_days"]), "build" if mil.is_naval_type(t) else "train",
				("\n" + why) if why != "" else ""])
		b.disabled = why != ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_recruit.add_child(b)
	var q := []
	for item in mil.queue_of(Game.player):
		if item["province"] == p.id:
			q.append("%s: %d days" % [mil.unit_name(StringName(item["type"])), int(item["days_left"])])
	if not q.is_empty():
		_military.add_child(UiTheme.dim_label("In training: " + ", ".join(q)))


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
	if c:
		Events.open_country_window.emit(c.index, "")
