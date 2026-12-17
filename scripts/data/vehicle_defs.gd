class_name VehicleDefs
## Port of lib/models.dart (Driver, TukColor, TukModel) from the Flutter game.
## Same ids, same Arabic names, same multipliers - so saved progress (model / driver / colour
## indices, per-model parts, condition...) can be mapped 1:1 in the later "menus + save" stage.

# --- drivers -----------------------------------------------------------------
# skin / shirt / hat are 0xAARRGGBB just like the Dart source.
const DRIVERS := [
	{"name": "عم سيد", "desc": "سواق قديم ومتوازن في كل حاجة.. اختيار آمن", "top_speed": 1.0, "accel": 1.0, "handling": 1.0, "tips": 1.0, "extra_time": 0, "skin": 0xFFC68642, "shirt": 0xFF546E7A, "hat": 0xFFFFFFFF, "female": false},
	{"name": "أبو حميد", "desc": "سريع زي الصاروخ.. بس الدركسيون تقيل شوية", "top_speed": 1.2, "accel": 1.1, "handling": 0.8, "tips": 1.0, "extra_time": 0, "skin": 0xFFB07D54, "shirt": 0xFFB71C1C, "hat": 0xFF212121, "female": false},
	{"name": "ريم", "desc": "شاطرة في التحكم وبتاخد بقشيش أكتر من الزباين", "top_speed": 1.0, "accel": 1.05, "handling": 1.2, "tips": 1.5, "extra_time": 0, "skin": 0xFFFFCC9B, "shirt": 0xFF7B1FA2, "hat": 0xFFEC407A, "female": true},
	{"name": "كابتن توتو", "desc": "بياخد وقت زيادة في أول اللعبة وفي كل مشوار", "top_speed": 0.95, "accel": 1.0, "handling": 1.0, "tips": 1.0, "extra_time": 4, "skin": 0xFFE0AC69, "shirt": 0xFFF9A825, "hat": 0xFF1565C0, "female": false},
	{"name": "الأسطى كيشو", "desc": "بيطلع من الصفر للسرعة في ثواني", "top_speed": 0.9, "accel": 1.3, "handling": 1.1, "tips": 1.1, "extra_time": 0, "skin": 0xFFA1887F, "shirt": 0xFF2E7D32, "hat": 0xFFFF6F00, "female": false},
]

# --- paint colours -----------------------------------------------------------
const COLORS := [
	{"name": "أصفر", "color": 0xFFFFC107},
	{"name": "أحمر", "color": 0xFFE53935},
	{"name": "أزرق", "color": 0xFF1E88E5},
	{"name": "أخضر", "color": 0xFF43A047},
	{"name": "برتقالي", "color": 0xFFFB8C00},
	{"name": "بنفسجي", "color": 0xFF8E24AA},
	{"name": "وردي", "color": 0xFFEC407A},
	{"name": "تركواز", "color": 0xFF00ACC1},
	{"name": "أسود", "color": 0xFF37474F},
]

