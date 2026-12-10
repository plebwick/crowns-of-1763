class_name Province
extends RefCounted
## One land province or sea zone. Static geography comes from data/map/provinces.json;
## dynamic state (owner, controller) comes from the scenario or a save.
##
## Future systems (economy, population, war) should keep their own per-province
## state in packed arrays indexed by province id rather than adding fields here,
## so each system stays self-contained and iterates cache-friendly data.

const NO_OWNER := -1

# --- static geography ---
var id: int
var key: String          ## stable identifier used by scenario and save files
var name: String
var source_country: String  ## modern country code of the source region (for tools/debugging)
var area_km2: int
var pixel_count: int
var center: Vector2      ## map pixel coordinates
var lat: float
var lon: float
var bbox: Rect2i
var coastal: bool
var neighbors: PackedInt32Array
var terrain: int = 0      ## index into World.terrains
var is_sea := false       ## sea zone (navies sail here); ids from World.sea_start on

# --- dynamic state ---
var owner: int = NO_OWNER       ## country index or NO_OWNER
var controller: int = NO_OWNER  ## who occupies it (differs from owner during wars)
var culture: int = 0            ## index into World.cultures
var religion: int = 0           ## index into World.religions
var development: int = 1        ## economic weight of the province, 1..
var population: float = 0.0     ## thousands of people


func is_owned() -> bool:
	return owner != NO_OWNER
