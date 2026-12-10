"""1763 ownership rules.

The map is built from modern first-level administrative regions (Natural Earth
admin-1). These rules assign each region (or each split piece of a large
region) to its owner on the start date. They are deliberately simple and
readable so they are easy to correct:

    owner(adm0, name, region, lat, lon) -> tag or "" (unclaimed land)

Order of evaluation:
  1. NAME_OVERRIDES[(adm0, name)]
  2. a country-specific function in SPECIAL (may use lat/lon)
  3. DEFAULT_BY_ADM0[adm0]
  4. "" (unclaimed)

Where history is approximate the rule is marked GUESS so it is easy to find.
"""

# --- 3. Whole modern countries that map to a single 1763 owner -------------
DEFAULT_BY_ADM0 = {
    # Europe
    "GBR": "GBR", "IRL": "GBR", "IMN": "GBR", "JEY": "GBR", "GGY": "GBR", "GIB": "GBR",
    "FRA": "FRA", "MCO": "FRA", "AND": "FRA",  # GUESS: Andorra/Monaco folded into France
    "ESP": "SPA", "PRT": "POR",
    "NLD": "NED", "BEL": "HAB", "LUX": "HAB", "LIE": "HAB",
    "CHE": "SWI", "AUT": "HAB", "CZE": "HAB", "SVK": "HAB", "HUN": "HAB", "SVN": "HAB",
    "HRV": "HAB", "SRB": "TUR", "BIH": "TUR", "MNE": "TUR", "ALB": "TUR", "MKD": "TUR",
    "KOS": "TUR", "BGR": "TUR", "GRC": "TUR", "CYP": "TUR", "CYN": "TUR", "ESB": "TUR", "WSB": "TUR",
    "TUR": "TUR", "MDA": "MOL", "ROU": "TUR",
    "DNK": "DEN", "NOR": "DEN", "ISL": "DEN", "FRO": "DEN", "GRL": "DEN",
    "SWE": "SWE", "ALD": "SWE", "FIN": "SWE",
    "EST": "RUS", "LVA": "RUS", "LTU": "PLC", "BLR": "PLC", "POL": "PLC", "UKR": "PLC",
    "RUS": "RUS", "DEU": "", "ITA": "", "MLT": "KNI", "SMR": "PAP", "VAT": "PAP",
    "GEO": "KKH", "ARM": "ZAN", "AZE": "ZAN",  # GUESS: Caucasian khanates shown under Persia
    # Middle East / Central Asia
    "IRQ": "TUR", "SYR": "TUR", "LBN": "TUR", "ISR": "TUR", "PSX": "TUR", "JOR": "TUR",
    "IRN": "ZAN", "AFG": "DUR", "KAZ": "KAZ", "UZB": "BUK", "TKM": "", "TJK": "", "KGZ": "",
    "YEM": "YEM", "OMN": "OMA", "ARE": "", "QAT": "BKH", "BHR": "BKH", "KWT": "",
    # South / East Asia
    "IND": "", "PAK": "DUR", "BGD": "BNG", "NPL": "GOR", "BTN": "BHU", "LKA": "NED",
    "CHN": "QNG", "TWN": "QNG", "HKG": "QNG", "MAC": "POR", "MNG": "QNG",
    "KOR": "JOS", "PRK": "JOS", "JPN": "JAP",
    "MMR": "KBG", "THA": "AYU", "LAO": "VIE", "KHM": "KHM", "VNM": "NGU",
    "MYS": "JOH", "SGP": "JOH", "BRN": "BRU", "IDN": "", "TLS": "POR", "PHL": "SPA",
    # Africa
    "MAR": "MOR", "DZA": "ALG", "TUN": "TUN", "LBY": "TRP", "EGY": "TUR",
    "SDN": "SNR", "ETH": "ETH", "ERI": "ETH",
    "CPV": "POR", "STP": "POR", "GNB": "POR", "GNQ": "POR", "SHN": "GBR", "GMB": "GBR",
    "MUS": "FRA", "SYC": "FRA",
    # Americas
    "USA": "", "CAN": "", "MEX": "SPA", "GTM": "SPA", "SLV": "SPA", "HND": "SPA",
    "NIC": "SPA", "CRI": "SPA", "PAN": "SPA", "BLZ": "SPA", "CUB": "SPA", "USG": "SPA",
    "DOM": "SPA", "PRI": "SPA", "TTO": "SPA", "HTI": "FRA",
    "JAM": "GBR", "BHS": "GBR", "BRB": "GBR", "ATG": "GBR", "KNA": "GBR", "MSR": "GBR",
    "AIA": "GBR", "VGB": "GBR", "CYM": "GBR", "TCA": "GBR", "BMU": "GBR",
    "DMA": "GBR", "GRD": "GBR", "VCT": "GBR",  # ceded to Britain in 1763
    "LCA": "FRA", "MAF": "FRA", "BLM": "FRA", "SPM": "FRA",
    "VIR": "DEN", "ABW": "NED", "CUW": "NED", "SXM": "NED",
    "COL": "SPA", "VEN": "SPA", "ECU": "SPA", "PER": "SPA", "BOL": "SPA", "PRY": "SPA",
    "URY": "SPA", "ARG": "SPA", "CHL": "SPA", "BRA": "POR",
    "GUY": "NED", "SUR": "NED",
}

