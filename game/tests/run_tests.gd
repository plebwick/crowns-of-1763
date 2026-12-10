extends SceneTree
## Headless test runner:
##   godot --headless --path game --script res://tests/run_tests.gd
## Exits with code 1 if any check fails.

var _failures := 0
var _checks := 0


func check(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	test_dates()
	var world := DataLoader.load_world()
	check(world != null, "world loads")
	if world:
		test_world(world)
		test_picking(world)
		test_ownership(world)
		test_simulation(world)
	print("%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)


func test_dates() -> void:
	var d := GameDate.parse("1763-02-16")
	check(d.to_display() == "16 February 1763", "display format")
	d = GameDate.new(1764, 2, 28)
	d.advance_day()
	check(d.to_iso() == "1764-02-29", "1764 is a leap year")
	d = GameDate.new(1800, 2, 28)
	var f := d.advance_day()
	check(d.to_iso() == "1800-03-01" and f == GameDate.NEW_MONTH, "1800 is not a leap year")
	d = GameDate.new(1763, 12, 31)
	f = d.advance_day()
	check(d.to_iso() == "1764-01-01" and f == GameDate.NEW_MONTH | GameDate.NEW_YEAR, "new year flags")
	check(GameDate.new(1763, 5, 1).is_before(GameDate.new(1763, 5, 2)), "ordering")


func test_world(w: World) -> void:
	check(w.province_count() > 3000, "province count (%d)" % w.province_count())
	check(w.countries.size() >= 100, "country count")
	check(w.start_date.to_iso() == "1763-02-16", "start date")
	for i in range(1, w.provinces.size()):
		var p := w.provinces[i]
		if p.id != i or p.neighbors.has(i):
			check(false, "province %d integrity" % i)
			break
		for n in p.neighbors:
			if not w.provinces[n].neighbors.has(i):
				check(false, "adjacency symmetric for %d-%d" % [i, n])
				return
	for tag in ["GBR", "FRA", "SPA", "POR", "PRU", "HAB", "RUS", "TUR"]:
		var c := w.country_by_tag(tag)
		check(c != null and c.exists(), "%s exists" % tag)
		check(c != null and w.get_province(c.capital).owner == c.index, "%s owns its capital" % tag)


func _owner_tag_at(w: World, lat: float, lon: float) -> String:
	# Miller projection, same as tools/mapgen/build_map.py
	var my := func(la: float) -> float: return 1.25 * log(tan(PI / 4 + 0.4 * deg_to_rad(la)))
	var x := (lon + 180.0) / 360.0 * w.map_width
	var y: float = (my.call(76.0) - my.call(lat)) / (my.call(76.0) - my.call(-56.0)) * w.map_height
	var c := w.owner_of(w.province_at(Vector2(x, y)))
	return c.tag if c else ""


func test_picking(w: World) -> void:
	var cases := [
		[51.5, -0.1, "GBR"], [48.85, 2.35, "FRA"], [40.4, -3.7, "SPA"], [38.7, -9.1, "POR"],
		[52.5, 13.4, "PRU"], [48.2, 16.4, "HAB"], [55.75, 37.6, "RUS"], [41.0, 28.95, "TUR"],
		[42.36, -71.06, "GBR"], [46.8, -71.2, "GBR"], [19.4, -99.1, "SPA"], [-22.9, -43.2, "POR"],
		[39.9, 116.4, "QNG"], [35.7, 139.7, "JAP"], [45.44, 12.33, "VEN"], [41.9, 12.5, "PAP"],
	]
	for c in cases:
		var got := _owner_tag_at(w, c[0], c[1])
		check(got == c[2], "owner at %s,%s expected %s got %s" % [c[0], c[1], c[2], got])
	check(w.province_at(Vector2(100, 1800)) == 0, "mid-Pacific is water")
	check(w.province_at(Vector2(-5, -5)) == 0, "outside map is water")


func test_ownership(w: World) -> void:
	var gbr := w.country_by_tag("GBR")
	var fra := w.country_by_tag("FRA")
	var pid := gbr.provinces[0]
	var n_gbr := gbr.provinces.size()
	var n_fra := fra.provinces.size()
	var events := []
	w.owner_changed.connect(func(a: int, b: int, c: int) -> void: events.append([a, b, c]))
	w.set_owner(pid, fra.index)
	check(gbr.provinces.size() == n_gbr - 1 and fra.provinces.size() == n_fra + 1, "set_owner updates lists")
	check(events.size() == 1 and events[0] == [pid, gbr.index, fra.index], "owner_changed emitted")
	w.set_owner(pid, gbr.index)
	check(gbr.provinces.size() == n_gbr, "ownership restored")


func test_simulation(w: World) -> void:
	var sim := Simulation.create_default(w)
	var stats := sim.get_system(&"realm_stats") as RealmStatsSystem
	check(stats != null, "realm stats registered")
	var d := w.date.copy()
	var months := 0
	var years := 0
	var t0 := Time.get_ticks_msec()
	for i in 365 * 10:
		var f := d.advance_day()
		sim.tick(d, f)
		if f & GameDate.NEW_MONTH:
			months += 1
		if f & GameDate.NEW_YEAR:
			years += 1
	var ms := Time.get_ticks_msec() - t0
	check(months == 120 and years == 10, "10 years of ticks (%d months, %d years)" % [months, years])
	check(stats.history[w.country_by_tag("GBR").index].size() == 10, "yearly history recorded")
	var saved := sim.save_state()
	var sim2 := Simulation.create_default(w)
	sim2.load_state(JSON.parse_string(JSON.stringify(saved)))
	check((sim2.get_system(&"realm_stats") as RealmStatsSystem).history[0].size() == stats.history[0].size(),
		"system state round-trips through JSON")
	print("10 simulated years took %d ms" % ms)
