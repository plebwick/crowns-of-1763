# Roadmap

## v0.1
- [x] World map, 3,646 provinces, 116 nations in 1763 borders
- [x] Province selection, hover, borders, country labels, three map modes
- [x] Main menu, country selection (list + click the map), observer-ready
- [x] Game clock: pause, 5 speeds, months/years, simulation system framework
- [x] Quicksave / load
- [x] Headless tests

## v0.2
- [x] Province data: terrain, culture, religion, population, development
- [x] Map modes: terrain, development, culture, religion; relief shading on every mode
- [x] Economy: tax, production and trade income from development; court, army, navy and
      interest expenses; treasury, tax level, maintenance sliders, loans, bankruptcy
- [x] Develop provinces with money; slow natural growth; simple AI investment

## v0.3
- [x] 349 sea zones generated from Natural Earth (tools/mapgen/build_sea_zones.py)
- [x] Armies (infantry, cavalry, artillery) and fleets (ships of the line, frigates, galleys,
      transports): recruitment, upkeep, manpower, sailors, force limits, reinforcement
- [x] Movement with A* over provinces; armies cross the sea on their own transports
- [x] Battles (dice, fire/shock phases, terrain, morale, combat width), retreats, naval battles
- [x] Forts, sieges, occupation (striped on the map), war score, peace deals, truces
- [x] Diplomacy: opinion, improve relations, alliances, subjects, call to arms, AI wars and peace
- [x] Rulers, stability, prestige, war exhaustion, three kinds of power points, technology
- [x] UI: top bar resources, nation screen with 12 tabs, outliner, army panel, peace screen,
      peace offers, news feed, diplomatic map mode

## v0.4
- [x] ModifierSystem: one registry of bonuses (data/common/modifiers.json); every system reads
      summed values with tooltips that name each source
- [x] Buildings (12 types, data/common/buildings.json): slots by development, construction
      time, upgrades (bastion fort → star fort), forts are buildings, fort maintenance, AI building
- [x] Supply limits and attrition
- [x] Idea groups (12 × 7 ideas + completion bonus), slots from administrative technology,
      national idea sets (traditions, ideas unlocked by group ideas, ambition)
- [x] Advisors (12 types, three seats, yearly candidate pool, salaries)
- [x] Generals and admirals (fire, shock, manoeuvre, siege), recruited for military power
- [x] Events and decisions as data (data/events, data/decisions) with a condition/effect
      script language (ScriptEngine); 38 events of the era, 11 decisions; player event popups
- [x] UI: Court (advisors), Ideas, Decisions tabs; active modifiers; buildings in the province
      panel; commanders and supply in the army panel

## v0.5
- [x] New look: Inter and Caladea fonts (OFL), generated gold-framed panels, 60 vector icons
      drawn at runtime (src/ui/icons.gd), screen vignette
- [x] Map: animated water with coastal shallows, watercolour land wash, realm frontier bands,
      country names curved along each realm's long axis, zoom limited so the map fills the screen
- [x] Top bar with icon resources and tooltips; icon menu (F1-F12) that toggles the nation tabs
- [x] Nation screen docked on the left, province view on the left, never both at once
- [x] Alert icons (events, deficit, war, idle generals, force limits, spare power, empty seats)
- [x] Minimap with icon map-mode buttons (keys 1-7), hover cards, restyled army panel,
      outliner, news feed, event window with a banner, title screen
- [x] Fixes: a country that loses its capital moves it to its best province (was left pointing
      at foreign land); capitals are saved; quicksave moved to Ctrl+S
- [x] tests/soak.gd: 40-year AI run that checks ownership, capitals, armies, wars and money

## Next
- [ ] AI naval invasions and fleet use
- [ ] Trade nodes and goods (replace the flat trade income)
- [ ] Government reforms, estates, heirs (tabs exist as placeholders)
- [ ] Culture acceptance and religious tolerance as player choices
- [ ] Rebels and unrest; revolutions that change governments
- [ ] Mission trees per nation
- [ ] Better province names and finer German/Italian/Indian borders
