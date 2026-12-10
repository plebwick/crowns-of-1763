"""1763 province attributes: culture, religion and population density.

Like rules_1763.py, these are readable rules keyed on the modern region a
province came from. Each function gets a `src` dict:
    {adm0, name, region, lat, lon, owner}
and returns an id. Edit freely, then re-run build_province_data.py.
"""
import colorsys

# ---------------------------------------------------------------------------
# Religions: id -> (name, group, colour)
# ---------------------------------------------------------------------------
RELIGIONS = {
    "catholic": ("Catholic", "christian", "#e8d27a"),
    "protestant": ("Lutheran", "christian", "#4f7fc9"),
    "reformed": ("Reformed", "christian", "#7a5fb8"),
    "anglican": ("Anglican", "christian", "#c4526a"),
    "orthodox": ("Orthodox", "christian", "#d98c3f"),
    "miaphysite": ("Miaphysite", "christian", "#b06a3a"),
    "sunni": ("Sunni", "muslim", "#3f9a4f"),
    "shia": ("Shia", "muslim", "#2f6e5a"),
    "ibadi": ("Ibadi", "muslim", "#7fb06a"),
    "hindu": ("Hindu", "dharmic", "#e0733a"),
    "sikh": ("Sikh", "dharmic", "#d9a33a"),
    "theravada": ("Theravada Buddhist", "eastern", "#e0b85a"),
    "mahayana": ("Mahayana Buddhist", "eastern", "#c7a06a"),
    "vajrayana": ("Vajrayana Buddhist", "eastern", "#b5634a"),
    "confucian": ("Confucian", "eastern", "#9e3a3a"),
    "shinto": ("Shinto", "eastern", "#d9637a"),
    "animist": ("Animist", "folk", "#8a7a5a"),
    "native": ("Native Faith", "folk", "#a08a6a"),
}

