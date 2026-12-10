class_name CountryWindow
extends PanelContainer
## The nation screen: one window with a tab per area of government.
## Shows the player's nation, or any other nation read-only (with diplomatic
## actions on the Diplomacy tab). Tabs rebuild their content when shown and
## when the month turns, which keeps each tab simple.

const TABS := ["court", "government", "economy", "trade", "technology", "ideas", "military",
	"diplomacy", "religion", "subjects", "missions", "ledger"]
const TAB_LABELS := {
	"court": "Court", "government": "Government", "economy": "Economy", "trade": "Trade",
	"technology": "Technology", "ideas": "Ideas", "military": "Military", "diplomacy": "Diplomacy",
	"religion": "Religion", "subjects": "Subjects", "missions": "Missions", "ledger": "Ledger",
}

var country := -1
var _tabs: TabContainer
var _pages := {}          # tab id -> VBoxContainer
var _title: Label
var _swatch: ColorRect
var _economy_panel: EconomyPanel


func _ready() -> void:
	custom_minimum_size = Vector2(940, 620)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	_swatch = UiTheme.color_swatch(Color.GRAY, Vector2(28, 28))
	_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_swatch)
	_title = UiTheme.title_label("", 24)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	head.add_child(UiTheme.button("✕", hide, "Close (Esc)"))
	box.add_child(head)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_theme_font_size_override("font_size", 13)
	_tabs.tab_changed.connect(func(_i: int) -> void: refresh())
	box.add_child(_tabs)
	for id in TABS:
		var scroll := ScrollContainer.new()
		scroll.name = TAB_LABELS[id]
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var page := VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 6)
		scroll.add_child(page)
		_tabs.add_child(scroll)
		_pages[id] = page

	Events.open_country_window.connect(open)
	Events.month_passed.connect(func(_d: GameDate) -> void: refresh())
	Events.war_changed.connect(refresh)
	Events.armies_changed.connect(func() -> void:
		if _current() in ["military", "court"]: refresh())
	Events.treasury_changed.connect(func(ci: int) -> void:
		if ci == country and _current() != "economy": refresh())
	visibility_changed.connect(refresh)
	hide()


func open(ci: int, tab := "") -> void:
	country = ci
	if tab != "" and TABS.has(tab):
		_tabs.current_tab = TABS.find(tab)
	elif ci != Game.player:
		_tabs.current_tab = TABS.find("diplomacy")
	show()
	refresh()


func _current() -> String:
	return TABS[_tabs.current_tab] if _tabs else ""


func _mine() -> bool:
	return country == Game.player and country >= 0


func refresh() -> void:
	if not is_visible_in_tree() or country < 0 or Game.world == null:
		return
	var c := Game.world.countries[country]
	_title.text = c.name + ("" if _mine() else "  (foreign nation)")
	_swatch.color = c.color
	var id := _current()
	var page: VBoxContainer = _pages[id]
	if id == "economy" and _mine():
		if _economy_panel == null:
			UiTheme.clear(page)
			_economy_panel = EconomyPanel.new()
			_economy_panel.embedded = true
			page.add_child(_economy_panel)
			_economy_panel.show()
		_economy_panel.refresh()
		return
	if id == "economy":
		_economy_panel = null
	UiTheme.clear(page)
	call("_tab_" + id, page, c)


# --- helpers -------------------------------------------------------------------

func _row(parent: Control, left: String, right: String, tip := "", color := UiTheme.TEXT) -> HBoxContainer:
	var r := HBoxContainer.new()
	var l := UiTheme.label(left)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.tooltip_text = tip
	l.mouse_filter = Control.MOUSE_FILTER_PASS if tip != "" else Control.MOUSE_FILTER_IGNORE
	r.add_child(l)
	var v := UiTheme.label(right, 15, color)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(v)
	parent.add_child(r)
	return r


func _columns(parent: Control, n := 2) -> Array[VBoxContainer]:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	parent.add_child(h)
	var out: Array[VBoxContainer] = []
	for i in n:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 5)
		h.add_child(v)
		out.append(v)
	return out


func _placeholder(parent: Control, text: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.BG_LIGHT, Color(UiTheme.BORDER, 0.4), 4, 10))
	var l := UiTheme.label(text, 14, UiTheme.TEXT_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(380, 0)
	p.add_child(l)
	parent.add_child(p)


func _country_button(ci: int, suffix := "") -> Button:
	var c := Game.world.countries[ci]
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.text = c.name + suffix
	b.icon = UiTheme.swatch_texture(c.color)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func() -> void: open(ci, "diplomacy"))
	return b