# --- vehicle models ----------------------------------------------------------
# id / name / sprite(=glb name) / desc / speed / accel / handling / tank / full_cost come straight
# from TukModel.  "mass" and "stage1" are new (3D physics).  stage1 = tuned + selectable (3-wheel tuk-tuks, 4-wheel cars/vans, 2-wheel bikes; Phase 1 of the open-world plan).
const MODELS := [
	{"id": "ape", "name": "أبي (أسود وأصفر)", "glb": "ape", "desc": "التوكتوك الأصلي", "speed": 1.0, "accel": 1.0, "handling": 1.0, "width": 1.0, "tank": 8, "full_cost": 90, "mass": 430.0, "stage1": true},
	{"id": "classic", "name": "كلاسيك", "glb": "tuk", "desc": "التوكتوك الأصلي", "speed": 1.0, "accel": 1.0, "handling": 1.0, "width": 1.0, "tank": 8, "full_cost": 90, "mass": 420.0, "stage1": true},
	{"id": "koko", "name": "توكتوك كوكو", "glb": "koko", "desc": "توكتوك مبتسم", "speed": 1.0, "accel": 1.0, "handling": 1.05, "width": 1.0, "tank": 8, "full_cost": 90, "mass": 420.0, "stage1": true},
	{"id": "bike", "name": "عجلة عيش", "glb": "bike", "desc": "خفيفة جداً وسهلة في اللف.. بس بطيئة", "speed": 0.55, "accel": 1.3, "handling": 1.4, "width": 0.6, "tank": 0, "full_cost": 0, "mass": 95.0, "stage1": false},
	{"id": "moto", "name": "موتوسيكل", "glb": "moto", "desc": "سريع وخفيف.. بس أي خبطة وجعاها", "speed": 1.3, "accel": 1.35, "handling": 1.25, "width": 0.62, "tank": 12, "full_cost": 80, "mass": 210.0, "stage1": true},
	{"id": "scooter", "name": "اسكوتر", "glb": "scooter", "desc": "رشيق وبيلف في الزحمة", "speed": 1.05, "accel": 1.2, "handling": 1.3, "width": 0.55, "tank": 6, "full_cost": 60, "mass": 150.0, "stage1": true},
	{"id": "hatch", "name": "هاتشباك", "glb": "hatch", "desc": "عربية صغيرة سريعة", "speed": 1.1, "accel": 1.0, "handling": 1.0, "width": 1.1, "tank": 35, "full_cost": 150, "mass": 950.0, "stage1": true},
	{"id": "fiat", "name": "فيات 128 القديمة", "glb": "fiat", "desc": "عربية زمان.. شكلها حكاية", "speed": 0.9, "accel": 0.9, "handling": 1.1, "width": 1.05, "tank": 30, "full_cost": 140, "mass": 800.0, "stage1": true},
	{"id": "sedan", "name": "ملاكي", "glb": "sedan", "desc": "عربية ملاكي مريحة", "speed": 1.15, "accel": 1.0, "handling": 0.95, "width": 1.15, "tank": 45, "full_cost": 170, "mass": 1250.0, "stage1": true},
	{"id": "taxi", "name": "تاكسي أبيض", "glb": "taxi", "desc": "التاكسي الأبيض المعروف", "speed": 1.15, "accel": 1.0, "handling": 0.95, "width": 1.15, "tank": 45, "full_cost": 170, "mass": 1250.0, "stage1": true},
	{"id": "suv", "name": "جيب 4×4", "glb": "suv", "desc": "قوي وتقيل شوية", "speed": 1.1, "accel": 0.95, "handling": 0.9, "width": 1.2, "tank": 60, "full_cost": 230, "mass": 1800.0, "stage1": true},
	{"id": "pickup", "name": "ربع نقل", "glb": "pickup", "desc": "شغّال ومحمّل", "speed": 0.95, "accel": 0.85, "handling": 0.9, "width": 1.2, "tank": 55, "full_cost": 210, "mass": 1600.0, "stage1": true},
	{"id": "microbus", "name": "ميكروباص", "glb": "microbus", "desc": "كبير وتقيل في اللف", "speed": 1.0, "accel": 0.8, "handling": 0.85, "width": 1.2, "tank": 60, "full_cost": 250, "mass": 2000.0, "stage1": true},
	{"id": "carrier", "name": "ناقلة سيارات", "glb": "carrier", "desc": "تريلة بتشيل ٦ عربيات.. تقيلة ومحتاجة غيارات", "speed": 0.9, "accel": 0.5, "handling": 0.6, "width": 1.25, "tank": 150, "full_cost": 450, "mass": 12000.0, "stage1": true},
	{"id": "tractor", "name": "جرار", "glb": "tractor", "desc": "بطيء بس جامد", "speed": 0.65, "accel": 0.7, "handling": 0.85, "width": 1.3, "tank": 60, "full_cost": 260, "mass": 3000.0, "stage1": false},
	{"id": "trailer", "name": "تريلة", "glb": "trailer", "desc": "عملاقة.. تقيلة في التسارع واللف", "speed": 0.95, "accel": 0.5, "handling": 0.6, "width": 1.1, "tank": 120, "full_cost": 420, "mass": 14000.0, "stage1": false},
	{"id": "airliner", "name": "طيارة ركاب", "glb": "airliner", "desc": "بتطير فوق الطريق", "speed": 1.35, "accel": 0.9, "handling": 0.9, "width": 1.5, "tank": 200, "full_cost": 600, "mass": 20000.0, "stage1": false},
	{"id": "heli", "name": "هليكوبتر", "glb": "heli", "desc": "خفيفة وسريعة في اللف", "speed": 1.2, "accel": 1.1, "handling": 1.2, "width": 1.0, "tank": 90, "full_cost": 380, "mass": 1200.0, "stage1": false},
	{"id": "bus", "name": "أتوبيس", "glb": "bus", "desc": "أكبر واحد في الشارع", "speed": 0.85, "accel": 0.6, "handling": 0.65, "width": 1.25, "tank": 100, "full_cost": 380, "mass": 9000.0, "stage1": true},
]


const EN_NAMES := {
	"ape": "Ape Tuk-tuk", "classic": "Classic Tuk-tuk", "koko": "Koko Tuk-tuk", "moto": "Motorcycle", "scooter": "Scooter",
	"hatch": "Hatchback", "fiat": "Fiat 128", "sedan": "Sedan", "taxi": "Taxi", "suv": "SUV", "pickup": "Pickup", "microbus": "Microbus", "bus": "City bus", "carrier": "Car carrier",
}

static func en_name(model: Dictionary) -> String:
	return EN_NAMES.get(model["id"], model["id"])


static func model_by_id(id: String) -> Dictionary:
	for m in MODELS:
		if m["id"] == id:
			return m
	return MODELS[0]


static func stage1_models() -> Array:
	var out := []
	for m in MODELS:
		if m["stage1"]:
			out.append(m)
	return out


## Dart ARGB int -> Godot Color
static func argb(v: int) -> Color:
	return Color((v >> 16 & 0xFF) / 255.0, (v >> 8 & 0xFF) / 255.0, (v & 0xFF) / 255.0, (v >> 24 & 0xFF) / 255.0)
