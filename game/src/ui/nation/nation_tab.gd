class_name NationTab
extends RefCounted
## Base for one tab of the nation screen (CountryWindow). A tab rebuilds its
## page from scratch on every refresh, which keeps it simple: read the
## systems, add controls, connect buttons that change state and call
## window.refresh().
##
## To add a tab: subclass this in src/ui/nation/, then register it in
## CountryWindow.tab_classes (and TABS / TAB_LABELS).

var window: CountryWindow


func build(_page: VBoxContainer, _c: Country) -> void:
	pass


func mine() -> bool:
	return window._mine()


func row(parent: Control, left: String, right: String, tip := "", color := UiTheme.TEXT) -> HBoxContainer:
	return window._row(parent, left, right, tip, color)


func columns(parent: Control, n := 2) -> Array[VBoxContainer]:
	return window._columns(parent, n)


func placeholder(parent: Control, text: String) -> void:
	window._placeholder(parent, text)


func refresh() -> void:
	window.refresh()


## A framed box for grouping (an idea group, an advisor seat...).
static func card(parent: Control, min_size := Vector2(0, 0)) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.BG_LIGHT, Color(UiTheme.BORDER, 0.5), 4, 8))
	p.custom_minimum_size = min_size
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	parent.add_child(p)
	return v


## A label that wraps, for descriptions.
static func text(parent: Control, s: String, size := 13, color := UiTheme.TEXT_DIM) -> Label:
	var l := UiTheme.label(s, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(200, 0)
	parent.add_child(l)
	return l
