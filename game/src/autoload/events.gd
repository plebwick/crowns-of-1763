extends Node
## Global signal bus. UI, map and systems talk through these signals so they
## don't hold references to each other.

# Map interaction
signal province_hovered(province_id: int)
signal province_clicked(province_id: int)
signal province_selected(province_id: int)  ## 0 clears the selection
signal focus_map_on(map_position: Vector2)
signal mapmode_changed(mode: StringName)

# Game flow
signal world_loaded
signal state_changed(state: int)
signal player_changed(country_index: int)
signal country_highlighted(country_index: int)  ## -1 clears

# Time
signal day_passed(date: GameDate)
signal month_passed(date: GameDate)
signal year_passed(date: GameDate)
signal speed_changed(speed: int, paused: bool)

# State changes
signal province_owner_changed(province_id: int, old_owner: int, new_owner: int)
signal province_changed(province_id: int)
signal treasury_changed(country_index: int)
signal country_bankrupt(country_index: int)
