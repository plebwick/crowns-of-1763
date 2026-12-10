class_name TopBar
extends PanelContainer
## Player nation and treasury on the left, date and speed controls on the right.

signal treasury_pressed

var _swatch: ColorRect
var _country: Label
var _stats: Label
var _treasury: Button
var _date: Label
var _pause: Button
var _speed_pips: Array[ColorRect] = []


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.BG, UiTheme.BORDER, 0, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)

	_swatch = UiTheme.color_swatch(Color.GRAY, Vector2(26, 26))
	row.add_child(_swatch)
	_country = UiTheme.title_label("", 20)
	row.add_child(_country)
	_stats = UiTheme.dim_label("", 14)
	row.add_child(_stats)
	_treasury = Button.new()
	_treasury.flat = true
	_treasury.focus_mode = Control.FOCUS_NONE
	_treasury.add_theme_font_size_override("font_size", 17)
	_treasury.pressed.connect(func() -> void: treasury_pressed.emit())
	row.add_child(_treasury)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	_date = Label.new()
	_date.add_theme_font_size_override("font_size", 19)
	_date.custom_minimum_size = Vector2(200, 0)
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_date)

	var slower := _small_button("−", "Slower (-)", Clock.slower)
	row.add_child(slower)
	_pause = _small_button("▶", "Pause / resume (Space)", Clock.toggle_pause)
	_pause.custom_minimum_size = Vector2(44, 0)
	row.add_child(_pause)
	var faster := _small_button("+", "Faster (+)", Clock.faster)
	row.add_child(faster)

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
	_on_speed(Clock.speed, Clock.paused)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE)


func refresh() -> void:
	var w := Game.world
	if w == null:
		return
	_date.text = w.date.to_display()
	var c := Game.player_country()
	if c:
		_swatch.color = c.color
		_country.text = c.name
		_stats.text = "%d provinces · development %d" % [c.provinces.size(), c.total_development(w)]
		var eco := Game.economy()
		var bal := eco.monthly_balance(c.index)
		_treasury.text = "%s %s  (%+.1f)" % [eco.symbol, UiTheme.format_number(int(eco.treasury[c.index])), bal]
		_treasury.add_theme_color_override("font_color", Color("#8fd16a") if bal >= 0 else Color("#e57a5a"))
		_treasury.tooltip_text = _ledger_tooltip(eco, c.index)
		_treasury.show()
	else:
		_treasury.hide()
		_swatch.color = Color(0.4, 0.4, 0.4)
		_country.text = "Observer"
		_stats.text = ""


func _on_speed(speed: int, paused: bool) -> void:
	_pause.text = "▶" if paused else "❚❚"
	for i in _speed_pips.size():
		var on := i < speed
		_speed_pips[i].color = (UiTheme.ACCENT if not paused else UiTheme.TEXT_DIM) if on else Color(1, 1, 1, 0.12)
	_date.add_theme_color_override("font_color", Color("#e57a5a") if paused else UiTheme.TEXT)


func _small_button(text: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(34, 0)
	b.pressed.connect(cb)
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