func _rank(c: Country) -> String:
	var dev := c.total_development(Game.world)
	if dev >= 600:
		return "Empire" if c.government != "republic" else "Great republic"
	if dev >= 120:
		return "Kingdom" if c.government != "republic" else "Republic"
	return "Duchy" if c.government != "republic" else "City republic"


# --- tabs ------------------------------------------------------------------------

func _tab_court(page: VBoxContainer, c: Country) -> void:
	var realm := Game.realm()
	var ci := c.index
	var r: Dictionary = realm.rulers[ci]
	var cols := _columns(page)
	cols[0].add_child(UiTheme.section("Ruler"))
	cols[0].add_child(UiTheme.title_label(r["name"], 20))
	_row(cols[0], "Age", str(realm.ruler_age(ci)))
	for k in 3:
		var key: String = RealmSystem.KINDS[k]
		_row(cols[0], RealmSystem.KIND_LABELS[k] + " skill", "%d / 6" % int(r[key]),
			"Adds %d %s power a month." % [int(r[key]), key.to_upper()])
	cols[0].add_child(HSeparator.new())
	cols[0].add_child(UiTheme.section("Heir"))
	_placeholder(cols[0], "Succession, heirs and consorts arrive in a later version. When a ruler dies, a new one takes the throne.")
	cols[1].add_child(UiTheme.section("Power"))
	for k in 3:
		_row(cols[1], RealmSystem.KIND_LABELS[k] + " power", "%d  (+%d / month)" % [
			int(realm.points(ci, k)), int(realm.monthly_points(ci, k))])
	_row(cols[1], "Prestige", "%d" % roundi(realm.prestige[ci]), "", UiTheme.good_bad(realm.prestige[ci]))
	cols[1].add_child(HSeparator.new())
	cols[1].add_child(UiTheme.section("Advisors"))
	_placeholder(cols[1], "Advisors (a treasurer, a diplomat, a general) will add power and bonuses. Coming later.")


func _tab_government(page: VBoxContainer, c: Country) -> void:
	var realm := Game.realm()
	var ci := c.index
	var cols := _columns(page)
	cols[0].add_child(UiTheme.section("State"))
	_row(cols[0], "Government", c.government_label())
	_row(cols[0], "Rank", _rank(c), "Empire from 600 development, kingdom from 120.")
	_row(cols[0], "Capital", Game.world.get_province(c.capital).name if c.capital else "-")
	_row(cols[0], "Provinces", str(c.provinces.size()))
	_row(cols[0], "Development", str(c.total_development(Game.world)))
	_row(cols[0], "Primary culture", Game.world.cultures[c.culture].name)
	_row(cols[0], "State religion", Game.world.religions[c.religion].name)
	cols[1].add_child(UiTheme.section("Stability"))
	_row(cols[1], "Stability", "%+d" % realm.stability[ci], "Each level changes tax income by 5%.",
		UiTheme.good_bad(realm.stability[ci]))
	if _mine():
		var b := UiTheme.button("Raise stability (%d ADM)" % int(realm.stability_cost(ci)),
			func() -> void:
				realm.raise_stability(ci)
				Events.treasury_changed.emit(ci)
				refresh())
		b.disabled = not realm.can_raise_stability(ci)
		cols[1].add_child(b)
	_row(cols[1], "War exhaustion", "%.1f" % realm.war_exhaustion[ci],
		"Lowers income and manpower recovery. Fades slowly in peacetime.", Color("#e57a5a"))
	if _mine():
		var b2 := UiTheme.button("Reduce war exhaustion (75 DIP)", func() -> void:
			realm.reduce_war_exhaustion(ci)
			Events.treasury_changed.emit(ci)
			refresh())
		b2.disabled = not realm.can_reduce_war_exhaustion(ci)
		cols[1].add_child(b2)
	_row(cols[1], "Income modifier", "%+d%%" % roundi((realm.tax_modifier(ci) - 1.0) * 100.0),
		"From stability, prestige, war exhaustion and administrative technology.")
	page.add_child(HSeparator.new())
	page.add_child(UiTheme.section("Reforms and estates"))
	_placeholder(page, "Government reforms, estates (nobility, clergy, burghers) and their privileges will live here. The revolutionary era can change governments when these arrive.")


