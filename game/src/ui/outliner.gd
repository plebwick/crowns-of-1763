class_name Outliner
extends PanelContainer
## Right-hand overview of the player's armies, fleets, wars, sieges and
## recruitment. Click an entry to select it and jump to it on the map.

var _box: VBoxContainer
var _dirty := true
var scroll: ScrollContainer


func _ready() -> void:
	custom_minimum_size = Vector2(270, 0)
	add_theme_stylebox_override("panel", UiTheme.frame(Color("#20252d"), Color("#15181d"), UiTheme.BORDER_DIM, 1, 5, 8.0, 0.06))
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(260, 60)
	add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 2)
	scroll.add_child(_box)
	Events.armies_changed.connect(func() -> void: _dirty = true)
	Events.war_changed.connect(func() -> void: _dirty = true)
	Events.armies_selected.connect(func(_ids: Array) -> void: _dirty = true)
	Events.player_changed.connect(func(_c: int) -> void: _dirty = true)
	Events.day_passed.connect(func(d: GameDate) -> void:
		if d.day % 5 == 0: _dirty = true)


func _process(_delta: float) -> void:
	if _dirty and is_visible_in_tree():
		_dirty = false
		_rebuild()


func _rebuild() -> void:
	UiTheme.clear(_box)
	_fill()
	scroll.custom_minimum_size.y = clampf(_box.get_combined_minimum_size().y + 4.0, 40.0, 430.0)


func _fill() -> void:
	var mil := Game.military()
	var dip := Game.diplomacy()
	var me := Game.player
	if mil == null or me < 0:
		return
	var w := Game.world
	var wars := dip.wars_of(me)
	if not wars.is_empty():
		_box.add_child(UiTheme.section("Wars"))
		for war in wars:
			var score := dip.war_score_for(war, war.side_of(me))
			var wid := war.id
			_entry("%s  %+d%%" % [war.name, roundi(score)], UiTheme.good_bad(score), "swords", func() -> void:
				if war.leader(war.side_of(me)) == me:
					Events.open_peace_window.emit(wid)
				else:
					Events.open_country_window.emit(me, "diplomacy"))
	for naval in [false, true]:
		var list := mil.armies_of(me, naval)
		_box.add_child(UiTheme.section("%s (%d)" % ["Fleets" if naval else "Armies", list.size()]))
		for a in list:
			var state := "anchor" if naval else "musket"
			if a.battle_id != 0:
				state = "swords"
			elif a.retreating:
				state = "broken_shield"
			elif a.is_moving():
				state = "chevron"
			elif mil.besieger(a.location) == a:
				state = "clock"
			var aid := a.id
			var sel := Game.selected_armies.has(a.id)
			_entry("%s  %s" % [a.name, a.strength_label()],
				UiTheme.ACCENT if sel else UiTheme.TEXT, state, func() -> void:
					Game.select_armies([aid])
					var army := mil.get_army(aid)
					if army:
						Events.focus_map_on.emit(w.provinces[army.location].center),
				"%s\n%s" % [w.provinces[a.location].name, "%.0f%% morale" % (a.morale_fraction() * 100.0)])
	var sieges := []
	for a in mil.armies:
		if (a.owner == me or (dip and dip.is_allied(me, a.owner))) and mil.besieger(a.location) == a:
			sieges.append(a)
	if not sieges.is_empty():
		_box.add_child(UiTheme.section("Sieges"))
		for a: Army in sieges:
			var pid := a.location
			_entry("%s  %d%%" % [w.provinces[pid].name, roundi(a.siege_progress / mil.siege_days_needed(pid) * 100.0)],
				UiTheme.TEXT, "castle", func() -> void: Events.focus_map_on.emit(w.provinces[pid].center))
	var q := mil.queue_of(me)
	if not q.is_empty():
		_box.add_child(UiTheme.section("Recruiting (%d)" % q.size()))
		for item in q.slice(0, 8):
			_entry("%s  %dd" % [mil.unit_name(StringName(item["type"])), int(item["days_left"])], UiTheme.TEXT_DIM, "tent",
				func() -> void: Events.focus_map_on.emit(w.provinces[item["province"]].center))


func _entry(text: String, color: Color, icon_name: String, cb: Callable, tip := "") -> void:
	var b := Button.new()
	b.icon = Icons.tex(icon_name, 14, Color(color, 0.85))
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = text
	b.tooltip_text = tip
	b.clip_text = true
	b.custom_minimum_size = Vector2(240, 0)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", color)
	b.pressed.connect(cb)
	_box.add_child(b)
