class_name ProvincePanel
extends PanelContainer
## The province view, docked top-left: a banner with the province's name
## over its terrain colour, the owner's shield, income boxes, facts,
## building slots (with a build menu for your own provinces), forts and
## sieges, forces present and recruitment.

const UNIT_ICONS := {&"infantry": "musket", &"cavalry": "horse", &"artillery": "cannon",
	&"heavy": "ship", &"light": "ship", &"galley": "ship", &"transport": "anchor"}

var world: World
var _province := 0
var _show_build := false
var _body: VBoxContainer
var _title: Label        # kept for tests and the tour


func _ready() -> void:
	custom_minimum_size = Vector2(400, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 7)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	_title = Label.new()

	Events.province_selected.connect(show_province)
	Events.province_owner_changed.connect(func(pid: int, _o: int, _n: int) -> void:
		if pid == _province and visible: show_province(pid))
	Events.province_changed.connect(func(pid: int) -> void:
		if pid == _province and visible: show_province(pid))
	Events.treasury_changed.connect(func(_ci: int) -> void:
		if visible: show_province(_province))
	Events.month_passed.connect(func(_d: GameDate) -> void:
		if visible: show_province(_province))
	Events.armies_changed.connect(func() -> void:
		if visible: _queue_refresh())
	Events.war_changed.connect(func() -> void:
		if visible: show_province(_province))
	hide()


var _refresh_queued := false


func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	(func() -> void:
		_refresh_queued = false
		if visible:
			show_province(_province)).call_deferred()


## The scroll area grows with content up to the space left on screen.
func _fit_height() -> void:
	var scroll := get_child(0) as ScrollContainer
	var avail := get_viewport_rect().size.y - 120.0 - 16.0
	scroll.custom_minimum_size = Vector2(376, minf(_body.get_combined_minimum_size().y, avail))


func show_province(pid: int) -> void:
	_province = pid
	var p := world.get_province(pid) if world else null
	if p == null:
		hide()
		return
	_title.text = p.name
	UiTheme.clear(_body)
	var c := world.get_country(p.owner)
	_banner(p, c)
	if p.is_sea:
		_sea(p)
	else:
		_land(p, c)
	show()
	_fit_height.call_deferred()


# --- header ------------------------------------------------------------------

func _banner(p: Province, c: Country) -> void:
	var tcol: Color = Color("#3a5a78") if p.is_sea else world.terrains[p.terrain].color
	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", UiTheme.frame(tcol.darkened(0.25), tcol.darkened(0.7), UiTheme.BORDER, 1, 4, 10.0, 0.12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	banner.add_child(v)
	var head := HBoxContainer.new()
	var t := UiTheme.title_label(p.name, 24)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(250, 0)
	head.add_child(t)
	head.add_child(UiTheme.close_button(func() -> void: Events.province_selected.emit(0)))
	v.add_child(head)
	var sub := ""
	if p.is_sea:
		sub = "Sea zone"
	else:
		sub = world.terrains[p.terrain].name
		if c and c.capital == p.id:
			sub += "  ·  capital of " + c.name
		if p.coastal:
			sub += "  ·  coastal"
	v.add_child(UiTheme.label(sub, 13, Color("#e8dcc0")))
	if not p.is_sea:
		var owner := Button.new()
		owner.flat = true
		owner.focus_mode = Control.FOCUS_NONE
		owner.alignment = HORIZONTAL_ALIGNMENT_LEFT
		owner.icon = UiTheme.flag_texture(c.color if c else Color(0.45, 0.42, 0.38), 26)
		owner.text = c.name if c else "Unclaimed land"
		owner.add_theme_font_override("font", UiTheme.font("bold"))
		owner.disabled = c == null
		owner.tooltip_text = "Open this nation's screen"
		if c:
			var ci := c.index
			owner.pressed.connect(func() -> void: Events.open_country_window.emit(ci, ""))
		v.add_child(owner)
	_body.add_child(banner)


