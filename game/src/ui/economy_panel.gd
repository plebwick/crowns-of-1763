class_name EconomyPanel
extends PanelContainer
## The player's ledger: monthly income and expenses, policies and loans.

var _treasury: Label
var _lines := {}          # line id -> value Label
var _income_total: Label
var _expense_total: Label
var _balance: Label
var _tax: OptionButton
var _army: HSlider
var _army_label: Label
var _navy: HSlider
var _navy_label: Label
var _debt: Label
var _take: Button
var _repay: Button
var _updating := false
## Inside the country window: no frame, no close button, always shown.
var embedded := false


func _ready() -> void:
	custom_minimum_size = Vector2(380, 0)
	if embedded:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)

	var head := HBoxContainer.new()
	var title := UiTheme.title_label("Treasury", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "✕"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(hide)
	head.add_child(close)
	close.visible = not embedded
	title.visible = not embedded
	box.add_child(head)
	_treasury = Label.new()
	_treasury.add_theme_font_size_override("font_size", 20)
	box.add_child(_treasury)
	box.add_child(HSeparator.new())

	box.add_child(UiTheme.dim_label("MONTHLY INCOME"))
	var grid := _grid(box)
	for k in EconomySystem.INCOME_LINES:
		_lines[k] = _row(grid, EconomySystem.LINE_LABELS[k])
	_income_total = _row(grid, "Total income", true)
	box.add_child(UiTheme.dim_label("MONTHLY EXPENSES"))
	grid = _grid(box)
	for k in EconomySystem.EXPENSE_LINES:
		_lines[k] = _row(grid, EconomySystem.LINE_LABELS[k])
	_expense_total = _row(grid, "Total expenses", true)
	box.add_child(HSeparator.new())
	grid = _grid(box)
	_balance = _row(grid, "Monthly balance", true)
	box.add_child(HSeparator.new())

	box.add_child(UiTheme.dim_label("POLICY"))
	var tax_row := HBoxContainer.new()
	var tl := Label.new()
	tl.text = "Tax level"
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tax_row.add_child(tl)
	_tax = OptionButton.new()
	for n in EconomySystem.TAX_LEVEL_NAMES:
		_tax.add_item(n)
	_tax.tooltip_text = "Higher taxes raise income now but slow the natural growth of development."
	_tax.item_selected.connect(func(i: int) -> void:
		if not _updating: Game.economy().set_tax_level(Game.player, i))
	tax_row.add_child(_tax)
	box.add_child(tax_row)
	var army := _slider_row(box, "Army maintenance", 0.25, 1.0,
		"Lower maintenance saves money but lowers army morale and slows reinforcement.")
	_army = army[0]
	_army_label = army[1]
	_army.value_changed.connect(func(v: float) -> void:
		if not _updating: Game.economy().set_army_maintenance(Game.player, v))
	var navy := _slider_row(box, "Navy maintenance", 0.0, 1.0,
		"Lower maintenance saves money but slows ship repairs.")
	_navy = navy[0]
	_navy_label = navy[1]
	_navy.value_changed.connect(func(v: float) -> void:
		if not _updating: Game.economy().set_navy_maintenance(Game.player, v))
	box.add_child(HSeparator.new())

	box.add_child(UiTheme.dim_label("LOANS"))
	_debt = Label.new()
	box.add_child(_debt)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 6)
	_take = Button.new()
	_take.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_take.pressed.connect(func() -> void: Game.economy().take_loan(Game.player))
	lrow.add_child(_take)
	_repay = Button.new()
	_repay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_repay.pressed.connect(func() -> void: Game.economy().repay_loan(Game.player))
	lrow.add_child(_repay)
	box.add_child(lrow)
	box.add_child(UiTheme.dim_label("If the treasury runs dry, loans are taken automatically.\nToo much debt leads to bankruptcy."))

	Events.treasury_changed.connect(func(ci: int) -> void: if ci == Game.player: refresh())
	Events.month_passed.connect(func(_d: GameDate) -> void: refresh())
	visibility_changed.connect(refresh)
	if not embedded:
		hide()


func refresh() -> void:
	if not is_visible_in_tree() or Game.player < 0:
		return
	var eco := Game.economy()
	var ci := Game.player
	var s := eco.symbol
	var l: Dictionary = eco.ledgers[ci]
	_treasury.text = "%s %s" % [s, UiTheme.format_number(int(eco.treasury[ci]))]
	for k in _lines:
		_lines[k].text = "%.2f" % l.get(k, 0.0)
	var inc := EconomySystem.income_of(l)
	var outgo := EconomySystem.expenses_of(l)
	_income_total.text = "%.2f" % inc
	_expense_total.text = "%.2f" % outgo
	_balance.text = "%+.2f" % (inc - outgo)
	_balance.add_theme_color_override("font_color", Color("#8fd16a") if inc >= outgo else Color("#e57a5a"))
	_updating = true
	_tax.select(eco.tax_level[ci])
	_army.value = eco.army_maintenance[ci]
	_navy.value = eco.navy_maintenance[ci]
	_updating = false
	_army_label.text = "%d%%" % roundi(eco.army_maintenance[ci] * 100)
	_navy_label.text = "%d%%" % roundi(eco.navy_maintenance[ci] * 100)
	_debt.text = "Debt: %s %s (%.2f interest a month)" % [s, UiTheme.format_number(int(eco.debt[ci])), l.get(&"interest", 0.0)]
	_take.text = "Borrow %s %d" % [s, int(eco.loan_size(ci))]
	_take.disabled = not eco.can_take_loan(ci)
	_repay.text = "Repay %s %d" % [s, int(minf(eco.debt[ci], eco.loan_size(ci)))]
	_repay.disabled = not eco.can_repay(ci)


func _grid(parent: Control) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	parent.add_child(g)
	return g


func _row(grid: GridContainer, label: String, bold := false) -> Label:
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := Label.new()
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.custom_minimum_size = Vector2(80, 0)
	if bold:
		l.add_theme_color_override("font_color", UiTheme.ACCENT)
		v.add_theme_color_override("font_color", UiTheme.ACCENT)
	grid.add_child(l)
	grid.add_child(v)
	return v


func _slider_row(parent: Control, label: String, lo: float, hi: float, tip: String) -> Array:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(150, 0)
	l.tooltip_text = tip
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.tooltip_text = tip
	row.add_child(s)
	var v := Label.new()
	v.custom_minimum_size = Vector2(48, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	parent.add_child(row)
	return [s, v]
