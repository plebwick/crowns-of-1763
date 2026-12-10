extends Node
## Root of the game scene: builds the map, camera and UI, and wires the game
## flow (main menu -> country selection -> playing) together.

## Top edge of the left-hand panels (below the top bar and the menu row).
const PANEL_TOP := 112

var map_view: MapView
var camera: MapCamera
var ui: CanvasLayer
var theme: Theme

var main_menu: MainMenu
var country_select: CountrySelect
var top_bar: TopBar
var province_panel: ProvincePanel
var mapmode_bar: MapmodeBar
var pause_menu: PauseMenu
var tooltip: HoverTooltip
var country_window: CountryWindow
var army_panel: ArmyPanel
var outliner: Outliner
var ribbon: MenuRibbon
var feed: MessageFeed
var peace_window: PeaceWindow
var peace_popup: PeaceOfferPopup
var event_popup: EventPopup
var alerts: AlertBar
var vignette: TextureRect
var _loading: Label


func _ready() -> void:
	theme = UiTheme.build()
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	var root := Control.new()
	root.name = "UiRoot"
	root.theme = theme
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	_loading = UiTheme.title_label("Loading the world...", 28)
	_loading.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	root.add_child(_loading)
	# let the loading text render before the heavy work
	await get_tree().process_frame
	await get_tree().process_frame
	_build()


func _build() -> void:
	if not Game.load_world():
		_loading.text = "Failed to load game data. See the log for details."
		return
	_loading.queue_free()
	var root: Control = ui.get_node("UiRoot")

	map_view = MapView.new()
	add_child(map_view)
	map_view.build(Game.world)
	camera = MapCamera.new()
	add_child(camera)
	camera.make_current()
	camera.setup(map_view)

	vignette = TextureRect.new()
	vignette.texture = UiTheme.vignette_texture()
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vignette)
	top_bar = TopBar.new()
	root.add_child(top_bar)
	ribbon = MenuRibbon.new()
	root.add_child(UiTheme.dock(ribbon, BoxContainer.ALIGNMENT_BEGIN, BoxContainer.ALIGNMENT_BEGIN, 8, PANEL_TOP - 56))
	alerts = AlertBar.new()
	root.add_child(UiTheme.dock(alerts, BoxContainer.ALIGNMENT_CENTER, BoxContainer.ALIGNMENT_BEGIN, 8, 60))
	army_panel = ArmyPanel.new()
	root.add_child(UiTheme.dock(army_panel, BoxContainer.ALIGNMENT_BEGIN, BoxContainer.ALIGNMENT_END, 8))
	province_panel = ProvincePanel.new()
	province_panel.world = Game.world
	root.add_child(UiTheme.dock(province_panel, BoxContainer.ALIGNMENT_BEGIN, BoxContainer.ALIGNMENT_BEGIN, 8, PANEL_TOP))
	outliner = Outliner.new()
	root.add_child(UiTheme.dock(outliner, BoxContainer.ALIGNMENT_END, BoxContainer.ALIGNMENT_BEGIN, 8, 60))
	feed = MessageFeed.new()
	root.add_child(UiTheme.dock(feed, BoxContainer.ALIGNMENT_CENTER, BoxContainer.ALIGNMENT_END, 16))
	# the nation screen fills the left side of the screen below the menu, as
	# in most grand strategy games, and never overlaps the province view
	country_window = CountryWindow.new()
	var cw_dock := MarginContainer.new()
	cw_dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cw_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "bottom"]:
		cw_dock.add_theme_constant_override("margin_" + side, 8)
	cw_dock.add_theme_constant_override("margin_top", PANEL_TOP)
	var cw_row := HBoxContainer.new()
	cw_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cw_dock.add_child(cw_row)
	cw_row.add_child(country_window)
	root.add_child(cw_dock)
	country_window.visibility_changed.connect(func() -> void:
		if country_window.visible:
			if province_panel.visible:
				Events.province_selected.emit(0)
			army_panel.modulate.a = 0.0
		else:
			army_panel.modulate.a = 1.0)
	Events.province_selected.connect(func(pid: int) -> void:
		if pid != 0 and country_window.visible:
			country_window.hide())
	peace_window = PeaceWindow.new()
	root.add_child(UiTheme.dock(peace_window, BoxContainer.ALIGNMENT_CENTER, BoxContainer.ALIGNMENT_CENTER))
	peace_popup = PeaceOfferPopup.new()
	root.add_child(UiTheme.dock(peace_popup, BoxContainer.ALIGNMENT_CENTER, BoxContainer.ALIGNMENT_BEGIN, 16, 90))
	event_popup = EventPopup.new()
	root.add_child(UiTheme.dock(event_popup, BoxContainer.ALIGNMENT_CENTER, BoxContainer.ALIGNMENT_CENTER))
	map_view.units.military = Game.military()
	Events.world_loaded.connect(func() -> void: map_view.units.military = Game.military())
	mapmode_bar = MapmodeBar.new()
	root.add_child(UiTheme.dock(mapmode_bar, BoxContainer.ALIGNMENT_END, BoxContainer.ALIGNMENT_END, 8))
	mapmode_bar.minimap.world = Game.world
	mapmode_bar.minimap.camera = camera
	Events.world_loaded.connect(func() -> void: mapmode_bar.minimap.world = Game.world)
	tooltip = HoverTooltip.new()
	tooltip.world = Game.world
	root.add_child(tooltip)

	country_select = CountrySelect.new()
	root.add_child(country_select)
	country_select.play_pressed.connect(_on_play)
	country_select.back_pressed.connect(_show_main_menu)

	main_menu = MainMenu.new()
	root.add_child(main_menu)
	main_menu.new_game_pressed.connect(_on_new_game)
	main_menu.load_pressed.connect(_on_load)
	main_menu.quit_pressed.connect(func() -> void: get_tree().quit())

	pause_menu = PauseMenu.new()
	root.add_child(pause_menu)
	pause_menu.resume_pressed.connect(func() -> void: pause_menu.hide())
	pause_menu.save_pressed.connect(_on_save)
	pause_menu.load_pressed.connect(_on_load)
	pause_menu.main_menu_pressed.connect(_show_main_menu)
	pause_menu.quit_pressed.connect(func() -> void: get_tree().quit())

	Events.province_clicked.connect(_on_province_clicked)
	Events.army_clicked.connect(_on_army_clicked)
	Events.province_right_clicked.connect(_on_province_right_clicked)
	Events.armies_selected.connect(func(ids: Array) -> void:
		if not ids.is_empty():
			province_panel.hide())
	Events.province_selected.connect(func(pid: int) -> void:
		if pid != 0 and not Game.selected_armies.is_empty():
			Game.select_armies([]))
	_show_main_menu()
	_maybe_start_tour()


