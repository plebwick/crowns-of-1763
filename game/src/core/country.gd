class_name Country
extends RefCounted
## A nation. Static definition from data/common/countries.json, runtime
## state (provinces, capital) maintained by World.

var index: int           ## position in World.countries; used everywhere at runtime
var tag: String          ## three-letter id used in data files
var name: String
var adjective: String
var color: Color
var major: bool
var government: String

var capital: int = 0     ## province id, 0 if none
var culture: int = 0     ## primary culture (index), from the capital at game start
var religion: int = 0    ## state religion (index), from the capital at game start
var provinces: PackedInt32Array = PackedInt32Array()
var total_area_km2: int = 0


func total_development(world: World) -> int:
	var d := 0
	for pid in provinces:
		d += world.provinces[pid].development
	return d


func exists() -> bool:
	return not provinces.is_empty()


func government_label() -> String:
	return government.replace("_", " ").capitalize()
