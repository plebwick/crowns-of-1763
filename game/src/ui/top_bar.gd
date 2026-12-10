class_name TopBar
extends PanelContainer
## Player nation, its key resources and the clock. Every resource opens the
## matching tab of the country window when clicked.

signal treasury_pressed

var _swatch: Button
var _country: Label
var _res := {}          # key -> Button
var _date: Label
var _pause: Button
var _speed_pips: Array[ColorRect] = []


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.BG, UiTheme.BORDER, 0, 6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)

	_swatch = Button.new()
	_swatch.custom_minimum_size = Vector2(34, 30)
	_swatch.focus_mode = Control.FOCUS_NONE
	_swatch.tooltip_text = "Your nation (open the court)"
	_swatch.pressed.connect(func() -> void: _open("court"))
	row.add_child(_swatch)
	_country = UiTheme.title_label("", 19)
	_country.custom_minimum_size = Vector2(150, 0)
	row.add_child(_country)
	row.add_child(VSeparator.new())

	for spec in [["treasury", "economy"], ["manpower", "military"], ["sailors", "military"],
			["stability", "government"], ["prestige", "court"], ["adm", "technology"],
			["dip", "technology"], ["mil", "technology"], ["exhaustion", "government"]]:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		var tab: String = spec[1]
		b.pressed.connect(func() -> void: _open(tab))
		row.add_child(b)
		_res[spec[0]] = b

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	_date = Label.new()
	_date.add_theme_font_size_override("font_size", 18)
	_date.custom_minimum_size = Vector2(170, 0)
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_date)
	row.add_child(_small_button("−", "Slower (-)", Clock.slower))
	_pause = _small_button("▶", "Pause / resume (Space)", Clock.toggle_pause)
	_pause.custom_minimum_size = Vector2(44, 0)
	row.add_child(_pause)
	row.add_child(_small_button("+", "Faster (+)", Clock.faster))
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 3)
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in Clock.MAX_SPEED:
		var p := ColorRect.new()
		p.custom_minimum_size = Vector2(7, 16)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pips.add_child(p)
		_speed_pips.append(p)
	row.add_child(pips)

	Events.day_passed.connect(func(d: GameDate) -> void: _date.text = d.to_display())
	Events.speed_changed.connect(_on_speed)
	Events.player_changed.connect(func(_i: int) -> void: refresh())
	Events.month_passed.connect(func(_d: GameDate) -> void: refresh())
	Events.province_owner_changed.connect(func(_p: int, _o: int, _n: int) -> void: refresh())
	Events.treasury_changed.connect(func(ci: int) -> void: if ci == Game.player: refresh())
	Events.armies_changed.connect(refresh)
	Events.war_changed.connect(refresh)
	_on_speed(Clock.speed, Clock.paused)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE)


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
		_swatch.modulate = Color(0.4, 0.4, 0.4)
		return
	var ci := c.index
	var sb := StyleBoxFlat.new()
	sb.bg_color = c.color
	sb.border_color = UiTheme.BORDER
	sb.set_border_width_all(2)
	for st in ["normal", "hover", "pressed"]:
		_swatch.add_theme_stylebox_override(st, sb)
	_country.text = c.name
	var eco := Game.economy()
	var mil := Game.military()
	var realm := Game.realm()
	var bal := eco.monthly_balance(ci)
	_put("treasury", "%s %s (%+.1f)" % [eco.symbol, UiTheme.format_number(int(eco.treasury[ci])), bal],
		_ledger_tooltip(eco, ci), UiTheme.good_bad(bal))
	_put("manpower", "⚔ %s" % UiTheme.short_number(mil.manpower[ci]),
		"Manpower: %s of %s men\nRecovers to full in about ten years. Used to recruit and reinforce regiments.\nArmy: %d of %d regiments (force limit)" % [
			UiTheme.format_number(int(mil.manpower[ci])), UiTheme.format_number(int(mil.max_manpower(ci))),
			mil.regiment_count(ci, false), mil.force_limit(ci)])
	_put("sailors", "⚓ %s" % UiTheme.short_number(mil.sailors[ci]),
		"Sailors: %s of %s\nNeeded to build and repair ships.\nNavy: %d of %d ships (naval force limit)" % [
			UiTheme.format_number(int(mil.sailors[ci])), UiTheme.format_number(int(mil.max_sailors(ci))),
			mil.regiment_count(ci, true), mil.naval_force_limit(ci)])
	var st := realm.stability[ci]
	_put("stability", "Stability %+d" % st,
		"Stability (-3 to +3) changes tax income by 5%% a level.\nRaise it with administrative power in the Government tab.",
		UiTheme.good_bad(st))
	_put("prestige", "Prestige %d" % roundi(realm.prestige[ci]),
		"Prestige (-100 to 100) comes from victories and fades over time. Each point adds 0.1% to income.",
		UiTheme.good_bad(realm.prestige[ci]))
	for k in 3:
		var key: String = RealmSystem.KINDS[k]
		_put(key, "%s %d" % [key.to_upper(), int(realm.points(ci, k))],
			"%s power: %d (+%d a month)\nSpent on %s." % [RealmSystem.KIND_LABELS[k], int(realm.points(ci, k)),
				int(realm.monthly_points(ci, k)),
				["technology and stability", "technology, relations and peace-making", "technology"][k]],
			[Color("#8fc3e8"), Color("#9fd18a"), Color("#e8a38a")][k])
	var we := realm.war_exhaustion[ci]
	_put("exhaustion", "Exhaustion %.1f" % we,
		"War exhaustion lowers tax income by 1.5% a point and slows manpower recovery.", Color("#e57a5a"))
	_res["exhaustion"].visible = we >= 0.1


func _put(key: String, text: String, tip: String, color := UiTheme.TEXT) -> void:
	var b: Button = _res[key]
	b.text = text
	b.tooltip_text = tip
	b.add_theme_color_override("font_color", color)


func _on_speed(speed: int, paused: bool) -> void:
	_pause.text = "▶" if paused else "❚❚"
	for i in _speed_pips.size():
		var on := i < speed
		_speed_pips[i].color = (UiTheme.ACCENT if not paused else UiTheme.TEXT_DIM) if on else Color(1, 1, 1, 0.12)
	_date.add_theme_color_override("font_color", Color("#e57a5a") if paused else UiTheme.TEXT)


func _small_button(text: String, tip: String, cb: Callable) -> Button:
	var b := UiTheme.button(text, cb, tip)
	b.custom_minimum_size = Vector2(34, 0)
	return b


func _ledger_tooltip(eco: EconomySystem, ci: int) -> String:
	var l: Dictionary = eco.ledgers[ci]
	var lines := ["Monthly income %.2f" % EconomySystem.income_of(l)]
	for k in EconomySystem.INCOME_LINES:
		lines.append("   %s  %.2f" % [EconomySystem.LINE_LABELS[k], l.get(k, 0.0)])
	lines.append("Monthly expenses %.2f" % EconomySystem.expenses_of(l))
	for k in EconomySystem.EXPENSE_LINES:
		lines.append("   %s  %.2f" % [EconomySystem.LINE_LABELS[k], l.get(k, 0.0)])
	lines.append("Debt %s %d" % [eco.symbol, int(eco.debt[ci])])
	lines.append("Click for the full ledger.")
	return "\n".join(lines)