func _maybe_start_tour() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tour="):
			var tour: Node = load("res://tests/tour.gd").new()
			tour.main = self
			tour.out_dir = arg.trim_prefix("--tour=")
			add_child(tour)
			tour.run()


# --- flow ------------------------------------------------------------------

func _show_main_menu() -> void:
	Game.set_state(Game.State.MAIN_MENU)
	Events.province_selected.emit(0)
	Events.country_highlighted.emit(-1)
	for c: Control in _game_panels() + [country_select, mapmode_bar, pause_menu]:
		c.hide()
	main_menu.show()


func _game_panels() -> Array[Control]:
	return [top_bar, province_panel, army_panel, ribbon, alerts, outliner, feed, country_window, peace_window, peace_popup]


func _show_game_ui() -> void:
	top_bar.show()
	top_bar.refresh()
	mapmode_bar.show()
	ribbon.show()
	alerts.show()
	alerts.refresh()
	outliner.show()


func _on_new_game() -> void:
	Game.reset_to_scenario()
	main_menu.hide()
	Game.set_state(Game.State.COUNTRY_SELECT)
	country_select.open(Game.world)
	mapmode_bar.show()


func _on_play(country_index: int) -> void:
	country_select.hide()
	Events.country_highlighted.emit(-1)
	Game.start_playing(country_index)
	_show_game_ui()
	var c := Game.player_country()
	if c and c.capital:
		camera.focus_on(Game.world.get_province(c.capital).center, 0.9)


func _on_save() -> void:
	var err := Game.save_game()
	pause_menu.set_status("Game saved." if err == OK else "Save failed: %s" % error_string(err))


func _on_load() -> void:
	var err := Game.load_game()
	if err != OK:
		if pause_menu.visible:
			pause_menu.set_status("Load failed: %s" % error_string(err))
		return
	for c: Control in _game_panels() + [main_menu, country_select, pause_menu]:
		c.hide()
	_show_game_ui()
	var c := Game.player_country()
	if c and c.capital:
		camera.focus_on(Game.world.get_province(c.capital).center, 0.9)


