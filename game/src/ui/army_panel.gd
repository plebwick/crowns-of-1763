class_name ArmyPanel
extends PanelContainer
## The selected army or fleet: what it is doing, its strength, morale and
## units, and the orders a player can give. Right-click the map to move.

var _title: Label
var _owner: Label
var _status: Label
var _body: VBoxContainer
var _buttons: HFlowContainer
var _ids: Array[int] = []


func _ready() -> void:
	custom_minimum_size = Vector2(360, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var head := HBoxContainer.new()
	_title = UiTheme.title_label("", 21)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	head.add_child(UiTheme.button("✕", func() -> void: Game.select_armies([]), "Deselect (Esc)"))
	box.add_child(head)
	_owner = UiTheme.dim_label("", 14)
	box.add_child(_owner)
	_status = UiTheme.label("", 15)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(330, 0)
	box.add_child(_status)
	box.add_child(HSeparator.new())
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 4)
	box.add_child(_body)
	box.add_child(HSeparator.new())
	_buttons = HFlowContainer.new()
	_buttons.add_theme_constant_override("h_separation", 6)
	_buttons.add_theme_constant_override("v_separation", 4)
	box.add_child(_buttons)
	box.add_child(UiTheme.dim_label("Right-click a province to move. Shift-click to select more.", 12))

	Events.armies_selected.connect(func(ids: Array) -> void:
		_ids.assign(ids)
		refresh())
	Events.armies_changed.connect(refresh)
	Events.day_passed.connect(func(_d: GameDate) -> void: if visible: refresh())
	hide()


func _armies() -> Array[Army]:
	var mil := Game.military()
	var out: Array[Army] = []
	if mil == null:
		return out
	for id in _ids:
		var a := mil.get_army(id)
		if a:
			out.append(a)
	return out


func refresh() -> void:
	var list := _armies()
	if list.is_empty():
		hide()
		return
	var mil := Game.military()
	var w := Game.world
	var a: Army = list[0]
	var c := w.countries[a.owner]
	_title.text = a.name if list.size() == 1 else "%d stacks selected" % list.size()
	_owner.text = "%s %s" % [c.adjective, "fleet" if a.naval else "army"]
	_status.text = _status_text(a, mil)
	UiTheme.clear(_body)
	var units := 0
	var str_sum := 0.0
	var mor := 0.0
	var counts := {}
	for s in list:
		units += s.units.size()
		str_sum += s.strength()
		mor += s.morale_fraction() * s.units.size()
		for u in s.units:
			counts[u.type] = counts.get(u.type, 0) + 1
	mor /= maxf(1.0, units)
	if a.naval:
		_line("Ships", str(units))
		_bar_line("Hull", str_sum / maxf(1.0, units), Color("#8fb3d9"))
	else:
		_line("Men", UiTheme.format_number(int(str_sum)))
		_bar_line("Strength", str_sum / maxf(1.0, units * 1000.0), Color("#c9a45a"))
	_bar_line("Morale", mor, Color("#5fbf5a"), "%.2f / %.2f" % [mor * a.max_morale, a.max_morale])
	var types := MilitarySystem.NAVAL_TYPES if a.naval else MilitarySystem.LAND_TYPES
	for t in types:
		if counts.get(t, 0) > 0:
			_line("   " + mil.unit_name(t), str(counts[t]))
	if a.naval:
		var cap := 0
		for s in list:
			for u in s.units:
				cap += int(mil.unit_def(u.type).get("capacity", 0))
		_line("Transport capacity", "%d regiments" % cap)
	var upkeep := 0.0
	for s in list:
		for u in s.units:
			upkeep += float(mil.unit_def(u.type)["upkeep"])
	_line("Upkeep", "%.2f a month" % upkeep)
	var ls := Game.leaders()
	var lead := ls.of_army(a) if ls and list.size() == 1 else null
	if list.size() == 1:
		var who := "%s (%s)" % [lead.title(), lead.pips_text()] if lead else "No commander"
		_line("Commander", who)
		if not a.naval and world_is_land(a.location):
			var att := mil.attrition_for(a)
			_line("Supply", "%d / %d regiments%s" % [mil.regiments_at(a.location, a.owner),
				roundi(mil.supply_limit(a.location, a.owner)), ("  ·  attrition %.0f%%" % (att * 100.0)) if att > 0.0 else ""])
	if a.battle_id != 0:
		_battle_info(a, mil)

	UiTheme.clear(_buttons)
	var mine := a.owner == Game.player
	if mine:
		var single := list.size() == 1
		var split := UiTheme.button("Split", func() -> void:
			var b := mil.split(a)
			if b:
				Game.select_armies([b.id]), "Split into two stacks")
		split.disabled = not single or a.units.size() < 2 or not mil.can_order(a)
		_buttons.add_child(split)
		_buttons.add_child(UiTheme.button("Merge", func() -> void:
			mil.merge_here(a)
			Game.select_armies([a.id]), "Merge every stack of yours here into this one"))
		_buttons.add_child(UiTheme.button("Stop", func() -> void:
			for s in list:
				if mil.can_order(s):
					s.path = PackedInt32Array()
			Events.armies_changed.emit(), "Cancel movement"))
		if single and ls:
			if lead == null:
				var lb := UiTheme.button("Assign leader", func() -> void:
					ls.ensure_leader(a)
					refresh(), "Put a free %s in command, recruiting one for %d military power if none is free." % [
						"admiral" if a.naval else "general", roundi(ls.recruit_cost(a.owner))])
				lb.disabled = ls.unassigned(a.owner, a.naval).is_empty() and not ls.can_recruit(a.owner, a.naval)
				_buttons.add_child(lb)
			else:
				_buttons.add_child(UiTheme.button("Relieve", func() -> void:
					ls.unassign(a)
					refresh(), "Remove the commander (they stay in service)"))
		var dis := UiTheme.button("Disband", func() -> void:
			for s in list:
				mil.disband(s)
			Game.select_armies([]), "Disband. Half the men return to the manpower pool.")
		dis.add_theme_color_override("font_color", Color("#e57a5a"))
		_buttons.add_child(dis)
	show()


