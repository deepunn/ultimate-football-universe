extends RefCounted
## Name, city and league pools for the fictional football world.
## Country and city names are real-world place names; clubs and players are fictional.

const COUNTRIES := [
	{
		"code": "TR",
		"name": "Türkiye",
		"cities": ["İstanbul", "Ankara", "İzmir", "Bursa", "Antalya", "Konya", "Trabzon", "Adana",
			"Gaziantep", "Kayseri", "Samsun", "Eskişehir", "Malatya", "Erzurum", "Mersin", "Denizli",
			"Rize", "Sakarya", "Aydın", "Sivas", "Kocaeli", "Manisa", "Hatay", "Balıkesir"],
		"first": ["Emre", "Mert", "Kerem", "Arda", "Cenk", "Hakan", "Ozan", "Berk", "Yusuf", "Efe",
			"Kaan", "Deniz", "Umut", "Barış", "Furkan", "Onur", "Serkan", "Tolga", "Volkan", "Alper",
			"Can", "Burak", "Ege", "Metin", "Emir", "Yiğit", "Taylan", "Selim", "Sinan", "Levent",
			"Tunç", "İlker"],
		"last": ["Yılmaz", "Demir", "Kaya", "Şahin", "Çelik", "Yıldız", "Yıldırım", "Öztürk", "Aydın", "Özdemir",
			"Arslan", "Doğan", "Kılıç", "Aslan", "Çetin", "Kara", "Koç", "Kurt", "Özkan", "Şimşek",
			"Polat", "Korkmaz", "Çakır", "Erdoğan", "Taş", "Aksoy", "Bulut", "Yavuz", "Güneş", "Toprak",
			"Acar", "Eren"],
		"suffixes": ["SK", "FK", "Spor", "United", "FC", "Yıldızları", "Kulübü", "Belediye", "Gençlik"],
		"leagues": [{"name": "Süper Lig", "tier": 1}, {"name": "1. Lig", "tier": 2}],
	},
	{
		"code": "EN",
		"name": "England",
		"cities": ["London", "Manchester", "Liverpool", "Leeds", "Newcastle", "Birmingham", "Sheffield", "Bristol",
			"Nottingham", "Leicester", "Southampton", "Brighton", "Norwich", "Sunderland", "Coventry", "Preston",
			"Derby", "Hull", "Middlesbrough", "Plymouth"],
		"first": ["Jack", "Harry", "Oliver", "George", "Charlie", "Thomas", "Lewis", "James", "Callum", "Mason",
			"Reece", "Tyler", "Jordan", "Connor", "Liam", "Ethan", "Nathan", "Aaron", "Kieran", "Declan",
			"Josh", "Luke", "Ben", "Sam", "Ryan", "Adam", "Matthew", "Scott", "Jamie", "Daniel",
			"Owen", "Henry"],
		"last": ["Smith", "Jones", "Taylor", "Brown", "Wilson", "Evans", "Thomas", "Roberts", "Walker", "Wright",
			"Robinson", "Thompson", "Hughes", "Edwards", "Green", "Hall", "Wood", "Harris", "Clarke", "Baker",
			"Turner", "Ward", "Cooper", "Morgan", "King", "Allen", "Hill", "Young", "Adams", "Campbell",
			"Moore", "Parker"],
		"suffixes": ["United", "City", "Town", "Rovers", "Athletic", "FC", "Wanderers", "Albion", "County"],
		"leagues": [{"name": "Premier Division", "tier": 1}, {"name": "The Championship", "tier": 2}],
	},
	{
		"code": "ES",
		"name": "Spain",
		"cities": ["Madrid", "Barcelona", "Valencia", "Sevilla", "Bilbao", "Málaga", "Zaragoza", "Murcia",
			"Palma", "Granada", "Valladolid", "Vigo", "Gijón", "Santander", "Cádiz", "Almería",
			"Alicante", "Oviedo", "Elche", "San Sebastián"],
		"first": ["Álvaro", "Sergio", "Javier", "Carlos", "Diego", "Pablo", "Adrián", "Rubén", "Iker", "Marco",
			"Raúl", "Hugo", "Mateo", "Lucas", "Daniel", "Andrés", "Fernando", "Marcos", "Iván", "Óscar",
			"David", "Jorge", "Mario", "Alejandro", "Álex", "Manuel", "Unai", "Gonzalo", "Víctor", "Héctor",
			"Enrique", "Miguel"],
		"last": ["García", "Martínez", "López", "Sánchez", "Pérez", "Gómez", "Fernández", "Ruiz", "Díaz", "Moreno",
			"Álvarez", "Romero", "Navarro", "Torres", "Domínguez", "Vázquez", "Ramos", "Gil", "Serrano", "Blanco",
			"Suárez", "Molina", "Morales", "Ortega", "Castro", "Ortiz", "Rubio", "Delgado", "Marín", "Núñez",
			"Iglesias", "Santos"],
		"suffixes": ["CF", "CD", "Unión", "Atlético", "Deportivo", "Sporting", "Real", "Balompié", "Racing"],
		"leagues": [{"name": "Primera División", "tier": 1}, {"name": "Segunda División", "tier": 2}],
	},
	{
		"code": "DE",
		"name": "Germany",
		"cities": ["Berlin", "München", "Hamburg", "Köln", "Frankfurt", "Stuttgart", "Düsseldorf", "Dortmund",
			"Leipzig", "Bremen", "Dresden", "Hannover", "Nürnberg", "Freiburg", "Kiel", "Mainz",
			"Bochum", "Augsburg", "Bielefeld", "Wiesbaden"],
		"first": ["Lukas", "Jonas", "Felix", "Leon", "Maximilian", "Paul", "Niklas", "Tim", "Jan", "Florian",
			"Marvin", "Tobias", "Philipp", "Julian", "Moritz", "Fabian", "Dominik", "Sebastian", "Kai", "Nico",
			"Simon", "Benedikt", "David", "Erik", "Lars", "Dennis", "Christian", "Kevin", "Matthias", "Johannes",
			"Alexander", "Marco"],
		"last": ["Müller", "Schmidt", "Schneider", "Fischer", "Weber", "Meyer", "Wagner", "Becker", "Hoffmann", "Schäfer",
			"Koch", "Richter", "Klein", "Wolf", "Schröder", "Neumann", "Schwarz", "Zimmermann", "Braun", "Krüger",
			"Hartmann", "Lange", "Werner", "Krause", "Brandt", "Sommer", "Vogel", "Peters", "Lehmann", "Köhler",
			"Keller", "Graf"],
		"suffixes": ["FC", "SV", "VfB", "TSV", "United", "Sport", "04", "Borussia", "Kickers"],
		"leagues": [{"name": "Bundesliga", "tier": 1}, {"name": "2. Bundesliga", "tier": 2}],
	},
	{
		"code": "IT",
		"name": "Italy",
		"cities": ["Roma", "Milano", "Napoli", "Torino", "Firenze", "Bologna", "Genova", "Palermo",
			"Bari", "Verona", "Padova", "Parma", "Udine", "Cagliari", "Lecce", "Bergamo",
			"Messina", "Brescia", "Pisa", "Salerno"],
		"first": ["Luca", "Marco", "Andrea", "Matteo", "Alessandro", "Davide", "Simone", "Federico", "Lorenzo", "Riccardo",
			"Gabriele", "Stefano", "Nicolò", "Francesco", "Giacomo", "Tommaso", "Emanuele", "Daniele", "Pietro", "Filippo",
			"Antonio", "Giuseppe", "Samuele", "Manuel", "Michele", "Paolo", "Roberto", "Alberto", "Vincenzo", "Leonardo",
			"Claudio", "Mario"],
		"last": ["Rossi", "Russo", "Ferrari", "Esposito", "Bianchi", "Romano", "Colombo", "Ricci", "Marino", "Greco",
			"Bruno", "Gallo", "Conti", "De Luca", "Mancini", "Costa", "Giordano", "Rizzo", "Lombardi", "Moretti",
			"Barbieri", "Fontana", "Santoro", "Mariani", "Rinaldi", "Caruso", "Ferrara", "Gatti", "Serra", "Villa",
			"Greppi", "Monti"],
		"suffixes": ["FC", "Calcio", "Sportiva", "Unione", "AC", "Virtus", "AS", "Sporting", "US"],
		"leagues": [{"name": "Serie A", "tier": 1}, {"name": "Serie B", "tier": 2}],
	},
	{
		"code": "FR",
		"name": "France",
		"cities": ["Paris", "Marseille", "Lyon", "Toulouse", "Nice", "Nantes", "Strasbourg", "Montpellier",
			"Bordeaux", "Lille", "Rennes", "Reims", "Toulon", "Grenoble", "Dijon", "Angers",
			"Le Havre", "Saint-Étienne", "Nîmes", "Metz"],
		"first": ["Lucas", "Hugo", "Théo", "Nathan", "Louis", "Gabriel", "Arthur", "Jules", "Adam", "Raphaël",
			"Enzo", "Mathis", "Maxime", "Antoine", "Clément", "Baptiste", "Quentin", "Romain", "Florian", "Alexis",
			"Julien", "Nicolas", "Sébastien", "Damien", "Pierre", "Valentin", "Léo", "Yanis", "Mehdi", "Rayan",
			"Thomas", "Paul"],
		"last": ["Martin", "Bernard", "Dubois", "Thomas", "Robert", "Richard", "Petit", "Durand", "Leroy", "Moreau",
			"Simon", "Laurent", "Lefebvre", "Michel", "Garcia", "David", "Bertrand", "Roux", "Vincent", "Fournier",
			"Morel", "Girard", "André", "Mercier", "Lambert", "Bonnet", "François", "Martinez", "Garnier", "Faure",
			"Rousseau", "Blanc"],
		"suffixes": ["FC", "Olympique", "Sportif", "Racing", "Union", "AC", "Stade", "AS", "SC"],
		"leagues": [{"name": "Ligue 1", "tier": 1}, {"name": "Ligue 2", "tier": 2}],
	},
]