# ---------------------------------------------------------------------------
# Cultures, grouped. Colours are generated from the group hue.
# group id -> (group name, hue 0..1, [(culture id, name, default religion)])
# ---------------------------------------------------------------------------
CULTURE_GROUPS = {
    "british": ("British", 0.00, [
        ("english", "English", "anglican"), ("scottish", "Scottish", "reformed"),
        ("welsh", "Welsh", "anglican"), ("irish", "Irish", "catholic"),
        ("anglo_american", "Anglo-American", "protestant")]),
    "french": ("French", 0.62, [
        ("french", "French", "catholic"), ("occitan", "Occitan", "catholic"),
        ("breton", "Breton", "catholic"), ("walloon", "Walloon", "catholic"),
        ("quebecois", "Canadien", "catholic")]),
    "iberian": ("Iberian", 0.12, [
        ("castilian", "Castilian", "catholic"), ("andalusian", "Andalusian", "catholic"),
        ("catalan", "Catalan", "catholic"), ("galician", "Galician", "catholic"),
        ("basque", "Basque", "catholic"), ("portuguese", "Portuguese", "catholic"),
        ("criollo", "Criollo", "catholic"), ("brazilian", "Brazilian", "catholic")]),
    "italian": ("Italian", 0.30, [
        ("piedmontese", "Piedmontese", "catholic"), ("lombard", "Lombard", "catholic"),
        ("venetian", "Venetian", "catholic"), ("ligurian", "Ligurian", "catholic"),
        ("tuscan", "Tuscan", "catholic"), ("roman", "Roman", "catholic"),
        ("neapolitan", "Neapolitan", "catholic"), ("sicilian", "Sicilian", "catholic"),
        ("sardinian", "Sardinian", "catholic"), ("corsican", "Corsican", "catholic"),
        ("maltese", "Maltese", "catholic")]),
    "german": ("German", 0.08, [
        ("prussian", "Prussian", "protestant"), ("low_saxon", "Low Saxon", "protestant"),
        ("saxon", "Saxon", "protestant"), ("rhenish", "Rhenish", "catholic"),
        ("hessian", "Hessian", "reformed"), ("swabian", "Swabian", "protestant"),
        ("bavarian", "Bavarian", "catholic"), ("austrian", "Austrian", "catholic"),
        ("swiss", "Swiss", "reformed"), ("dutch", "Dutch", "reformed"),
        ("flemish", "Flemish", "catholic"), ("cape_dutch", "Cape Dutch", "reformed")]),
    "scandinavian": ("Scandinavian", 0.55, [
        ("danish", "Danish", "protestant"), ("norwegian", "Norwegian", "protestant"),
        ("swedish", "Swedish", "protestant"), ("icelandic", "Icelandic", "protestant")]),
    "finno_ugric": ("Finno-Ugric", 0.48, [
        ("finnish", "Finnish", "protestant"), ("estonian", "Estonian", "protestant"),
        ("hungarian", "Hungarian", "catholic"), ("sami", "Sami", "protestant"),
        ("komi", "Permian", "orthodox")]),
    "baltic": ("Baltic", 0.40, [
        ("lithuanian", "Lithuanian", "catholic"), ("latvian", "Latvian", "protestant")]),
    "west_slavic": ("West Slavic", 0.88, [
        ("polish", "Polish", "catholic"), ("czech", "Czech", "catholic"),
        ("slovak", "Slovak", "catholic")]),
    "east_slavic": ("East Slavic", 0.36, [
        ("russian", "Russian", "orthodox"), ("ruthenian", "Ruthenian", "orthodox"),
        ("belarusian", "Belarusian", "orthodox"), ("cossack", "Cossack", "orthodox")]),
    "south_slavic": ("South Slavic", 0.70, [
        ("slovene", "Slovene", "catholic"), ("croatian", "Croatian", "catholic"),
        ("serbian", "Serbian", "orthodox"), ("bosniak", "Bosniak", "sunni"),
        ("bulgarian", "Bulgarian", "orthodox")]),
    "balkan": ("Balkan", 0.18, [
        ("greek", "Greek", "orthodox"), ("albanian", "Albanian", "sunni"),
        ("romanian", "Romanian", "orthodox")]),
    "caucasian": ("Caucasian", 0.95, [
        ("georgian", "Georgian", "orthodox"), ("armenian", "Armenian", "miaphysite"),
        ("circassian", "Circassian", "sunni"), ("chechen", "Vainakh", "sunni"),
        ("avar", "Dagestani", "sunni")]),
    "turkic": ("Turkic", 0.45, [
        ("turkish", "Turkish", "sunni"), ("azeri", "Azeri", "shia"),
        ("tatar", "Tatar", "sunni"), ("bashkir", "Bashkir", "sunni"),
        ("kazakh", "Kazakh", "sunni"), ("uzbek", "Uzbek", "sunni"),
        ("turkmen", "Turkmen", "sunni"), ("kyrgyz", "Kyrgyz", "sunni"),
        ("uyghur", "Uyghur", "sunni"), ("yakut", "Yakut", "animist"),
        ("siberian", "Siberian", "animist")]),
    "mongolic": ("Mongolic", 0.16, [
        ("mongol", "Mongol", "vajrayana"), ("kalmyk", "Kalmyk", "vajrayana"),
        ("buryat", "Buryat", "vajrayana")]),
    "arab": ("Arab", 0.25, [
        ("maghrebi", "Maghrebi", "sunni"), ("egyptian", "Egyptian", "sunni"),
        ("levantine", "Levantine", "sunni"), ("iraqi", "Mesopotamian", "sunni"),
        ("bedouin", "Bedouin", "sunni"), ("hejazi", "Hejazi", "sunni"),
        ("yemeni", "Yemeni", "sunni"), ("omani", "Omani", "ibadi"),
        ("sudanese", "Sudanese", "sunni"), ("hassaniya", "Hassaniya", "sunni")]),
    "berber": ("Berber", 0.10, [
        ("berber", "Amazigh", "sunni"), ("tuareg", "Tuareg", "sunni")]),
    "iranian": ("Iranian", 0.33, [
        ("persian", "Persian", "shia"), ("kurdish", "Kurdish", "sunni"),
        ("luri", "Luri", "shia"), ("pashtun", "Pashtun", "sunni"),
        ("baloch", "Baloch", "sunni"), ("tajik", "Tajik", "sunni"),
        ("khorasani", "Khorasani", "shia")]),
    "indian": ("Indian", 0.06, [
        ("hindustani", "Hindustani", "hindu"), ("bengali", "Bengali", "hindu"),
        ("bihari", "Bihari", "hindu"), ("oriya", "Odia", "hindu"),
        ("marathi", "Marathi", "hindu"), ("gujarati", "Gujarati", "hindu"),
        ("rajput", "Rajasthani", "hindu"), ("punjabi", "Punjabi", "sikh"),
        ("kashmiri", "Kashmiri", "sunni"), ("sindhi", "Sindhi", "sunni"),
        ("pahari", "Pahari", "hindu"), ("assamese", "Assamese", "hindu"),
        ("nepali", "Nepali", "hindu"), ("gondi", "Gond", "animist")]),
    "dravidian": ("Dravidian", 0.02, [
        ("telugu", "Telugu", "hindu"), ("kannada", "Kannada", "hindu"),
        ("tamil", "Tamil", "hindu"), ("malayali", "Malayali", "hindu"),
        ("sinhala", "Sinhalese", "theravada")]),
    "east_asian": ("East Asian", 0.97, [
        ("han", "Han", "confucian"), ("cantonese", "Cantonese", "confucian"),
        ("min", "Min", "confucian"), ("manchu", "Manchu", "confucian"),
        ("korean", "Korean", "confucian"), ("japanese", "Japanese", "shinto"),
        ("ryukyuan", "Ryukyuan", "shinto"), ("ainu", "Ainu", "animist"),
        ("tibetan", "Tibetan", "vajrayana"), ("zhuang", "Zhuang", "animist"),
        ("hui", "Hui", "sunni")]),
    "southeast_asian": ("Southeast Asian", 0.42, [
        ("burmese", "Burmese", "theravada"), ("shan", "Shan", "theravada"),
        ("mon", "Mon", "theravada"), ("thai", "Thai", "theravada"),
        ("lao", "Lao", "theravada"), ("khmer", "Khmer", "theravada"),
        ("vietnamese", "Vietnamese", "mahayana"), ("malay", "Malay", "sunni"),
        ("javanese", "Javanese", "sunni"), ("bugis", "Bugis", "sunni"),
        ("dayak", "Dayak", "animist"), ("filipino", "Filipino", "catholic"),
        ("moro", "Moro", "sunni"), ("papuan", "Papuan", "animist"),
        ("balinese", "Balinese", "hindu")]),
    "west_african": ("West African", 0.28, [
        ("wolof", "Wolof", "sunni"), ("mande", "Mande", "sunni"),
        ("fulani", "Fulani", "sunni"), ("mossi", "Mossi", "animist"),
        ("akan", "Akan", "animist"), ("fon", "Fon", "animist"),
        ("yoruba", "Yoruba", "animist"), ("edo", "Edo", "animist"),
        ("igbo", "Igbo", "animist"), ("hausa", "Hausa", "sunni"),
        ("kanuri", "Kanuri", "sunni"), ("songhai", "Songhai", "sunni"),
        ("kru", "Kru", "animist"), ("sara", "Sara", "animist")]),
    "central_african": ("Central African", 0.52, [
        ("kongo", "Kongo", "catholic"), ("mbundu", "Mbundu", "animist"),
        ("luba", "Luba", "animist"), ("bantu_forest", "Mongo", "animist"),
        ("fang", "Fang", "animist"), ("ovimbundu", "Ovimbundu", "animist")]),
    "east_african": ("East African", 0.15, [
        ("amhara", "Amhara", "miaphysite"), ("tigray", "Tigrayan", "miaphysite"),
        ("oromo", "Oromo", "animist"), ("somali", "Somali", "sunni"),
        ("afar", "Afar", "sunni"), ("swahili", "Swahili", "sunni"),
        ("nilotic", "Nilotic", "animist"), ("nubian", "Nubian", "sunni"),
        ("fur", "Fur", "sunni"), ("baganda", "Ganda", "animist")]),
    "southern_african": ("Southern African", 0.20, [
        ("nguni", "Nguni", "animist"), ("sotho", "Sotho", "animist"),
        ("shona", "Shona", "animist"), ("khoisan", "Khoisan", "animist"),
        ("malagasy", "Malagasy", "animist"), ("makua", "Makua", "animist")]),
    "north_american": ("North American", 0.07, [
        ("iroquoian", "Haudenosaunee", "native"), ("algonquian", "Anishinaabe", "native"),
        ("shawnee", "Shawnee", "native"), ("cree", "Cree", "native"),
        ("cherokee", "Cherokee", "native"), ("muskogean", "Muskogee", "native"),
        ("choctaw", "Choctaw", "native"), ("siouan", "Lakota", "native"),
        ("comanche", "Comanche", "native"), ("apache", "Apache", "native"),
        ("pueblo", "Pueblo", "native"), ("caddo", "Caddo", "native"),
        ("salish", "Salish", "native"), ("athabaskan", "Dene", "native"),
        ("inuit", "Inuit", "native"), ("californian", "Californian", "native"),
        ("shoshone", "Shoshone", "native"), ("tlingit", "Tlingit", "native")]),
    "meso_american": ("Mesoamerican", 0.11, [
        ("nahua", "Nahua", "catholic"), ("maya", "Maya", "catholic"),
        ("zapotec", "Zapotec", "catholic"), ("chichimec", "Chichimec", "native"),
        ("miskito", "Miskito", "native"), ("afro_caribbean", "Afro-Caribbean", "catholic")]),
    "south_american": ("South American", 0.22, [
        ("quechua", "Quechua", "catholic"), ("aymara", "Aymara", "catholic"),
        ("guarani", "Guarani", "catholic"), ("tupi", "Tupi", "native"),
        ("amazonian", "Amazonian", "native"), ("mapuche", "Mapuche", "native"),
        ("patagonian", "Tehuelche", "native"), ("chaco", "Chaco", "native"),
        ("muisca", "Muisca", "catholic")]),
    "oceanian": ("Oceanian", 0.58, [
        ("aboriginal", "Aboriginal", "animist"), ("maori", "Maori", "animist"),
        ("polynesian", "Polynesian", "animist"), ("melanesian", "Melanesian", "animist"),
        ("micronesian", "Micronesian", "animist")]),
}


def culture_table():
    """id -> dict(name, group, group_name, religion, color)"""
    out = {}
    for gid, (gname, hue, members) in CULTURE_GROUPS.items():
        n = len(members)
        for i, (cid, cname, rel) in enumerate(members):
            t = i / max(1, n - 1)
            r, g, b = colorsys.hsv_to_rgb((hue + (t - 0.5) * 0.06) % 1.0,
                                          0.35 + 0.35 * ((i * 7) % n) / max(1, n - 1),
                                          0.55 + 0.4 * t)
            out[cid] = {"name": cname, "group": gid, "group_name": gname, "religion": rel,
                        "color": "#%02x%02x%02x" % (int(r * 255), int(g * 255), int(b * 255))}
    return out


