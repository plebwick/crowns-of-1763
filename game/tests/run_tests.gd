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
		test_province_data(world)
		test_economy(world)
		test_military(world)
		test_realm_systems(world)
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
	check(w.province_count() - w.land_count() > 250, "sea zones loaded")
	var ports := 0
	for i in w.land_ids():
		for n in w.provinces[i].neighbors:
			if w.is_sea(n):
				ports += 1
				break
	check(ports > 1000, "many provinces border a sea zone (%d)" % ports)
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
	check(w.is_sea(w.province_at(Vector2(100, 1800))), "mid-Pacific is a sea zone")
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
	# losing the capital moves it to another province
	var cap := gbr.capital
	w.set_owner(cap, fra.index, false)
	check(gbr.capital != cap and gbr.capital != 0 and w.provinces[gbr.capital].owner == gbr.index,
		"capital moves when lost")
	w.set_owner(cap, gbr.index, false)
	gbr.capital = cap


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


func test_province_data(w: World) -> void:
	check(w.terrains.size() >= 8 and w.cultures.size() > 100 and w.religions.size() >= 15, "definitions loaded")
	var fra := w.country_by_tag("FRA")
	var gbr := w.country_by_tag("GBR")
	var tur := w.country_by_tag("TUR")
	var qng := w.country_by_tag("QNG")
	check(w.cultures[fra.culture].id == "french", "France is French (%s)" % w.cultures[fra.culture].id)
	check(w.religions[fra.religion].id == "catholic", "France is Catholic")
	check(w.religions[gbr.religion].id == "anglican", "Britain is Anglican")
	check(w.religions[tur.religion].id == "sunni", "Ottomans are Sunni")
	check(w.religions[qng.religion].id == "confucian", "Qing are Confucian")
	var paris := w.get_province(fra.capital)
	check(paris.development >= 20, "Paris is highly developed (%d)" % paris.development)
	var total_pop := 0.0
	var max_dev := 0
	for i in range(1, w.provinces.size()):
		total_pop += w.provinces[i].population
		max_dev = maxi(max_dev, w.provinces[i].development)
	check(total_pop > 600000.0 and total_pop < 1000000.0, "world population plausible (%.0f thousand)" % total_pop)
	check(max_dev <= 45, "development capped")


func test_economy(w: World) -> void:
	var sim := Simulation.create_default(w)
	var eco := sim.get_system(&"economy") as EconomySystem
	check(eco != null, "economy registered")
	var fra := w.country_by_tag("FRA").index
	var gbr := w.country_by_tag("GBR").index
	check(eco.monthly_income(fra) > 10.0, "France has a real income (%.1f)" % eco.monthly_income(fra))
	check(eco.debt[gbr] > 0.0, "Britain starts in debt after the war")
	for c in w.countries:
		if c.exists() and EconomySystem.income_of(eco.ledgers[c.index]) <= 0.0:
			check(false, "%s has income" % c.tag)
			break
	# loans
	var t0 := eco.treasury[fra]
	var d0 := eco.debt[fra]
	check(eco.take_loan(fra), "can borrow")
	check(is_equal_approx(eco.treasury[fra] - t0, eco.debt[fra] - d0), "loan adds equally to treasury and debt")
	check(eco.repay_loan(fra), "can repay")
	# development investment
	var pid := w.country_by_tag("FRA").provinces[0]
	var dev0 := w.provinces[pid].development
	eco.treasury[fra] = 100000.0
	var cost := eco.develop_cost(pid)
	check(eco.develop(fra, pid), "can develop own province")
	check(w.provinces[pid].development == dev0 + 1, "development rises")
	check(is_equal_approx(eco.treasury[fra], 100000.0 - cost), "development is paid for")
	check(not eco.develop(gbr, pid), "cannot develop a foreign province")
	w.provinces[pid].development = dev0
	# tax level changes income
	var inc_normal := eco.monthly_income(fra)
	eco.set_tax_level(fra, EconomySystem.TAX_HIGH)
	check(eco.monthly_income(fra) > inc_normal, "high taxes raise income")
	eco.set_tax_level(fra, EconomySystem.TAX_NORMAL)
	# a month of ticks moves the treasury by the balance
	var bal := eco.monthly_balance(gbr)
	var tr := eco.treasury[gbr]
	eco.on_month(w.date)
	if tr + bal >= 0.0:
		check(absf(eco.treasury[gbr] - (tr + bal)) < 0.5, "month applies the balance")
	# bankruptcy path never leaves negative treasury
	var spa := w.country_by_tag("SPA").index
	eco.treasury[spa] = -1.0e9
	eco.on_month(w.date)
	check(eco.treasury[spa] >= 0.0, "deficits are covered by loans or bankruptcy")
	# save round-trip
	var saved: Dictionary = JSON.parse_string(JSON.stringify(eco.save_state()))
	var eco2 := EconomySystem.new()
	eco2.setup(w)
	eco2.load_state(saved)
	check(absf(eco2.treasury[gbr] - eco.treasury[gbr]) < 0.01 and absf(eco2.debt[gbr] - eco.debt[gbr]) < 0.01,
		"economy state round-trips")
	DataLoader.apply_scenario(w, w.scenario_path)


