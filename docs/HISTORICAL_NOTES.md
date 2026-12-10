# 1763 setup: assumptions and simplifications

The map starts from modern administrative regions, so borders follow modern lines and some
historical states are merged or simplified. These are the main judgment calls, so they're easy to
revisit. Search `GUESS` in `tools/mapgen/rules_1763.py` for the code.

## Deliberate historical choices

* **Start date 16 February 1763**: the day after the Treaty of Hubertusburg; Paris was signed on
  10 February.
* **Britain** holds the Thirteen Colonies, Quebec (south of 49°N), Nova Scotia, Newfoundland,
  Florida, and the newly ceded Caribbean islands. The Ohio Country and the Great Lakes are native
  nations (Pontiac's War starts in May 1763).
* **Louisiana** is Spanish (ceded at Fontainebleau in 1762) although French officials stayed until
  1766.
* **Corsica** is Paoli's independent republic, not Genoa.
* **Native nations** included: Haudenosaunee, Odawa Confederacy, Shawnee, Cherokee, Muscogee,
  Choctaw, Comanche, Lakota, Miskito, Mapuche. Other interiors are unclaimed land.
* **India**: Mughal remnant around Delhi, Marathas, Bengal, Awadh, Hyderabad, Mysore, Carnatic,
  Travancore, Rajputana (one tag for the Rajput states), Sikh misls; British and French trading
  posts are too small to show at this map resolution, except Pondicherry (French).

## Known simplifications

* **Holy Roman Empire** follows modern German Länder, one owner each (e.g. all of
  North Rhine-Westphalia is Cologne; Thuringia is Saxony). Swedish Pomerania is merged into
  Mecklenburg. Small states (Salzburg, Trier, Mainz, Württemberg vs Baden, Anhalt...) are missing.
* **Minorca** (British) is merged into Spain's Balearics. **Gibraltar** is too small to appear.
* **Caucasus khanates** are shown under Persia; Dagestan and Chechnya are unclaimed.
* **Rajputana** and the **Sikh misls** are each one country.
* **Africa and Oceania** are mostly unclaimed apart from the major states listed in countries.json.
* **Province names**: modern names where the source region kept one; split wilderness provinces
  get compass names like "Krasnoyarsk (North II)". These are placeholders.

Natural Earth has only state-level detail for some countries (Germany, US, India, China), so
provinces there are larger than in Europe's France or Italy.

## Province data (v0.2), all estimates
- **Population** uses rough 1760s country totals (e.g. France ~25M, Britain and Ireland ~10M,
  Qing ~200M, Mughal lands ~150M), spread over provinces by terrain, plus large cities
  (London, Paris, Naples, Constantinople, Beijing, Edo, Delhi...). World total ~800M, close to
  common estimates for 1760. Individual provinces can be well off.
- **Culture** follows modern country and region boundaries with 1763 corrections: French
  Quebec and Louisiana, Dutch and German pockets in the colonies are not modelled; native
  cultures in unsettled North America; Wales, Scotland, Ireland, Brittany, Catalonia and
  others are their own cultures.
- **Religion** follows culture by default (Anglican English, Reformed Scots, Dutch and Swiss,
  Catholic Irish, Lutheran north Germans, Orthodox Russians and Balkans, Shia Persians, Sunni
  Turks) with regional overrides, and "Animist" stands in for local traditional beliefs where no
  organised religion dominated (Siberia, inner Africa, Australia, the American interior).
  Mixed regions (Swiss cantons, Dutch Catholics, Indian Muslims outside the Mughal heartland)
  are simplified to one religion per province.
- **Starting finances** (`scenarios/1763/economy.json`): the Seven Years' War belligerents start
  in debt (Britain heaviest, then France, Saxony, Austria, Sweden), Prussia starts debt-free with
  savings, and the Dutch, Venetian and Genoese republics start rich. Other countries start with
  six months of income and no debt.

## Armies, navies and diplomacy (v0.3), all estimates
- **Starting forces** (`scenarios/1763/military.json`) are scaled-down impressions of 1763
  establishments: one regiment stands for 1,000 men, so Prussia's 41 regiments are far smaller
  than its real ~150,000 men. Britain has the largest fleet, France and Spain follow.
- **Alliances**: the Franco-Spanish Family Compact, the Franco-Austrian alliance of 1756 and the
  Anglo-Portuguese alliance. The Russo-Prussian alliance (1764) is left for the game to decide.
- **Subjects**: Hanover in personal union with Britain, Courland a fief of Poland, Crimea a vassal
  and Moldavia and Wallachia tributaries of the Ottomans, Ryukyu a tributary of Japan.
- **Rulers** on the start date are historical; their skill ratings are game estimates.
