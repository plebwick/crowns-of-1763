class_name Province
extends RefCounted
## One land province. Static geography comes from data/map/provinces.json;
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

# --- dynamic state ---
var owner: int = NO_OWNER       ## country index or NO_OWNER
var controller: int = NO_OWNER  ## who occupies it (differs from owner during wars)


func is_owned() -> bool:
	return owner != NO_OWNER