# --- 1. Exact (adm0, name) overrides ---------------------------------------
NAME_OVERRIDES = {}

def _set(adm0, names, tag):
    for n in names:
        NAME_OVERRIDES[(adm0, n)] = tag

# Holy Roman Empire, at modern Land resolution (GUESS: one owner per Land)
_set("DEU", ["Brandenburg", "Berlin", "Sachsen-Anhalt"], "PRU")
_set("DEU", ["Niedersachsen"], "HAN")
_set("DEU", ["Bremen"], "BRE")
_set("DEU", ["Hamburg"], "HAM")
_set("DEU", ["Schleswig-Holstein"], "DEN")
_set("DEU", ["Mecklenburg-Vorpommern"], "MEC")
_set("DEU", ["Sachsen", "Thüringen"], "SAX")
_set("DEU", ["Bayern"], "BAV")
_set("DEU", ["Baden-Württemberg"], "WUR")
_set("DEU", ["Hessen"], "HES")
_set("DEU", ["Rheinland-Pfalz", "Saarland"], "PAL")
_set("DEU", ["Nordrhein-Westfalen"], "KOL")

# Italy
_set("ITA", ["Turin", "Cuneo", "Asti", "Alessandria", "Novara", "Vercelli", "Biella",
             "Verbano-Cusio-Ossola", "Aoste", "Sassari", "Nuoro", "Olbia-Tempio", "Oristrano",
             "Medio Campidano", "Cagliari", "Ogliastra", "Carbonia-Iglesias"], "SAR")
_set("ITA", ["Genova", "Savona", "Imperia", "La Spezia"], "GEN")
_set("ITA", ["Milano", "Como", "Varese", "Lodi", "Pavia", "Cremona", "Mantova", "Lecco",
             "Monza e Brianza", "Gorizia", "Trieste", "Bozen", "Trento"], "HAB")
_set("ITA", ["Bergamo", "Brescia", "Venezia", "Padova", "Rovigo", "Verona", "Vicenza",
             "Treviso", "Belluno", "Udine", "Pordenone"], "VEN")
_set("ITA", ["Sondrio"], "SWI")
_set("ITA", ["Piacenza", "Parma"], "PAR")
_set("ITA", ["Reggio Emilia", "Modena", "Massa-Carrara"], "MOD")
_set("ITA", ["Lucca"], "LUC")
_set("ITA", ["Firenze", "Prato", "Pistoia", "Pisa", "Livorno", "Siena", "Arezzo", "Grosseto"], "TUS")
_set("ITA", ["Bologna", "Ferrara", "Ravenna", "Forlì-Cesena", "Rimini", "Pesaro e Urbino",
             "Ancona", "Macerata", "Fermo", "Ascoli Piceno", "Perugia", "Terni", "Roma",
             "Viterbo", "Rieti", "Latina", "Frosinone"], "PAP")
# everything else in Italy (south + Sicily) -> Naples, see SPECIAL

# France
_set("FRA", ["Haute-Corse", "Corse-du-Sud"], "COR")  # Paoli's Corsican Republic
_set("FRA", ["Savoie", "Haute-Savoie", "Alpes-Maritimes"], "SAR")
_set("FRA", ["Vaucluse"], "PAP")  # Avignon and the Comtat
_set("FRA", ["Guyane française"], "FRA")

