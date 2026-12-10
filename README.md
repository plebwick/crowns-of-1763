# Crowns of 1763 (working title)

An original desktop grand strategy game that starts on **16 February 1763**, the day after the
Seven Years' War ends, and runs into the Napoleonic era. History is a starting point rather than a
script: nothing is railroaded.

Version 0.5 has the world map (3,646 provinces, 349 sea zones, 116 nations in their 1763
borders), province terrain, culture, religion and development, an economy with buildings, armies
and navies with generals and admirals, supply and attrition, war, sieges and peace treaties,
alliances and subjects, rulers, advisors, stability, prestige, power points, technology, idea
groups and national ideas, events and decisions of the era, an AI that wages its own wars, and a
full nation screen (a few tabs are still placeholders for later systems). Version 0.5 gives it a
new look: a painted-style map with animated water, curved country names, a framed dark-and-gold
interface with vector icons, a left-docked nation screen and province view, alert icons, a
minimap and hover cards. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) and [docs/ROADMAP.md](docs/ROADMAP.md).

## Run it

1. Install [Godot 4.6](https://godotengine.org/download) (the standard build, not .NET).
2. Open Godot, choose **Import**, and select `game/project.godot`.
3. Press **F5** (Run Project).

The first import takes a few seconds while Godot scans the project.

## Controls

| Action | Input |
| --- | --- |
| Pan the map | drag with any mouse button, or W A S D / arrow keys |
| Zoom | mouse wheel (towards the cursor) |
| Select a province | left click |
| Select an army or fleet | left click its counter (shift-click to add more) |
| Move the selection | right click a province or sea zone |
| Nation screen | icon menu under the top bar, or F1 Court, F2 Government, F3 Economy, F4 Trade, F5 Technology, F6 Ideas, F7 Military, F8 Diplomacy, F9 Religion, F10 Subjects, F11 Decisions, F12 Ledger (press again to close); also C, T, M, L |
| Recruit | select one of your provinces; ships need a port |
| Build | select one of your provinces and press Build in the Buildings section |
| Ideas, advisors, decisions | Ideas, Court and Decisions buttons under the top bar |
| Generals | select an army and press Assign leader (or recruit in the Military tab) |
| War and peace | open a foreign nation (click its name in a province) and use the Diplomacy tab |
| Pause / resume | Space |
| Game speed | `+` / `-`, or the buttons in the top bar |
| Map modes | 1 Political, 2 Diplomatic, 3 Terrain, 4 Development, 5 Culture, 6 Religion, 7 Provinces, or the buttons under the minimap |
| Look elsewhere | click or drag on the minimap |
| Alerts | round icons at the top centre; click one to go to the problem |
| Jump to your capital | Home |
| Quicksave | Ctrl+S (or from the Esc menu) |
| Menu | Esc |

## Layout

```
game/                 Godot project (open game/project.godot)
  data/               all game content, plain JSON + PNG, moddable
  src/core/           data model: World, Province, Country, GameDate, DataLoader
  src/autoload/       Events (signal bus), Game (flow, save/load), Clock (time)
  src/systems/        simulation systems: modifiers, realm, ideas, diplomacy, military,
                      economy, buildings, advisors, leaders, events
  src/military/       army, regiment, battle and war data classes
  src/map/            map renderer, shader, camera, map modes, labels
  src/ui/             menus, top bar, panels, theme (src/ui/nation/: nation screen tabs)
  tests/              headless tests and a screenshot tour
tools/mapgen/         Python pipeline that builds the map from Natural Earth data
docs/                 architecture, data formats, historical notes, roadmap
```

## Tests

```
godot --headless --path game --script res://tests/run_tests.gd
```

## Credits

Map geometry derived from [Natural Earth](https://www.naturalearthdata.com/) (public domain).
