class_name PeaceWindow
extends PanelContainer
## Peace negotiations for a war the player leads: pick occupied provinces to
## demand, offer a white peace, or concede. Shows whether the enemy accepts.

var _war_id := 0
var _box: VBoxContainer
var _picked := {}


func _ready() -> void:
	custom_minimum_size = Vector2(560, 480)
	var outer := UiTheme.window(self, "Peace negotiations", Vector2(560, 480))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_box)
	Events.open_peace_window.connect(open)
	Events.war_changed.connect(func() -> void: if visible: _rebuild())
	hide()


func open(war_id: int) -> void:
	_war_id = war_id
	_picked.clear()
	show()
	_rebuild()


func _rebuild() -> void:
	UiTheme.clear(_box)
	var dip := Game.diplomacy()
	var w := dip.get_war(_war_id)
	var me := Game.player
	if w == null or w.side_of(me) < 0:
		hide()
		return
	var side := w.side_of(me)
	var enemy := w.leader(1 - side)
	var score := dip.war_score_for(w, side)
	_box.add_child(UiTheme.title_label(w.name, 20))
	_box.add_child(UiTheme.label("With %s  ·  war score %+d%%" % [Game.world.countries[enemy].name, roundi(score)], 16, UiTheme.good_bad(score)))
	_box.add_child(UiTheme.dim_label("Started %s. War score grows with occupied land (capitals count double) and battles won (up to 40)." % GameDate.parse(w.start).to_display()))
	_box.add_child(HSeparator.new())
	var cands := dip.demandable(w, side)
	var cost := 0.0
	for pid: int in _picked:
		cost += dip.province_cost(w, pid)
	_box.add_child(UiTheme.section("Provinces you hold that you can demand"))
	if cands.is_empty():
		_box.add_child(UiTheme.dim_label("You hold none of their land. Occupy provinces to demand them."))
	for pid in cands:
		var p := Game.world.provinces[pid]
		var cb := CheckBox.new()
		cb.focus_mode = Control.FOCUS_NONE
		cb.text = "%s (%s, development %d)  costs %d%%" % [p.name, Game.world.countries[p.owner].name, p.development, ceili(dip.province_cost(w, pid))]
		cb.button_pressed = _picked.has(pid)
		cb.toggled.connect(func(on: bool) -> void:
			if on:
				_picked[pid] = true
			else:
				_picked.erase(pid)
			_rebuild())
		_box.add_child(cb)
	_box.add_child(HSeparator.new())
	var demands: Array = _picked.keys()
	var accept := dip.ai_accepts_peace(w, side, demands, false) or score >= 99.0
	_box.add_child(UiTheme.label("Demands cost %d%% of %d%% war score. %s" % [ceili(cost), maxi(0, roundi(score)),
		"They will accept." if accept and not demands.is_empty() else ("They will refuse." if not demands.is_empty() else "")], 15,
		UiTheme.good_bad(1.0 if accept else -1.0)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var send := UiTheme.button("Send demands", func() -> void:
		if not dip.propose_peace(w, side, demands):
			Game.world.message.emit(me, "%s refuses your terms." % Game.world.countries[enemy].name, &"peace")
		_picked.clear()
		_rebuild())
	send.disabled = demands.is_empty()
	row.add_child(send)
	var white_ok := dip.ai_accepts_peace(w, side, [], true)
	row.add_child(UiTheme.button("Offer white peace", func() -> void:
		if not dip.propose_peace(w, side, [], true):
			Game.world.message.emit(me, "%s refuses a white peace." % Game.world.countries[enemy].name, &"peace")
		_rebuild(), "Everyone keeps what they owned before the war. %s" % ("They will accept." if white_ok else "They will refuse.")))
	var theirs := dip.demandable(w, 1 - side)
	row.add_child(UiTheme.button("Concede defeat", func() -> void:
		dip.concede(w, side, theirs)
		_rebuild(), "Give them every province of yours they hold (%d) and end the war." % theirs.size()))
	_box.add_child(row)
