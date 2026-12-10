# Architecture

Engine: **Godot 4.6, GDScript, GL Compatibility renderer** (runs on older GPUs; the game is 2D).

## Principles

1. **Data-driven.** Provinces, countries and the scenario are files in `game/data`. Nothing about
   1763 is hard-coded in scripts, so new scenarios (say, 1789) or mods are data changes.
2. **One source of truth.** `World` holds all game state. Changes go through its methods
   (`World.set_owner`) so derived data (each country's province list) never goes stale.
3. **Systems, not god objects.** Each mechanic (economy, population, diplomacy, war) is a
   `GameSystem` with its own state and calendar hooks. Systems don't reach into each other.
4. **Signals for decoupling.** The map and the UI listen to `Events`. Neither knows the other exists.
5. **Scale.** The design targets ~4,000 provinces, ~150 countries and daily ticks at high speed.

## Runtime structure

```
Main (scene root, src/main.gd)
├── MapView (Node2D)        3 Sprite2Ds sharing one ShaderMaterial (east-west wrap)
│   └── CountryLabels       country names, re-rasterised at screen size
├── MapCamera (Camera2D)    zoom to cursor, drag/keys pan, wraps around the globe
└── CanvasLayer → UiRoot    MainMenu, CountrySelect, TopBar, ProvincePanel,
                            MapmodeBar, PauseMenu, HoverTooltip

Autoloads
  Events   global signal bus
  Game     World + Simulation, game state machine, save/load
  Clock    advances the date at speed 1-5 and ticks the Simulation
```

Flow: `LOADING → MAIN_MENU → COUNTRY_SELECT → PLAYING` (see `Game.State`).

## Data model (`src/core`)

| Class | Role |
| --- | --- |
| `World` | provinces (index = id, 0 unused), countries (index), lookups, date, the id map |
| `Province` | static geography (name, area, neighbours, coastal) + owner/controller |
| `Country` | tag, name, colour, government, capital, province list (maintained by World) |
| `GameDate` | Gregorian calendar value with leap years, `advance_day()` returns month/year flags |
| `DataLoader` | reads JSON/PNG into a World and applies a scenario |

Runtime code refers to countries by **index** and provinces by **id** (ints). Files and saves
refer to them by **tag** and **key** (strings) so they survive regenerating the map or reordering
the country list.

## Simulation (`src/systems`)

```gdscript
class_name EconomySystem extends GameSystem
var treasury := PackedFloat64Array()        # per country index
func get_id() -> StringName: return &"economy"
func setup(w): super.setup(w); treasury.resize(w.countries.size())
func on_month(date): ...                     # collect taxes
func save_state() -> Dictionary: ...
func load_state(d: Dictionary) -> void: ...
```

Register it in `Simulation.create_default()`; the order of `add()` calls is the tick order.
Per-province or per-country state lives in packed arrays indexed by id/index: compact and fast
to iterate. `RealmStatsSystem` is a working example. Save games store each system's
`save_state()` under its id.

`EconomySystem` (`src/systems/economy_system.gd`) is the first real system. It caches each
province's monthly tax, production and trade yield in packed arrays and refreshes one province
when its development, owner or tax level changes; each month it only sums those per country into
a ledger, applies the balance to the treasury, and borrows (or goes bankrupt) when the treasury
goes negative. Every number comes from `data/common/economy.json`. UI reads it through
`Game.economy()`.

Systems in tick order (`Simulation.create_default`): **ModifierSystem**, **RealmSystem** (rulers,
power, stability, prestige, war exhaustion, technology), **IdeaSystem**, **DiplomacySystem**
(opinion, alliances, subjects, truces, wars, war score, peace, AI war and peace),
**MilitarySystem** (armies and fleets, recruitment, A* movement, battles, sieges, supply and
attrition, manpower, AI orders), **EconomySystem**, **BuildingSystem**, **AdvisorSystem**,
**LeaderSystem**, **EventSystem** and **RealmStatsSystem**.

### Modifiers: how bonuses flow

Nothing hard-codes where a bonus comes from. `ModifierSystem` sums named sources into keys
listed in `data/common/modifiers.json` (`tax_income`, `land_morale`, `local_fort`...). Systems
contribute in two ways:

* **providers**: a callable `func(ci) -> [{label, values}]` (or per province) registered at setup.
  RealmSystem provides stability/prestige/technology sources, IdeaSystem ideas, AdvisorSystem
  advisors, BuildingSystem buildings (province scope). Call `mods.mark_country(ci)` /
  `mark_province(pid)` when your sources change; country totals are rebuilt monthly anyway.
* **stored sources**: `mods.add_country(ci, id, label, values, months)` for events and
  decisions; they expire on their own and are saved.

Readers call `mods.country(ci, &"key")` or `mods.province(pid, &"key")`, and the UI calls
`country_tooltip()` to show every source. To add a new kind of bonus: add the key to
modifiers.json and read it where it matters. To add a new source of bonuses: register a provider.

### Events and decisions

`EventSystem` loads every file in `data/events/` and `data/decisions/`. Conditions and effects are
JSON evaluated by `ScriptEngine` (`src/core/script_engine.gd`, documented at the top of the file).
New content needs no code; a new condition or effect is one `match` branch there.

### Other system notes

* Economy expense lines from other systems use `EconomySystem.expense_providers` (advisors, forts).
* `Simulation.detach_systems()` drops world-signal connections of a previous simulation (new game,
  load, tests) so old systems stop reacting.
* The nation screen's newer tabs are `NationTab` subclasses in `src/ui/nation/`; register a tab in
  `CountryWindow.tab_classes`.
They are linked to each other by plain references set in `create_default`, never through
autoloads, so the headless tests can run them without the UI. Armies, battles and wars are
small data classes in `src/military/`. Systems report news with `World.message`, which `Game`
keeps as a log and relays to `Events.message`.

Performance today: a game year with every nation's AI takes about 0.9-1.1 s headless
(roughly 1.5-2 ms per day), well inside the 40 days per second of the fastest speed. Speed 5 runs 40 days per
second, capped at 10 days per frame so a slow frame can't snowball.

## User interface (`src/ui`)

* `UiTheme` holds the palette, fonts (`assets/fonts`, OFL) and every shared widget: generated
  gradient frames (`frame()`), buttons, sections, bars, flags (`flag_texture()`), icon buttons.
  Change the look there, not in individual panels.
* `Icons` draws vector icons at runtime from signed-distance shapes and caches them:
  `Icons.tex("coins", 18, color)`. Add an icon as one `match` branch; buildings.json names icons.
* Layout (`main.gd`): top bar, icon menu (`MenuRibbon`, F1-F12) and alerts (`AlertBar`) at the
  top; the nation screen (`CountryWindow`) and province view share the left side and close each
  other; outliner on the right; minimap and map modes (`MapmodeBar` + `Minimap`) bottom right;
  army panel bottom left; news feed bottom centre. `PANEL_TOP` sets where left panels start.
* Alerts are rules in `AlertBar._collect()`: each returns an icon, colour, tooltip and action.

## Map rendering (`src/map`)

* `data/map/provinces.png` stores a **province id per pixel** (red + green×256). It is loaded
  once into an RG8 texture (8192×3621) and kept in RAM for picking.
* The shader looks up each pixel's colour and owner in two small **lookup textures** (256 wide,
  one texel per province). Changing a map mode or a province's owner rewrites a few texels, not
  the 30-megapixel map.
* Borders are computed in the shader by comparing ids **one screen pixel** apart, so they stay
  crisp at every zoom. Country borders appear where the owner differs; province borders fade
  out when zoomed far out.
* Picking is a memory read: `World.province_at(pos)`.
* Map modes are functions `Province → Color` in `MapModes`. Add a mode by adding a branch.
* The owner LUT also stores each province's occupier, and the shader stripes occupied land in the
  occupier's colour (from a small per-country colour LUT).
* `UnitLayer` draws army and fleet counters, paths, battles and siege bars with `_draw()` at a
  constant screen size, and answers which counter is under the mouse.

## Adding things later

* **Economy:** done in v0.2 (see above). Trade nodes, goods and buildings will add new ledger
  lines and yield arrays to `EconomySystem` or sit in their own systems that it reads.
* **War:** done in v0.3; generals, supply and attrition in v0.4.
* **Naval:** sea zones are ids after the land provinces (`World.sea_start`); the shader draws any
  id from `sea_start` as water and uses the colour LUT alpha to tint sea zones if a mode wants to.
* **Events and decisions:** done in v0.4 (see above). Missions could reuse the same conditions
  and effects.