# ---------------------------------------------------------------------------
# Culture rules
# ---------------------------------------------------------------------------
CULTURE_BY_ADM0 = {
    "GBR": "english", "IRL": "irish", "IMN": "english", "JEY": "english", "GGY": "english",
    "GIB": "castilian", "FRA": "french", "MCO": "ligurian", "AND": "catalan",
    "ESP": "castilian", "PRT": "portuguese", "NLD": "dutch", "BEL": "flemish", "LUX": "walloon",
    "LIE": "swiss", "CHE": "swiss", "AUT": "austrian", "CZE": "czech", "SVK": "slovak",
    "HUN": "hungarian", "SVN": "slovene", "HRV": "croatian", "SRB": "serbian", "BIH": "bosniak",
    "MNE": "serbian", "ALB": "albanian", "MKD": "bulgarian", "KOS": "albanian", "BGR": "bulgarian",
    "GRC": "greek", "CYP": "greek", "CYN": "turkish", "ESB": "greek", "WSB": "greek",
    "TUR": "turkish", "MDA": "romanian", "ROU": "romanian",
    "DNK": "danish", "NOR": "norwegian", "ISL": "icelandic", "FRO": "norwegian", "GRL": "inuit",
    "SWE": "swedish", "ALD": "swedish", "FIN": "finnish", "EST": "estonian", "LVA": "latvian",
    "LTU": "lithuanian", "BLR": "belarusian", "POL": "polish", "UKR": "ruthenian", "RUS": "russian",
    "DEU": "saxon", "ITA": "neapolitan", "MLT": "maltese", "SMR": "roman", "VAT": "roman",
    "GEO": "georgian", "ARM": "armenian", "AZE": "azeri",
    "IRQ": "iraqi", "SYR": "levantine", "LBN": "levantine", "ISR": "levantine", "PSX": "levantine",
    "JOR": "bedouin", "IRN": "persian", "AFG": "pashtun", "KAZ": "kazakh", "UZB": "uzbek",
    "TKM": "turkmen", "TJK": "tajik", "KGZ": "kyrgyz", "SAU": "bedouin", "YEM": "yemeni",
    "OMN": "omani", "ARE": "bedouin", "QAT": "bedouin", "BHR": "bedouin", "KWT": "bedouin",
    "IND": "hindustani", "PAK": "punjabi", "BGD": "bengali", "NPL": "nepali", "BTN": "tibetan",
    "LKA": "sinhala", "MDV": "sinhala", "CHN": "han", "TWN": "min", "HKG": "cantonese",
    "MAC": "cantonese", "MNG": "mongol", "KOR": "korean", "PRK": "korean", "JPN": "japanese",
    "MMR": "burmese", "THA": "thai", "LAO": "lao", "KHM": "khmer", "VNM": "vietnamese",
    "MYS": "malay", "SGP": "malay", "BRN": "malay", "IDN": "malay", "TLS": "papuan",
    "PHL": "filipino", "PNG": "papuan",
    "MAR": "maghrebi", "DZA": "maghrebi", "TUN": "maghrebi", "LBY": "maghrebi", "EGY": "egyptian",
    "SDN": "sudanese", "SDS": "nilotic", "ETH": "amhara", "ERI": "tigray", "DJI": "afar",
    "SOM": "somali", "SOL": "somali", "KEN": "nilotic", "UGA": "baganda", "TZA": "swahili",
    "RWA": "luba", "BDI": "luba", "COD": "bantu_forest", "COG": "kongo", "GAB": "fang",
    "GNQ": "fang", "CMR": "fang", "CAF": "sara", "TCD": "sara", "NER": "hausa", "NGA": "hausa",
    "BEN": "fon", "TGO": "fon", "GHA": "akan", "CIV": "kru", "LBR": "kru", "SLE": "mande",
    "GIN": "fulani", "GNB": "mande", "SEN": "wolof", "GMB": "wolof", "MRT": "hassaniya",
    "SAH": "hassaniya", "MLI": "mande", "BFA": "mossi", "AGO": "mbundu", "ZMB": "luba",
    "MWI": "makua", "MOZ": "makua", "ZWE": "shona", "BWA": "sotho", "NAM": "khoisan",
    "ZAF": "nguni", "LSO": "sotho", "SWZ": "nguni", "MDG": "malagasy", "COM": "swahili",
    "MUS": "malagasy", "SYC": "swahili", "CPV": "portuguese", "STP": "portuguese", "SHN": "english",
    "USA": "anglo_american", "CAN": "cree", "MEX": "nahua", "GTM": "maya", "BLZ": "maya",
    "SLV": "nahua", "HND": "maya", "NIC": "criollo", "CRI": "criollo", "PAN": "criollo",
    "CUB": "criollo", "DOM": "criollo", "PRI": "criollo", "HTI": "afro_caribbean",
    "JAM": "afro_caribbean", "BHS": "anglo_american", "BMU": "anglo_american",
    "COL": "criollo", "VEN": "criollo", "ECU": "quechua", "PER": "quechua", "BOL": "aymara",
    "PRY": "guarani", "URY": "criollo", "ARG": "criollo", "CHL": "criollo", "BRA": "brazilian",
    "GUY": "afro_caribbean", "SUR": "afro_caribbean", "FLK": "patagonian",
    "AUS": "aboriginal", "NZL": "maori", "FJI": "melanesian", "SLB": "melanesian",
    "VUT": "melanesian", "NCL": "melanesian", "FSM": "micronesian", "PLW": "micronesian",
    "MHL": "micronesian", "KIR": "micronesian", "NRU": "micronesian", "GUM": "micronesian",
    "MNP": "micronesian",
}

CULTURE_BY_NAME = {}


def _c(adm0, names, cul):
    for n in names:
        CULTURE_BY_NAME[(adm0, n)] = cul


# British Isles
_c("GBR", ["Highland", "Moray", "Aberdeenshire", "Aberdeen", "Angus", "Dundee", "Perthshire and Kinross",
           "Fife", "Stirling", "Falkirk", "Clackmannanshire", "West Lothian", "Edinburgh", "Midlothian",
           "East Lothian", "Scottish Borders", "Dumfries and Galloway", "South Ayrshire", "North Ayshire",
           "East Ayrshire", "Inverclyde", "Renfrewshire", "East Renfrewshire", "West Dunbartonshire",
           "East Dunbartonshire", "Glasgow", "North Lanarkshire", "South Lanarkshire", "Argyll and Bute",
           "Eilean Siar", "Orkney", "Shetland Islands"], "scottish")
_c("GBR", ["Flintshire", "Wrexham", "Powys", "Monmouthshire", "Newport", "Cardiff", "Vale of Glamorgan",
           "Bridgend", "Neath Port Talbot", "Swansea", "Carmarthenshire", "Pembrokeshire", "Ceredigion",
           "Gwynedd", "Conwy", "Denbighshire", "Anglesey", "Caerphilly", "Rhondda, Cynon, Taff",
           "Blaenau Gwent", "Torfaen", "Merthyr Tydfil"], "welsh")
_c("GBR", ["Fermanagh", "Newry and Mourne", "Armagh", "Dungannon", "Strabane", "Derry"], "irish")
# France
_c("FRA", ["Finistère", "Côtes-d'Armor", "Morbihan"], "breton")
_c("FRA", ["Haute-Corse", "Corse-du-Sud"], "corsican")
_c("FRA", ["Pyrénées-Orientales"], "catalan")
_c("FRA", ["Pyrénées-Atlantiques"], "basque")
_c("FRA", ["Bas-Rhin", "Haute-Rhin", "Moselle"], "rhenish")
_c("FRA", ["Nord"], "flemish")
_c("FRA", ["Savoie", "Haute-Savoie"], "piedmontese")
_c("FRA", ["Alpes-Maritimes"], "ligurian")
_c("FRA", ["Martinique", "Guadeloupe", "La Réunion", "Guyane française"], "afro_caribbean")
_c("FRA", ["Mayotte"], "swahili")
# Belgium
_c("BEL", ["Hainaut", "Namur", "Luxembourg", "Liege", "Walloon Brabant"], "walloon")
_c("NLD", ["Bonaire", "St. Eustatius", "Saba"], "afro_caribbean")
_c("CHE", ["Genève", "Vaud", "Neuchâtel", "Jura", "Fribourg"], "french")
_c("CHE", ["Ticino"], "lombard")
# Iberia
_c("ESP", ["Barcelona", "Tarragona", "Lérida", "Gerona", "Baleares", "Valencia", "Castellón",
           "Alicante"], "catalan")
