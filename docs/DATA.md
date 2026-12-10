# Data files and the map pipeline

All content is in `game/data`. JSON is UTF-8.

| File | Edited by | Contents |
| --- | --- | --- |
| `map/provinces.png` | generated | province id per pixel: `id = R + G*256` (B is only for visual contrast) |
| `map/provinces.json` | generated | per province: id, key, name, area_km2, pixel center, lat/lon, bbox, coastal, neighbors |
| `map/water.png` | generated | distance-to-coast shading for the sea |
| `map/relief.png` | generated | half-resolution hillshade drawn over the land in every map mode |
| `common/terrain.json` | by hand | terrain types: colour, `production` multiplier, `development_cost` multiplier |
| `common/cultures.json` | generated, then editable | culture groups and cultures (colour, default religion) |
| `common/religions.json` | generated, then editable | religions and religion groups |
| `common/units.json` | by hand | unit types and every military rule (combat, movement, sieges, manpower) |
| `common/realm.json` | by hand | power points, stability, prestige, war exhaustion, technology names and costs |
| `scenarios/1763/military.json` | by hand | starting armies and fleets |
| `scenarios/1763/diplomacy.json` | by hand | starting alliances, subjects and opinions |
| `scenarios/1763/rulers.json` | by hand | rulers on the start date |
| `common/modifiers.json` | by hand | every modifier key: display name, percent or flat, good or bad |
| `common/buildings.json` | by hand | buildings (cost, months, requirements, modifiers, upkeep), slots, starting buildings |
| `common/ideas.json` | by hand | idea groups, idea cost, slot technology levels |
| `common/national_ideas.json` | by hand | national idea sets by tag, with fallbacks by religion group |
| `common/advisors.json` | by hand | advisor types, salaries, candidate pool, surnames |
| `scenarios/1763/ideas.json` | by hand | idea groups held on the start date |
| `events/*.json` | by hand | events: trigger, mean time to happen, options with effects (see `src/core/script_engine.gd`) |
| `decisions/*.json` | by hand | decisions: potential, allow, effects |
| `common/economy.json` | by hand | every economy number: tax/production/trade rates, expenses, loans, development costs |
| `scenarios/1763/setup.json` → `provinces` | generated, then editable | per province: culture, religion, population (thousands), development |
| `scenarios/1763/economy.json` | by hand | starting treasury and debt per country, in months of income |
| `common/countries.json` | by hand | tag, name, adjective, colour, government, `major`, capital hint |
| `scenarios/1763/setup.json` | generated, then editable | start date, owners (`province key → tag`), capitals |

`provinces.png` and `water.png` use Godot's **Keep File** importer so they ship byte-for-byte.
Never let Godot compress or filter the id map.

## Regenerating the map

```
pip install -r tools/mapgen/requirements.txt
# download and unzip into one folder (e.g. ~/ne):
#   https://naciscdn.org/naturalearth/10m/cultural/ne_10m_admin_1_states_provinces.zip
#   https://naciscdn.org/naturalearth/10m/physical/ne_10m_lakes.zip
python3 tools/mapgen/build_map.py --ne-dir ~/ne --out game
python3 tools/mapgen/preview.py game preview.png     # quick political preview, no Godot needed
```

What the pipeline does:

1. Reads Natural Earth's modern first-level regions (states, provinces, counties).
2. Assigns each a 1763 owner with `tools/mapgen/rules_1763.py`.
3. Rasterises them on a Miller projection (8192 px wide, 76°N to 56°S) and carves out big lakes.
4. **Merges** regions under 7,000 km² into a same-owner neighbour (London's boroughs become London).
5. **Splits** provinces over 90,000 km² into pieces of about 60,000 km² (Siberia, the Sahara,
   Canada), then re-applies the owner rules to each piece so lat/lon rules work per piece.
6. Writes stable keys (`adm1_code`, or `adm1_code.N` for split pieces), ids, adjacency, and the
   scenario.

Options: `--width`, `--min-km2`, `--max-km2`, `--split-target-km2`.

### Province data (terrain, culture, religion, development)

```
# also download into the same folder:
#   https://naciscdn.org/naturalearth/50m/raster/SR_50M.zip          (shaded relief)
#   https://naciscdn.org/naturalearth/50m/raster/NE1_50M_SR_W.zip    (land cover colours)
python3 tools/mapgen/build_province_data.py --ne-dir ~/ne --out game
```

* **Terrain** comes from the relief raster's ruggedness (mountains, hills) and the land-cover
  colour (desert, steppe, forest, jungle, tundra, glacier, plains) averaged per province.
* **Culture and religion** come from rules in `tools/mapgen/province_data_1763.py`: a default per
  modern country plus overrides by region name (Wales, Brittany, Quebec, Bohemia, Punjab...).
* **Population** spreads rough 1760s country estimates over provinces weighted by terrain, with
  big cities added on top. **Development** = `0.08 × population(thousands)^0.85`, clamped 1 to 45.
  All of these numbers are estimates; see docs/HISTORICAL_NOTES.md.

### Sea zones

```
# also download into the same folder:
#   https://naciscdn.org/naturalearth/10m/physical/ne_10m_geography_marine_polys.zip
python3 tools/mapgen/build_sea_zones.py --ne-dir ~/ne --out game
```

Run it after `build_map.py`. Water bodies bigger than `--min-sea-px` are split into about
`--zones` zones by weighted k-means (smaller near coasts), named after Natural Earth's marine
areas or the nearest coast. Sea zones take ids after the last land province and are marked
`"sea": true` in provinces.json; adjacency then links ports to their sea zones.

## Changing who owns what

The quickest way is to edit `owners` in `scenarios/1763/setup.json` directly. For changes that
should survive regenerating the map, edit `rules_1763.py`:

* `DEFAULT_BY_ADM0`: whole modern countries → owner
* `NAME_OVERRIDES` via `_set(adm0, [names], tag)`: specific regions
* `SPECIAL`: per-country functions that can use latitude/longitude (e.g. split Texas)
* `RENAMES`: period names for modern regions

Every tag used must exist in `common/countries.json`.

## Adding a country

Add an entry to `countries.json` with a unique three-letter tag, give it provinces in the rules
or the scenario, and re-run the pipeline (or just edit the scenario).
