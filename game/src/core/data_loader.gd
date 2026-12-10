class_name DataLoader
extends RefCounted
## Reads the data files into a World. All game content lives in res://data:
##   data/map/provinces.png      province id per pixel (R + G*256), generated
##   data/map/provinces.json     province definitions and adjacency, generated
##   data/map/water.png          distance-to-coast shading, generated
##   data/common/countries.json  nation definitions, hand-edited
##   data/scenarios/<name>/setup.json  start date, owners, capitals

const MAP_DIR := "res://data/map/"
const COUNTRIES_FILE := "res://data/common/countries.json"
const TERRAIN_FILE := "res://data/common/terrain.json"
const CULTURES_FILE := "res://data/common/cultures.json"
const RELIGIONS_FILE := "res://data/common/religions.json"
const DEFAULT_SCENARIO := "res://data/scenarios/1763/setup.json"


static func read_json(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("Could not read %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return null
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("Invalid JSON in %s" % path)
	return parsed


static func read_png(path: String) -> Image:
	# The PNGs use the "keep" importer so their exact bytes ship with the game;
	# province ids must never be filtered or compressed.
	var bytes := FileAccess.get_file_as_bytes(path)
	var img := Image.new()
	var err := img.load_png_from_buffer(bytes)
	if err != OK:
		push_error("Could not load %s: %s" % [path, error_string(err)])
		return null
	return img


static func load_world(scenario_path: String = DEFAULT_SCENARIO) -> World:
	var t0 := Time.get_ticks_msec()
	var world := World.new()
	_load_definitions(world)
	if not _load_map(world):
		return null
	_load_countries(world)
	if not apply_scenario(world, scenario_path):
		return null
	print("World loaded: %d provinces, %d sea zones, %d countries in %d ms" % [
		world.land_count(), world.province_count() - world.land_count(), world.countries.size(),
		Time.get_ticks_msec() - t0])
	return world


static func _load_map(world: World) -> bool:
	var defs: Variant = read_json(MAP_DIR + "provinces.json")
	if defs == null:
		return false
	world.map_width = int(defs["width"])
	world.map_height = int(defs["height"])
	var proj: Dictionary = defs.get("projection", {})
	world.lat_top = float(proj.get("lat_top", 76.0))
	world.lat_bottom = float(proj.get("lat_bottom", -56.0))
	for d: Dictionary in defs["provinces"]:
		var p := Province.new()
		p.id = int(d["id"])
		p.key = d["key"]
		p.name = d["name"]
		p.source_country = d["adm0"]
		p.area_km2 = int(d["area_km2"])
		p.pixel_count = int(d["pixels"])
		p.center = Vector2(d["center"][0], d["center"][1])
		p.lat = d["lat"]
		p.lon = d["lon"]
		var b: Array = d["bbox"]
		p.bbox = Rect2i(int(b[0]), int(b[1]), int(b[2]) - int(b[0]), int(b[3]) - int(b[1]))
		p.coastal = d["coastal"]
		p.neighbors = PackedInt32Array(d["neighbors"])
		p.terrain = maxi(0, world.def_index("terrain", d.get("terrain", "plains")))
		p.is_sea = d.get("sea", false)
		if p.is_sea and world.sea_start > p.id:
			world.sea_start = p.id
		assert(p.id == world.provinces.size(), "province ids must be contiguous from 1")
		world.provinces.append(p)
		world.key_to_id[p.key] = p.id

	var img := read_png(MAP_DIR + "provinces.png")
	if img == null:
		return false
	if img.get_width() != world.map_width or img.get_height() != world.map_height:
		push_error("provinces.png size does not match provinces.json")
		return false
	img.convert(Image.FORMAT_RG8)
	world.id_image = img
	world.id_bytes = img.get_data()
	world.water_image = read_png(MAP_DIR + "water.png")
	world.relief_image = read_png(MAP_DIR + "relief.png")
	return true


static func _load_definitions(world: World) -> void:
	for spec in [["terrain", TERRAIN_FILE, "terrain", world.terrains],
			["culture", CULTURES_FILE, "cultures", world.cultures],
			["religion", RELIGIONS_FILE, "religions", world.religions]]:
		var data: Variant = read_json(spec[1])
		if data == null:
			continue
		for d: Dictionary in data[spec[2]]:
			var g := GameDef.new()
			g.id = d["id"]
			g.name = d["name"]
			g.color = Color.html(d["color"])
			g.group = d.get("group", "")
			g.data = d
			world.register_def(spec[0], spec[3], g)
	var cul: Variant = read_json(CULTURES_FILE)
	if cul:
		world.culture_groups = cul.get("groups", {})


static func _load_countries(world: World) -> void:
	var data: Variant = read_json(COUNTRIES_FILE)
	for d: Dictionary in data["countries"]:
		var c := Country.new()
		c.index = world.countries.size()
		c.tag = d["tag"]
		c.name = d["name"]
		c.adjective = d.get("adjective", c.name)
		c.color = Color.html(d["color"])
		c.major = d.get("major", false)
		c.government = d.get("government", "monarchy")
		world.countries.append(c)
		world.tag_to_index[c.tag] = c.index


## Resets dynamic state to a scenario's starting position.
static func apply_scenario(world: World, scenario_path: String) -> bool:
	var s: Variant = read_json(scenario_path)
	if s == null:
		return false
	world.scenario_path = scenario_path
	world.scenario_name = s.get("name", "")
	world.scenario_description = s.get("description", "")
	world.start_date = GameDate.parse(s["start_date"])
	world.date = world.start_date.copy()
	for i in range(1, world.provinces.size()):
		world.provinces[i].owner = Province.NO_OWNER
		world.provinces[i].controller = Province.NO_OWNER
	var owners: Dictionary = s["owners"]
	for key: String in owners:
		var pid: int = world.key_to_id.get(key, 0)
		var ci: int = world.tag_to_index.get(owners[key], -1)
		if pid == 0 or ci < 0:
			push_warning("Scenario: unknown province %s or tag %s" % [key, owners[key]])
			continue
		world.provinces[pid].owner = ci
		world.provinces[pid].controller = ci
	var pdata: Dictionary = s.get("provinces", {})
	for key: String in pdata:
		var pid: int = world.key_to_id.get(key, 0)
		if pid == 0:
			continue
		apply_province_state(world, world.provinces[pid], pdata[key])
	world.rebuild_country_index()
	var capitals: Dictionary = s.get("capitals", {})
	for c in world.countries:
		c.capital = world.key_to_id.get(capitals.get(c.tag, ""), 0)
		if c.capital == 0 and c.exists():
			c.capital = c.provinces[0]
		if c.capital:
			c.culture = world.provinces[c.capital].culture
			c.religion = world.provinces[c.capital].religion
	return true


## Applies {culture, religion, development, population} to a province.
## Used for scenario files and save games alike.
static func apply_province_state(world: World, p: Province, d: Dictionary) -> void:
	if d.has("culture"):
		p.culture = maxi(0, world.def_index("culture", d["culture"]))
	if d.has("religion"):
		p.religion = maxi(0, world.def_index("religion", d["religion"]))
	if d.has("development"):
		p.development = maxi(1, int(d["development"]))
	if d.has("population"):
		p.population = float(d["population"])


static func province_state(world: World, p: Province) -> Dictionary:
	return {"culture": world.cultures[p.culture].id, "religion": world.religions[p.religion].id,
		"development": p.development, "population": snappedf(p.population, 0.1)}