const STADIUM_PREFIXES := ["Atlas", "Central", "Royal", "Crown", "Liberty", "National", "Olympic", "Grand", "Star", "Victory",
	"North", "South", "East", "West", "Harbor", "River", "Bridge", "Park", "Union", "Merkez"]

const FORMATIONS := {
	"4-3-3": ["GK", "DL", "DC", "DC", "DR", "DM", "MC", "MC", "AML", "AMR", "ST"],
	"4-4-2": ["GK", "DL", "DC", "DC", "DR", "ML", "MC", "MC", "MR", "ST", "ST"],
	"4-2-3-1": ["GK", "DL", "DC", "DC", "DR", "DM", "DM", "AML", "AMC", "AMR", "ST"],
	"3-5-2": ["GK", "DC", "DC", "DC", "DL", "DM", "MC", "MC", "DR", "ST", "ST"],
}


static func country_by_code(code: String) -> Dictionary:
	for c in COUNTRIES:
		if c["code"] == code:
			return c
	return COUNTRIES[0]


static func _pick(values: Array, rng: RandomNumberGenerator = null):
	if values.is_empty():
		return null
	if rng == null:
		return values[randi() % values.size()]
	return values[rng.randi_range(0, values.size() - 1)]


static func _pick_string(values: Array, rng: RandomNumberGenerator = null, fallback: String = "") -> String:
	var picked = _pick(values, rng)
	if picked == null:
		return fallback
	return str(picked)