_c("ESP", ["La Coruña", "Lugo", "Orense", "Pontevedra"], "galician")
_c("ESP", ["Gipuzkoa", "Bizkaia", "Álava", "Navarra"], "basque")
_c("ESP", ["Sevilla", "Cádiz", "Huelva", "Córdoba", "Jaén", "Granada", "Málaga", "Almería", "Murcia"],
   "andalusian")
_c("ESP", ["Ceuta", "Melilla"], "castilian")
_c("ESP", ["Santa Cruz de Tenerife", "Las Palmas"], "castilian")
# Italy by region
_ITALY_REGIONS = {
    "Piemonte": "piedmontese", "Valle d'Aosta": "piedmontese", "Lombardia": "lombard",
    "Veneto": "venetian", "Friuli-Venezia Giulia": "venetian", "Trentino-Alto Adige": "venetian",
    "Liguria": "ligurian", "Emilia-Romagna": "lombard", "Toscana": "tuscan", "Umbria": "roman",
    "Marche": "roman", "Lazio": "roman", "Abruzzo": "neapolitan", "Molise": "neapolitan",
    "Campania": "neapolitan", "Apulia": "neapolitan", "Basilicata": "neapolitan",
    "Calabria": "neapolitan", "Sicily": "sicilian", "Sardegna": "sardinian",
}
_c("ITA", ["Bozen"], "austrian")
# Germany
_c("DEU", ["Brandenburg", "Berlin", "Mecklenburg-Vorpommern"], "prussian")
_c("DEU", ["Niedersachsen", "Bremen", "Hamburg", "Schleswig-Holstein", "Sachsen-Anhalt"], "low_saxon")
_c("DEU", ["Sachsen", "Thüringen"], "saxon")
_c("DEU", ["Nordrhein-Westfalen", "Rheinland-Pfalz", "Saarland"], "rhenish")
_c("DEU", ["Hessen"], "hessian")
_c("DEU", ["Baden-Württemberg"], "swabian")
_c("DEU", ["Bayern"], "bavarian")
# Central Europe
_c("POL", ["Silesian", "Lower Silesian", "Opole", "Lubusz", "West Pomeranian", "Warmian-Masurian"],
   "prussian")
_c("ROU", ["Harghita", "Covasna"], "hungarian")
_c("SVK", [], "slovak")
_c("SRB", ["Severno-Backi", "Zapadno-Backi", "Južno-Backi"], "hungarian")
_c("UKR", ["Crimea"], "tatar")
_c("UKR", ["Kherson", "Zaporizhzhya", "Mykolayiv", "Odessa"], "tatar")
_c("UKR", ["Dnipropetrovs'k", "Donets'k", "Luhans'k"], "cossack")
_c("UKR", ["Transcarpathia"], "ruthenian")
_c("FIN", ["Lapland"], "sami")
_c("GRC", ["Anatoliki Makedonia kai Thraki"], "turkish")
_c("BGR", [], "bulgarian")
_c("MKD", [], "bulgarian")
_c("GEO", ["Abkhazia"], "circassian")
_c("ARM", [], "armenian")
# Russia
_c("RUS", ["Crimea", "Sevastopol", "Tatarstan", "Astrakhan'"], "tatar")
_c("RUS", ["Krasnodar", "Adygey", "Karachay-Cherkess", "Kabardin-Balkar"], "circassian")
_c("RUS", ["North Ossetia", "Ingush", "Chechnya"], "chechen")
_c("RUS", ["Dagestan"], "avar")
_c("RUS", ["Kalmyk"], "kalmyk")
_c("RUS", ["Bashkortostan", "Orenburg"], "bashkir")
_c("RUS", ["Rostov", "Volgograd"], "cossack")
_c("RUS", ["Komi", "Udmurt", "Perm'", "Mariy-El", "Mordovia", "Chuvash", "Nenets", "Karelia"], "komi")
_c("RUS", ["Buryat", "Chita"], "buryat")
_c("RUS", ["Sakha (Yakutia)"], "yakut")
_c("RUS", ["Tuva", "Gorno-Altay", "Khakass", "Yamal-Nenets", "Khanty-Mansiy", "Krasnoyarsk", "Evenk",
           "Taymyr", "Maga Buryatdan", "Chukchi Autonomous Okrug", "Kamchatka", "Koryak", "Sakhalin",
           "Khabarovsk", "Amur", "Yevrey", "Primor'ye", "Irkutsk", "Tomsk"], "siberian")
_c("RUS", ["Kaliningrad"], "prussian")
# Middle East / Central Asia
_c("TUR", ["Van", "Hakkari", "Sirnak", "Mardin", "Batman", "Siirt", "Bitlis", "Mus", "Bingöl",
           "Diyarbakir", "Tunceli", "Agri", "Iğdir", "Sanliurfa", "Adiyaman"], "kurdish")
_c("TUR", ["Kars", "Ardahan", "Artvin"], "armenian")
_c("TUR", ["Hatay", "Kilis"], "levantine")
_c("IRQ", ["Dihok", "Arbil", "As-Sulaymaniyah", "Sulaymaniyah", "Ninawa", "Kirkuk", "Erbil", "Duhok"],
   "kurdish")
_c("IRN", ["West Azarbaijan", "East Azarbaijan", "Ardebil", "Zanjan"], "azeri")
_c("IRN", ["Kordestan", "Kermanshah", "Ilam"], "kurdish")
_c("IRN", ["Lorestan", "Kohgiluyeh and Buyer Ahmad", "Chahar Mahall and Bakhtiari"], "luri")
_c("IRN", ["Sistan and Baluchestan"], "baloch")
_c("IRN", ["Razavi Khorasan", "North Khorasan", "South Khorasan"], "khorasani")
_c("IRN", ["Khuzestan"], "iraqi")
_c("AFG", ["Badakhshan", "Takhar", "Kunduz", "Balkh", "Parwan", "Kapisa", "Bamyan", "Hirat", "Samangan",
           "Baghlan", "Panjshir"], "tajik")
_c("AFG", ["Jawzjan", "Faryab", "Sari Pul"], "uzbek")
_c("AFG", ["Nimroz"], "baloch")
_c("PAK", ["Sind"], "sindhi")
_c("PAK", ["Baluchistan"], "baloch")
_c("PAK", ["K.P.", "F.A.T.A."], "pashtun")
_c("PAK", ["Azad Kashmir", "Northern Areas"], "kashmiri")
_c("UZB", ["Karakalpakstan"], "kazakh")
_c("SAU", ["Makkah", "Al Madinah", "Tabuk", "Al Bahah"], "hejazi")
_c("SAU", ["Jizan", "`Asir", "Najran"], "yemeni")
_c("SYR", [], "levantine")
_c("CHN", ["Xinjiang"], "uyghur")
_c("CHN", ["Xizang", "Qinghai"], "tibetan")
_c("CHN", ["Inner Mongol"], "mongol")
_c("CHN", ["Heilongjiang", "Jilin", "Liaoning"], "manchu")
_c("CHN", ["Guangdong", "Hainan"], "cantonese")
_c("CHN", ["Guangxi"], "zhuang")
_c("CHN", ["Fujian"], "min")
_c("CHN", ["Ningxia"], "hui")
_c("JPN", ["Hokkaidō"], "ainu")
_c("JPN", ["Okinawa"], "ryukyuan")
# South Asia
_INDIA = {
    "West Bengal": "bengali", "Bihar": "bihari", "Jharkhand": "bihari", "Odisha": "oriya",
    "Maharashtra": "marathi", "Goa": "marathi", "Gujarat": "gujarati",
    "Dadra and Nagar Haveli and Daman and Diu": "gujarati", "Rajasthan": "rajput",
    "Punjab": "punjabi", "Haryana": "hindustani", "Chandigarh": "punjabi",
    "Jammu and Kashmir": "kashmiri", "Ladakh": "tibetan", "Himachal Pradesh": "pahari",
    "Uttarakhand": "pahari", "Assam": "assamese", "Arunachal Pradesh": "assamese",
    "Meghalaya": "assamese", "Nagaland": "assamese", "Manipur": "assamese", "Mizoram": "assamese",
    "Tripura": "bengali", "Sikkim": "tibetan", "Telangana": "telugu", "Andhra Pradesh": "telugu",
    "Karnataka": "kannada", "Tamil Nadu": "tamil", "Puducherry": "tamil", "Kerala": "malayali",
    "Lakshadweep": "malayali", "Chhattisgarh": "gondi", "Andaman and Nicobar": "papuan",
}
_c("LKA", ["Yāpanaya", "Kilinŏchchi", "Mulativ", "Mannārama", "Vavuniyāva", "Trikuṇāmalaya",
           "Maḍakalapuva"], "tamil")