_set("CHE", ["Neuchâtel"], "PRU")
_set("BEL", ["Liege"], "LIE")
_set("ESP", ["Baleares"], "SPA")  # GUESS: Minorca (British) is merged into the Balearics

# Croatia: Venetian Dalmatia and Istria, Ragusa
_set("HRV", ["Istarska", "Zadarska", "Šibensko-Kninska", "Splitsko-Dalmatinska"], "VEN")
_set("HRV", ["Dubrovacko-Neretvanska"], "RAG")
_set("GRC", ["Ionioi Nisoi"], "VEN")

# Serbia: Vojvodina was Habsburg
_set("SRB", ["Severno-Backi", "Zapadno-Backi", "Južno-Backi", "Severno-Banatski",
             "Srednje-Banatski", "Južno-Banatski", "Sremski"], "HAB")

# Romania: Transylvania/Banat (Habsburg), Wallachia, Moldavia, Dobruja (Ottoman)
_set("ROU", ["Satu Mare", "Arad", "Bihor", "Timis", "Caras-Severin", "Maramures", "Cluj",
             "Bistrita-Nasaud", "Salaj", "Hunedoara", "Alba", "Sibiu", "Brasov", "Covasna",
             "Harghita", "Mures"], "HAB")
_set("ROU", ["Dolj", "Olt", "Mehedinti", "Gorj", "Vâlcea", "Arges", "Teleorman", "Giurgiu",
             "Dâmbovita", "Prahova", "Ilfov", "Bucharest", "Ialomita", "Calarasi", "Buzau",
             "Braila"], "WAL")
_set("ROU", ["Suceava", "Botosani", "Iasi", "Neamt", "Bacau", "Vaslui", "Vrancea", "Galati"], "MOL")

# Poland: Silesia and Ducal Prussia were Prussian
_set("POL", ["Silesian", "Lower Silesian", "Opole", "West Pomeranian", "Lubusz",
             "Warmian-Masurian"], "PRU")

# Ukraine: Left-bank Hetmanate (Russia), Crimean Khanate in the south
_set("UKR", ["Chernihiv", "Sumy", "Poltava", "Kharkiv", "Kiev City", "Luhans'k", "Donets'k",
             "Dnipropetrovs'k", "Kirovohrad"], "RUS")
_set("UKR", ["Kherson", "Zaporizhzhya", "Mykolayiv", "Odessa"], "CRI")
_set("UKR", ["Transcarpathia"], "HAB")
_set("UKR", ["Chernivtsi"], "MOL")

# Russia
_set("RUS", ["Kaliningrad"], "PRU")
_set("RUS", ["Crimea", "Sevastopol", "Krasnodar"], "CRI")
_set("RUS", ["Adygey", "Karachay-Cherkess", "Kabardin-Balkar"], "CIR")
_set("RUS", ["North Ossetia", "Ingush", "Chechnya", "Dagestan", "Chukchi Autonomous Okrug"], "")
_set("RUS", ["Kalmyk"], "KLM")
_set("RUS", ["Primor'ye", "Amur", "Yevrey", "Khabarovsk", "Tuva", "Gorno-Altay"], "QNG")
_set("RUS", ["Sakhalin"], "")

# Finland: Old Finland (east of Kymi) ceded to Russia in 1721/1743
_set("FIN", ["South Karelia", "Kymenlaakso"], "RUS")

# Georgia
_set("GEO", ["Imereti", "Racha-Lechkhumi-Kvemo Svaneti", "Guria", "Samegrelo-Zemo Svaneti",
             "Abkhazia"], "IME")
_set("GEO", ["Ajaria", "Samtskhe-Javakheti"], "TUR")

# Iran: Afsharid Khorasan
_set("IRN", ["Razavi Khorasan", "North Khorasan", "South Khorasan"], "AFS")

# Pakistan
_set("PAK", ["Sind"], "SND")
_set("PAK", ["Baluchistan"], "KLT")

# Central Asia
_set("UZB", ["Khorezm", "Karakalpakstan"], "KHI")
_set("UZB", ["Ferghana", "Namangan", "Andijon", "Tashkent", "Sirdaryo"], "KOK")

