class_name ServiceDefs
## What each vehicle can do for a living.
##   tuk   : tuk-tuks - groups of 2-3 (sometimes 1), inside the city, now and then a trip out of town
##   moto  : motorbikes / scooters - one passenger, inside the city
##   taxi  : white taxi (and the pickup) - street hail, groups of 3-4, any city
##   hail  : private cars (sedan, hatchback, Fiat, SUV) - a ride-hailing app: requests with a price, accept / counter / decline, star rating
##   micro : microbus, 14 seats - runs lines between the terminal (mawqef) and the bus stops, or from city to city
##   bus   : city bus, 40 seats - same, bigger
##   other : anything else keeps the old one-passenger taxi job
const ROLE := {
	"ape": "tuk", "classic": "tuk", "koko": "tuk", "moto": "moto", "scooter": "moto",
	"taxi": "taxi", "pickup": "taxi",
	"hatch": "hail", "fiat": "hail", "sedan": "hail", "suv": "hail",
	"microbus": "micro", "bus": "bus",
}
const SEATS := {"ape": 3, "classic": 3, "koko": 3, "moto": 1, "scooter": 1, "taxi": 4, "pickup": 2, "hatch": 3, "fiat": 3, "sedan": 4, "suv": 4, "microbus": 14, "bus": 40}

const ROLE_EN := {"tuk": "Tuk-tuk", "moto": "Bike taxi", "taxi": "Taxi", "hail": "Ride-hailing", "micro": "Microbus line", "bus": "Bus line", "other": "Taxi"}
const ROLE_AR := {"tuk": "توكتوك", "moto": "موتوسيكل", "taxi": "تاكسي", "hail": "تطبيق توصيل", "micro": "خط ميكروباص", "bus": "خط أتوبيس", "other": "تاكسي"}

const RIDER_NAMES := ["Mona", "Karim", "Salma", "Omar", "Nour", "Youssef", "Hana", "Ahmed", "Laila", "Mostafa", "Farida", "Tarek", "Dina", "Hassan", "Mariam", "Ali"]
const RIDER_NAMES_AR := ["منى", "كريم", "سلمى", "عمر", "نور", "يوسف", "هنا", "أحمد", "ليلى", "مصطفى", "فريدة", "طارق", "دينا", "حسن", "مريم", "علي"]


static func role_of(model_id: String) -> String:
	return String(ROLE.get(model_id, "other"))


static func seats_of(model_id: String) -> int:
	return int(SEATS.get(model_id, 1))


static func is_transit(role: String) -> bool:
	return role == "micro" or role == "bus"


## Size of a group waiting at the kerb for this kind of vehicle (never more than the seats).
static func party(role: String, seats: int) -> int:
	var pool: Array
	match role:
		"tuk": pool = [1, 2, 2, 2, 3, 3, 3]
		"taxi": pool = [1, 2, 3, 3, 3, 4, 4, 4]
		"hail": pool = [1, 1, 2, 2, 3, 4]
		_: pool = [1]
	var n: int = pool[randi() % pool.size()]
	return clampi(n, 1, maxi(seats, 1))


static func intercity_chance(role: String) -> float:
	match role:
		"tuk", "moto": return 0.0
		"taxi": return 0.4
		"hail": return 0.3
		_: return 0.45


static func outskirts_chance(role: String) -> float:
	match role:
		"tuk": return 0.2
		"moto": return 0.12
		_: return 0.0


## Ticket per passenger on a bus / microbus line.
static func ticket_city(role: String) -> float:
	return 3.0 if role == "bus" else 5.0


static func ticket_inter(role: String, metres: float) -> float:
	return (6.0 + 0.006 * metres) if role == "bus" else (8.0 + 0.008 * metres)
