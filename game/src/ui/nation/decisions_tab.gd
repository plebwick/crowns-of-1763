class_name DecisionsTab
extends NationTab
## Decisions the nation can enact, plus the record of recent events.


func build(page: VBoxContainer, c: Country) -> void:
	var ev := Game.events()
	var ci := c.index
	page.add_child(UiTheme.section("Decisions"))
	var list := ev.visible_decisions(ci)
	if list.is_empty():
		page.add_child(UiTheme.dim_label("No decisions are open to this nation right now."))
	for d in list:
		var box := card(page)
		var head := HBoxContainer.new()
		var title := UiTheme.label(d.get("name", d["id"]), 15, UiTheme.ACCENT)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		if mine():
			var dd := d
			var b := UiTheme.button("Enact", func() -> void:
				ev.take(dd, ci)
				Events.treasury_changed.emit(ci)
				refresh())
			b.disabled = not ev.can_take(d, ci)
			if b.disabled:
				b.tooltip_text = "Requirements not met:\n" + ev.engine.describe_condition(d.get("allow", {}))
			head.add_child(b)
		box.add_child(head)
		text(box, d.get("text", ""), 13)
		box.add_child(UiTheme.label(ev.engine.describe(d.get("effects"), ci), 13))
		var req := ev.engine.describe_condition(d.get("allow", {}))
		if req != "":
			box.add_child(UiTheme.dim_label("Requires: " + req.replace("\n", ", "), 12))
	if mine():
		page.add_child(HSeparator.new())
		page.add_child(UiTheme.section("Recent events"))
		if ev.history.is_empty():
			page.add_child(UiTheme.dim_label("None yet."))
		for h: Dictionary in ev.history:
			row(page, "%s  %s" % [GameDate.parse(h["date"]).to_display(), h["title"]], h["option"])
	page.add_child(HSeparator.new())
	page.add_child(UiTheme.section("Missions"))
	placeholder(page, "Mission trees will give each nation goals that fit 1763 without forcing history: settling the Ohio country, reforming the Spanish empire, or keeping the American colonies loyal.")