# Arabia
_set("SAU", ["Makkah", "Al Madinah", "Tabuk"], "TUR")  # Sharifate of Mecca
_set("SAU", ["Ar Riyad", "Al Quassim"], "DIR")
_set("SAU", ["Ash Sharqiyah"], "BKH")
_set("SAU", ["`Asir", "Jizan", "Najran"], "YEM")

# India
_set("IND", ["Delhi", "Haryana"], "MUG")
_set("IND", ["Uttar Pradesh"], "AWD")
_set("IND", ["West Bengal", "Bihar", "Jharkhand"], "BNG")
_set("IND", ["Maharashtra", "Madhya Pradesh", "Gujarat", "Chhattisgarh", "Odisha"], "MAR")
_set("IND", ["Telangana", "Andhra Pradesh"], "HYD")
_set("IND", ["Karnataka"], "MYS")
_set("IND", ["Tamil Nadu"], "ARC")
_set("IND", ["Kerala"], "TRV")
_set("IND", ["Rajasthan"], "RJP")
_set("IND", ["Punjab", "Chandigarh", "Himachal Pradesh"], "SIK")
_set("IND", ["Jammu and Kashmir"], "DUR")
_set("IND", ["Goa", "Dadra and Nagar Haveli and Daman and Diu"], "POR")
_set("IND", ["Puducherry"], "FRA")
_set("IND", ["Assam", "Arunachal Pradesh"], "AHO")

# Sri Lanka: Kandyan interior
_set("LKA", ["Mahanuvara", "Mātale", "Nuvara Ĕliya", "Badulla", "Kægalla", "Mŏṇarāgala",
             "Anurādhapura", "Pŏḷŏnnaruva", "Kuruṇægala", "Ratnapura", "Vavuniyāva", "Ampāra"], "KDY")

# Japan
_set("JPN", ["Hokkaidō"], "")
_set("JPN", ["Okinawa"], "RYU")

# Malaysia / Indonesia
_set("MYS", ["Melaka"], "NED")
_set("MYS", ["Sabah", "Sarawak", "Labuan"], "BRU")
_set("IDN", ["Jakarta Raya", "Banten", "Jawa Barat", "Jawa Timur", "Maluku", "Maluku Utara",
             "Sulawesi Selatan", "Nusa Tenggara Timur"], "NED")
_set("IDN", ["Jawa Tengah", "Yogyakarta"], "MAT")
_set("IDN", ["Aceh"], "ACE")
_set("IDN", ["Kepulauan Riau", "Riau"], "JOH")
_set("IDN", ["Kalimantan Selatan"], "BAN")

# Philippines: Muslim south
_set("PHL", ["Sulu", "Tawi-Tawi", "Basilan"], "SUL")

# Africa
_set("SDN", ["Central Darfur", "Southern Darfur", "North Darfur", "Western Darfur",
             "Eastern Darfur"], "DAR")
_set("SDN", ["Red Sea"], "TUR")
_set("ERI", ["Semenawi Keyih Bahri", "Debubawi Keyih Bahri"], "TUR")
_set("ETH", ["Somali", "Afar", "Southern Nations, Nationalities and Peoples",
             "Gambela Peoples", "Benshangul-Gumaz"], "")
_set("ZAF", ["Western Cape"], "NED")
_set("AGO", ["Luanda", "Bengo", "Cuanza Norte", "Cuanza Sul", "Benguela", "Malanje"], "POR")
_set("AGO", ["Zaire", "Uíge"], "KON")
_set("COD", ["Kongo-Central", "Bas-Congo"], "KON")
_set("MOZ", ["Nampula", "Zambezia", "Sofala", "Inhambane", "Tete", "Cabo Delgado"], "POR")
_set("TZA", ["Zanzibar South and Central", "Kaskazini-Unguja", "Zanzibar West",
             "Kusini-Pemba", "Kaskazini-Pemba", "Dar-Es-Salaam", "Pwani", "Lindi"], "OMA")