func world_is_land(pid: int) -> bool:
	return Game.world.is_land(pid)


func _status_text(a: Army, mil: MilitarySystem) -> String:
	var w := Game.world
	var here := w.provinces[a.location].name
	if a.battle_id != 0:
		return "Fighting at %s." % here
	if a.retreating:
		return "Retreating to %s." % w.provinces[a.destination()].name
	if a.is_moving():
		var days := a.move_left
		var prev := a.path[0]
		for i in range(1, a.path.size()):
			days += mil.travel_days(a, prev, a.path[i])
			prev = a.path[i]
		return "Marching from %s to %s, about %d days." % [here, w.provinces[a.destination()].name, ceili(days)] \
			if not a.naval else "Sailing to %s, about %d days." % [w.provinces[a.destination()].name, ceili(days)]
	if mil.besieger(a.location) == a:
		var need := mil.siege_days_needed(a.location)
		var verb := "Besieging" if mil.fort_level(a.location) > 0 else "Occupying"
		return "%s %s: %d%% done (fort level %d)." % [verb, here, roundi(a.siege_progress / need * 100.0), mil.fort_level(a.location)]
	if not a.naval and w.is_sea(a.location):
		return "Embarked on ships in %s." % here
	return "Stationed in %s." % here


func _battle_info(a: Army, mil: MilitarySystem) -> void:
	for b in mil.battles:
		if b.id != a.battle_id:
			continue
		_body.add_child(HSeparator.new())
		_body.add_child(UiTheme.section("Battle of %s, day %d" % [Game.world.provinces[b.location].name, b.days]))
		for s in 2:
			var ci: int = b.countries[s]
			var mor := 0.0
			var n := 0
			for st: Army in b.sides[s]:
				for u in st.units:
					mor += u.morale
					n += 1
			var label := "%s: %s, morale %d%%, dice %d" % [Game.world.countries[ci].name,
				UiTheme.short_number(b.side_strength(s)) if not b.naval else "%.1f ships" % b.side_strength(s),
				roundi(mor / maxf(1, n) * 100.0), b.rolls[s]]
			_body.add_child(UiTheme.label(label, 14, Game.world.countries[ci].color.lightened(0.3)))
		if b.terrain_penalty > 0:
			_body.add_child(UiTheme.dim_label("Attacker suffers -%d from terrain." % b.terrain_penalty))


func _line(left: String, right: String) -> void:
	var r := HBoxContainer.new()
	var l := UiTheme.label(left)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	r.add_child(UiTheme.label(right))
	_body.add_child(r)


func _bar_line(left: String, v: float, color: Color, text := "") -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	var l := UiTheme.label(left)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	r.add_child(UiTheme.bar(v, color, 140))
	r.add_child(UiTheme.label(text if text != "" else "%d%%" % roundi(v * 100.0), 14))
	_body.add_child(r)
