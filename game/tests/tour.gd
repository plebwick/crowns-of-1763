extends Node
## Automated visual tour used for screenshots and smoke tests:
##   godot --path game -- --tour=/tmp/shots
## Walks through the menus, the map modes, the nation screen and a short war.

var main: Node
var out_dir := ""


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _wait(30)
	await _shot("01_main_menu")
	main._on_new_game()
	await _wait(5)
	var w: World = Game.world
	var gbr: Country = w.country_by_tag("GBR")
	main.country_select._select(gbr.index, true)
	_view(Vector2(4400, 900), 0.45)
	await _wait(5)
	await _shot("02_country_select")
	main._on_play(gbr.index)
	_view(Vector2(2380, 1130), 0.8)
	_days(30)
	# the first event of the reign (the cost of the last war)
	var ev: EventSystem = Game.events()
	if ev.pending.is_empty():
		ev.fire_by_id("gbr_war_debts", gbr.index)
	await _wait(5)
	await _shot("03a_event")
	while not ev.pending.is_empty():
		main.event_popup._choose(0)
	await _wait(2)
	var boston: int = w.province_at(Vector2(2420, 1050))
	Events.province_selected.emit(boston)
	await _wait(5)
	await _shot("03_playing_america")
	Events.province_selected.emit(0)
	# Europe with armies and fleets
	_view(Vector2(4150, 860), 1.1)
	var mil: MilitarySystem = Game.military()
	var home: Army = mil.armies_of(gbr.index)[0]
	Game.select_armies([home.id])
	await _wait(5)
	await _shot("04_army_selected")
	_view(Vector2(4096, 1500), 0.12)
	await _wait(5)
	await _shot("05_world")
	var shots := [
		[MapModes.TERRAIN, Vector2(4300, 1000), 0.35, "06_terrain_europe"],
		[MapModes.DEVELOPMENT, Vector2(4096, 1500), 0.12, "07_development_world"],
		[MapModes.CULTURE, Vector2(4300, 950), 0.4, "08_culture_europe"],
		[MapModes.RELIGION, Vector2(4096, 1500), 0.12, "09_religion_world"],
		[MapModes.DIPLOMATIC, Vector2(4300, 950), 0.4, "10_diplomatic_europe"],
	]
	for s in shots:
		Events.mapmode_changed.emit(s[0])
		_view(s[1], s[2])
		await _wait(5)
		await _shot(s[3])
	Events.mapmode_changed.emit(MapModes.POLITICAL)
	Game.select_armies([])
	# the nation screen
	_view(Vector2(4180, 860), 1.0)
	for tab in ["court", "government", "economy", "technology", "ideas", "military", "diplomacy", "decisions", "ledger"]:
		main.country_window.open(gbr.index, tab)
		await _wait(4)
		await _shot("11_nation_" + tab)
	main.country_window.open(w.country_by_tag("FRA").index, "diplomacy")
	await _wait(4)
	await _shot("12_foreign_france")
	main.country_window.hide()
	# a short war with France
	var dip: DiplomacySystem = Game.diplomacy()
	var war := dip.declare_war(gbr.index, w.country_by_tag("FRA").index)
	print("war: ", war.name if war else "refused", " attackers ", war.attackers if war else [], " defenders ", war.defenders if war else [])
	var calais: int = w.province_at(w.pixel_of(1.85, 50.95))
	var dover_sea := 0
	for n in w.provinces[calais].neighbors:
		if w.is_sea(n):
			dover_sea = n
	var fleet: Army = mil.armies_of(gbr.index, true)[0]
	print("fleet order: ", mil.order_move(fleet, dover_sea), " fleet at ", w.provinces[fleet.location].name, " target ", w.provinces[dover_sea].name)
	_days(25)
	print("army order (via the Channel): ", mil.order_move(home, calais))
	Game.select_armies([home.id])
	_view(w.provinces[calais].center, 1.3)
	await _wait(5)
	await _shot("13_crossing_the_channel")
	_days(70)
	Game.select_armies([home.id])
	_view(w.provinces[calais].center, 1.1)
	await _wait(5)
	await _shot("14_war_in_france")
	print("war score: ", dip.war_score_for(war, 0) if dip.wars.has(war) else "war over")
	if dip.wars.has(war):
		main.peace_window.open(war.id)
		await _wait(5)
		await _shot("15_peace_window")
		main.peace_window.hide()
	Events.province_selected.emit(gbr.capital)
	main.outliner._dirty = true
	main.province_panel._show_build = true
	main.province_panel.show_province(gbr.capital)
	await _wait(5)
	await _shot("16_province_buildings")
	while not ev.pending.is_empty():
		main.event_popup._choose(0)
	print("messages: ", Game.messages.size())
	for m in Game.messages.slice(-12):
		print("  ", m["date"], " ", m["text"])
	print("tour date: ", w.date.to_display())
	# keyboard: F3 opens the economy tab, again closes it; opening the nation
	# screen closes the province view
	main.ribbon.handle_key(KEY_F3)
	await _wait(2)
	print("F3 opens economy: ", main.country_window.visible and main.country_window._current() == "economy",
		", province view closed: ", not main.province_panel.visible)
	main.ribbon.handle_key(KEY_F3)
	await _wait(2)
	print("F3 again closes: ", not main.country_window.visible)
	# hover card
	Events.mapmode_changed.emit(MapModes.DEVELOPMENT)
	_view(w.provinces[calais].center, 1.0)
	await _wait(3)
	Events.province_hovered.emit(calais)
	main.tooltip.global_position = Vector2(800, 450)
	await _wait(3)
	await _shot("17_hover_development")
	Events.province_hovered.emit(0)
	Events.mapmode_changed.emit(MapModes.POLITICAL)
	# save and load round trip
	var path := "user://tour_save.json"
	var before_date := w.date.to_iso()
	var before_owner := w.provinces[calais].owner
	print("save: ", error_string(Game.save_game(path)))
	print("load: ", error_string(Game.load_game(path)))
	print("load keeps date and owners: ", Game.world.date.to_iso() == before_date,
		" ", Game.world.provinces[calais].owner == before_owner, " player ", Game.player == gbr.index)
	await _wait(5)
	await _shot("18_after_load")
	get_tree().quit()


func _days(n: int) -> void:
	for i in n:
		Clock.advance_one_day()


func _view(pos: Vector2, z: float) -> void:
	main.camera._target_zoom = z
	main.camera.zoom = Vector2.ONE * z
	main.camera.position = pos
	main.camera._clamp()
	main.camera._notify_zoom()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