# Southeast Asia
_c("MMR", ["Shan", "Kayah"], "shan")
_c("MMR", ["Mon", "Kayin", "Tanintharyi"], "mon")
_c("THA", ["Yala", "Pattani", "Narathiwat", "Satun"], "malay")
_c("MYS", ["Sabah", "Sarawak"], "dayak")
_c("IDN", ["Jawa Tengah", "Jawa Timur", "Yogyakarta", "Jawa Barat", "Jakarta Raya", "Banten"], "javanese")
_c("IDN", ["Sulawesi Selatan", "Sulawesi Barat", "Sulawesi Tenggara"], "bugis")
_c("IDN", ["Kalimantan Barat", "Kalimantan Tengah", "Kalimantan Timur"], "dayak")
_c("IDN", ["Papua", "Papua Barat", "Maluku", "Maluku Utara", "Nusa Tenggara Timur"], "papuan")
_c("IDN", ["Bali", "Nusa Tenggara Barat"], "balinese")
_c("PHL", ["Sulu", "Tawi-Tawi", "Basilan", "Lanao del Sur", "Maguindanao", "Cotabato"], "moro")
# Africa
_c("MAR", [], "maghrebi")
_c("DZA", ["Tamanghasset", "Illizi", "Adrar"], "tuareg")
_c("LBY", ["Ghat", "Murzuq"], "tuareg")
_c("SDN", ["Central Darfur", "Southern Darfur", "North Darfur", "Western Darfur", "Eastern Darfur"], "fur")
_c("SDN", ["Northern", "River Nile"], "nubian")
_c("EGY", ["Aswan"], "nubian")
_c("ETH", ["Tigray"], "tigray")
_c("ETH", ["Oromiya", "Southern Nations, Nationalities and Peoples", "Benshangul-Gumaz", "Gambela Peoples"],
   "oromo")
_c("ETH", ["Somali", "Dire Dawa", "Harari People"], "somali")
_c("ETH", ["Afar"], "afar")
_c("KEN", ["Coast"], "swahili")
_c("KEN", ["North-Eastern"], "somali")
_c("NGA", ["Oyo", "Ogun", "Osun", "Kwara", "Ekiti", "Ondo", "Lagos"], "yoruba")
_c("NGA", ["Edo", "Delta"], "edo")
_c("NGA", ["Anambra", "Imo", "Abia", "Enugu", "Ebonyi", "Rivers", "Bayelsa", "Akwa Ibom", "Cross River"],
   "igbo")
_c("NGA", ["Borno", "Yobe"], "kanuri")
_c("NGA", ["Adamawa", "Taraba", "Gombe"], "fulani")
_c("MLI", ["Timbuktu", "Gao", "Kidal"], "songhai")
_c("NER", ["Agadez"], "tuareg")
_c("NER", ["Tillabéri", "Niamey", "Dosso"], "songhai")
_c("TCD", ["Kanem", "Lac", "Barh El Gazel"], "kanuri")
_c("SEN", ["Kédougou", "Tambacounda", "Kolda", "Matam"], "fulani")
_c("ZAF", ["Western Cape"], "cape_dutch")
_c("ZAF", ["Northern Cape"], "khoisan")
_c("ZAF", ["Free State", "Gauteng", "North West", "Limpopo"], "sotho")
_c("AGO", ["Zaire", "Uíge", "Cabinda"], "kongo")
_c("AGO", ["Huambo", "Bié", "Benguela", "Huíla", "Cuanza Sul"], "ovimbundu")
_c("COD", ["Bas-Congo", "Kongo-Central", "Kinshasa City", "Bandundu"], "kongo")
_c("COD", ["Katanga", "Kasaï-Oriental", "Kasaï-Occidental"], "luba")
_c("TZA", ["Mwanza", "Kagera", "Geita", "Mara", "Simiyu", "Shinyanga"], "baganda")
_c("MOZ", ["Maputo", "Gaza", "Inhambane"], "nguni")
_c("MOZ", ["Manica", "Sofala", "Tete"], "shona")
# Americas
_c("CAN", ["Québec"], "quebecois")
_c("CAN", ["Nova Scotia", "New Brunswick", "Prince Edward Island"], "quebecois")
_c("CAN", ["Newfoundland and Labrador"], "english")
_c("CAN", ["Nunavut"], "inuit")
_c("CAN", ["British Columbia"], "salish")
_c("CAN", ["Yukon", "Northwest Territories"], "athabaskan")
_c("CAN", ["Ontario"], "algonquian")
_c("MEX", ["Yucatán", "Campeche", "Quintana Roo", "Tabasco", "Chiapas"], "maya")
_c("MEX", ["Oaxaca", "Guerrero"], "zapotec")
_c("MEX", ["Sonora", "Chihuahua", "Coahuila", "Nuevo León", "Tamaulipas", "Durango", "Sinaloa",
           "Baja California", "Baja California Sur", "Zacatecas", "San Luis Potosí", "Nayarit"], "chichimec")
_c("MEX", ["Distrito Federal", "Jalisco", "Guanajuato", "Querétaro", "Aguascalientes"], "criollo")
_c("NIC", ["Atlántico Norte", "Atlántico Sur"], "miskito")
_c("HND", ["Gracias a Dios"], "miskito")
_c("BOL", ["Beni", "Pando", "Santa Cruz"], "amazonian")
_c("PER", ["Loreto", "Ucayali", "Madre de Dios", "Lima", "Lima Province"], "criollo")
_c("COL", ["Amazonas", "Vaupés", "Guainía", "Caquetá", "Putumayo", "Guaviare", "Vichada"], "amazonian")
_c("COL", ["Cundinamarca", "Boyacá", "Bogota"], "muisca")
_c("ECU", ["Guayas", "Pichincha"], "criollo")
_c("ECU", ["Orellana", "Pastaza", "Napo", "Sucumbios", "Morona Santiago", "Zamora Chinchipe"], "amazonian")
_c("VEN", ["Amazonas", "Bolívar", "Delta Amacuro"], "amazonian")
_c("BRA", ["Amazonas", "Acre", "Rondônia", "Roraima", "Amapá", "Pará", "Mato Grosso", "Tocantins"],
   "amazonian")
_c("BRA", ["Rio Grande do Sul", "Paraná", "Santa Catarina", "Mato Grosso do Sul"], "guarani")
_c("ARG", ["Formosa", "Chaco"], "chaco")
_c("ARG", ["Misiones", "Corrientes"], "guarani")
_c("ARG", ["Neuquén", "Río Negro", "Chubut", "Santa Cruz", "Tierra del Fuego", "La Pampa"], "patagonian")
_c("CHL", ["La Araucanía", "Bío-Bío", "Los Ríos", "Ñuble"], "mapuche")
_c("CHL", ["Aisén del General Carlos Ibáñez del Campo", "Magallanes y Antártica Chilena"], "patagonian")


