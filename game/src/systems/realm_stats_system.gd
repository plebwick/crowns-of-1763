class_name RealmStatsSystem
extends GameSystem
## Example system: keeps monthly statistics per country (province count and
## land area) and a short history. It shows the pattern future systems follow:
## per-country packed arrays, monthly updates, save/load and a query method.

var province_counts := PackedInt32Array()
var areas := PackedInt64Array()
## Per country: Array of [iso_date, province_count] snapshots, taken each January.
var history: Array = []


func get_id() -> StringName:
	return &"realm_stats"


func setup(w: World) -> void:
	super.setup(w)
	province_counts.resize(world.countries.size())
	areas.resize(world.countries.size())
	history.clear()
	for i in world.countries.size():
		history.append([])
	_recount()


func on_month(_date: GameDate) -> void:
	_recount()


func on_year(date: GameDate) -> void:
	for c in world.countries:
		if c.exists():
			history[c.index].append([date.to_iso(), province_counts[c.index]])


func provinces_of(country_index: int) -> int:
	return province_counts[country_index]


func _recount() -> void:
	for c in world.countries:
		province_counts[c.index] = c.provinces.size()
		areas[c.index] = c.total_area_km2


func save_state() -> Dictionary:
	var h := {}
	for c in world.countries:
		if not history[c.index].is_empty():
			h[c.tag] = history[c.index]
	return {"history": h}


func load_state(data: Dictionary) -> void:
	var h: Dictionary = data.get("history", {})
	for tag: String in h:
		var c := world.country_by_tag(tag)
		if c:
			history[c.index] = h[tag]
	_recount()