static func all_country_codes() -> Array[String]:
	var codes: Array[String] = []
	for c in COUNTRIES:
		codes.append(str(c.get("code", "")))
	return codes


static func random_country(rng: RandomNumberGenerator = null) -> Dictionary:
	var picked = _pick(COUNTRIES, rng)
	if picked is Dictionary:
		return picked
	return COUNTRIES[0]


static func random_city(country: Dictionary, rng: RandomNumberGenerator = null) -> String:
	return _pick_string(country.get("cities", []), rng, "")


static func random_first_name(country: Dictionary, rng: RandomNumberGenerator = null) -> String:
	return _pick_string(country.get("first", []), rng, "")


static func random_last_name(country: Dictionary, rng: RandomNumberGenerator = null) -> String:
	return _pick_string(country.get("last", []), rng, "")


static func random_full_name(country: Dictionary, rng: RandomNumberGenerator = null) -> String:
	var first_name := random_first_name(country, rng)
	var last_name := random_last_name(country, rng)
	if first_name == "" or last_name == "":
		return (first_name + " " + last_name).strip_edges()
	return "%s %s" % [first_name, last_name]


static func random_club_name(country: Dictionary, rng: RandomNumberGenerator = null) -> String:
	# Builds a fictional club name from generic place/suffix pools (no real-club claims).
	var city := random_city(country, rng)
	var suffix := _pick_string(country.get("suffixes", []), rng, "FC")
	if city == "":
		city = "Central"
	return "%s %s" % [city, suffix]


static func random_stadium_name(rng: RandomNumberGenerator = null, city: String = "") -> String:
	var prefix := _pick_string(STADIUM_PREFIXES, rng, "National")
	# Mix in a city name occasionally for variety when a city is provided.
	var use_city := false
	if city != "":
		use_city = (randi() % 3) == 0 if rng == null else rng.randi_range(0, 2) == 0
	if use_city:
		return "%s %s Stadium" % [city, prefix]
	return "%s Stadium" % prefix


static func random_formation(rng: RandomNumberGenerator = null) -> String:
	var keys := FORMATIONS.keys()
	return _pick_string(keys, rng, "4-4-2")