_set("KEN", ["Coast"], "OMA")
_set("SEN", ["Saint-Louis"], "GBR")
_set("SEN", ["Dakar"], "FRA")
_set("NGA", ["Oyo", "Ogun", "Osun", "Kwara", "Ekiti", "Ondo"], "OYO")
_set("NGA", ["Lagos"], "OYO")
_set("NGA", ["Edo", "Delta"], "BNN")
_set("NGA", ["Borno", "Yobe"], "BOR")
_set("BEN", ["Zou", "Atlantique", "Ouémé", "Mono", "Kouffo", "Plateau", "Littoral", "Collines"], "DAH")
_set("GHA", ["Ashanti", "Brong Ahafo", "Central", "Eastern", "Western"], "ASH")
_set("MLI", ["Ségou"], "SEG")
_set("GIN", [], "FUT")
_set("TCD", ["Ouaddaï", "Wadi Fira", "Sila"], "WAD")
_set("NIC", ["Atlántico Norte", "Atlántico Sur"], "MSK")
_set("HND", ["Gracias a Dios"], "MSK")

# Americas: Brazil interior, Uruguay
_set("BRA", ["Acre", "Roraima", "Rondônia"], "")
_set("URY", ["Colonia"], "POR")  # Colonia do Sacramento returned in 1763


# --- 2. Country functions that use coordinates -----------------------------

def _ita(name, region, lat, lon):
    return "NAP"  # anything in Italy not matched above is the south


def _usa(name, region, lat, lon):
    colonies = {"New Hampshire", "Massachusetts", "Rhode Island", "Connecticut", "New Jersey",
                "Pennsylvania", "Delaware", "Maryland", "Virginia", "North Carolina",
                "South Carolina", "Georgia", "District of Columbia", "Maine", "Vermont", "Florida"}
    if name in colonies:
        return "GBR"
    if name == "New York":
        # GUESS: Iroquoia covers the west and centre of the province
        return "IRO" if lon < -75.3 and lat > 42.0 else "GBR"
    if name in ("Michigan", "Wisconsin", "Indiana"):
        return "ODA"
    if name in ("Ohio", "Kentucky", "West Virginia"):
        return "SHA"
    if name == "Tennessee":
        return "CHE"
    if name == "Alabama":
        return "CRK"
    if name == "Mississippi":
        return "CHC"
    if name == "Louisiana":
        return "SPA"  # ceded to Spain at Fontainebleau (1762)
    if name == "Texas":
        return "COM" if lat > 31.5 else "SPA"
    if name == "New Mexico":
        return "SPA" if lon < -105.5 else "COM"
    if name in ("Oklahoma", "Kansas", "Colorado"):
        return "COM"
    if name in ("South Dakota", "North Dakota", "Nebraska"):
        return "LAK"
    if name == "Arizona":
        return "SPA" if lat < 32.8 else ""
    return ""


def _can(name, region, lat, lon):
    if name in ("Nova Scotia", "New Brunswick", "Prince Edward Island"):
        return "GBR"
    if name == "Québec":
        return "GBR" if lat < 49.0 else ""
    if name == "Newfoundland and Labrador":
        return "GBR" if lon > -60.0 else ""  # the island; Labrador is unclaimed
    return ""


def _ukr(name, region, lat, lon):
    return "PLC"


def _rus(name, region, lat, lon):
    return "RUS"


def _lva(name, region, lat, lon):
    if lon >= 26.0:
        return "PLC"   # Latgalia (Polish Livonia)
    if lat < 56.85:
        return "CRL"   # Duchy of Courland
    return "RUS"       # Livonia


def _arg(name, region, lat, lon):
    if name in ("Formosa", "Chaco"):
        return ""
    return "SPA" if lat > -36.5 else ""


def _chl(name, region, lat, lon):
    if lat > -37.0:
        return "SPA"
    if lat > -41.0:
        return "MAP"
    return "SPA" if name == "Los Lagos" and lat > -42.5 else ""


def _vnm(name, region, lat, lon):
    return "DAV" if lat > 17.6 else "NGU"


def _tha(name, region, lat, lon):
    return "KBG" if lat > 17.8 and lon < 100.5 else "AYU"  # Lan Na under Burma


def _lao(name, region, lat, lon):
    return "LUA" if lat > 19.3 else "VIE"


def _phl(name, region, lat, lon):
    if lat < 8.4 and lon > 123.0:
        return "MGD"
    return "SPA"


def _idn(name, region, lat, lon):
    return ""


def _dza(name, region, lat, lon):
    return "ALG" if lat > 32.0 else ""


def _lby(name, region, lat, lon):
    return "TRP" if lat > 29.5 else ""


def _mar(name, region, lat, lon):
    return "MOR" if lat > 27.6 else ""


def _sau(name, region, lat, lon):
    return ""


