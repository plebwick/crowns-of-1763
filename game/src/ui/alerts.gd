class_name AlertBar
extends HBoxContainer
## Round alert icons under the top bar that point out things needing the
## player's attention (an empty idea slot, an affordable technology, a
## deficit...). Each has a tooltip and opens the right screen when clicked.
##
## To add an alert, add a check to _collect(): it returns entries of
## {icon, color, tip, action: Callable}.

const SIZE := 34

var _last_key := ""


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Events.month_passed.connect(func(_d: GameDate) -> void: refresh())
	Events.treasury_changed.connect(func(ci: int) -> void: if ci == Game.player: refresh())
	Events.player_changed.connect(func(_ci: int) -> void: refresh())
	Events.war_changed.connect(refresh)
	Events.armies_changed.connect(refresh)
	Events.game_event.connect(func(_e: Dictionary) -> void: refresh())


func refresh() -> void:
	if Game.world == null or Game.player < 0 or Game.simulation == null:
		UiTheme.clear(self)
		_last_key = ""
		return
	var list := _collect(Game.player)
	var key := ""
	for a: Dictionary in list:
		key += a["icon"] + a["tip"]
	if key == _last_key:
		return
	_last_key = key
	UiTheme.clear(self)
	for a: Dictionary in list:
		add_child(_alert_button(a))


func _alert_button(a: Dictionary) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(SIZE, SIZE)
	b.icon = Icons.tex(a["icon"], 20, Color("#f2e6c8"))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = a["tip"]
	var col: Color = a["color"]
	for st in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = col.darkened(0.55 if st == "normal" else 0.35)
		s.border_color = col if st == "normal" else col.lightened(0.3)
		s.set_border_width_all(2)
		s.set_corner_radius_all(SIZE / 2)
		s.shadow_color = Color(0, 0, 0, 0.5)
		s.shadow_size = 4
		s.anti_aliasing = true
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(a["action"])
	return b


func _open(tab: String) -> Callable:
	return func() -> void: Events.open_country_window.emit(Game.player, tab)


func _collect(ci: int) -> Array:
	var out := []
	const WARN := Color("#d8664a")
	const GOOD := Color("#6fae4a")
	const INFO := Color("#c9a24f")
	var realm := Game.realm()
	var eco := Game.economy()
	var ideas := Game.ideas()
	var adv := Game.advisors()
	var dip := Game.diplomacy()
	var mil := Game.military()
	var ev := Game.events()
	if ev and not ev.pending.is_empty():
		out.append({"icon": "scroll", "color": INFO, "tip": "An event awaits your decision.",
			"action": func() -> void: get_tree().current_scene.event_popup.show_next()})
	if eco.monthly_balance(ci) < 0.0:
		out.append({"icon": "coin", "color": WARN, "tip": "Your monthly balance is negative (%+.1f).\nRaise taxes, cut maintenance or take a loan." % eco.monthly_balance(ci),
			"action": _open("economy")})
	if dip.is_at_war(ci):
		var names := []
		for w in dip.wars_of(ci):
			names.append(w.name)
		out.append({"icon": "swords", "color": WARN, "tip": "At war:\n" + "\n".join(names), "action": _open("diplomacy")})
		var lacking := 0
		for a in mil.armies_of(ci):
			if a.leader == 0 and a.units.size() >= 6:
				lacking += 1
		if lacking > 0:
			out.append({"icon": "star", "color": WARN, "tip": "%d of your armies have no general." % lacking, "action": _open("military")})
	if mil.regiment_count(ci, false) > mil.force_limit(ci):
		out.append({"icon": "person", "color": WARN, "tip": "Your army is over the force limit: upkeep is doubled for the excess.", "action": _open("military")})
	if realm.stability[ci] < 1 and realm.can_raise_stability(ci):
		out.append({"icon": "scales", "color": GOOD, "tip": "You can raise stability (%d administrative power)." % int(realm.stability_cost(ci)), "action": _open("government")})
	for k in 3:
		if realm.can_buy_tech(ci, k):
			out.append({"icon": "gear", "color": GOOD, "tip": "You can research %s technology %d." % [RealmSystem.KIND_LABELS[k].to_lower(), realm.tech_level(ci, k) + 1],
				"action": _open("technology")})
			break
	if ideas.picked[ci].size() < ideas.slots(ci):
		out.append({"icon": "bulb", "color": INFO, "tip": "You have a free idea slot. Choose an idea group.", "action": _open("ideas")})
	else:
		for e: Array in ideas.picked[ci]:
			if ideas.can_take_idea(ci, e[0]):
				out.append({"icon": "bulb", "color": GOOD, "tip": "You can adopt the next %s idea." % ideas.group_name(e[0]), "action": _open("ideas")})
				break
	for k in 3:
		if adv.advisor(ci, k).is_empty():
			out.append({"icon": "person", "color": INFO, "tip": "Your %s advisor's seat is empty." % RealmSystem.KIND_LABELS[k].to_lower(), "action": _open("court")})
			break
	for d in ev.visible_decisions(ci):
		if ev.can_take(d, ci):
			out.append({"icon": "seal_scroll", "color": GOOD, "tip": "A decision can be enacted: %s." % d.get("name", d["id"]), "action": _open("decisions")})
			break
	return out