def _usa(src):
    n, lat, lon = src["name"], src["lat"], src["lon"]
    colonies = {"New Hampshire", "Massachusetts", "Rhode Island", "Connecticut", "New Jersey",
                "Pennsylvania", "Delaware", "Maryland", "Virginia", "North Carolina",
                "South Carolina", "Georgia", "District of Columbia", "Maine", "Vermont"}
    if n in colonies:
        return "anglo_american"
    if n == "New York":
        return "iroquoian" if src["owner"] == "IRO" else "anglo_american"
    table = {
        "Florida": "muskogean", "Michigan": "algonquian", "Wisconsin": "algonquian",
        "Minnesota": "siouan", "Indiana": "algonquian", "Illinois": "algonquian",
        "Ohio": "shawnee", "Kentucky": "shawnee", "West Virginia": "shawnee", "Tennessee": "cherokee",
        "Alabama": "muskogean", "Mississippi": "choctaw", "Louisiana": "french",
        "Arkansas": "caddo", "Missouri": "siouan", "Iowa": "siouan", "Texas": "comanche",
        "Oklahoma": "comanche", "Kansas": "comanche", "Colorado": "comanche",
        "Nebraska": "siouan", "South Dakota": "siouan", "North Dakota": "siouan",
        "Montana": "siouan", "Wyoming": "shoshone", "Idaho": "shoshone", "Utah": "shoshone",
        "Nevada": "shoshone", "New Mexico": "pueblo", "Arizona": "apache",
        "California": "californian", "Oregon": "salish", "Washington": "salish",
        "Alaska": "tlingit", "Hawaii": "polynesian",
    }
    if n == "Texas" and lat < 31.5:
        return "criollo"
    if n == "Alaska" and lat > 62:
        return "inuit"
    return table.get(n, "algonquian")


def _can(src):
    if src["name"] == "Québec" and src["lat"] > 49:
        return "cree"
    if src["name"] == "Newfoundland and Labrador" and src["lon"] < -60:
        return "inuit"
    if src["name"] in ("Manitoba", "Saskatchewan", "Alberta", "Ontario") and src["lat"] > 57:
        return "athabaskan" if src["name"] != "Ontario" else "cree"
    if src["name"] in ("Québec", "Nunavut", "Northwest Territories") and src["lat"] > 60:
        return "inuit"
    key = (src["adm0"], src["name"])
    return CULTURE_BY_NAME.get(key, "cree")


def culture_of(src):
    adm0, name = src["adm0"], src["name"]
    if adm0 == "USA":
        return _usa(src)
    if adm0 == "CAN":
        return _can(src)
    if adm0 == "ITA" and (adm0, name) not in CULTURE_BY_NAME:
        return _ITALY_REGIONS.get(src["region"], "neapolitan")
    if adm0 == "IND":
        return _INDIA.get(name, "hindustani")
    if adm0 == "LVA" and src["lon"] >= 26.0:
        return "latvian"
    if adm0 == "RUS":
        if (adm0, name) in CULTURE_BY_NAME:
            return CULTURE_BY_NAME[(adm0, name)]
        return "siberian" if src["lon"] > 66 and src["lat"] > 50 else "russian"
    if adm0 == "KAZ" and src["lat"] > 53.5:
        return "russian"
    if adm0 == "AUS":
        return "aboriginal"
    if (adm0, name) in CULTURE_BY_NAME:
        return CULTURE_BY_NAME[(adm0, name)]
    if adm0 in CULTURE_BY_ADM0:
        return CULTURE_BY_ADM0[adm0]
    # fallbacks for small territories, by location
    lat, lon = src["lat"], src["lon"]
    if -100 < lon < -55 and 8 < lat < 27:
        return "afro_caribbean"
    if lon > 130 or lon < -120:
        return "polynesian" if lat < 0 or lon < -120 else "micronesian"
    if 40 < lon < 80 and lat < 0:
        return "swahili"
    return "polynesian"


# ---------------------------------------------------------------------------
# Religion: culture default, then overrides
# ---------------------------------------------------------------------------
RELIGION_BY_NAME = {}


def _r(adm0, names, rel):
    for n in names:
        RELIGION_BY_NAME[(adm0, n)] = rel


_r("DEU", ["Nordrhein-Westfalen", "Rheinland-Pfalz", "Saarland", "Bayern"], "catholic")
_r("DEU", ["Hessen"], "reformed")
_r("NLD", ["Noord-Brabant", "Limburg"], "catholic")
_r("CHE", ["Lucerne", "Uri", "Schwyz", "Obwalden", "Nidwalden", "Zug", "Fribourg", "Solothurn", "Ticino",
           "Valais", "Jura", "Appenzell Innerrhoden"], "catholic")
_r("HUN", ["Hajdú-Bihar", "Debrecen", "Szabolcs-Szatmár-Bereg", "Nyíregyháza"], "reformed")
_r("ROU", ["Cluj", "Alba", "Sibiu", "Brasov", "Mures", "Bistrita-Nasaud", "Hunedoara", "Salaj",
           "Maramures", "Satu Mare", "Bihor", "Arad", "Timis", "Caras-Severin"], "orthodox")
_r("ROU", ["Harghita", "Covasna"], "reformed")
_r("UKR", ["L'viv", "Ternopil'", "Ivano-Frankivs'k"], "catholic")  # Uniate, simplified
_r("BLR", ["Grodno", "Brest"], "catholic")
_r("LVA", [], "protestant")
_r("ALB", ["Gjirokastër", "Korçë", "Berat", "Vlorë"], "orthodox")
_r("BIH", ["Republika Srpska"], "orthodox")
_r("LBN", ["Mount Lebanon", "North Lebanon"], "catholic")  # Maronites
_r("IRQ", ["Baghdad", "Al-Basrah", "Karbala'", "An-Najaf", "Babil", "Al-Qadisiyah", "Dhi-Qar",
           "Maysan", "Al-Muthannia", "Wasit", "Basrah", "Najaf"], "shia")
_r("YEM", ["Sana'a", "Amanat Al Asimah", "Sa`dah", "Amran", "Hajjah", "Dhamar", "Al Mahwit", "Al Jawf",
           "Raymah"], "shia")  # Zaydi, simplified
_r("BHR", [], "shia")
_r("AZE", [], "shia")
_r("EGY", ["Asyut", "Suhag", "Qena", "Al Minya"], "sunni")
_r("IND", ["Jammu and Kashmir"], "sunni")
_r("IND", ["Delhi"], "sunni")
_r("IND", ["Ladakh", "Sikkim", "Arunachal Pradesh"], "vajrayana")
_r("BGD", ["Dhaka", "Chittagong", "Rajshahi", "Khulna", "Barisal", "Sylhet", "Rangpur"], "sunni")
_r("PAK", ["Punjab"], "sunni")
_r("NPL", [], "hindu")
_r("BTN", [], "vajrayana")
_r("LAO", [], "theravada")
_r("MNG", [], "vajrayana")
_r("KOR", [], "confucian")
_r("VNM", [], "mahayana")
_r("PHL", ["Sulu", "Tawi-Tawi", "Basilan", "Lanao del Sur", "Maguindanao", "Cotabato"], "sunni")
_r("ETH", ["Somali", "Afar", "Harari People", "Dire Dawa"], "sunni")
_r("ERI", ["Semenawi Keyih Bahri", "Debubawi Keyih Bahri", "Gash Barka", "Anseba"], "sunni")
_r("NGA", ["Kwara"], "sunni")
_r("IRL", [], "catholic")
_r("GBR", ["Derry", "Strabane", "Fermanagh", "Dungannon", "Armagh", "Newry and Mourne"], "catholic")
_r("GBR", ["Belfast", "Carrickfergus", "Newtownabbey", "North Down", "Ards", "Larne", "Antrim",
           "Ballymena", "Lisburn", "Down", "Craigavon", "Banbridge", "Ballymoney", "Coleraine",
           "Limavady", "Magherafelt", "Cookstown", "Moyle", "Castlereagh"], "reformed")