func _on_province_clicked(pid: int) -> void:
	if Game.state == Game.State.PLAYING:
		if not Game.selected_armies.is_empty():
			Game.select_armies([])
		Events.province_selected.emit(pid)


func _on_army_clicked(id: int, add: bool) -> void:
	if Game.state != Game.State.PLAYING:
		return
	var mil := Game.military()
	var a := mil.get_army(id)
	if a == null:
		return
	var ids: Array[int] = []
	if add:
		for other in Game.selected_armies:
			var o := mil.get_army(other)
			if o and o.owner == a.owner and o.naval == a.naval and other != id:
				ids.append(other)
		if not Game.selected_armies.has(id):
			ids.append(id)
	else:
		ids.append(id)
	Events.province_selected.emit(0)
	Game.select_armies(ids)


func _on_province_right_clicked(pid: int) -> void:
	if Game.state != Game.State.PLAYING or Game.selected_armies.is_empty():
		return
	var mil := Game.military()
	var failed := 0
	var ordered := 0
	for id in Game.selected_armies:
		var a := mil.get_army(id)
		if a == null or a.owner != Game.player:
			continue
		if mil.order_move(a, pid):
			ordered += 1
		elif pid != a.location:
			failed += 1
	if failed and not ordered:
		var why := "No route to %s." % Game.world.provinces[pid].name
		var a0 := mil.get_army(Game.selected_armies[0])
		if a0 and not a0.naval and Game.world.is_sea(pid):
			why += " Armies need your transports in that sea zone."
		elif a0 and a0.naval and Game.world.is_land(pid):
			why = "Fleets sail in sea zones. Right-click the sea next to a port."
		elif a0 and not a0.naval:
			why += " You need military access (alliance, war or your own land)."
		Game.world.message.emit(Game.player, why, &"order")


# --- input -------------------------------------------------------------------

func _process(delta: float) -> void:
	# drift the map slowly behind the title screen
	if camera and Game.state == Game.State.MAIN_MENU:
		camera.position.x = fposmod(camera.position.x + 12.0 * delta / camera.zoom.x, Game.world.map_width)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or Game.world == null:
		return
	var k: Key = event.keycode
	if Game.state == Game.State.PLAYING:
		match k:
			KEY_SPACE:
				if not pause_menu.visible:
					Clock.toggle_pause()
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				Clock.faster()
			KEY_MINUS, KEY_KP_SUBTRACT:
				Clock.slower()
			KEY_ESCAPE:
				if peace_window.visible:
					peace_window.hide()
				elif country_window.visible:
					country_window.hide()
				elif not Game.selected_armies.is_empty():
					Game.select_armies([])
				elif province_panel.visible:
					Events.province_selected.emit(0)
				else:
					pause_menu.visible = not pause_menu.visible
					Clock.set_paused(true)
			KEY_S:
				if event.ctrl_pressed or event.meta_pressed:
					_on_quicksave()
			KEY_T:
				_toggle_window("economy")
			KEY_L:
				_toggle_window("diplomacy")
			KEY_M:
				_toggle_window("military")
			KEY_C:
				_toggle_window("court")
			_:
				if k >= KEY_F1 and k <= KEY_F12 and not pause_menu.visible:
					ribbon.handle_key(k)
			KEY_HOME:
				var c := Game.player_country()
				if c and c.capital:
					camera.focus_on(Game.world.get_province(c.capital).center)
	if Game.state in [Game.State.PLAYING, Game.State.COUNTRY_SELECT]:
		if k >= KEY_1 and k < KEY_1 + MapModes.ALL.size() and not camera._text_input_focused():
			Events.mapmode_changed.emit(MapModes.ALL[k - KEY_1])
	if Game.state == Game.State.COUNTRY_SELECT and k == KEY_ESCAPE:
		_show_main_menu()


func _toggle_window(tab: String) -> void:
	if camera._text_input_focused() or Game.player < 0:
		return
	ribbon.open_tab(tab)


func _on_quicksave() -> void:
	var err := Game.save_game()
	Game.world.message.emit(Game.player, "Game saved." if err == OK else "Save failed: %s" % error_string(err), &"system")
