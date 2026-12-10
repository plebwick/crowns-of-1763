class_name PeaceOfferPopup
extends PanelContainer
## Shows a peace offer the AI has sent to the player, with accept/refuse.

var _box: VBoxContainer
var _offer: Dictionary


func _ready() -> void:
	_box = UiTheme.window(self, "Peace offer", Vector2(460, 0))
	Events.war_changed.connect(_check)
	Events.message.connect(func(_c: int, _t: String, cat: StringName) -> void:
		if cat == &"peace_offer": _check())
	hide()


func _check() -> void:
	var dip := Game.diplomacy()
	if dip == null or dip.pending_offers.is_empty():
		hide()
		return
	_offer = dip.pending_offers[0]
	var w := dip.get_war(int(_offer["war"]))
	if w == null:
		dip.pending_offers.remove_at(0)
		hide()
		return
	var body: Node = _box.get_child(_box.get_child_count() - 1) if _box.get_child_count() > 1 else null
	if body and body.name == "Body":
		_box.remove_child(body)
		body.queue_free()
	var v := VBoxContainer.new()
	v.name = "Body"
	v.add_theme_constant_override("separation", 6)
	_box.add_child(v)
	var from: Country = Game.world.countries[w.leader(int(_offer["from_side"]))]
	var text: String
	if _offer.get("white", false):
		text = "%s proposes a white peace in the %s. Nobody gains anything." % [from.name, w.name]
	elif _offer.get("concede", false):
		text = "%s concedes the %s and offers you:" % [from.name, w.name]
	else:
		text = "%s demands peace in the %s. You would give up:" % [from.name, w.name]
	var l := UiTheme.label(text)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(420, 0)
	v.add_child(l)
	for pid: int in _offer["provinces"]:
		var p := Game.world.provinces[pid]
		v.add_child(UiTheme.dim_label("  %s (development %d)" % [p.name, p.development], 14))
	var my_side := 1 - int(_offer["from_side"])
	v.add_child(UiTheme.label("Your war score: %+d%%" % roundi(dip.war_score_for(w, my_side)), 15))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var offer := _offer
	row.add_child(UiTheme.button("Accept", func() -> void:
		dip.answer_offer(offer, true)
		_check()))
	row.add_child(UiTheme.button("Refuse", func() -> void:
		dip.answer_offer(offer, false)
		_check()))
	v.add_child(row)
	show()
	Clock.set_paused(true)
