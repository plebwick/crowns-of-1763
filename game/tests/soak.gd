extends SceneTree
## Long AI-only run that checks the game state stays sane every year:
##   godot --headless --path game --script res://tests/soak.gd -- --years=40

var problems := 0


func _initialize() -> void:
	var years := 40
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--years="):
			years = int(a.trim_prefix("--years="))
	var w := DataLoader.load_world()
	var sim := Simulation.create_default(w)
	var d := w.date.copy()
	var t0 := Time.get_ticks_msec()
	var y := 0
	while y < years:
		var f := d.advance_day()
		w.date = d
		sim.tick(d, f)
		if f & GameDate.NEW_YEAR:
			y += 1
			_check(w, sim, d)
	print("soak: %d years in %d ms, %d problems" % [years, Time.get_ticks_msec() - t0, problems])
	var dip := sim.get_system(&"diplomacy") as DiplomacySystem
	var alive := 0
	for c in w.countries:
		if c.exists():
			alive += 1
	print("countries alive %d / %d, wars %d" % [alive, w.countries.size(), dip.wars.size()])
	var saved := sim.save_state()
	var sim2 := Simulation.create_default(w)
	sim2.load_state(JSON.parse_string(JSON.stringify(saved)))
	print("save/load after soak ok")
	quit(1 if problems else 0)


func _bad(msg: String) -> void:
	problems += 1
	if problems < 40:
		printerr("  PROBLEM ", msg)


func _check(w: World, sim: Simulation, d: GameDate) -> void:
	var eco := sim.get_system(&"economy") as EconomySystem
	var mil := sim.get_system(&"military") as MilitarySystem
	var dip := sim.get_system(&"diplomacy") as DiplomacySystem
	var tag := d.to_display()
	for c in w.countries:
		var t := eco.treasury[c.index]
		if is_nan(t) or is_inf(t):
			_bad("%s %s treasury %s" % [tag, c.tag, t])
		if c.exists() and not c.provinces.has(c.capital):
			_bad("%s %s capital %d not owned" % [tag, c.tag, c.capital])
		for pid in c.provinces:
			if w.provinces[pid].owner != c.index:
				_bad("%s %s lists province %d owned by %d" % [tag, c.tag, pid, w.provinces[pid].owner])
	for pid in w.land_ids():
		var p := w.provinces[pid]
		if p.owner >= 0 and not w.countries[p.owner].provinces.has(pid):
			_bad("%s province %d missing from owner list" % [tag, pid])
	for a in mil.armies:
		if a.units.is_empty():
			_bad("%s empty army %d" % [tag, a.id])
		if not w.countries[a.owner].exists():
			_bad("%s army %d of dead country %s" % [tag, a.id, w.countries[a.owner].tag])
		if a.location <= 0 or a.location >= w.provinces.size():
			_bad("%s army %d bad location" % [tag, a.id])
		elif a.naval and w.is_land(a.location) and not w.provinces[a.location].coastal:
			_bad("%s fleet %d inland at %d" % [tag, a.id, a.location])
		for u in a.units:
			if is_nan(u.strength) or is_nan(u.morale):
				_bad("%s army %d NaN unit" % [tag, a.id])
	for war in dip.wars:
		if war.attackers.is_empty() or war.defenders.is_empty():
			_bad("%s war %s has an empty side" % [tag, war.name])
		for ci in Array(war.attackers) + Array(war.defenders):
			if not w.countries[ci].exists():
				_bad("%s war %s includes dead %s" % [tag, war.name, w.countries[ci].tag])