func _sea(p: Province) -> void:
	_fact_grid([["Area", "%s km²" % UiTheme.format_number(p.area_km2)]])
	var l := UiTheme.label("Fleets sail here. Armies can cross when your transports are in this sea zone.", 13, UiTheme.TEXT_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(l)
	_list_stacks(p)


# --- land ----------------------------------------------------------------------

func _land(p: Province, c: Country) -> void:
	var eco := Game.economy()
	# development and the three income boxes
	var dev_row := HBoxContainer.new()
	dev_row.add_theme_constant_override("separation", 6)
	var dev := _stat_box("bars", "%d" % p.development, "Development",
		"Development %d\nRaises taxes, production, trade, manpower, supply and building slots." % p.development, UiTheme.ACCENT)
	dev_row.add_child(dev)
	if c and eco:
		dev_row.add_child(_stat_box("coin", "%.2f" % eco.yield_tax[p.id], "Tax", _yield_tip(p, "tax"), Color("#f0c75e")))
		dev_row.add_child(_stat_box("hammer", "%.2f" % eco.yield_production[p.id], "Production", _yield_tip(p, "production"), Color("#d9b48a")))
		dev_row.add_child(_stat_box("ship", "%.2f" % eco.yield_trade[p.id], "Trade", _yield_tip(p, "trade"), Color("#9cc3dd")))
	_body.add_child(dev_row)
	var mine := c != null and c.index == Game.player
	if mine:
		var b := UiTheme.button("Develop province  (%s %d)" % [eco.symbol, int(eco.develop_cost(p.id))], func() -> void:
			Game.economy().develop(Game.player, p.id), "Invest in roads, farmland and towns. Raises development by 1.")
		b.icon = Icons.tex("arrow_up", 16, UiTheme.GOOD)
		b.disabled = not eco.can_develop(Game.player, p.id)
		_body.add_child(b)
	# facts
	var cul := world.cultures[p.culture]
	var rel := world.religions[p.religion]
	var cul_note := ""
	var rel_note := ""
	if c:
		cul_note = "" if world.culture_accepted(c, p.culture) else " (foreign)"
		rel_note = "" if p.religion == c.religion else " (heretic)"
	_fact_grid([
		["Population", _format_population(p.population)],
		["Area", "%s km²" % UiTheme.format_number(p.area_km2)],
		["Culture", cul.name + cul_note],
		["Religion", rel.name + rel_note],
	])
	_fill_buildings(p, c)
	_fill_military(p, c)


func _stat_box(icon: String, value: String, caption: String, tip: String, col: Color) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiTheme.frame(Color("#1d2229"), Color("#12151a"), UiTheme.BORDER_DIM, 1, 4, 5.0, 0.05))
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.tooltip_text = tip
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 4)
	h.add_child(UiTheme.icon(icon, 18, col))
	var l := UiTheme.bold_label(value, 16, UiTheme.TEXT)
	h.add_child(l)
	v.add_child(h)
	var cap := UiTheme.dim_label(caption, 11)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cap)
	box.add_child(v)
	return box


func _yield_tip(p: Province, kind: String) -> String:
	var mods := Game.mods()
	var key := StringName("local_" + kind)
	var lines := ["Monthly %s from %s." % [kind, p.name]]
	for pair in mods.province_breakdown(p.id, key):
		lines.append("%s: %s" % [pair[0], mods.format_value(key, pair[1])])
	if p.owner >= 0:
		var ck := StringName(kind + ("_income"))
		for pair in mods.country_breakdown(p.owner, ck):
			lines.append("%s: %s (nation)" % [pair[0], mods.format_value(ck, pair[1])])
	return "\n".join(lines)


func _fact_grid(rows: Array) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 3)
	for r: Array in rows:
		g.add_child(UiTheme.dim_label(r[0], 13))
		var v := UiTheme.label(r[1], 14)
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.custom_minimum_size = Vector2(240, 0)
		g.add_child(v)
	_body.add_child(g)


