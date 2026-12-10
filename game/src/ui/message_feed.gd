class_name MessageFeed
extends PanelContainer
## Recent news: battles, sieges, wars, peace treaties and court events.
## Shows the player's own news and major world events, newest first.

const MAX_LINES := 5

var _box: VBoxContainer
var _log: Array[Dictionary] = []


func _ready() -> void:
	custom_minimum_size = Vector2(470, 0)
	add_theme_stylebox_override("panel", UiTheme.frame(Color("#20252dd8"), Color("#15181dd8"), Color(UiTheme.BORDER_DIM, 0.8), 1, 5, 8.0, 0.05))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 1)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	Events.message.connect(_on_message)
	Events.world_loaded.connect(func() -> void:
		_log.clear()
		_rebuild())
	_rebuild()


static func is_relevant(country: int, category: StringName) -> bool:
	var me := Game.player
	if country == me and me >= 0:
		return true
	if category in [&"war", &"peace"]:
		return true
	if category == &"peace_offer":
		return country == me
	var c := Game.world.get_country(country)
	if category == &"ruler" and c and c.major:
		return true
	if category == &"battle":
		return true
	var dip := Game.diplomacy()
	if dip and me >= 0 and country >= 0 and (dip.is_allied(me, country) or dip.at_war(me, country)):
		return category in [&"ruler", &"court"]
	return false


func _on_message(country: int, text: String, category: StringName) -> void:
	if not is_relevant(country, category):
		return
	_log.push_front({"date": Game.world.date.to_display(), "text": text, "category": category})
	if _log.size() > MAX_LINES:
		_log.resize(MAX_LINES)
	_rebuild()


func _rebuild() -> void:
	UiTheme.clear(_box)
	visible = not _log.is_empty() and Game.state == Game.State.PLAYING
	for i in _log.size():
		var m: Dictionary = _log[i]
		var color := UiTheme.TEXT
		var icon := "scroll"
		match m["category"]:
			&"war":
				color = Color("#f08a6a")
				icon = "swords"
			&"peace", &"peace_offer":
				color = Color("#9fd18a")
				icon = "dove"
			&"battle":
				color = Color("#f2d27a")
				icon = "sword"
			&"siege":
				color = Color("#f2d27a")
				icon = "castle"
			&"court", &"ruler":
				color = Color("#b9c8e8")
				icon = "crown"
			&"tech":
				color = Color("#b9c8e8")
				icon = "gear"
			&"order":
				icon = "exclaim"
			&"system":
				icon = "save"
		var fade := 1.0 - i * 0.12
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := TextureRect.new()
		ic.texture = Icons.tex(icon, 14, Color(color, fade))
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		ic.custom_minimum_size = Vector2(16, 18)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
		var l := UiTheme.label("%s  %s" % [m["date"], m["text"]], 12, Color(color, fade))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(430, 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l)
		_box.add_child(row)
