extends RefCounted
## Name, city and league pools for the fictional football world.
## Country names are real; clubs and players are fictional.

const COUNTRIES := [
	{
		"code": "TR",
		"name": "Türkiye",
		"cities": ["İstanbul", "Ankara", "İzmir", "Bursa", "Antalya", "Konya", "Trabzon", "Adana",
			"Gaziantep", "Kayseri", "Samsun", "Eskişehir", "Malatya", "Erzurum", "Mersin", "Denizli",
			"Rize", "Sakarya", "Aydın", "Sivas"],
		"first": ["Emre", "Mert", "Kerem", "Arda", "Cenk", "Hakan", "Ozan", "Berk", "Yusuf", "Efe",
			"Kaan", "Deniz", "Umut", "Barış", "Furkan", "Onur", "Serkan", "Tolga", "Volkan", "Alper",
			"Can", "Burak", "Ege", "Metin"],
		"last": ["Yılmaz", "Demir", "Kaya", "Şahin", "Çelik", "Yıldız", "Yıldırım", "Öztürk", "Aydın", "Özdemir",
			"Arslan", "Doğan", "Kılıç", "Aslan", "Çetin", "Kara", "Koç", "Kurt", "Özkan", "Şimşek",
			"Polat", "Korkmaz", "Çakır", "Erdoğan"],
		"suffixes": ["SK", "FK", "Spor", "United", "FC", "Yıldızları", "Kulübü"],
		"leagues": [{"name": "Süper Lig", "tier": 1}, {"name": "1. Lig", "tier": 2}],
	},
	{
		"code": "EN",
		"name": "England",
		"cities": ["London", "Manchester", "Liverpool", "Leeds", "Newcastle", "Birmingham", "Sheffield", "Bristol",
			"Nottingham", "Leicester", "Southampton", "Brighton", "Norwich", "Sunderland", "Coventry", "Preston"],
		"first": ["Jack", "Harry", "Oliver", "George", "Charlie", "Thomas", "Lewis", "James", "Callum", "Mason",
			"Reece", "Tyler", "Jordan", "Connor", "Liam", "Ethan", "Nathan", "Aaron", "Kieran", "Declan",
			"Josh", "Luke", "Ben", "Sam"],
		"last": ["Smith", "Jones", "Taylor", "Brown", "Wilson", "Evans", "Thomas", "Roberts", "Walker", "Wright",
			"Robinson", "Thompson", "Hughes", "Edwards", "Green", "Hall", "Wood", "Harris", "Clarke", "Baker",
			"Turner", "Ward", "Cooper", "Morgan"],
		"suffixes": ["United", "City", "Town", "Rovers", "Athletic", "FC", "Wanderers"],
		"leagues": [{"name": "Premier Division", "tier": 1}, {"name": "The Championship", "tier": 2}],
	},
	{
		"code": "ES",
		"name": "Spain",
		"cities": ["Madrid", "Barcelona", "Valencia", "Sevilla", "Bilbao", "Málaga", "Zaragoza", "Murcia",
			"Palma", "Granada", "Valladolid", "Vigo", "Gijón", "Santander", "Cádiz", "Almería"],
		"first": ["Álvaro", "Sergio", "Javier", "Carlos", "Diego", "Pablo", "Adrián", "Rubén", "Iker", "Marco",
			"Raúl", "Hugo", "Mateo", "Lucas", "Daniel", "Andrés", "Fernando", "Marcos", "Iván", "Óscar",
			"David", "Jorge", "Mario", "Alejandro"],
		"last": ["García", "Martínez", "López", "Sánchez", "Pérez", "Gómez", "Fernández", "Ruiz", "Díaz", "Moreno",
			"Álvarez", "Romero", "Navarro", "Torres", "Domínguez", "Vázquez", "Ramos", "Gil", "Serrano", "Blanco",
			"Suárez", "Molina", "Morales", "Ortega"],
		"suffixes": ["CF", "CD", "Unión", "Atlético", "Deportivo", "Sporting", "Real"],
		"leagues": [{"name": "Primera División", "tier": 1}, {"name": "Segunda División", "tier": 2}],
	},
	{
		"code": "DE",
		"name": "Germany",
		"cities": ["Berlin", "München", "Hamburg", "Köln", "Frankfurt", "Stuttgart", "Düsseldorf", "Dortmund",
			"Leipzig", "Bremen", "Dresden", "Hannover", "Nürnberg", "Freiburg", "Kiel", "Mainz"],
		"first": ["Lukas", "Jonas", "Felix", "Leon", "Maximilian", "Paul", "Niklas", "Tim", "Jan", "Florian",
			"Marvin", "Tobias", "Philipp", "Julian", "Moritz", "Fabian", "Dominik", "Sebastian", "Kai", "Nico",
			"Simon", "Benedikt", "David", "Erik"],
		"last": ["Müller", "Schmidt", "Schneider", "Fischer", "Weber", "Meyer", "Wagner", "Becker", "Hoffmann", "Schäfer",
			"Koch", "Richter", "Klein", "Wolf", "Schröder", "Neumann", "Schwarz", "Zimmermann", "Braun", "Krüger",
			"Hartmann", "Lange", "Werner", "Krause"],
		"suffixes": ["FC", "SV", "VfB", "TSV", "United", "Sport", "04"],
		"leagues": [{"name": "Bundesliga", "tier": 1}, {"name": "2. Bundesliga", "tier": 2}],
	},
	{
		"code": "IT",
		"name": "Italy",
		"cities": ["Roma", "Milano", "Napoli", "Torino", "Firenze", "Bologna", "Genova", "Palermo",
			"Bari", "Verona", "Padova", "Parma", "Udine", "Cagliari", "Lecce", "Bergamo"],
		"first": ["Luca", "Marco", "Andrea", "Matteo", "Alessandro", "Davide", "Simone", "Federico", "Lorenzo", "Riccardo",
			"Gabriele", "Stefano", "Nicolò", "Francesco", "Giacomo", "Tommaso", "Emanuele", "Daniele", "Pietro", "Filippo",
			"Antonio", "Giuseppe", "Samuele", "Manuel"],
		"last": ["Rossi", "Russo", "Ferrari", "Esposito", "Bianchi", "Romano", "Colombo", "Ricci", "Marino", "Greco",
			"Bruno", "Gallo", "Conti", "De Luca", "Mancini", "Costa", "Giordano", "Rizzo", "Lombardi", "Moretti",
			"Barbieri", "Fontana", "Santoro", "Mariani"],
		"suffixes": ["FC", "Calcio", "Sportiva", "Unione", "AC", "Virtus"],
		"leagues": [{"name": "Serie A", "tier": 1}, {"name": "Serie B", "tier": 2}],
	},
	{
		"code": "FR",
		"name": "France",
		"cities": ["Paris", "Marseille", "Lyon", "Toulouse", "Nice", "Nantes", "Strasbourg", "Montpellier",
			"Bordeaux", "Lille", "Rennes", "Reims", "Toulon", "Grenoble", "Dijon", "Angers"],
		"first": ["Lucas", "Hugo", "Théo", "Nathan", "Louis", "Gabriel", "Arthur", "Jules", "Adam", "Raphaël",
			"Enzo", "Mathis", "Maxime", "Antoine", "Clément", "Baptiste", "Quentin", "Romain", "Florian", "Alexis",
			"Julien", "Nicolas", "Sébastien", "Damien"],
		"last": ["Martin", "Bernard", "Dubois", "Thomas", "Robert", "Richard", "Petit", "Durand", "Leroy", "Moreau",
			"Simon", "Laurent", "Lefebvre", "Michel", "Garcia", "David", "Bertrand", "Roux", "Vincent", "Fournier",
			"Morel", "Girard", "André", "Mercier"],
		"suffixes": ["FC", "Olympique", "Sportif", "Racing", "Union", "AC"],
		"leagues": [{"name": "Ligue 1", "tier": 1}, {"name": "Ligue 2", "tier": 2}],
	},
]

const STADIUM_PREFIXES := ["Atlas", "Yıldız", "Kartal", "Boğaz", "Cumhuriyet", "Zafer", "Barış", "Güneş", "Ay", "Deniz",
	"Kale", "Şehir", "Efsane", "Kuzey", "Güney", "Doğu", "Batı", "Merkez", "Liman", "Vadi"]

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
