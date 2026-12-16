class_name PaintDefs
extends RefCounted
## Colour presets, paint finishes and the accessory catalogue (names are English + Arabic).

const DEFAULT_BODY := "#FFC107"

const COLORS := [
	{"en": "Taxi Yellow", "ar": "أصفر", "c": "#FFC107"},
	{"en": "Red", "ar": "أحمر", "c": "#E53935"},
	{"en": "Blue", "ar": "أزرق", "c": "#1E88E5"},
	{"en": "Green", "ar": "أخضر", "c": "#43A047"},
	{"en": "Orange", "ar": "برتقالي", "c": "#FB8C00"},
	{"en": "Purple", "ar": "بنفسجي", "c": "#8E24AA"},
	{"en": "Pink", "ar": "وردي", "c": "#EC407A"},
	{"en": "Turquoise", "ar": "تركواز", "c": "#00ACC1"},
	{"en": "Black", "ar": "أسود", "c": "#15161A"},
	{"en": "Graphite", "ar": "رمادي غامق", "c": "#37474F"},
	{"en": "White", "ar": "أبيض", "c": "#F4F4F2"},
	{"en": "Silver", "ar": "فضي", "c": "#B0B7BD"},
	{"en": "Navy", "ar": "كحلي", "c": "#0D2A57"},
	{"en": "Maroon", "ar": "عنابي", "c": "#7B1E2B"},
	{"en": "Sand", "ar": "رملي", "c": "#C9B28A"},
	{"en": "Gold", "ar": "ذهبي", "c": "#C9A227"},
	{"en": "Olive", "ar": "زيتي", "c": "#3E5B3A"},
	{"en": "Sky Blue", "ar": "سماوي", "c": "#6EC3F4"},
]

const FINISHES := [
	{"id": "gloss", "en": "Gloss", "ar": "لامع", "rough": 0.20, "metal": 0.12},
	{"id": "matte", "en": "Matte", "ar": "مطفي", "rough": 0.88, "metal": 0.0},
	{"id": "metallic", "en": "Metallic", "ar": "معدني", "rough": 0.30, "metal": 0.85},
]

# Accessory catalogue.  "kinds" = which vehicle kinds can have it (ArcadeVehicle.kind: two / three / four).
# "models" (optional) = restrict to these model ids.  Each option has an id (saved) and en/ar labels.
const ACCESSORIES := [
	{"id": "tint", "en": "Window tint", "ar": "تظليل الزجاج", "kinds": ["three", "four"],
		"opts": [["none", "None", "بدون"], ["light", "Light", "خفيف"], ["dark", "Dark", "غامق"]]},
	{"id": "rims", "en": "Rims", "ar": "الجنوط", "kinds": ["two", "three", "four"],
		"opts": [["stock", "Stock", "أصلي"], ["silver", "Silver", "فضي"], ["black", "Black", "أسود"], ["gold", "Gold", "ذهبي"], ["red", "Red", "أحمر"], ["blue", "Blue", "أزرق"]]},
	{"id": "roof_lights", "en": "Roof LED bar", "ar": "كشافات السقف", "kinds": ["three", "four"],
		"opts": [["off", "Off", "بدون"], ["on", "On", "تركيب"]]},
	{"id": "spoiler", "en": "Spoiler", "ar": "اسبويلر", "kinds": ["four"], "models": ["hatch", "sedan", "taxi", "fiat", "suv"],
		"opts": [["off", "Off", "بدون"], ["on", "On", "تركيب"]]},
	{"id": "rear_box", "en": "Delivery box", "ar": "صندوق توصيل", "kinds": ["two"],
		"opts": [["off", "Off", "بدون"], ["on", "On", "تركيب"]]},
	{"id": "underglow", "en": "Underglow", "ar": "إضاءة سفلية", "kinds": ["two", "three", "four"],
		"opts": [["off", "Off", "بدون"], ["blue", "Blue", "أزرق"], ["red", "Red", "أحمر"], ["green", "Green", "أخضر"], ["purple", "Purple", "بنفسجي"], ["white", "White", "أبيض"]]},
	{"id": "fanous", "en": "Ramadan lantern", "ar": "فانوس رمضان", "kinds": ["two", "three", "four"],
		"opts": [["off", "Off", "بدون"], ["on", "On", "تعليق"]]},
	{"id": "flag", "en": "Egypt flag", "ar": "علم مصر", "kinds": ["two", "three", "four"],
		"opts": [["off", "Off", "بدون"], ["on", "On", "تركيب"]]},
]


static func kind_of(glb: String) -> String:
	var n: int = ModelMeta.DATA[glb]["wheels"].size()
	return "two" if n == 2 else ("three" if n == 3 else "four")


## Accessories that can be fitted to this vehicle model.
static func accessories_for(model: Dictionary) -> Array:
	var out := []
	var kind := kind_of(model["glb"])
	for a in ACCESSORIES:
		if not (kind in a["kinds"]):
			continue
		if a.has("models") and not (String(model["glb"]) in a["models"]):
			continue
		out.append(a)
	return out


static func opt_index(acc: Dictionary, opt_id: String) -> int:
	for i in acc["opts"].size():
		if acc["opts"][i][0] == opt_id:
			return i
	return 0