func _tab_economy(page: VBoxContainer, c: Country) -> void:
	# foreign view: summary only
	var eco := Game.economy()
	var ci := c.index
	_row(page, "Monthly income", "%.1f" % eco.monthly_income(ci))
	_row(page, "Monthly balance", "%+.1f" % eco.monthly_balance(ci), "", UiTheme.good_bad(eco.monthly_balance(ci)))
	_row(page, "Treasury (estimate)", "%s %s" % [eco.symbol, UiTheme.format_number(int(eco.treasury[ci]))])
	_row(page, "Debt", "%s %s" % [eco.symbol, UiTheme.format_number(int(eco.debt[ci]))])


func _tab_trade(page: VBoxContainer, c: Country) -> void:
	var eco := Game.economy()
	var ci := c.index
	_row(page, "Trade income", "%.2f a month" % eco.ledgers[ci].get(&"trade", 0.0))
	page.add_child(UiTheme.section("Leading ports"))
	var ports := []
	for pid in c.provinces:
		if eco.yield_trade[pid] > 0.0:
			ports.append(pid)
	ports.sort_custom(func(a: int, b: int) -> bool: return eco.yield_trade[a] > eco.yield_trade[b])
	for pid: int in ports.slice(0, 10):
		_row(page, Game.world.provinces[pid].name, "%.2f" % eco.yield_trade[pid])
	if ports.is_empty():
		page.add_child(UiTheme.dim_label("No coastal trade."))
	page.add_child(HSeparator.new())
	page.add_child(UiTheme.section("Trade network"))
	_placeholder(page, "Trade nodes, goods and merchants will replace the flat coastal trade income. Light ships protecting trade and colonial goods (sugar, tobacco, tea) will matter here.")


func _tab_technology(page: VBoxContainer, c: Country) -> void:
	var realm := Game.realm()
	var ci := c.index
	var eff: Dictionary = realm.cfg["technology"]["effects"]
	var cols := _columns(page, 3)
	for k in 3:
		var col := cols[k]
		var key: String = RealmSystem.KINDS[k]
		col.add_child(UiTheme.section(RealmSystem.KIND_LABELS[k]))
		var lvl := realm.tech_level(ci, k)
		col.add_child(UiTheme.title_label("Level %d" % lvl, 20))
		col.add_child(UiTheme.label(realm.tech_name(k, lvl), 15))
		var nxt := UiTheme.dim_label("Next: " + realm.tech_name(k, lvl + 1))
		col.add_child(nxt)
		col.add_child(UiTheme.dim_label(eff[key]))
		if _mine():
			var b := UiTheme.button("Research (%d %s)" % [int(realm.tech_cost(ci, k)), key.to_upper()], func() -> void:
				realm.buy_tech(ci, k)
				Events.treasury_changed.emit(ci)
				refresh())
			b.disabled = not realm.can_buy_tech(ci, k)
			col.add_child(b)
	page.add_child(HSeparator.new())
	page.add_child(UiTheme.section("Institutions"))
	_placeholder(page, "Ideas that spread across the world (the Enlightenment, manufactories, the revolution in industry) will change technology costs here.")


