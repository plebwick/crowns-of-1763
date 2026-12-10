class_name CourtTab
extends NationTab
## Ruler, monarch power and the three advisor seats with candidates.


func build(page: VBoxContainer, c: Country) -> void:
	var realm := Game.realm()
	var adv := Game.advisors()
	var ci := c.index
	var r: Dictionary = realm.rulers[ci]
	var cols := columns(page)
	cols[0].add_child(UiTheme.section("Ruler"))
	cols[0].add_child(UiTheme.title_label(r["name"], 20))
	row(cols[0], "Age", str(realm.ruler_age(ci)))
	for k in 3:
		var key: String = RealmSystem.KINDS[k]
		row(cols[0], RealmSystem.KIND_LABELS[k] + " skill", "%d / 6" % int(r[key]),
			"Adds %d %s power a month." % [int(r[key]), key.to_upper()])
	cols[0].add_child(HSeparator.new())
	cols[0].add_child(UiTheme.section("Heir"))
	placeholder(cols[0], "Succession, heirs and consorts arrive in a later version. When a ruler dies, a new one takes the throne.")
	cols[1].add_child(UiTheme.section("Power"))
	var mods := Game.mods()
	for k in 3:
		var key := StringName(RealmSystem.KINDS[k] + "_monthly")
		var tip := "Base %d, ruler %d\n%s" % [int(realm.cfg["power"]["base_monthly"]), int(r[RealmSystem.KINDS[k]]),
			mods.country_tooltip(ci, key)]
		row(cols[1], RealmSystem.KIND_LABELS[k] + " power", "%d  (+%d / month)" % [
			int(realm.points(ci, k)), int(realm.monthly_points(ci, k))], tip)
	row(cols[1], "Prestige", "%d" % roundi(realm.prestige[ci]), "", UiTheme.good_bad(realm.prestige[ci]))

	page.add_child(HSeparator.new())
	page.add_child(UiTheme.section("Advisors"))
	var seats := columns(page, 3)
	for k in 3:
		var col := seats[k]
		col.add_child(UiTheme.label(RealmSystem.KIND_LABELS[k] + " advisor", 15, UiTheme.ACCENT))
		var a := adv.advisor(ci, k)
		var box := card(col, Vector2(0, 92))
		if a.is_empty():
			box.add_child(UiTheme.dim_label("Seat empty."))
		else:
			box.add_child(UiTheme.label("%s" % a["name"], 15))
			box.add_child(UiTheme.dim_label("%s, skill %d, age %d" % [adv.type_name(a["type"]), int(a["skill"]),
				Game.world.date.year - int(a["born"])]))
			text(box, adv.describe(a), 12)
			box.add_child(UiTheme.dim_label("Salary %.1f a month" % adv.salary(ci, a)))
			if mine():
				var kk := k
				box.add_child(UiTheme.button("Dismiss", func() -> void:
					adv.dismiss(ci, kk)
					refresh()))
		if not mine():
			continue
		col.add_child(UiTheme.dim_label("Candidates"))
		for cand: Dictionary in adv.candidates(ci, k):
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.text = "%s (%s %d)\nHire %d, then %.1f a month" % [cand["name"], adv.type_name(cand["type"]),
				int(cand["skill"]), roundi(adv.hire_cost(ci, cand)), adv.salary(ci, cand)]
			b.tooltip_text = adv.describe(cand) + ("\nReplaces the current advisor." if not a.is_empty() else "")
			b.disabled = not adv.can_hire(ci, cand)
			var cc := cand
			b.pressed.connect(func() -> void:
				adv.hire(ci, cc)
				refresh())
			col.add_child(b)
		col.add_child(UiTheme.dim_label("New candidates every year.", 12))
