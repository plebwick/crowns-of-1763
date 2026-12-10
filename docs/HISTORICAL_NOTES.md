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