func _tab_ideas(page: VBoxContainer, _c: Country) -> void:
	page.add_child(UiTheme.section("National traditions"))
	_placeholder(page, "Each nation will have its own traditions and ambitions.")
	page.add_child(UiTheme.section("Idea groups"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for g in ["Administration", "Economy", "Commerce", "Exploration", "Diplomacy", "Influence",
			"Espionage", "Maritime", "Offense", "Defense", "Quantity", "Quality",
			"Religion", "Humanism", "Innovation", "Enlightenment"]:
		var b := Button.new()
		b.text = g + "\n(locked)"
		b.custom_minimum_size = Vector2(190, 54)
		b.disabled = true
		b.tooltip_text = "Idea groups arrive in a later version."
		grid.add_child(b)
	page.add_child(grid)


func _tab_military(page: VBoxContainer, c: Country) -> void:
	var mil := Game.military()
	var realm := Game.realm()
	var ci := c.index
	var cols := _columns(page)
	cols[0].add_child(UiTheme.section("Land forces"))
	_row(cols[0], "Regiments", "%d / %d" % [mil.regiment_count(ci, false), mil.force_limit(ci)],
		"Regiments over the force limit cost double upkeep.")
	_row(cols[0], "Manpower", "%s / %s" % [UiTheme.short_number(mil.manpower[ci]), UiTheme.short_number(mil.max_manpower(ci))])
	_row(cols[0], "Morale", "%.2f" % mil.max_morale_of(ci), "From military technology and army maintenance.")
	_row(cols[0], "Land combat", "%+d%%" % roundi((realm.land_combat_modifier(ci) - 1.0) * 100.0))
	cols[1].add_child(UiTheme.section("Naval forces"))
	_row(cols[1], "Ships", "%d / %d" % [mil.regiment_count(ci, true), mil.naval_force_limit(ci)])
	_row(cols[1], "Sailors", "%s / %s" % [UiTheme.short_number(mil.sailors[ci]), UiTheme.short_number(mil.max_sailors(ci))])
	_row(cols[1], "Naval combat", "%+d%%" % roundi((realm.naval_combat_modifier(ci) - 1.0) * 100.0))
	page.add_child(HSeparator.new())
	for naval in [false, true]:
		page.add_child(UiTheme.section("Fleets" if naval else "Armies"))
		var list := mil.armies_of(ci, naval)
		if list.is_empty():
			page.add_child(UiTheme.dim_label("None."))
		for a in list:
			var r := HBoxContainer.new()
			var b := Button.new()
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.text = "%s  ·  %s" % [a.name, Game.world.provinces[a.location].name]
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var aid := a.id
			b.pressed.connect(func() -> void:
				if _mine():
					Game.select_armies([aid])
				Events.focus_map_on.emit(Game.world.provinces[mil.get_army(aid).location].center))
			r.add_child(b)
			var comp := ""
			if naval:
				comp = "%d heavy, %d light, %d galleys, %d transports" % [a.count(&"heavy"), a.count(&"light"), a.count(&"galley"), a.count(&"transport")]
			else:
				comp = "%d inf, %d cav, %d art  ·  %s men" % [a.count(&"infantry"), a.count(&"cavalry"), a.count(&"artillery"), UiTheme.format_number(a.men())]
			r.add_child(UiTheme.dim_label(comp, 14))
			page.add_child(r)
	if _mine():
		var q := mil.queue_of(ci)
		if not q.is_empty():
			page.add_child(UiTheme.section("Being recruited"))
			for item in q:
				_row(page, "%s in %s" % [mil.unit_name(StringName(item["type"])), Game.world.provinces[item["province"]].name],
					"%d days" % int(item["days_left"]))
	page.add_child(HSeparator.new())
	page.add_child(UiTheme.section("Generals and admirals"))
	_placeholder(page, "Leaders with fire, shock and manoeuvre skills will command your stacks. Recruit units by selecting one of your provinces.")


func _tab_diplomacy(page: VBoxContainer, c: Country) -> void:
	var dip := Game.diplomacy()
	var ci := c.index
	var me := Game.player
	if not _mine() and me >= 0:
		_foreign_diplomacy(page, c)
		page.add_child(HSeparator.new())
	var cols := _columns(page)
	cols[0].add_child(UiTheme.section("Allies"))
	var al := dip.allies(ci)
	for a in al:
		cols[0].add_child(_country_button(a))
	if al.is_empty():
		cols[0].add_child(UiTheme.dim_label("None."))
	cols[0].add_child(UiTheme.section("Subjects"))
	var subs := dip.subjects(ci)
	for s in subs:
		cols[0].add_child(_country_button(s, "  (%s)" % dip.subject_type[s]))
	if dip.overlord[ci] >= 0:
		cols[0].add_child(UiTheme.dim_label("%s of %s" % [dip.subject_type[ci], Game.world.countries[dip.overlord[ci]].name]))
	elif subs.is_empty():
		cols[0].add_child(UiTheme.dim_label("None."))
	cols[1].add_child(UiTheme.section("Wars"))
	var ws := dip.wars_of(ci)
	if ws.is_empty():
		cols[1].add_child(UiTheme.dim_label("At peace."))
	for w in ws:
		var side := w.side_of(ci)
		var score := dip.war_score_for(w, side)
		var box := VBoxContainer.new()
		box.add_child(UiTheme.label(w.name, 16, UiTheme.ACCENT))
		var enemies := []
		for e in w.members(1 - side):
			enemies.append(Game.world.countries[e].name)
		var el := UiTheme.dim_label("Against " + ", ".join(enemies))
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		el.custom_minimum_size = Vector2(360, 0)
		box.add_child(el)
		_row(box, "War score", "%+d%%" % roundi(score), "From occupied land (capitals count double) and battles won.", UiTheme.good_bad(score))
		if _mine() and w.leader(side) == ci:
			var wid := w.id
			box.add_child(UiTheme.button("Negotiate peace", func() -> void: Events.open_peace_window.emit(wid)))
		cols[1].add_child(box)
	page.add_child(HSeparator.new())
	page.add_child(UiTheme.section("Relations" if _mine() else "Their neighbours"))
	var others := dip.neighbours(ci)
	for cc in Game.world.countries:
		if cc.major and cc.index != ci and cc.exists() and not others.has(cc.index):
			others.append(cc.index)
	others.sort_custom(func(a: int, b: int) -> bool: return dip.opinion(a, ci) > dip.opinion(b, ci))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	for o: int in others:
		grid.add_child(_country_button(o))
		var op := dip.opinion(o, ci)
		var l := UiTheme.label("Opinion of %s: %+d" % [c.name if not _mine() else "you", roundi(op)], 14, UiTheme.good_bad(op))
		l.tooltip_text = dip.opinion_breakdown(o, ci)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(l)
		var st := ""
		if dip.at_war(o, ci):
			st = "At war"
		elif dip.is_allied(o, ci):
			st = "Allied"
		elif dip.has_truce(o, ci):
			st = "Truce until %d" % dip.truce_end_year(o, ci)
		grid.add_child(UiTheme.dim_label(st, 14))
	page.add_child(grid)


func _foreign_diplomacy(page: VBoxContainer, c: Country) -> void:
	var dip := Game.diplomacy()
	var realm := Game.realm()
	var mil := Game.military()
	var me := Game.player
	var ci := c.index
	var cols := _columns(page)
	cols[0].add_child(UiTheme.section("Relations with you"))
	var op := dip.opinion(ci, me)
	var l := UiTheme.label("Their opinion of you: %+d" % roundi(op), 16, UiTheme.good_bad(op))
	l.tooltip_text = dip.opinion_breakdown(ci, me)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	cols[0].add_child(l)
	_row(cols[0], "Ruler", "%s (%d/%d/%d)" % [realm.rulers[ci]["name"], int(realm.rulers[ci]["adm"]), int(realm.rulers[ci]["dip"]), int(realm.rulers[ci]["mil"])])
	_row(cols[0], "Government", c.government_label())
	_row(cols[0], "Development", str(c.total_development(Game.world)))
	_row(cols[0], "Army", "%s men (%d regiments)" % [UiTheme.short_number(mil.land_power(ci) * 1000.0 / maxf(realm.land_combat_modifier(ci), 0.01)), mil.regiment_count(ci, false)])
	_row(cols[0], "Navy", "%d ships" % mil.regiment_count(ci, true))
	_row(cols[0], "Your army", "%s men" % UiTheme.short_number(mil.land_power(me) * 1000.0 / maxf(realm.land_combat_modifier(me), 0.01)))
	cols[1].add_child(UiTheme.section("Actions"))
	var improve := UiTheme.button("Improve relations (+%d, %d DIP)" % [int(DiplomacySystem.IMPROVE_RELATIONS_AMOUNT), int(DiplomacySystem.IMPROVE_RELATIONS_COST)],
		func() -> void:
			dip.improve_relations(me, ci)
			refresh())
	improve.disabled = not dip.can_improve_relations(me, ci)
	cols[1].add_child(improve)
	if dip.is_allied(me, ci):
		cols[1].add_child(UiTheme.button("Break alliance", func() -> void:
			dip.break_alliance(me, ci)
			refresh()))
	else:
		var why := dip.alliance_refusal(me, ci)
		var ally := UiTheme.button("Offer alliance", func() -> void:
			dip.offer_alliance(me, ci)
			refresh(), why if why != "" else "They are willing.")
		ally.disabled = why != ""
		cols[1].add_child(ally)
		if why != "":
			cols[1].add_child(UiTheme.dim_label(why))
	if dip.at_war(me, ci):
		var w := dip.war_between(me, ci)
		if w and w.leader(w.side_of(me)) == me and w.leader(w.side_of(ci)) == ci:
			var wid := w.id
			cols[1].add_child(UiTheme.button("Negotiate peace", func() -> void: Events.open_peace_window.emit(wid)))
		else:
			cols[1].add_child(UiTheme.dim_label("Peace is made between war leaders."))
	else:
		var block := dip.war_block_reason(me, ci)
		var allies_join := []
		for a in dip.allies(ci):
			allies_join.append(Game.world.countries[a].name)
		var tip := "Their allies may join: %s" % (", ".join(allies_join) if not allies_join.is_empty() else "none")
		if op > -50.0:
			tip += "\nDeclaring war on a nation that does not hate you costs 1 stability."
		var dw := UiTheme.button("Declare war", func() -> void:
			dip.declare_war(me, ci)
			refresh(), block if block != "" else tip)
		dw.disabled = block != ""
		dw.add_theme_color_override("font_color", Color("#e57a5a"))
		cols[1].add_child(dw)
		if block != "":
			cols[1].add_child(UiTheme.dim_label(block))
	cols[1].add_child(UiTheme.button("Show capital", func() -> void:
		if c.capital:
			Events.province_selected.emit(c.capital)
			Events.focus_map_on.emit(Game.world.provinces[c.capital].center)))


func _tab_religion(page: VBoxContainer, c: Country) -> void:
	var w := Game.world
	var by := {}
	var total := 0.0
	for pid in c.provinces:
		var p := w.provinces[pid]
		by[p.religion] = by.get(p.religion, 0.0) + p.development
		total += p.development
	_row(page, "State religion", w.religions[c.religion].name)
	var unity: float = by.get(c.religion, 0.0) / maxf(total, 1.0)
	_row(page, "Religious unity", "%d%%" % roundi(unity * 100.0), "Share of development following the state religion.")
	page.add_child(UiTheme.section("Faiths of the realm"))
	var keys := by.keys()
	keys.sort_custom(func(a: int, b: int) -> bool: return by[a] > by[b])
	for r: int in keys:
		var h := HBoxContainer.new()
		h.add_child(UiTheme.color_swatch(w.religions[r].color, Vector2(14, 14)))
		var l := UiTheme.label(w.religions[r].name)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(UiTheme.bar(by[r] / maxf(total, 1.0), w.religions[r].color, 200))
		h.add_child(UiTheme.label("  %d%%" % roundi(by[r] / maxf(total, 1.0) * 100.0)))
		page.add_child(h)
	page.add_child(HSeparator.new())
	_placeholder(page, "Tolerance, missionaries, conversion and the Papacy will be added here.")


func _tab_subjects(page: VBoxContainer, c: Country) -> void:
	var dip := Game.diplomacy()
	var subs := dip.subjects(c.index)
	if subs.is_empty():
		page.add_child(UiTheme.dim_label("No subjects."))
	for s in subs:
		var h := HBoxContainer.new()
		h.add_child(_country_button(s))
		h.add_child(UiTheme.dim_label("%s  ·  development %d  ·  opinion %+d" % [dip.subject_type[s],
			Game.world.countries[s].total_development(Game.world), roundi(dip.opinion(s, c.index))]))
		page.add_child(h)
	page.add_child(HSeparator.new())
	_placeholder(page, "Vassalisation, annexation, colonial nations and liberty desire will be added here. Subjects already follow their overlord into wars.")


func _tab_missions(page: VBoxContainer, _c: Country) -> void:
	_placeholder(page, "Missions and decisions will give each nation goals that fit 1763 without forcing history: settling the Ohio country, reforming the Spanish empire, partitioning Poland, or keeping the American colonies loyal.")


func _tab_ledger(page: VBoxContainer, _c: Country) -> void:
	var w := Game.world
	var eco := Game.economy()
	var mil := Game.military()
	var list := w.living_countries()
	list.sort_custom(func(a: Country, b: Country) -> bool: return a.total_development(w) > b.total_development(w))
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 18)
	for h in ["Nation", "Development", "Provinces", "Income", "Army", "Ships"]:
		grid.add_child(UiTheme.section(h))
	for c in list.slice(0, 30):
		grid.add_child(_country_button(c.index))
		grid.add_child(UiTheme.label(str(c.total_development(w))))
		grid.add_child(UiTheme.label(str(c.provinces.size())))
		grid.add_child(UiTheme.label("%.1f" % eco.monthly_income(c.index)))
		grid.add_child(UiTheme.label(UiTheme.short_number(mil.regiment_count(c.index, false) * 1000.0)))
		grid.add_child(UiTheme.label(str(mil.regiment_count(c.index, true))))
	page.add_child(grid)
