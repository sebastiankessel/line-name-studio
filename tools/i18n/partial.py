# Language code, language name and the nine roles for the game languages that have no full
# translation yet. Other texts fall back to English. Order of ROLES: name, help.
EN = ["Local", "short trips within one town", "Shuttle", "links a town to its station, airport or port",
      "Regional", "connects neighboring towns", "Intercity", "long trips between cities",
      "Express", "few stops, high speed", "Workers", "brings workers to an industry",
      "Freight", "supplies industries", "Transfer", "moves goods between terminals",
      "Distribution", "delivers goods into a town"]

P = {
"de": ("de", "Deutsch", ["Ortsverkehr", "kurze Fahrten innerhalb einer Stadt", "Zubringer", "verbindet eine Stadt mit ihrem Bahnhof, Flughafen oder Hafen",
       "Regional", "verbindet Nachbarstädte", "Fernverkehr", "lange Fahrten zwischen Städten", "Express", "wenige Halte, hohe Geschwindigkeit",
       "Werkverkehr", "bringt Arbeiter zu einer Industrie", "Güterverkehr", "beliefert Industrien", "Umschlag", "bewegt Waren zwischen Terminals",
       "Verteilung", "liefert Waren in eine Stadt"]),
"fr": ("fr", "Français", ["Local", "trajets courts dans une ville", "Navette", "relie une ville à sa gare, son aéroport ou son port",
       "Régional", "relie des villes voisines", "Intercités", "longs trajets entre villes", "Express", "peu d'arrêts, grande vitesse",
       "Ouvriers", "amène les ouvriers à une industrie", "Fret", "approvisionne les industries", "Transbordement", "déplace des marchandises entre terminaux",
       "Distribution", "livre des marchandises dans une ville"]),
"it": ("it", "Italiano", ["Locale", "brevi viaggi in una città", "Navetta", "collega una città alla sua stazione, aeroporto o porto",
       "Regionale", "collega città vicine", "Intercity", "lunghi viaggi tra città", "Espresso", "poche fermate, alta velocità",
       "Operai", "porta gli operai a un'industria", "Merci", "rifornisce le industrie", "Trasbordo", "sposta merci tra terminal",
       "Distribuzione", "consegna merci in una città"]),
"nl": ("nl", "Nederlands", ["Lokaal", "korte ritten binnen één stad", "Pendel", "verbindt een stad met haar station, luchthaven of haven",
       "Regionaal", "verbindt naburige steden", "Intercity", "lange ritten tussen steden", "Sneldienst", "weinig haltes, hoge snelheid",
       "Werkvervoer", "brengt arbeiders naar een industrie", "Vracht", "bevoorraadt industrieën", "Overslag", "verplaatst goederen tussen terminals",
       "Distributie", "levert goederen in een stad"]),
"pl": ("pl", "Polski", ["Lokalna", "krótkie przejazdy w obrębie miasta", "Dowozowa", "łączy miasto z jego dworcem, lotniskiem lub portem",
       "Regionalna", "łączy sąsiednie miasta", "Międzymiastowa", "długie przejazdy między miastami", "Ekspresowa", "mało przystanków, duża prędkość",
       "Pracownicza", "dowozi pracowników do zakładu", "Towarowa", "zaopatruje zakłady", "Przeładunkowa", "przewozi towary między terminalami",
       "Dystrybucyjna", "dostarcza towary do miasta"]),
"pt_BR": ("pt_BR", "Português (Brasil)", ["Local", "viagens curtas dentro de uma cidade", "Translado", "liga uma cidade à sua estação, aeroporto ou porto",
       "Regional", "liga cidades vizinhas", "Intermunicipal", "viagens longas entre cidades", "Expresso", "poucas paradas, alta velocidade",
       "Operários", "leva operários a uma indústria", "Carga", "abastece indústrias", "Transbordo", "move mercadorias entre terminais",
       "Distribuição", "entrega mercadorias numa cidade"]),
"ru": ("ru", "Русский", ["Местная", "короткие поездки внутри города", "Шаттл", "связывает город с его вокзалом, аэропортом или портом",
       "Региональная", "связывает соседние города", "Междугородняя", "дальние поездки между городами", "Экспресс", "мало остановок, высокая скорость",
       "Рабочая", "возит рабочих на предприятие", "Грузовая", "снабжает предприятия", "Перевалка", "перевозит грузы между терминалами",
       "Развозная", "развозит грузы по городу"]),
"ja": ("ja", "日本語", ["ローカル", "町の中の短い移動", "シャトル", "町と駅・空港・港を結ぶ",
       "リージョナル", "近隣の町を結ぶ", "都市間", "都市間の長い移動", "急行", "停車が少なく高速",
       "通勤", "労働者を産業へ運ぶ", "貨物", "産業に供給する", "積み替え", "ターミナル間で貨物を運ぶ",
       "配送", "町へ貨物を届ける"]),
"ko": ("ko", "한국어", ["지역", "한 마을 안의 짧은 이동", "셔틀", "마을과 역, 공항 또는 항구를 잇는다",
       "광역", "이웃 마을을 잇는다", "도시 간", "도시 사이의 긴 이동", "급행", "정차가 적고 빠르다",
       "통근", "노동자를 산업 시설로 데려간다", "화물", "산업 시설에 공급한다", "환적", "터미널 사이로 화물을 옮긴다",
       "배송", "마을로 화물을 배달한다"]),
"zh_CN": ("zh_CN", "简体中文", ["本地", "城镇内的短途", "接驳", "连接城镇与车站、机场或港口",
       "区域", "连接相邻城镇", "城际", "城市之间的长途", "快速", "停靠少，速度快",
       "通勤", "把工人送到工业", "货运", "为工业供货", "转运", "在货运站之间运送货物",
       "配送", "把货物送进城镇"]),
"zh_TW": ("zh_TW", "繁體中文", ["本地", "城鎮內的短途", "接駁", "連接城鎮與車站、機場或港口",
       "區域", "連接相鄰城鎮", "城際", "城市之間的長途", "快速", "停靠少，速度快",
       "通勤", "把工人送到工業", "貨運", "為工業供貨", "轉運", "在貨運站之間運送貨物",
       "配送", "把貨物送進城鎮"]),
}


def table(locale):
    if locale not in P:
        return None
    code, name, roles = P[locale]
    assert len(roles) == len(EN), locale
    t = {"LNS_LANGUAGE_CODE": code, "LNS_LANGUAGE_NAME": name}
    t.update(dict(zip(EN, roles)))
    return t
