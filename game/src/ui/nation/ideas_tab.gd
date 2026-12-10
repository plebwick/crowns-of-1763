class_name IdeasTab
extends NationTab
## National ideas and idea groups: pick groups into free slots, buy ideas.


func build(page: VBoxContainer, c: Country) -> void:
	var ideas := Game.ideas()
	var realm := Game.realm()
	var mods := Game.mods()
	var ci := c.index
	var ns := ideas.national_set(ci)
	var cols := columns(page)
	cols[0].add_child(UiTheme.section(ns.get("name", "National ideas")))
	cols[0].add_child(UiTheme.label("Traditions: " + mods.describe(ns.get("traditions", {})), 14))
	var un := ideas.national_unlocked(ci)
	var list: Array = ns.get("ideas", [])
	for i in list.size():
		var got := i < un
		var l := UiTheme.label("%s %s: %s" % ["✓" if got else "·", list[i]["name"], mods.describe(list[i]["modifiers"])], 13,
			UiTheme.TEXT if got else UiTheme.TEXT_DIM)
		cols[0].add_child(l)
	cols[0].add_child(UiTheme.label("Ambition: " + mods.describe(ns.get("ambition", {})), 13,
		UiTheme.TEXT if un >= 7 else UiTheme.TEXT_DIM))
	cols[0].add_child(UiTheme.dim_label("One national idea unlocks for every %d group ideas taken (%d taken)." % [
		int(ideas.cfg["national"]["ideas_per_unlock"]), ideas.total_ideas(ci)], 12))

	cols[1].add_child(UiTheme.section("Idea slots"))
	row(cols[1], "Slots", "%d of %d used" % [ideas.picked[ci].size(), ideas.slots(ci)],
		"Administrative technology opens slots at levels %s." % ", ".join(ideas.cfg["slot_tech"].map(func(x: Variant) -> String: return str(int(x)))))
	var nxt := ideas.next_slot_tech(ci)
	if nxt:
		row(cols[1], "Next slot", "administrative technology %d" % nxt)
	row(cols[1], "Cost per idea", "%d power" % roundi(ideas.idea_cost(ci)), mods.country_tooltip(ci, &"idea_cost"))
	for k in 3:
		row(cols[1], RealmSystem.KIND_LABELS[k] + " power", str(int(realm.points(ci, k))))

	page.add_child(HSeparator.new())
	page.add_child(UiTheme.section("Chosen idea groups"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	page.add_child(grid)
	for e: Array in ideas.picked[ci]:
		_group_card(grid, ci, e[0], int(e[1]))
	if ideas.picked[ci].is_empty():
		page.add_child(UiTheme.dim_label("No idea groups chosen yet."))

	if mine() and ideas.picked[ci].size() < ideas.slots(ci):
		page.add_child(UiTheme.section("Choose a new idea group"))
		var pick := GridContainer.new()
		pick.columns = 4
		pick.add_theme_constant_override("h_separation", 8)
		pick.add_theme_constant_override("v_separation", 6)
		page.add_child(pick)
		for gid in ideas.group_order:
			if ideas.has_group(ci, gid):
				continue
			var g: Dictionary = ideas.groups[gid]
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(200, 44)
			b.text = "%s\n(%s)" % [g["name"], RealmSystem.KIND_LABELS[ideas.group_kind(gid)].to_lower()]
			var tips := []
			for idea: Dictionary in g["ideas"]:
				tips.append("%s: %s" % [idea["name"], mods.describe(idea["modifiers"])])
			tips.append("Complete: " + mods.describe(g["bonus"]["modifiers"]))
			b.tooltip_text = "\n".join(tips)
			var gg := gid
			b.pressed.connect(func() -> void:
				ideas.pick_group(ci, gg)
				refresh())
			pick.add_child(b)


func _group_card(parent: Control, ci: int, gid: String, n: int) -> void:
	var ideas := Game.ideas()
	var mods := Game.mods()
	var g: Dictionary = ideas.groups[gid]
	var box := card(parent, Vector2(205, 0))
	box.add_child(UiTheme.label(g["name"], 15, UiTheme.ACCENT))
	box.add_child(UiTheme.dim_label("%s  ·  %d / 7" % [RealmSystem.KIND_LABELS[ideas.group_kind(gid)], n], 12))
	for i in 7:
		var idea: Dictionary = g["ideas"][i]
		var l := UiTheme.label(("✓ " if i < n else "· ") + idea["name"], 12, UiTheme.TEXT if i < n else UiTheme.TEXT_DIM)
		l.tooltip_text = mods.describe(idea["modifiers"])
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(l)
	var bonus := UiTheme.label("★ " + g["bonus"]["name"], 12, UiTheme.TEXT if n >= 7 else UiTheme.TEXT_DIM)
	bonus.tooltip_text = mods.describe(g["bonus"]["modifiers"])
	bonus.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(bonus)
	if mine() and n < 7:
		var nxt: Dictionary = g["ideas"][n]
		var b := UiTheme.button("Adopt (%d %s)" % [roundi(ideas.idea_cost(ci)), String(g["kind"]).to_upper()], func() -> void:
			ideas.take_idea(ci, gid)
			Events.treasury_changed.emit(ci)
			refresh(), "%s: %s" % [nxt["name"], mods.describe(nxt["modifiers"])])
		b.disabled = not ideas.can_take_idea(ci, gid)
		box.add_child(b)
	if mine() and n == 0:
		box.add_child(UiTheme.button("Remove", func() -> void:
			ideas.abandon_group(ci, gid)
			refresh()))
