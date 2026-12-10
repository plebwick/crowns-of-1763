class_name TopBar
extends PanelContainer
## The strip across the top of the screen: the player's shield and name,
## resources with icons (each opens the matching nation tab), and the date
## with speed controls on the right.

const RESOURCES := [
	# key, icon, colour, tab
	["treasury", "coin", Color("#f0c75e"), "economy"],
	["manpower", "person", Color("#d9c7a0"), "military"],
	["sailors", "anchor", Color("#9cc3dd"), "military"],
	["stability", "scales", Color("#cfd8c0"), "government"],
	["prestige", "star", Color("#f3d57a"), "court"],
	["adm", "pillar", UiTheme.ADM_COLOR, "technology"],
	["dip", "letter", UiTheme.DIP_COLOR, "technology"],
	["mil", "sword", UiTheme.MIL_COLOR, "technology"],
	["exhaustion", "broken_shield", UiTheme.BAD, "government"],
]

signal treasury_pressed

var _flag: Button
var _country: Label
var _res := {}          # key -> Button
var _date: Label
var _pause: Button
var _speed_pips: Array[Panel] = []
var _date_panel: PanelContainer


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.frame(Color("#262c35"), Color("#14171c"), UiTheme.BORDER, 1, 0, 0.0, 0.08))
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 6)
	m.add_theme_constant_override("margin_right", 6)
	m.add_theme_constant_override("margin_top", 3)
	m.add_theme_constant_override("margin_bottom", 3)
	m.add_child(row)
	add_child(m)

	_flag = Button.new()
	_flag.flat = true
	_flag.focus_mode = Control.FOCUS_NONE
	_flag.custom_minimum_size = Vector2(40, 40)
	_flag.expand_icon = true
	_flag.tooltip_text = "Your nation (F1)"
	_flag.pressed.connect(func() -> void: _open("court"))
	row.add_child(_flag)
	_country = UiTheme.title_label("", 18)
	_country.custom_minimum_size = Vector2(150, 0)
	_country.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_country)
	row.add_child(_divider())

	for spec in RESOURCES:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.icon = Icons.tex(spec[1], 20, spec[2])
		b.add_theme_font_override("font", UiTheme.font("bold"))
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_constant_override("h_separation", 5)
		b.add_theme_stylebox_override("hover", UiTheme.frame(Color("#3a414c"), Color("#262b33"), UiTheme.BORDER_DIM, 1, 4, 4.0, 0.1))
		b.add_theme_stylebox_override("normal", _pad())
		b.add_theme_stylebox_override("pressed", _pad())
		var tab: String = spec[3]
		b.pressed.connect(func() -> void: _open(tab))
		row.add_child(b)
		_res[spec[0]] = b

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	_date_panel = PanelContainer.new()
	_date_panel.add_theme_stylebox_override("panel", UiTheme.frame(Color("#0f1216"), Color("#1b1f25"), UiTheme.BORDER_DIM, 1, 4, 4.0, 0.0))
	var dbox := HBoxContainer.new()
	dbox.add_theme_constant_override("separation", 6)
	_date_panel.add_child(dbox)
	dbox.add_child(UiTheme.icon_button("minus", Clock.slower, "Slower (-)", 26))
	_pause = UiTheme.icon_button("play", Clock.toggle_pause, "Pause / resume (Space)", 30)
	dbox.add_child(_pause)
	dbox.add_child(UiTheme.icon_button("plus", Clock.faster, "Faster (+)", 26))
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 2)
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	_date = Label.new()
	_date.add_theme_font_override("font", UiTheme.font("title"))
	_date.add_theme_font_size_override("font_size", 18)
	_date.custom_minimum_size = Vector2(150, 0)
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(_date)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 3)
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in Clock.MAX_SPEED:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(14, 4)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.add_child(p)
		_speed_pips.append(p)
	dv.add_child(pips)
	dbox.add_child(dv)
	row.add_child(_date_panel)

	Events.day_passed.connect(func(d: GameDate) -> void: _date.text = d.to_display())
	Events.speed_changed.connect(_on_speed)
	Events.player_changed.connect(func(_i: int) -> void: refresh())
	Events.month_passed.connect(func(_d: GameDate) -> void: refresh())
	Events.province_owner_changed.connect(func(_p: int, _o: int, _n: int) -> void: refresh())
	Events.treasury_changed.connect(func(ci: int) -> void: if ci == Game.player: refresh())
	Events.armies_changed.connect(refresh)
	Events.war_changed.connect(refresh)
	_on_speed(Clock.speed, Clock.paused)


func _pad() -> StyleBox:
	var s := StyleBoxEmpty.new()
	s.set_content_margin_all(4)
	return s


func _divider() -> Control:
	var v := VSeparator.new()
	v.custom_minimum_size = Vector2(10, 0)
	return v


func _open(tab: String) -> void:
	if Game.player >= 0:
		Events.open_country_window.emit(Game.player, tab)


