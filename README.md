# Crowns of 1763 (working title)

An original desktop grand strategy game that starts on **16 February 1763**, the day after the
Seven Years' War ends, and runs into the Napoleonic era. History is a starting point rather than a
script: nothing is railroaded.

Version 0.1 is the foundation: the world map with 3,646 provinces and 116 nations in their 1763
borders, the UI shell, the country selection screen, and the running game clock. Economy, diplomacy
and war come next, on top of the system framework described in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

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
| Pause / resume | Space |
| Game speed | `+` / `-`, or the buttons in the top bar |
| Map modes | F1 Political, F2 Terrain, F3 Development, F4 Culture, F5 Religion, F6 Provinces (or the buttons bottom right) |
| Treasury / economy panel | T, or click the money in the top bar |
| Jump to your capital | Home |
| Quicksave | F9 (or from the Esc menu) |
| Menu | Esc |

## Layout

```
game/                 Godot project (open game/project.godot)
  data/               all game content, plain JSON + PNG, moddable
  src/core/           data model: World, Province, Country, GameDate, DataLoader
  src/autoload/       Events (signal bus), Game (flow, save/load), Clock (time)
  src/systems/        simulation systems (economy, war... plug in here)
  src/map/            map renderer, shader, camera, map modes, labels
  src/ui/             menus, top bar, panels, theme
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
