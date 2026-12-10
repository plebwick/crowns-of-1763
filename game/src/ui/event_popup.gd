class_name EventPopup
extends PanelContainer
## Shows the player's pending events one at a time: title, text and one
## button per option (effects in the tooltip and under the button). The game
## pauses while an event waits, like a letter from the court.

var _title: Label
var _text: Label
var _date: Label
var _options: VBoxContainer
var _entry: Dictionary
var _banner: PanelContainer
var _banner_icon: TextureRect

## Banner picture per kind of event, chosen from words in the event id.
const THEMES := [
	["debt", "coins", Color("#4a4424"), Color("#221f10")],
	["tax", "coins", Color("#4a4424"), Color("#221f10")],
	["war", "swords", Color("#5a2a24"), Color("#2a1512")],
	["army", "swords", Color("#5a2a24"), Color("#2a1512")],
	["revolt", "fire", Color("#5e3320"), Color("#2b160e")],
	["rebel", "fire", Color("#5e3320"), Color("#2b160e")],
	["trade", "ship", Color("#24435a"), Color("#10202c")],
	["navy", "anchor", Color("#24435a"), Color("#10202c")],
	["colon", "anchor", Color("#2c4a4a"), Color("#122424")],
	["church", "sun", Color("#5a4a24"), Color("#2a2210")],
	["relig", "sun", Color("#5a4a24"), Color("#2a2210")],
	["harvest", "drop", Color("#3a4a26"), Color("#1a2210")],
	["plague", "drop", Color("#3c3a2e"), Color("#1c1a14")],
	["science", "bulb", Color("#2e3a5a"), Color("#141a2a")],
	["enlight", "bulb", Color("#2e3a5a"), Color("#141a2a")],
	["heir", "crown", Color("#4a2a4a"), Color("#201220")],
	["ruler", "crown", Color("#4a2a4a"), Color("#201220")],
	["court", "crown", Color("#4a2a4a"), Color("#201220")],
]


func _ready() -> void:
	var box := UiTheme.window(self, "Event", Vector2(520, 0))
	_banner = PanelContainer.new()
	_banner.custom_minimum_size = Vector2(0, 110)
	box.add_child(_banner)
	_banner_icon = TextureRect.new()
	_banner_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_banner.add_child(_banner_icon)
	_title = UiTheme.title_label("", 20)
	box.add_child(_title)
	_date = UiTheme.dim_label("")
	box.add_child(_date)
	_text = UiTheme.label("", 15)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(480, 0)
	box.add_child(_text)
	box.add_child(HSeparator.new())
	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 6)
	box.add_child(_options)
	Events.game_event.connect(func(_e: Dictionary) -> void: show_next())
	Events.world_loaded.connect(func() -> void: hide())
	Events.player_changed.connect(func(_ci: int) -> void: show_next())
	hide()


func show_next() -> void:
	var ev := Game.events()
	if ev == null or ev.pending.is_empty():
		hide()
		return
	_entry = ev.pending[0]
	var e := ev.get_event(_entry["event"])
	var ci: int = _entry["country"]
	var pid: int = _entry["province"]
	_title.text = ev.format_text(e.get("title", ""), ci, pid)
	_set_banner(String(_entry["event"]))
	_date.text = GameDate.parse(_entry["date"]).to_display() + \
		("" if ev.pending.size() == 1 else "   (%d more waiting)" % (ev.pending.size() - 1))
	_text.text = ev.format_text(e.get("text", ""), ci, pid)
	UiTheme.clear(_options)
	var opts: Array = e.get("options", [])
	for i in opts.size():
		var o: Dictionary = opts[i]
		var effects := ev.engine.describe(o.get("effects"), ci)
		var b := UiTheme.button(o.get("name", "OK"), func() -> void: _choose(i), effects)
		b.disabled = not ev.option_available(_entry, i)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_options.add_child(b)
		if effects != "":
			var l := UiTheme.dim_label("   " + effects.replace("\n", "\n   "), 12)
			_options.add_child(l)
	show()
	Clock.set_paused(true)


func _choose(i: int) -> void:
	var ev := Game.events()
	ev.choose(_entry, i)
	Events.treasury_changed.emit(_entry["country"])
	if _entry["province"]:
		Events.province_changed.emit(_entry["province"])
	show_next()


func _set_banner(id: String) -> void:
	var theme: Array = ["", "seal_scroll", Color("#3a3428"), Color("#1a1712")]
	for t: Array in THEMES:
		if id.contains(t[0]):
			theme = t
			break
	_banner.add_theme_stylebox_override("panel",
		UiTheme.frame(theme[2], theme[3], UiTheme.BORDER_DIM, 1, 4, 6.0, 0.12))
	_banner_icon.texture = Icons.tex(theme[1], 76, Color(1.0, 0.9, 0.7, 0.85))