# --- buildings ---------------------------------------------------------------------

func _fill_buildings(p: Province, c: Country) -> void:
	var bs := Game.buildings()
	if bs == null or c == null:
		return
	var head := HBoxContainer.new()
	var t := UiTheme.section("Buildings  %d / %d" % [bs.buildings_in(p.id).size(), bs.slots(p.id)])
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.tooltip_text = "One slot, plus one for every %d development." % int(bs.cfg["slots"]["per_development"])
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_child(t)
	var mine := c.index == Game.player
	if mine:
		var toggle := UiTheme.button("Build" if not _show_build else "Hide", func() -> void:
			_show_build = not _show_build
			show_province(p.id), "Show the buildings you can construct here")
		toggle.icon = Icons.tex("hammer", 14, UiTheme.ACCENT)
		head.add_child(toggle)
	_body.add_child(head)
	# slot squares: built, under construction, free
	var slots := HFlowContainer.new()
	slots.add_theme_constant_override("h_separation", 5)
	slots.add_theme_constant_override("v_separation", 5)
	var q := bs.in_progress(p.id)
	for id: String in bs.buildings_in(p.id):
		var d: Dictionary = bs.defs[id]
		slots.add_child(_slot(d.get("icon", "dot"), UiTheme.ACCENT, "%s\n%s%s" % [d["name"],
			Game.mods().describe(d.get("modifiers", {})),
			("\nUpkeep %.1f a month" % float(d["upkeep"])) if d.has("upkeep") else ""], -1.0))
	if not q.is_empty():
		var qd: Dictionary = bs.defs[q["id"]]
		var frac := 1.0 - float(q["left"]) / maxf(1.0, float(q["total"]))
		var s := _slot(qd.get("icon", "dot"), UiTheme.TEXT_DIM, "%s under construction: %d months left%s" % [
			qd["name"], int(q["left"]), "\nClick to cancel (no refund)." if mine else ""], frac)
		if mine:
			s.gui_input.connect(func(e: InputEvent) -> void:
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					bs.cancel(p.id))
		slots.add_child(s)
	var free := bs.slots(p.id) - bs.used_slots(p.id)
	for i in maxi(0, free):
		slots.add_child(_slot("", UiTheme.TEXT_DIM, "Empty building slot", -1.0))
	_body.add_child(slots)
	# provincial modifiers that are not buildings (events, famine...)
	var names := {}
	for id: String in bs.buildings_in(p.id):
		names[bs.name_of(id)] = true
	for src: Dictionary in Game.mods().province_sources(p.id):
		if not names.has(src["label"]):
			var l2 := UiTheme.label("%s: %s" % [src["label"], Game.mods().describe(src["values"])], 12, UiTheme.TEXT_DIM)
			l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_body.add_child(l2)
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
		var b := UiTheme.button("%s\n%s %d · %d months" % [d["name"], eco.symbol, roundi(bs.cost(Game.player, id)), int(d["months"])], func() -> void:
			bs.build(Game.player, p.id, id)
			show_province(p.id),
			"%s\n%s%s%s" % [d["name"], Game.mods().describe(d.get("modifiers", {})),
				("\nUpkeep %.1f a month" % float(d["upkeep"])) if d.has("upkeep") else "", ("\n\n" + why) if why != "" else ""])
		b.icon = Icons.tex(d.get("icon", "dot"), 22, UiTheme.ACCENT if why == "" else UiTheme.TEXT_DIM)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = why != ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		grid.add_child(b)
	_body.add_child(grid)