func _days(sim: Simulation, w: World, n: int) -> void:
	for i in n:
		var f := w.date.advance_day()
		sim.tick(w.date, f)


## Modifiers, buildings, ideas, advisors, leaders, events and decisions.
func test_realm_systems(w: World) -> void:
	DataLoader.apply_scenario(w, w.scenario_path)
	var sim := Simulation.create_default(w)
	var mods := sim.get_system(&"modifiers") as ModifierSystem
	var eco := sim.get_system(&"economy") as EconomySystem
	var mil := sim.get_system(&"military") as MilitarySystem
	var bs := sim.get_system(&"buildings") as BuildingSystem
	var ideas := sim.get_system(&"ideas") as IdeaSystem
	var adv := sim.get_system(&"advisors") as AdvisorSystem
	var ls := sim.get_system(&"leaders") as LeaderSystem
	var ev := sim.get_system(&"events") as EventSystem
	var realm := sim.get_system(&"realm") as RealmSystem
	var gbr := w.country_by_tag("GBR")
	var gi := gbr.index
	w.player = gi
	# modifiers: stored sources add up and expire
	var before := mods.country(gi, &"tax_income")
	mods.add_country(gi, "test", "Test", {"tax_income": 0.5}, 2)
	check(is_equal_approx(mods.country(gi, &"tax_income"), before + 0.5), "country modifier adds up")
	check(mods.country_tooltip(gi, &"tax_income").contains("Test"), "modifier tooltip names its source")
	var inc0: float = eco.compute_ledger(gi)[&"tax"]
	mods.remove_country(gi, "test")
	check(eco.compute_ledger(gi)[&"tax"] < inc0, "tax income follows the modifier")
	mods.add_country(gi, "short", "Short", {"tax_income": 0.1}, 1)
	for i in 40:
		sim.tick(w.date, w.date.advance_day())
	check(not mods.has_country(gi, "short"), "timed modifier expires")
	# buildings: forts are buildings; seeded at capitals
	check(mil.fort_level(gbr.capital) == 2, "London has a star fort")
	check(bs.has_building(gbr.capital, "temple"), "capital starts with a temple")
	var pid := 0
	for p in gbr.provinces:
		if bs.buildings_in(p).is_empty() and w.provinces[p].controller == gi:
			pid = p
			break
	check(pid != 0, "found an empty British province")
	eco.treasury[gi] = 10000.0
	var tax0 := eco.yield_tax[pid]
	check(bs.build(gi, pid, "temple"), "can build a temple")
	check(not bs.can_build(gi, pid, "workshop"), "one construction at a time")
	for m in 13:
		bs.on_month(w.date)
	check(bs.has_building(pid, "temple"), "temple completes")
	check(eco.yield_tax[pid] > tax0 * 1.3, "temple raises local tax (%.2f -> %.2f)" % [tax0, eco.yield_tax[pid]])
	check(eco.compute_ledger(gi)[&"forts"] > 0.0, "forts cost maintenance")
	# ideas
	check(ideas.taken(gi, "maritime") == 7, "Britain starts with maritime ideas complete")
	check(mods.country(gi, &"naval_morale") > 0.2, "maritime and traditions raise naval morale")
	var spare := ""
	for e: Array in ideas.picked[gi]:
		if e[1] < 7:
			spare = e[0]
	realm.power[gi * 3 + ideas.group_kind(spare)] = 999.0
	var n0 := ideas.taken(gi, spare)
	check(ideas.take_idea(gi, spare) and ideas.taken(gi, spare) == n0 + 1, "can adopt an idea")
	# advisors
	var cand: Dictionary = adv.candidates(gi, 0)[0]
	var adm0 := realm.monthly_points(gi, RealmSystem.ADM)
	adv.dismiss(gi, 0)
	var adm1 := realm.monthly_points(gi, RealmSystem.ADM)
	check(adm1 < adm0 or adv.advisor(gi, 0).is_empty(), "dismissing an advisor costs power")
	check(adv.hire(gi, cand), "can hire an advisor")
	check(is_equal_approx(realm.monthly_points(gi, RealmSystem.ADM), adm1 + float(cand["skill"])), "advisor adds skill to monthly power")
	check(eco.compute_ledger(gi)[&"advisors"] > 0.0, "advisors are paid")
	# leaders
	var army := mil.armies_of(gi)[0]
	realm.power[gi * 3 + RealmSystem.MIL] = 500.0
	ls.unassign(army)
	check(ls.ensure_leader(army) and ls.of_army(army) != null, "a general takes command")
	# events and decisions
	check(ev.events.size() >= 30 and ev.decisions.size() >= 10, "events and decisions load (%d, %d)" % [ev.events.size(), ev.decisions.size()])
	ev.pending.clear()
	check(ev.fire_by_id("gbr_war_debts", gi) and ev.pending.size() == 1, "player event waits for an answer")
	var t0 := eco.treasury[gi]
	ev.choose(ev.pending[0], 0)
	check(eco.treasury[gi] > t0 and ev.engine.country_flags[gi].has("colonial_taxation"), "event option applies effects")
	check(ev.engine.check({"has_flag": "colonial_taxation", "year": {">=": 1763}, "not": {"at_war": true}}, gi), "conditions evaluate")
	var dec: Dictionary = {}
	for x in ev.decisions:
		if x["id"] == "royal_academy":
			dec = x
	eco.treasury[gi] = 1000.0
	check(ev.can_take(dec, gi) and ev.take(dec, gi), "decision can be enacted")
	check(mods.has_country(gi, "royal_academy") and not ev.can_take(dec, gi), "decision applies once")
	for e in ev.events:
		for o: Dictionary in e.get("options", []):
			ev.engine.describe(o.get("effects"), gi)
	# save and load the new systems
	var saved := sim.save_state()
	var sim2 := Simulation.create_default(w)
	sim2.load_state(JSON.parse_string(JSON.stringify(saved)))
	var bs2 := sim2.get_system(&"buildings") as BuildingSystem
	var ideas2 := sim2.get_system(&"ideas") as IdeaSystem
	var mods2 := sim2.get_system(&"modifiers") as ModifierSystem
	check(bs2.has_building(pid, "temple"), "buildings survive saving")
	check(ideas2.taken(gi, spare) == n0 + 1, "ideas survive saving")
	check(mods2.has_country(gi, "royal_academy"), "event modifiers survive saving")
	check((sim2.get_system(&"events") as EventSystem).taken.has("GBR:royal_academy"), "decisions survive saving")
	check((sim2.get_system(&"leaders") as LeaderSystem).of_army((sim2.get_system(&"military") as MilitarySystem).get_army(army.id)) != null,
		"leaders survive saving")
	w.player = -1