_r("USA", ["Pennsylvania", "New Jersey", "New York", "Delaware"], "protestant")
_r("USA", ["Massachusetts", "Connecticut", "New Hampshire", "Maine", "Vermont", "Rhode Island"], "reformed")
_r("USA", ["Maryland"], "catholic")
_r("USA", ["Virginia", "North Carolina", "South Carolina", "Georgia", "District of Columbia"], "anglican")
_r("USA", ["Louisiana", "Texas", "New Mexico", "Florida"], "catholic")


def religion_of(src, culture, cultures):
    adm0, name = src["adm0"], src["name"]
    if (adm0, name) in RELIGION_BY_NAME:
        return RELIGION_BY_NAME[(adm0, name)]
    if adm0 == "IRL":
        return "catholic"
    if adm0 == "AZE":
        return "shia"
    if adm0 == "BTN":
        return "vajrayana"
    if adm0 == "MNG":
        return "vajrayana"
    if adm0 == "LVA":
        return "catholic" if src["lon"] >= 26.0 else "protestant"
    # colonial America: native cultures inside Spanish/Portuguese realms are Catholic
    rel = cultures[culture]["religion"]
    if rel == "native" and src["owner"] in ("SPA", "POR", "FRA"):
        return "catholic"
    if adm0 == "PHL":
        return "catholic"
    return rel


# ---------------------------------------------------------------------------
# Population density, people per km^2, around 1763 (rough regional estimates)
# ---------------------------------------------------------------------------
DENSITY_BY_ADM0 = {
    # Western Europe
    "GBR": 45, "IRL": 38, "IMN": 30, "JEY": 80, "GGY": 80, "FRA": 46, "BEL": 75, "NLD": 60,
    "LUX": 40, "CHE": 38, "DEU": 40, "AUT": 30, "CZE": 40, "ITA": 55, "MLT": 300, "SMR": 100,
    "ESP": 18, "PRT": 30, "AND": 20, "MCO": 100,
    # North / East Europe
    "DNK": 18, "NOR": 2.3, "SWE": 4.5, "FIN": 1.8, "ISL": 0.5, "FRO": 3, "EST": 8, "LVA": 9,
    "LTU": 12, "POL": 22, "BLR": 9, "UKR": 12, "RUS": 9, "HUN": 15, "SVK": 22, "SVN": 30,
    "HRV": 22, "SRB": 12, "BIH": 11, "MNE": 10, "ALB": 12, "MKD": 12, "KOS": 12, "BGR": 13,
    "GRC": 15, "ROU": 12, "MDA": 10, "CYP": 15, "CYN": 15,
    # Middle East / Central Asia
    "TUR": 12, "GEO": 9, "ARM": 9, "AZE": 8, "IRQ": 3, "SYR": 8, "LBN": 30, "ISR": 15, "PSX": 20,
    "JOR": 2, "IRN": 3.5, "AFG": 5, "PAK": 18, "KAZ": 0.4, "UZB": 6, "TKM": 0.6, "TJK": 4,
    "KGZ": 2, "SAU": 0.6, "YEM": 7, "OMN": 1.5, "ARE": 0.8, "QAT": 0.5, "BHR": 30, "KWT": 2,
    # South / East Asia
    "IND": 48, "BGD": 95, "NPL": 20, "BTN": 4, "LKA": 18, "CHN": 30, "TWN": 20, "HKG": 40,
    "MAC": 300, "MNG": 0.4, "KOR": 70, "PRK": 45, "JPN": 80, "MMR": 6, "THA": 6, "LAO": 3,
    "KHM": 5, "VNM": 25, "MYS": 2, "SGP": 5, "BRN": 2, "IDN": 7, "TLS": 10, "PHL": 6, "PNG": 2,
    # Africa
    "MAR": 7, "DZA": 1.2, "TUN": 6, "LBY": 0.3, "EGY": 4, "SDN": 1.5, "SDS": 2, "ETH": 6,
    "ERI": 4, "DJI": 1, "SOM": 1.5, "SOL": 1.5, "KEN": 3, "UGA": 9, "TZA": 3, "RWA": 25,
    "BDI": 25, "COD": 3, "COG": 2, "GAB": 1, "GNQ": 3, "CMR": 4, "CAF": 2, "TCD": 1, "NER": 1.2,
    "NGA": 14, "BEN": 9, "TGO": 9, "GHA": 7, "CIV": 4, "LBR": 3, "SLE": 5, "GIN": 4, "GNB": 5,
    "SEN": 6, "GMB": 8, "MRT": 0.3, "SAH": 0.1, "MLI": 1.5, "BFA": 6, "AGO": 1.5, "ZMB": 1.2,
    "MWI": 6, "MOZ": 2.5, "ZWE": 2, "BWA": 0.3, "NAM": 0.2, "ZAF": 1, "LSO": 4, "SWZ": 5,
    "MDG": 2, "COM": 30, "MUS": 15, "SYC": 1, "CPV": 12, "STP": 12, "SHN": 10,
    # Americas
    "USA": 0.25, "CAN": 0.03, "MEX": 2.5, "GTM": 4, "BLZ": 0.5, "SLV": 8, "HND": 1.5, "NIC": 1.2,
    "CRI": 0.8, "PAN": 1, "CUB": 1.5, "DOM": 1.5, "HTI": 9, "PRI": 6, "JAM": 15,
    "BHS": 0.5, "BRB": 200, "TTO": 2, "COL": 0.9, "VEN": 0.6, "ECU": 1.6, "PER": 0.9,
    "BOL": 0.6, "PRY": 0.4, "URY": 0.1, "ARG": 0.1, "CHL": 0.5, "BRA": 0.2, "GUY": 0.3,
    "SUR": 0.4, "GRL": 0.005,
    # Oceania
    "AUS": 0.04, "NZL": 0.4, "FJI": 5,
}

