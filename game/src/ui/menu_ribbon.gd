class_name MenuRibbon
extends PanelContainer
## Row of icon buttons under the top bar that open the tabs of the nation
## screen (F1-F12 open them too). The button of the open tab is lit.

const ENTRIES := [
	["court", "crown", "Court: ruler, power and advisors", KEY_F1],
	["government", "pillar", "Government: stability and modifiers", KEY_F2],
	["economy", "coins", "Economy: ledger, taxes and loans", KEY_F3],
	["trade", "ship", "Trade", KEY_F4],
	["technology", "gear", "Technology", KEY_F5],
	["ideas", "bulb", "Ideas: national ideas and idea groups", KEY_F6],
	["military", "swords", "Military: armies, fleets and leaders", KEY_F7],
	["diplomacy", "letter", "Diplomacy: allies, wars and relations", KEY_F8],
	["religion", "sun", "Religion", KEY_F9],
	["subjects", "shields", "Subjects", KEY_F10],
	["decisions", "seal_scroll", "Decisions and recent events", KEY_F11],
	["ledger", "bars", "Ledger: compare nations", KEY_F12],
]

var _buttons := {}


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.frame(Color("#20252d"), Color("#15181d"), UiTheme.BORDER_DIM, 1, 5, 4.0, 0.06))
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	add_child(box)
	for e in ENTRIES:
		var tab: String = e[0]
		var b := UiTheme.icon_button(e[1], func() -> void: open_tab(tab),
			"%s (%s)" % [e[2], OS.get_keycode_string(e[3])], 36, Color("#e6d6ae"))
		b.toggle_mode = true
		b.button_pressed = false
		box.add_child(b)
		_buttons[tab] = b
	Events.open_country_window.connect(func(_ci: int, _tab: String) -> void: _sync.call_deferred())


func open_tab(tab: String) -> void:
	if Game.player < 0:
		return
	var main := get_tree().current_scene
	var cw: CountryWindow = main.country_window if main and "country_window" in main else null
	# clicking the lit button again closes the screen, as in most strategy games
	if cw and cw.visible and cw.country == Game.player and cw._current() == tab:
		cw.hide()
	else:
		Events.open_country_window.emit(Game.player, tab)
	_sync.call_deferred()


## Handles F1-F12. Returns true when the key was used.
func handle_key(keycode: int) -> bool:
	for e in ENTRIES:
		if e[3] == keycode:
			open_tab(e[0])
			return true
	return false


func _sync() -> void:
	var main := get_tree().current_scene
	var cw: CountryWindow = main.country_window if main and "country_window" in main else null
	for tab: String in _buttons:
		var on := cw != null and cw.visible and cw.country == Game.player and cw._current() == tab
		_buttons[tab].set_pressed_no_signal(on)


func _process(_d: float) -> void:
	# cheap: keep the lit button right when the window is closed elsewhere
	if Engine.get_process_frames() % 10 == 0:
		_sync()
