class_name MenuRibbon
extends PanelContainer
## Column of buttons under the top bar that open the tabs of the nation screen.

const ENTRIES := [["court", "Court", "Ruler, power and advisors"], ["government", "Govern", "Government and stability"],
	["economy", "Economy", "Ledger, taxes and loans (T)"], ["trade", "Trade", "Trade income"],
	["technology", "Tech", "Technology"], ["ideas", "Ideas", "National ideas and idea groups"],
	["military", "Military", "Armies, fleets, generals and admirals"], ["diplomacy", "Diplo", "Allies, wars and relations"],
	["religion", "Faith", "Religion"], ["subjects", "Subjects", "Vassals and unions"],
	["decisions", "Decisions", "Decisions and recent events"], ["ledger", "Ledger", "Compare nations"]]


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.BG, Color(UiTheme.BORDER, 0.7), 4, 4))
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	add_child(box)
	for e in ENTRIES:
		var tab: String = e[0]
		var b := UiTheme.button(e[1], func() -> void:
			if Game.player >= 0:
				Events.open_country_window.emit(Game.player, tab), e[2])
		b.custom_minimum_size = Vector2(0, 0)
		b.add_theme_font_size_override("font_size", 13)
		box.add_child(b)
