extends Node
## Automated visual tour used for screenshots and smoke tests:
##   godot --path game -- --tour=/tmp/shots
## Walks through main menu, country selection and play, saving PNGs.

var main: Node
var out_dir := ""


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _wait(30)
	await _shot("01_main_menu")
	main._on_new_game()
	await _wait(5)
	var gbr: Country = Game.world.country_by_tag("GBR")
	main.country_select._select(gbr.index, true)
	_view(Vector2(4400, 900), 0.45)
	await _wait(5)
	await _shot("02_country_select")
	main._on_play(gbr.index)
	_view(Vector2(2380, 1130), 0.8)
	Clock.set_speed(5)
	Clock.set_paused(false)
	await _wait(60)
	Clock.set_paused(true)
	var boston: int = Game.world.province_at(Vector2(2420, 1050))
	Events.province_selected.emit(boston)
	await _wait(5)
	await _shot("03_playing_america")
	_view(Vector2(4250, 820), 1.6)
	Events.province_selected.emit(Game.world.province_at(Vector2(4180, 860)))
	await _wait(5)
	await _shot("04_europe_zoomed")
	_view(Vector2(4096, 1500), 0.12)
	Events.province_selected.emit(0)
	await _wait(5)
	await _shot("05_world")
	Events.mapmode_changed.emit(MapModes.PROVINCES)
	_view(Vector2(5900, 1150), 0.5)
	await _wait(5)
	await _shot("06_provinces_asia")
	var shots := [
		[MapModes.TERRAIN, Vector2(4300, 1000), 0.35, "07_terrain_europe"],
		[MapModes.DEVELOPMENT, Vector2(4096, 1500), 0.12, "08_development_world"],
		[MapModes.CULTURE, Vector2(4300, 950), 0.4, "09_culture_europe"],
		[MapModes.RELIGION, Vector2(4096, 1500), 0.12, "10_religion_world"],
	]
	for s in shots:
		Events.mapmode_changed.emit(s[0])
		_view(s[1], s[2])
		await _wait(5)
		await _shot(s[3])
	Events.mapmode_changed.emit(MapModes.POLITICAL)
	_view(Vector2(4180, 860), 1.2)
	Events.province_selected.emit(Game.world.country_by_tag("GBR").capital)
	main.economy_panel.visible = true
	await _wait(5)
	await _shot("11_economy_panel")
	print("tour date: ", Game.world.date.to_display())
	get_tree().quit()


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