func refresh() -> void:
	var w := Game.world
	if w == null or not is_visible_in_tree():
		return
	_date.text = w.date.to_display()
	var c := Game.player_country()
	for b: Button in _res.values():
		b.visible = c != null
	if c == null:
		_country.text = "Observer"
		_flag.icon = UiTheme.flag_texture(Color(0.4, 0.4, 0.4), 40)
		return
	var ci := c.index
	_flag.icon = UiTheme.flag_texture(c.color, 40)
	_country.text = c.name
	var eco := Game.economy()
	var mil := Game.military()
	var realm := Game.realm()
	var mods := Game.mods()
	var bal := eco.monthly_balance(ci)
	_put("treasury", "%s  %+.1f" % [UiTheme.format_number(int(eco.treasury[ci])), bal],
		_ledger_tooltip(eco, ci), UiTheme.good_bad(bal))
	_put("manpower", UiTheme.short_number(mil.manpower[ci]),
		"Manpower: %s of %s men\nUsed to recruit and reinforce regiments.\nArmy: %d of %d regiments (force limit)\n\n%s" % [
			UiTheme.format_number(int(mil.manpower[ci])), UiTheme.format_number(int(mil.max_manpower(ci))),
			mil.regiment_count(ci, false), mil.force_limit(ci), mods.country_tooltip(ci, &"manpower")])
	_put("sailors", UiTheme.short_number(mil.sailors[ci]),
		"Sailors: %s of %s\nNeeded to build and repair ships.\nNavy: %d of %d ships (naval force limit)" % [
			UiTheme.format_number(int(mil.sailors[ci])), UiTheme.format_number(int(mil.max_sailors(ci))),
			mil.regiment_count(ci, true), mil.naval_force_limit(ci)])
	var st := realm.stability[ci]
	_put("stability", "%+d" % st,
		"Stability %+d (from -3 to +3)\nChanges tax income by 5%% a level. Raise it with administrative power in the Government tab." % st,
		UiTheme.good_bad(st))
	_put("prestige", "%d" % roundi(realm.prestige[ci]),
		"Prestige %d (from -100 to 100)\nComes from victories and fades over time. Adds to income and morale." % roundi(realm.prestige[ci]),
		UiTheme.good_bad(realm.prestige[ci]))
	for k in 3:
		var key: String = RealmSystem.KINDS[k]
		_put(key, "%d" % int(realm.points(ci, k)),
			"%s power: %d (+%d a month)\nSpent on %s.\n\n%s" % [RealmSystem.KIND_LABELS[k], int(realm.points(ci, k)),
				int(realm.monthly_points(ci, k)),
				["technology, ideas and stability", "technology, ideas, relations and peace", "technology, ideas and generals"][k],
				mods.country_tooltip(ci, StringName(key + "_monthly"))],
			UiTheme.TEXT)
	var we := realm.war_exhaustion[ci]
	_put("exhaustion", "%.1f" % we,
		"War exhaustion %.1f\nLowers tax income and slows manpower recovery. Fades in peacetime." % we, UiTheme.BAD)
	_res["exhaustion"].visible = we >= 0.1


func _put(key: String, text: String, tip: String, color := UiTheme.TEXT) -> void:
	var b: Button = _res[key]
	b.text = text
	b.tooltip_text = tip
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", color.lightened(0.2))


func _on_speed(speed: int, paused: bool) -> void:
	_pause.icon = Icons.tex("play" if paused else "pause", 18, UiTheme.TEXT)
	for i in _speed_pips.size():
		var on := i < speed
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(2)
		sb.bg_color = (UiTheme.ACCENT if not paused else UiTheme.TEXT_DIM) if on else Color(1, 1, 1, 0.1)
		_speed_pips[i].add_theme_stylebox_override("panel", sb)
	_date.add_theme_color_override("font_color", UiTheme.BAD if paused else UiTheme.TEXT)
	_date.tooltip_text = "Paused" if paused else "Speed %d" % speed


func _ledger_tooltip(eco: EconomySystem, ci: int) -> String:
	var l: Dictionary = eco.ledgers[ci]
	var lines := ["Treasury %s %s" % [eco.symbol, UiTheme.format_number(int(eco.treasury[ci]))], "",
		"Monthly income %.2f" % EconomySystem.income_of(l)]
	for k in EconomySystem.INCOME_LINES:
		lines.append("   %s  %.2f" % [EconomySystem.LINE_LABELS[k], l.get(k, 0.0)])
	lines.append("Monthly expenses %.2f" % EconomySystem.expenses_of(l))
	for k in EconomySystem.EXPENSE_LINES:
		if l.get(k, 0.0) > 0.0:
			lines.append("   %s  %.2f" % [EconomySystem.LINE_LABELS[k], l.get(k, 0.0)])
	lines.append("Debt %s %d" % [eco.symbol, int(eco.debt[ci])])
	lines.append("Click for the full ledger.")
	return "\n".join(lines)