func test_military(w: World) -> void:
	DataLoader.apply_scenario(w, w.scenario_path)
	var sim := Simulation.create_default(w)
	var mil := sim.get_system(&"military") as MilitarySystem
	var dip := sim.get_system(&"diplomacy") as DiplomacySystem
	var realm := sim.get_system(&"realm") as RealmSystem
	var eco := sim.get_system(&"economy") as EconomySystem
	var gbr := w.country_by_tag("GBR")
	var fra := w.country_by_tag("FRA")
	var prussia := w.country_by_tag("PRU")
	w.player = gbr.index   # keep the AI from giving British troops orders
	check(mil.armies_of(gbr.index).size() == 2 and mil.armies_of(gbr.index, true).size() == 2, "Britain starts with two armies and two fleets")
	check(mil.armies.size() > 100, "every nation has forces (%d stacks)" % mil.armies.size())
	for a in mil.armies:
		if a.naval != w.is_sea(a.location):
			check(false, "%s %s placed on %s" % [w.countries[a.owner].tag, a.name, w.provinces[a.location].name])
			break
	check(eco.ledgers[gbr.index][&"army"] > 5.0 and eco.ledgers[gbr.index][&"navy"] > 5.0, "upkeep comes from real units")
	check(dip.is_allied(fra.index, w.country_by_tag("SPA").index), "Family Compact alliance")
	check(dip.overlord[w.country_by_tag("HAN").index] == gbr.index, "Hanover in union with Britain")
	check(realm.rulers[prussia.index]["name"] == "Frederick II", "Frederick rules Prussia")
	# no access through neutral land
	var paris := fra.capital
	var army := mil.armies_of(gbr.index)[0]
	check(mil.find_path(army, paris).is_empty(), "no route into a neutral nation")
	# war
	var war := dip.declare_war(gbr.index, fra.index)
	check(war != null and dip.at_war(gbr.index, fra.index), "war declared")
	check(war.defenders.has(w.country_by_tag("SPA").index), "Spain joins France")
	check(war.attackers.has(w.country_by_tag("HAN").index), "Hanover follows Britain")
	check(dip.war_block_reason(gbr.index, fra.index) != "", "cannot declare twice")
	var calais := w.province_at(w.pixel_of(1.85, 50.95))
	check(w.provinces[calais].owner == fra.index, "Calais is French")
	var fleet := mil.armies_of(gbr.index, true)[0]
	check(mil.transport_capacity(gbr.index, fleet.location) >= army.units.size(), "Channel Fleet can carry the army")
	check(mil.order_move(army, calais), "army can cross the Channel on transports")
	var crossed_sea := false
	for pid in army.path:
		if w.is_sea(pid):
			crossed_sea = true
	check(crossed_sea, "route goes over a sea zone")
	# siege: clear French troops away, walk in, wait
	for a in mil.armies_at(calais):
		mil.remove_army(a)
	var guard := 0
	while army.location != calais and guard < 60:
		_days(sim, w, 1)
		guard += 1
	check(army.location == calais, "army arrives in Calais (%d days)" % guard)
	_days(sim, w, int(mil.siege_days_needed(calais)) + 20)
	check(w.provinces[calais].controller == gbr.index, "Calais occupied (fort %d)" % mil.fort_level(calais))
	check(dip.demandable(war, 0).has(calais) and dip.province_cost(war, calais) >= 1.0, "occupied Calais can be demanded")
	# battle: drop a French army on top
	var units: Array[Regiment] = []
	for i in 10:
		units.append(Regiment.make(&"infantry"))
	var french := mil.create_army(fra.index, calais, units)
	var before := army.strength() + french.strength()
	_days(sim, w, 1)
	check(mil.battles.size() > 0 or army.battle_id != 0 or not mil.get_army(french.id), "battle starts")
	guard = 0
	while (army.battle_id != 0 or (mil.get_army(french.id) and french.battle_id != 0)) and guard < 60:
		_days(sim, w, 1)
		guard += 1
	check(guard < 60, "battle ends (%d days)" % guard)
	var after := army.strength() + (french.strength() if mil.get_army(french.id) else 0.0)
	check(after < before, "battles cost men")
	check(not mil.get_army(french.id) or french.location != calais or french.retreating, "loser leaves the field")
	# peace
	dip.make_peace(war, 0, [calais])
	check(w.provinces[calais].owner == gbr.index, "peace transfers Calais")
	check(not dip.at_war(gbr.index, fra.index) and dip.has_truce(gbr.index, fra.index), "truce after peace")
	# recruitment
	eco.treasury[gbr.index] = 5000.0
	var n0 := mil.regiment_count(gbr.index, false)
	check(mil.recruit(gbr.index, gbr.capital, &"infantry"), "can recruit in the capital")
	check(not mil.recruit(fra.index, gbr.capital, &"infantry"), "cannot recruit in foreign land")
	_days(sim, w, 31)
	check(mil.regiment_count(gbr.index, false) == n0 + 1, "recruit appears after training")
	# technology
	realm.power[gbr.index * 3 + RealmSystem.MIL] = 999.0
	var lvl := realm.tech_level(gbr.index, RealmSystem.MIL)
	check(realm.buy_tech(gbr.index, RealmSystem.MIL) and realm.tech_level(gbr.index, RealmSystem.MIL) == lvl + 1, "buy military technology")
	# save round trip
	var saved: Dictionary = JSON.parse_string(JSON.stringify(sim.save_state()))
	var sim2 := Simulation.create_default(w)
	sim2.load_state(saved)
	var mil2 := sim2.get_system(&"military") as MilitarySystem
	check(mil2.armies.size() == mil.armies.size(), "armies round-trip (%d vs %d)" % [mil2.armies.size(), mil.armies.size()])
	check((sim2.get_system(&"realm") as RealmSystem).tech_level(gbr.index, RealmSystem.MIL) == lvl + 1, "realm round-trips")
	check((sim2.get_system(&"diplomacy") as DiplomacySystem).has_truce(gbr.index, fra.index), "diplomacy round-trips")
	w.player = -1
	DataLoader.apply_scenario(w, w.scenario_path)
