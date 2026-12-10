# Data files and the map pipeline

All content is in `game/data`. JSON is UTF-8.

| File | Edited by | Contents |
| --- | --- | --- |
| `map/provinces.png` | generated | province id per pixel: `id = R + G*256` (B is only for visual contrast) |
| `map/provinces.json` | generated | per province: id, key, name, area_km2, pixel center, lat/lon, bbox, coastal, neighbors |
| `map/water.png` | generated | distance-to-coast shading for the sea |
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
