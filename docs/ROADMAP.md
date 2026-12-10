# Roadmap

## v0.1 (this version)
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

## Next
- [ ] Generals and admirals, attrition and supply limits
- [ ] AI naval invasions and fleet use
- [ ] Trade nodes and goods (replace the flat trade income)
- [ ] Buildings (forts the player can build, workshops, docks)
- [ ] Idea groups, government reforms, estates, advisors, heirs (tabs exist as placeholders)
- [ ] Culture acceptance and religious tolerance as player choices
- [ ] Events and decisions as data (colonial unrest, revolutions) with emergent triggers
- [ ] Better province names and finer German/Italian/Indian borders
