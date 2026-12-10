class_name World
extends RefCounted
## The complete game state: map geometry, provinces, countries and the date.
## Everything that changes during play goes through methods here so that
## derived data (country province lists) and signals stay consistent.

signal owner_changed(province_id: int, old_owner: int, new_owner: int)
## A province's development, culture or other state changed.
signal province_changed(province_id: int)
signal treasury_changed(country_index: int)
signal country_bankrupt(country_index: int)

var map_width: int
var map_height: int
## Province id per map pixel, two bytes (low, high) per pixel, row-major.
var id_bytes: PackedByteArray
## The same data as an RG8 image, used to build the GPU texture.
var id_image: Image
var water_image: Image
var relief_image: Image

## Index 0 is a null placeholder so provinces[id] works directly.
var provinces: Array[Province] = [null]
var countries: Array[Country] = []
var tag_to_index := {}
var terrains: Array[GameDef] = []
var cultures: Array[GameDef] = []
var religions: Array[GameDef] = []
var culture_groups := {}   ## group id -> display name
var _def_index := {}       ## "kind:id" -> index
var key_to_id := {}

var scenario_path := ""
var scenario_name := ""
var scenario_description := ""
var start_date: GameDate
## Country index controlled by the player (-1 when observing). Systems use it
## to skip AI decisions for the player.
var player := -1
var date: GameDate


func def_index(kind: String, id: String) -> int:
	return _def_index.get(kind + ":" + id, -1)


func register_def(kind: String, list: Array[GameDef], d: GameDef) -> void:
	d.index = list.size()
	list.append(d)
	_def_index[kind + ":" + d.id] = d.index


## True if a province of this culture counts as "accepted" by the country.
func culture_accepted(country: Country, culture_index: int) -> bool:
	return cultures[culture_index].group == cultures[country.culture].group


func province_count() -> int:
	return provinces.size() - 1


func get_province(id: int) -> Province:
	if id <= 0 or id >= provinces.size():
		return null
	return provinces[id]


func get_country(index: int) -> Country:
	if index < 0 or index >= countries.size():
		return null
	return countries[index]


func country_by_tag(tag: String) -> Country:
	var i: int = tag_to_index.get(tag, -1)
	return get_country(i)


func owner_of(province_id: int) -> Country:
	var p := get_province(province_id)
	return get_country(p.owner) if p else null


## Province id under a map pixel (0 = water/none). x wraps around the globe.
func province_at(pixel: Vector2) -> int:
	var x := posmod(int(floor(pixel.x)), map_width)
	var y := int(floor(pixel.y))
	if y < 0 or y >= map_height:
		return 0
	var i := (y * map_width + x) * 2
	return id_bytes[i] | (id_bytes[i + 1] << 8)


func set_owner(province_id: int, new_owner: int, emit := true) -> void:
	var p := provinces[province_id]
	var old := p.owner
	if old == new_owner:
		return
	if old != Province.NO_OWNER:
		var oc := countries[old]
		var idx := oc.provinces.find(province_id)
		if idx >= 0:
			oc.provinces.remove_at(idx)
		oc.total_area_km2 -= p.area_km2
	p.owner = new_owner
	p.controller = new_owner
	if new_owner != Province.NO_OWNER:
		var nc := countries[new_owner]
		nc.provinces.append(province_id)
		nc.total_area_km2 += p.area_km2
	if emit:
		owner_changed.emit(province_id, old, new_owner)


## Rebuilds every country's province list from province owners.
func rebuild_country_index() -> void:
	for c in countries:
		c.provinces = PackedInt32Array()
		c.total_area_km2 = 0
	for i in range(1, provinces.size()):
		var p := provinces[i]
		if p.owner != Province.NO_OWNER:
			var c := countries[p.owner]
			c.provinces.append(i)
			c.total_area_km2 += p.area_km2


## Countries that own at least one province, majors first then by name.
func living_countries() -> Array[Country]:
	var out: Array[Country] = []
	for c in countries:
		if c.exists():
			out.append(c)
	out.sort_custom(func(a: Country, b: Country) -> bool:
		if a.major != b.major:
			return a.major
		return a.name.naturalnocasecmp_to(b.name) < 0)
	return out