def _sdn(name, region, lat, lon):
    return "SNR"


def _tkm(name, region, lat, lon):
    return ""


def _gin(name, region, lat, lon):
    return "FUT" if 10.0 < lat < 12.0 and lon < -11.0 else ""


def _ind(name, region, lat, lon):
    return ""


def _bfa(name, region, lat, lon):
    mossi = {"Centre", "Plateau-Central", "Centre-Nord", "Centre-Ouest", "Centre-Sud", "Nord",
             "Centre-Est"}
    return "MOS" if region in mossi else ""


def _kaz(name, region, lat, lon):
    return "KAZ"


SPECIAL = {
    "ITA": _ita, "USA": _usa, "CAN": _can, "UKR": _ukr, "RUS": _rus, "LVA": _lva,
    "ARG": _arg, "CHL": _chl, "VNM": _vnm, "THA": _tha, "LAO": _lao, "PHL": _phl,
    "IDN": _idn, "DZA": _dza, "LBY": _lby, "MAR": _mar, "SAU": _sau, "SDN": _sdn,
    "TKM": _tkm, "GIN": _gin, "IND": _ind, "KAZ": _kaz, "BFA": _bfa,
}


def owner(adm0, name, region, lat, lon):
    key = (adm0, name)
    if key in NAME_OVERRIDES:
        return NAME_OVERRIDES[key]
    fn = SPECIAL.get(adm0)
    if fn is not None:
        return fn(name, region, lat, lon)
    return DEFAULT_BY_ADM0.get(adm0, "")


# Optional period-appropriate names for some modern regions.
RENAMES = {
    ("DEU", "Nordrhein-Westfalen"): "Westphalia",
    ("DEU", "Niedersachsen"): "Lower Saxony",
    ("DEU", "Sachsen-Anhalt"): "Magdeburg",
    ("DEU", "Bayern"): "Bavaria",
    ("DEU", "Sachsen"): "Saxony",
    ("DEU", "Thüringen"): "Thuringia",
    ("DEU", "Hessen"): "Hesse",
    ("DEU", "Rheinland-Pfalz"): "Rhineland",
    ("DEU", "Baden-Württemberg"): "Swabia",
    ("DEU", "Mecklenburg-Vorpommern"): "Mecklenburg",
    ("POL", "West Pomeranian"): "Pomerania",
    ("POL", "Warmian-Masurian"): "East Prussia",
    ("POL", "Pomeranian"): "Royal Prussia",
    ("POL", "Kuyavian-Pomeranian"): "Kuyavia",
    ("POL", "Lower Silesian"): "Lower Silesia",
    ("POL", "Silesian"): "Upper Silesia",
    ("POL", "Greater Poland"): "Greater Poland",
    ("POL", "Masovian"): "Masovia",
    ("POL", "Lesser Poland"): "Lesser Poland",
    ("USA", "District of Columbia"): "Potomac",
    ("UKR", "Kiev City"): "Kiev",
    ("RUS", "City of St. Petersburg"): "St. Petersburg",
    ("RUS", "Moskva"): "Moscow",
    ("RUS", "Moskovskaya"): "Muscovy",
    ("CAN", "Québec"): "Quebec",
    ("CAN", "Nova Scotia"): "Acadia",
    ("CAN", "Ontario"): "Upper Lakes",
    ("CAN", "Manitoba"): "Rupert's Land",
    ("CHN", "Inner Mongol"): "Inner Mongolia",
    ("CHN", "Xizang"): "Tibet",
    ("IND", "Telangana"): "Golconda",
    ("IND", "Uttar Pradesh"): "Awadh",
    ("IND", "Odisha"): "Orissa",
    ("IND", "Karnataka"): "Mysore",
    ("IND", "Tamil Nadu"): "Carnatic",
    ("IND", "Kerala"): "Malabar",
    ("IND", "Maharashtra"): "Deccan",
    ("IND", "Madhya Pradesh"): "Malwa",
    ("IND", "Rajasthan"): "Rajputana",
    ("IND", "West Bengal"): "Bengal",
    ("IDN", "Jakarta Raya"): "Batavia",
    ("PAK", "K.P."): "Peshawar",
    ("PAK", "F.A.T.A."): "Waziristan",
    ("PAK", "Northern Areas"): "Gilgit",
    ("USA", "New York"): "New York",
}