func _slot(icon: String, col: Color, tip: String, progress: float) -> Control:
	var p := PanelContainer.new()
	var filled := icon != ""
	p.add_theme_stylebox_override("panel", UiTheme.frame(Color("#2b313a") if filled else Color("#15181d"),
		Color("#1a1e24") if filled else Color("#101215"), UiTheme.BORDER if filled else UiTheme.BORDER_DIM, 1, 4, 3.0, 0.1))
	p.custom_minimum_size = Vector2(44, 44)
	p.tooltip_text = tip
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	if filled:
		var ic := UiTheme.icon(icon, 28, col)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		p.add_child(ic)
	if progress >= 0.0:
		var bar := UiTheme.bar(progress, UiTheme.ACCENT, 34, 5)
		bar.size_flags_vertical = Control.SIZE_SHRINK_END
		bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		p.add_child(bar)
	return p


# --- military ----------------------------------------------------------------------

func _list_stacks(p: Province) -> void:
	var mil := Game.military()
	if mil == null:
		return
	var here := mil.armies_at(p.id)
	if here.is_empty():
		return
	_body.add_child(UiTheme.section("Forces here"))
	for a in here:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = UiTheme.flag_texture(world.countries[a.owner].color, 20)
		b.text = "%s (%s)  %s" % [a.name, world.countries[a.owner].adjective, a.strength_label()]
		var aid := a.id
		b.pressed.connect(func() -> void: Game.select_armies([aid]))
		_body.add_child(b)


func _fill_military(p: Province, c: Country) -> void:
	var mil := Game.military()
	if mil == null:
		return
	_body.add_child(UiTheme.section("Defence"))
	var f := mil.fort_level(p.id)
	var rows := [["Fort", "level %d" % f if f > 0 else "none"]]
	if c:
		rows.append(["Supply limit", "%d regiments" % roundi(mil.supply_limit(p.id, c.index))])
	if p.controller != p.owner and p.controller >= 0:
		rows.append(["Occupied by", world.countries[p.controller].name])
	var sieger := mil.besieger(p.id)
	if sieger:
		rows.append(["Siege", "%s, %d%%" % [world.countries[sieger.owner].name,
			roundi(sieger.siege_progress / mil.siege_days_needed(p.id) * 100.0)]])
	_fact_grid(rows)
	_list_stacks(p)
	if c == null or c.index != Game.player:
		return
	_body.add_child(UiTheme.section("Recruit"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	var types: Array[StringName] = []
	types.append_array(MilitarySystem.LAND_TYPES)
	if mil.is_port(p.id):
		types.append_array(MilitarySystem.NAVAL_TYPES)
	var eco := Game.economy()
	for t in types:
		var d := mil.unit_def(t)
		var why := mil.recruit_block_reason(Game.player, p.id, t)
		var b := UiTheme.button("%s  %s %d" % [d["name"], eco.symbol, roundi(mil.unit_cost(Game.player, t))], func() -> void:
			mil.recruit(Game.player, p.id, t)
			show_province(p.id),
			"%s\nCost %d, upkeep %.2f a month, %d days to %s.%s" % [d["name"], roundi(mil.unit_cost(Game.player, t)), float(d["upkeep"]),
				int(d["build_days"]), "build" if mil.is_naval_type(t) else "train",
				("\n" + why) if why != "" else ""])
		b.icon = Icons.tex(UNIT_ICONS.get(t, "dot"), 18, UiTheme.ACCENT if why == "" else UiTheme.TEXT_DIM)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = why != ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		grid.add_child(b)
	_body.add_child(grid)
	var q := []
	for item in mil.queue_of(Game.player):
		if item["province"] == p.id:
			q.append("%s: %d days" % [mil.unit_name(StringName(item["type"])), int(item["days_left"])])
	if not q.is_empty():
		_body.add_child(UiTheme.dim_label("In training: " + ", ".join(q)))


func _format_population(k: float) -> String:
	if k >= 1000.0:
		return "%.2f million" % (k / 1000.0)
	if k >= 1.0:
		return "%s" % UiTheme.format_number(int(round(k * 1000.0)))
	return "fewer than 1,000"