# Regional corrections (multiplier) by (adm0, name)
DENSITY_FACTOR = {
    ("USA", "Massachusetts"): 50, ("USA", "Connecticut"): 55, ("USA", "Rhode Island"): 60,
    ("USA", "New Hampshire"): 20, ("USA", "Pennsylvania"): 25, ("USA", "New Jersey"): 45,
    ("USA", "New York"): 12, ("USA", "Delaware"): 40, ("USA", "Maryland"): 50, ("USA", "Virginia"): 25,
    ("USA", "North Carolina"): 14, ("USA", "South Carolina"): 10, ("USA", "Georgia"): 3,
    ("USA", "District of Columbia"): 50, ("USA", "Maine"): 6, ("USA", "Vermont"): 4,
    ("CAN", "Québec"): 4, ("CAN", "Nova Scotia"): 8, ("CAN", "Prince Edward Island"): 6,
    ("CAN", "New Brunswick"): 4,
    ("RUS", "Moskva"): 8, ("RUS", "Moskovskaya"): 4, ("RUS", "City of St. Petersburg"): 10,
    ("BRA", "Bahia"): 8, ("BRA", "Pernambuco"): 12, ("BRA", "Minas Gerais"): 8,
    ("BRA", "Rio de Janeiro"): 15, ("BRA", "São Paulo"): 4, ("BRA", "Alagoas"): 8,
    ("BRA", "Paraíba"): 6, ("BRA", "Sergipe"): 6,
    ("MEX", "Distrito Federal"): 10, ("MEX", "México"): 6, ("MEX", "Puebla"): 5, ("MEX", "Tlaxcala"): 5,
    ("MEX", "Oaxaca"): 3, ("MEX", "Jalisco"): 2, ("MEX", "Guanajuato"): 4,
    ("PER", "Lima"): 6, ("PER", "Cusco"): 5, ("COL", "Cundinamarca"): 6, ("COL", "Boyacá"): 6,
    ("EGY", "Al Qahirah"): 6, ("EGY", "Al Jizah"): 4,
    ("CHN", "Jiangsu"): 4, ("CHN", "Zhejiang"): 3.6, ("CHN", "Anhui"): 2.6, ("CHN", "Shandong"): 2.8,
    ("CHN", "Henan"): 2.4, ("CHN", "Hubei"): 1.8, ("CHN", "Hunan"): 1.4, ("CHN", "Jiangxi"): 1.6,
    ("CHN", "Fujian"): 1.3, ("CHN", "Guangdong"): 1.2, ("CHN", "Hebei"): 1.8, ("CHN", "Beijing"): 3,
    ("CHN", "Shanghai"): 5, ("CHN", "Tianjin"): 3, ("CHN", "Shanxi"): 1.3, ("CHN", "Shaanxi"): 1,
    ("CHN", "Sichuan"): 0.7, ("CHN", "Chongqing"): 1, ("CHN", "Xinjiang"): 0.02, ("CHN", "Xizang"): 0.03,
    ("CHN", "Qinghai"): 0.03, ("CHN", "Inner Mongol"): 0.05, ("CHN", "Heilongjiang"): 0.02,
    ("CHN", "Jilin"): 0.05, ("CHN", "Gansu"): 0.25,
    ("IND", "Rajasthan"): 0.6, ("IND", "Ladakh"): 0.02, ("IND", "Jammu and Kashmir"): 0.4,
    ("IND", "Uttar Pradesh"): 1.3, ("IND", "Bihar"): 1.4, ("IND", "West Bengal"): 1.6,
    ("IND", "Arunachal Pradesh"): 0.05, ("IND", "Andaman and Nicobar"): 0.05,
    ("PAK", "Baluchistan"): 0.15, ("PAK", "Northern Areas"): 0.1,
    ("EGY", "Matrouh"): 0.01, ("EGY", "Al Wadi at Jadid"): 0.01, ("EGY", "Janub Sina'"): 0.05,
    ("EGY", "Shamal Sina'"): 0.1, ("EGY", "Al Bahr al Ahmar"): 0.02,
    ("IRQ", "Baghdad"): 6, ("IRQ", "Al-Basrah"): 3, ("IRQ", "Al-Anbar"): 0.2,
    ("SAU", "Makkah"): 3, ("SAU", "Al Madinah"): 2,
    ("NLD", "Noord-Holland"): 2, ("NLD", "Zuid-Holland"): 2,
    ("FRA", "Paris"): 8, ("GBR", "Greater London"): 8, ("ITA", "Napoli"): 3,
    ("SWE", "Norrbotten"): 0.1, ("SWE", "Västerbotten"): 0.3, ("SWE", "Jämtland"): 0.4,
    ("FIN", "Lapland"): 0.1, ("NOR", "Finnmark"): 0.1, ("NOR", "Svalbard"): 0.0,
}

# Major cities of c. 1763: (name, lat, lon, population in thousands).
# Added on top of the rural density of the province that contains them.
CITIES = [
    ("London", 51.5, -0.12, 700), ("Paris", 48.85, 2.35, 600), ("Naples", 40.85, 14.27, 320),
    ("Amsterdam", 52.37, 4.9, 200), ("Lisbon", 38.72, -9.14, 200), ("Vienna", 48.21, 16.37, 180),
    ("Rome", 41.9, 12.5, 160), ("Madrid", 40.42, -3.7, 150), ("Venice", 45.44, 12.33, 140),
    ("Milan", 45.46, 9.19, 120), ("Moscow", 55.75, 37.6, 200), ("St Petersburg", 59.93, 30.33, 150),
    ("Berlin", 52.52, 13.4, 120), ("Dublin", 53.35, -6.26, 140), ("Palermo", 38.12, 13.36, 120),
    ("Lyon", 45.76, 4.84, 115), ("Marseille", 43.3, 5.37, 90), ("Hamburg", 53.55, 10.0, 90),
    ("Copenhagen", 55.68, 12.57, 90), ("Stockholm", 59.33, 18.07, 70), ("Warsaw", 52.23, 21.01, 30),
    ("Prague", 50.08, 14.43, 75), ("Seville", 37.39, -5.98, 80), ("Barcelona", 41.39, 2.17, 80),
    ("Edinburgh", 55.95, -3.19, 60), ("Genoa", 44.41, 8.93, 85), ("Turin", 45.07, 7.69, 90),
    ("Florence", 43.77, 11.25, 75), ("Dresden", 51.05, 13.74, 60), ("Bordeaux", 44.84, -0.58, 70),
    ("Constantinople", 41.01, 28.97, 600), ("Smyrna", 38.42, 27.14, 100), ("Cairo", 30.04, 31.24, 260),
    ("Aleppo", 36.2, 37.16, 110), ("Damascus", 33.51, 36.29, 90), ("Baghdad", 33.31, 44.36, 70),
    ("Isfahan", 32.65, 51.67, 80), ("Shiraz", 29.61, 52.53, 50), ("Tabriz", 38.08, 46.29, 50),
    ("Algiers", 36.75, 3.06, 50), ("Tunis", 36.8, 10.18, 90), ("Fez", 34.03, -5.0, 100),
    ("Delhi", 28.65, 77.23, 300), ("Lucknow", 26.85, 80.95, 200), ("Murshidabad", 24.18, 88.27, 250),
    ("Calcutta", 22.57, 88.36, 150), ("Patna", 25.6, 85.1, 150), ("Benares", 25.32, 83.0, 150),
    ("Ahmedabad", 23.02, 72.57, 120), ("Surat", 21.17, 72.83, 150), ("Pune", 18.52, 73.86, 100),
    ("Hyderabad", 17.39, 78.49, 150), ("Madras", 13.08, 80.27, 100), ("Bombay", 18.96, 72.82, 60),
    ("Lahore", 31.55, 74.34, 100), ("Kabul", 34.53, 69.17, 50), ("Bukhara", 39.77, 64.42, 60),
    ("Beijing", 39.9, 116.4, 900), ("Guangzhou", 23.13, 113.26, 600), ("Hangzhou", 30.27, 120.15, 500),
    ("Suzhou", 31.3, 120.6, 500), ("Nanjing", 32.06, 118.8, 400), ("Wuhan", 30.59, 114.3, 400),
    ("Xi'an", 34.34, 108.94, 200), ("Chengdu", 30.66, 104.07, 150), ("Edo", 35.68, 139.69, 1000),
    ("Osaka", 34.69, 135.5, 400), ("Kyoto", 35.01, 135.77, 350), ("Seoul", 37.57, 126.98, 190),
    ("Ayutthaya", 14.35, 100.57, 200), ("Ava", 21.86, 95.98, 100), ("Hue", 16.46, 107.59, 60),
    ("Batavia", -6.13, 106.82, 100), ("Manila", 14.6, 120.98, 60),
    ("Mexico City", 19.43, -99.13, 110), ("Puebla", 19.04, -98.21, 55), ("Lima", -12.05, -77.04, 55),
    ("Havana", 23.13, -82.38, 40), ("Salvador", -12.97, -38.5, 40), ("Rio de Janeiro", -22.9, -43.2, 30),
    ("Philadelphia", 39.95, -75.16, 25), ("Boston", 42.36, -71.06, 16), ("New York", 40.71, -74.0, 20),
    ("Quebec", 46.81, -71.21, 8), ("Potosi", -19.58, -65.75, 70), ("Quito", -0.18, -78.47, 30),
    ("Bogota", 4.71, -74.07, 20), ("Buenos Aires", -34.6, -58.38, 20),
]
