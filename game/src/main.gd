extends Node
## Root of the game scene: builds the map, camera and UI, and wires the game
## flow (main menu -> country selection -> playing) together.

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
var economy_panel: EconomyPanel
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

	top_bar = TopBar.new()
	root.add_child(top_bar)
	province_panel = ProvincePanel.new()
	province_panel.world = Game.world
	root.add_child(UiTheme.dock(province_panel, BoxContainer.ALIGNMENT_BEGIN, BoxContainer.ALIGNMENT_END))
	economy_panel = EconomyPanel.new()
	root.add_child(UiTheme.dock(economy_panel, BoxContainer.ALIGNMENT_END, BoxContainer.ALIGNMENT_BEGIN, 16, 64))
	top_bar.treasury_pressed.connect(func() -> void: economy_panel.visible = not economy_panel.visible)
	mapmode_bar = MapmodeBar.new()
	root.add_child(UiTheme.dock(mapmode_bar, BoxContainer.ALIGNMENT_END, BoxContainer.ALIGNMENT_END))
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
	for c: Control in [country_select, top_bar, province_panel, mapmode_bar, pause_menu, economy_panel]:
		c.hide()
	main_menu.show()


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
	top_bar.show()
	top_bar.refresh()
	mapmode_bar.show()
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
	for c: Control in [main_menu, country_select, pause_menu, province_panel]:
		c.hide()
	top_bar.show()
	top_bar.refresh()
	mapmode_bar.show()
	var c := Game.player_country()
	if c and c.capital:
		camera.focus_on(Game.world.get_province(c.capital).center, 0.9)


func _on_province_clicked(pid: int) -> void:
	if Game.state == Game.State.PLAYING:
		Events.province_selected.emit(pid)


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
				if province_panel.visible:
					Events.province_selected.emit(0)
				else:
					pause_menu.visible = not pause_menu.visible
					Clock.set_paused(true)
			KEY_F9:
				_on_save()
			KEY_T:
				if not camera._text_input_focused():
					economy_panel.visible = not economy_panel.visible
			KEY_HOME:
				var c := Game.player_country()
				if c and c.capital:
					camera.focus_on(Game.world.get_province(c.capital).center)
	if Game.state in [Game.State.PLAYING, Game.State.COUNTRY_SELECT]:
		if k >= KEY_F1 and k < KEY_F1 + MapModes.ALL.size():
			Events.mapmode_changed.emit(MapModes.ALL[k - KEY_F1])
	if Game.state == Game.State.COUNTRY_SELECT and k == KEY_ESCAPE:
		_show_main_menu()
